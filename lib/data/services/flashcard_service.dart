import 'dart:convert';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/smart_flashcard.dart';
import '../remote/supabase_service.dart';
import 'pending_sync_service.dart';
import 'spaced_repetition_service.dart';

class DeckSrStats {
  const DeckSrStats({
    required this.total,
    required this.due,
    required this.learning,
    required this.newCount,
    required this.mature,
    this.archived = 0,
    this.weak = 0,
  });

  final int total;
  final int due;
  final int learning;
  final int newCount;
  final int mature;
  final int archived;
  final int weak;
}

class OverallSrStats {
  const OverallSrStats({
    required this.totalCards,
    required this.dueToday,
    required this.learningToday,
    required this.newToday,
    required this.matureCount,
    required this.reviewedToday,
    required this.retentionRate,
    this.archivedCount = 0,
    this.weakCount = 0,
  });

  final int totalCards;
  final int dueToday;
  final int learningToday;
  final int newToday;
  final int matureCount;
  final int reviewedToday;
  final double retentionRate;
  final int archivedCount;
  final int weakCount;
}

class FlashcardService {
  FlashcardService({required this.store, SupabaseService? remote})
    : remote = remote ?? SupabaseService.instance;

  final LocalStore store;
  final SupabaseService remote;
  final _uuid = const Uuid();
  final scheduler = const SpacedRepetitionService();

  Future<bool> get isOnline async {
    final result = await Connectivity().checkConnectivity();
    return result.any((e) => e != ConnectivityResult.none);
  }

  List<SmartFlashcardSet> sets() {
    final list = store
        .all(store.smartSets)
        .map(SmartFlashcardSet.fromJson)
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  SmartFlashcardSet? getSet(String setId) {
    final raw = store.smartSets.get(setId);
    if (raw is! Map) return null;
    return SmartFlashcardSet.fromJson(Map<String, dynamic>.from(raw));
  }

  List<SmartFlashcard> allCards({bool includeArchived = false}) {
    final list = store
        .all(store.smartCards)
        .map(SmartFlashcard.fromJson)
        .where((c) => includeArchived || !c.isArchived)
        .toList();
    return list;
  }

  List<SmartFlashcard> archivedCards([String? setId]) {
    final list = store
        .all(store.smartCards)
        .map(SmartFlashcard.fromJson)
        .where((c) => c.isArchived && (setId == null || c.setId == setId))
        .toList();
    list.sort((a, b) => b.effectiveCreatedAt.compareTo(a.effectiveCreatedAt));
    return list;
  }

  List<SmartFlashcard> cardsFor(
    String setId, {
    bool includeArchived = false,
  }) {
    final list = allCards(
      includeArchived: includeArchived,
    ).where((c) => c.setId == setId).toList();
    list.sort((a, b) => a.position.compareTo(b.position));
    return list;
  }

  Future<void> saveSet(SmartFlashcardSet set, List<SmartFlashcard> cards) async {
    await store.put(store.smartSets, set.id, set.toJson());
    for (final card in cards) {
      await store.put(store.smartCards, card.id, card.toJson());
    }
    await _saveRemote(kind: 'set', payload: set.toJson());
  }

  Future<SmartFlashcardSet> createDeck({
    required String title,
    String topic = '',
    String subject = '',
    String sourceFileName = 'Custom Deck',
  }) async {
    final now = DateTime.now();
    final deck = SmartFlashcardSet(
      id: _uuid.v4(),
      userId: remote.userId,
      title: title.trim().isEmpty ? 'Untitled Deck' : title.trim(),
      sourceFileName: sourceFileName,
      topic: topic.trim(),
      subject: subject.trim(),
      cardCount: 0,
      createdAt: now,
      updatedAt: now,
    );
    await store.put(store.smartSets, deck.id, deck.toJson());
    await _saveRemote(kind: 'set', payload: deck.toJson());
    return deck;
  }

  Future<SmartFlashcardSet?> renameDeck(
    String setId,
    String newTitle, {
    String? topic,
    String? subject,
  }) async {
    final existing = getSet(setId);
    if (existing == null) return null;
    final updated = existing.copyWith(
      title: newTitle.trim().isEmpty ? existing.title : newTitle.trim(),
      topic: topic ?? existing.topic,
      subject: subject ?? existing.subject,
      updatedAt: DateTime.now(),
    );
    await store.put(store.smartSets, updated.id, updated.toJson());
    await _saveRemote(kind: 'set', payload: updated.toJson());
    return updated;
  }

  /// Permanently deletes an entire deck and ONLY its member cards.
  Future<int> deleteDeck(String setId) async {
    final deckCards = cardsFor(setId, includeArchived: true);
    for (final card in deckCards) {
      await store.delete(store.smartCards, card.id);
      await _sync.remove('flashcards', card.id);
    }
    await store.delete(store.smartSets, setId);
    await _sync.remove('flashcard_sets', setId);
    return deckCards.length;
  }

  Future<SmartFlashcardSet> saveGeneratedSet({
    required String title,
    required String sourceFileName,
    required String topic,
    required List<GeneratedCard> generated,
    String subject = '',
  }) async {
    final now = DateTime.now();
    final set = SmartFlashcardSet(
      id: _uuid.v4(),
      userId: remote.userId,
      title: title,
      sourceFileName: sourceFileName,
      topic: topic,
      subject: subject,
      cardCount: generated.length,
      createdAt: now,
      updatedAt: now,
    );
    await store.put(store.smartSets, set.id, set.toJson());
    for (var i = 0; i < generated.length; i++) {
      final gen = generated[i];
      final card = SmartFlashcard(
        id: _uuid.v4(),
        setId: set.id,
        question: gen.question,
        answer: gen.answer,
        topic: gen.topic,
        subject: gen.subject.isNotEmpty ? gen.subject : subject,
        explanation: gen.explanation,
        difficulty: gen.difficulty,
        choices: gen.choices,
        keyTerms: gen.keyTerms,
        position: i,
        srState: FlashcardSrState.newCard,
        createdAt: now,
        updatedAt: now,
        pageNumber: gen.pageNumber,
        sourceSnippet: gen.sourceSnippet,
        cardType: gen.cardType,
        isStrictPdfGrounded: gen.isStrictPdfGrounded,
      );
      await store.put(store.smartCards, card.id, card.toJson());
    }
    await _saveRemote(kind: 'set', payload: set.toJson());
    return set;
  }

  Future<void> updateCard(SmartFlashcard card) async {
    final stamped = card.copyWith(updatedAt: DateTime.now());
    await store.put(store.smartCards, stamped.id, stamped.toJson());
    await _saveRemote(kind: 'card', payload: stamped.toJson());
  }

  /// Permanently deletes a single flashcard and syncs the deletion.
  Future<bool> deleteCard(String cardId) async {
    final raw = store.smartCards.get(cardId);
    if (raw is! Map) return false;
    final card = SmartFlashcard.fromJson(Map<String, dynamic>.from(raw));
    await store.delete(store.smartCards, cardId);
    await _sync.remove('flashcards', cardId);
    await _refreshDeckCount(card.setId);
    return true;
  }

  /// Permanently deletes a batch of flashcards, updating only affected decks.
  Future<int> deleteCards(Iterable<String> cardIds) async {
    final affectedDecks = <String>{};
    var deleted = 0;
    for (final id in cardIds.toSet()) {
      final raw = store.smartCards.get(id);
      if (raw is! Map) continue;
      final card = SmartFlashcard.fromJson(Map<String, dynamic>.from(raw));
      affectedDecks.add(card.setId);
      await store.delete(store.smartCards, id);
      await _sync.remove('flashcards', id);
      deleted++;
    }
    for (final deckId in affectedDecks) {
      await _refreshDeckCount(deckId);
    }
    return deleted;
  }

  /// Computes which flashcards match an age-based cleanup filter WITHOUT deleting them.
  List<SmartFlashcard> previewOlderCards({
    required FlashcardAgeFilter filter,
    DateTime? customStart,
    DateTime? customEnd,
    String? setId,
    bool includeArchived = true,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final candidates = (setId != null && setId.isNotEmpty)
        ? cardsFor(setId, includeArchived: includeArchived)
        : allCards(includeArchived: includeArchived);

    DateTime? cutoff;
    switch (filter) {
      case FlashcardAgeFilter.olderThan7Days:
        cutoff = now.subtract(const Duration(days: 7));
        break;
      case FlashcardAgeFilter.olderThan30Days:
        cutoff = now.subtract(const Duration(days: 30));
        break;
      case FlashcardAgeFilter.olderThan90Days:
        cutoff = now.subtract(const Duration(days: 90));
        break;
      case FlashcardAgeFilter.olderThan6Months:
        cutoff = now.subtract(const Duration(days: 180));
        break;
      case FlashcardAgeFilter.customRange:
        break;
    }

    final matched = candidates.where((card) {
      final created = card.effectiveCreatedAt;
      if (filter == FlashcardAgeFilter.customRange) {
        if (customStart != null && created.isBefore(customStart)) {
          return false;
        }
        if (customEnd != null) {
          final endOfDay = DateTime(
            customEnd.year,
            customEnd.month,
            customEnd.day,
            23,
            59,
            59,
          );
          if (created.isAfter(endOfDay)) return false;
        }
        return true;
      }
      return cutoff != null && created.isBefore(cutoff);
    }).toList();

    matched.sort(
      (a, b) => a.effectiveCreatedAt.compareTo(b.effectiveCreatedAt),
    );
    return matched;
  }

  /// Permanently deletes flashcards matching an age filter (call only after user confirmation!).
  Future<int> deleteOlderCards({
    required FlashcardAgeFilter filter,
    DateTime? customStart,
    DateTime? customEnd,
    String? setId,
    bool includeArchived = true,
    DateTime? nowOverride,
  }) async {
    final toDelete = previewOlderCards(
      filter: filter,
      customStart: customStart,
      customEnd: customEnd,
      setId: setId,
      includeArchived: includeArchived,
      nowOverride: nowOverride,
    );
    return deleteCards(toDelete.map((c) => c.id));
  }

  /// Archives or restores a single flashcard.
  Future<SmartFlashcard?> setCardArchived(String cardId, bool archived) async {
    final raw = store.smartCards.get(cardId);
    if (raw is! Map) return null;
    final card = SmartFlashcard.fromJson(Map<String, dynamic>.from(raw));
    final updated = card.copyWith(
      isArchived: archived,
      updatedAt: DateTime.now(),
    );
    await updateCard(updated);
    await _refreshDeckCount(card.setId);
    return updated;
  }

  Future<int> setCardsArchived(Iterable<String> cardIds, bool archived) async {
    var count = 0;
    for (final id in cardIds.toSet()) {
      final res = await setCardArchived(id, archived);
      if (res != null) count++;
    }
    return count;
  }

  /// Duplicates a card inside the same deck.
  Future<SmartFlashcard?> duplicateCard(String cardId) async {
    final raw = store.smartCards.get(cardId);
    if (raw is! Map) return null;
    final orig = SmartFlashcard.fromJson(Map<String, dynamic>.from(raw));
    final existing = cardsFor(orig.setId, includeArchived: true);
    final now = DateTime.now();
    final copy = SmartFlashcard(
      id: _uuid.v4(),
      setId: orig.setId,
      question: orig.question,
      answer: orig.answer,
      topic: orig.topic,
      subject: orig.subject,
      explanation: orig.explanation,
      difficulty: orig.difficulty,
      choices: orig.choices,
      keyTerms: orig.keyTerms,
      position: existing.length,
      srState: FlashcardSrState.newCard,
      createdAt: now,
      updatedAt: now,
      sourceBacklink: orig.sourceBacklink,
      pageNumber: orig.pageNumber,
      sourceSnippet: orig.sourceSnippet,
      cardType: orig.cardType,
      isStrictPdfGrounded: orig.isStrictPdfGrounded,
    );
    await updateCard(copy);
    await _refreshDeckCount(orig.setId);
    return copy;
  }

  /// Moves a flashcard to another deck, updating both decks' card counts.
  Future<SmartFlashcard?> moveCardToDeck(
    String cardId,
    String targetSetId,
  ) async {
    final raw = store.smartCards.get(cardId);
    if (raw is! Map) return null;
    final card = SmartFlashcard.fromJson(Map<String, dynamic>.from(raw));
    if (card.setId == targetSetId) return card;
    final oldSetId = card.setId;
    final targetCards = cardsFor(targetSetId, includeArchived: true);
    final moved = card.copyWith(
      setId: targetSetId,
      position: targetCards.length,
      updatedAt: DateTime.now(),
    );
    await updateCard(moved);
    await _refreshDeckCount(oldSetId);
    await _refreshDeckCount(targetSetId);
    return moved;
  }

  /// Exports flashcards (all or a specific deck) as formatted JSON.
  String exportCardsAsJson({String? setId, bool includeArchived = false}) {
    final cards = (setId != null && setId.isNotEmpty)
        ? cardsFor(setId, includeArchived: includeArchived)
        : allCards(includeArchived: includeArchived);
    final payload = {
      'exported_at': DateTime.now().toIso8601String(),
      'app': 'ChemBuddy',
      'count': cards.length,
      'cards': cards.map((c) => c.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Exports flashcards as RFC-4180 CSV (compatible with Anki / Quizlet import).
  String exportCardsAsCsv({String? setId, bool includeArchived = false}) {
    final cards = (setId != null && setId.isNotEmpty)
        ? cardsFor(setId, includeArchived: includeArchived)
        : allCards(includeArchived: includeArchived);
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    final buf = StringBuffer(
      'Question,Answer,Explanation,Topic,Subject,Type,Difficulty,Status\n',
    );
    for (final c in cards) {
      buf.writeln(
        [
          esc(c.question),
          esc(c.answer),
          esc(c.explanation),
          esc(c.topic),
          esc(c.subject),
          esc(c.cardType.displayLabel),
          esc(c.difficulty.name),
          esc(c.srState.name),
        ].join(','),
      );
    }
    return buf.toString();
  }

  Future<void> _refreshDeckCount(String setId) async {
    final deck = getSet(setId);
    if (deck == null) return;
    final activeCount = cardsFor(setId, includeArchived: false).length;
    if (deck.cardCount != activeCount) {
      final updated = deck.copyWith(
        cardCount: activeCount,
        updatedAt: DateTime.now(),
      );
      await store.put(store.smartSets, updated.id, updated.toJson());
      await _saveRemote(kind: 'set', payload: updated.toJson());
    }
  }

  /// Rates a card with Anki / SM-2 spaced repetition calculation.
  Future<SmartFlashcard> applyRating(
    String cardId,
    FlashcardRating rating,
  ) async {
    final raw = store.smartCards.get(cardId);
    if (raw is! Map) {
      throw StateError('Flashcard $cardId not found.');
    }
    final card = SmartFlashcard.fromJson(Map<String, dynamic>.from(raw));

    final scheduled = scheduler.schedule(card: card, rating: rating);
    await updateCard(scheduled);
    return scheduled;
  }

  /// Legacy compatibility wrapper
  Future<void> updateSpacedRepetition(String cardId, String rating) async {
    FlashcardRating r;
    if (rating == 'easy') {
      r = FlashcardRating.easy;
    } else if (rating == 'difficult' || rating == 'hard') {
      r = FlashcardRating.hard;
    } else if (rating == 'again') {
      r = FlashcardRating.again;
    } else {
      r = FlashcardRating.good;
    }
    await applyRating(cardId, r);
  }

  List<SmartFlashcard> getDueCards([String? setId, int limit = 50]) {
    final cards = setId != null ? cardsFor(setId) : allCards();
    final due = cards.where((c) => c.isDue).toList();
    due.sort(
      (a, b) => (a.nextReviewAt ?? DateTime.now()).compareTo(
        b.nextReviewAt ?? DateTime.now(),
      ),
    );
    return due.take(limit).toList();
  }

  List<SmartFlashcard> getNewCards([String? setId, int limit = 10]) {
    final cards = setId != null ? cardsFor(setId) : allCards();
    final newOnes = cards.where((c) => c.isNew).toList();
    newOnes.sort((a, b) => a.position.compareTo(b.position));
    return newOnes.take(limit).toList();
  }

  List<SmartFlashcard> getLearningCards([String? setId]) {
    final cards = setId != null ? cardsFor(setId) : allCards();
    return cards.where((c) => c.isLearning).toList();
  }

  List<SmartFlashcard> getWeakCards([String? setId]) {
    final cards = setId != null ? cardsFor(setId) : allCards();
    final weak = cards.where((c) => c.isWeak).toList();
    weak.sort((a, b) {
      final lapseCmp = b.lapseCount.compareTo(a.lapseCount);
      if (lapseCmp != 0) return lapseCmp;
      return a.easeFactor.compareTo(b.easeFactor);
    });
    return weak;
  }

  List<SmartFlashcard> getRandomPracticeCards([String? setId, int limit = 25]) {
    final cards = List<SmartFlashcard>.from(
      setId != null ? cardsFor(setId) : allCards(),
    );
    cards.shuffle(math.Random());
    return cards.take(limit).toList();
  }

  /// Builds a complete daily spaced repetition queue respecting limits:
  /// Learning cards (top priority) + Due Review cards (up to limit) + New cards (up to limit).
  List<SmartFlashcard> getSpacedRepetitionQueue({
    String? setId,
    int newLimit = SpacedRepetitionService.defaultDailyNewCards,
    int reviewLimit = SpacedRepetitionService.defaultDailyReviews,
  }) {
    final queue = <SmartFlashcard>[];
    final seen = <String>{};

    // 1. Learning / Lapse cards
    for (final c in getLearningCards(setId)) {
      if (seen.add(c.id)) {
        queue.add(c);
      }
    }

    // 2. Due Review cards
    for (final c in getDueCards(setId, reviewLimit)) {
      if (seen.add(c.id)) {
        queue.add(c);
      }
    }

    // 3. New cards
    for (final c in getNewCards(setId, newLimit)) {
      if (seen.add(c.id)) {
        queue.add(c);
      }
    }

    return queue;
  }

  int countDueCards(String setId) => getDueCards(setId).length;

  DeckSrStats getDeckStats(String setId) {
    final all = cardsFor(setId, includeArchived: true);
    var total = 0;
    var due = 0;
    var learning = 0;
    var newCount = 0;
    var mature = 0;
    var archived = 0;
    var weak = 0;

    for (final c in all) {
      if (c.isArchived) {
        archived++;
        continue;
      }
      total++;
      if (c.isDue) due++;
      if (c.isLearning) learning++;
      if (c.isNew) newCount++;
      if (c.isMature) mature++;
      if (c.isWeak) weak++;
    }

    return DeckSrStats(
      total: total,
      due: due,
      learning: learning,
      newCount: newCount,
      mature: mature,
      archived: archived,
      weak: weak,
    );
  }

  OverallSrStats getOverallStats() {
    final all = allCards(includeArchived: true);
    var totalActive = 0;
    var archived = 0;
    var due = 0;
    var learning = 0;
    var newCount = 0;
    var mature = 0;
    var weak = 0;

    for (final c in all) {
      if (c.isArchived) {
        archived++;
        continue;
      }
      totalActive++;
      if (c.isDue) due++;
      if (c.isLearning) learning++;
      if (c.isNew) newCount++;
      if (c.isMature) mature++;
      if (c.isWeak) weak++;
    }

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final attempts = store
        .all(store.flashcardAttempts)
        .map(FlashcardAttempt.fromJson)
        .where((a) => !a.createdAt.isBefore(todayStart))
        .toList();

    var goodOrEasy = 0;
    for (final a in attempts) {
      final rating = a.selfRating.toLowerCase();
      if (rating == 'good' || rating == 'easy') {
        goodOrEasy++;
      }
    }
    final retention = attempts.isNotEmpty
        ? (goodOrEasy / attempts.length) * 100
        : 0.0;

    return OverallSrStats(
      totalCards: totalActive,
      dueToday: due,
      learningToday: learning,
      newToday: newCount,
      matureCount: mature,
      reviewedToday: attempts.length,
      retentionRate: retention,
      archivedCount: archived,
      weakCount: weak,
    );
  }

  /// Real study analytics derived strictly from persisted Hive records.
  FlashcardAnalyticsSummary getAnalyticsSummary({DateTime? nowOverride}) {
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final next7 = today.add(const Duration(days: 7));

    final all = allCards(includeArchived: true);
    var active = 0;
    var archived = 0;
    var newCards = 0;
    var learning = 0;
    var dueToday = 0;
    var mastered = 0;
    var weak = 0;
    var upcoming7 = 0;

    for (final c in all) {
      if (c.isArchived) {
        archived++;
        continue;
      }
      active++;
      if (c.isNew) newCards++;
      if (c.isLearning) learning++;
      if (c.isDue) dueToday++;
      if (c.isMature) mastered++;
      if (c.isWeak) weak++;
      final nr = c.nextReviewAt;
      if (nr != null && nr.isAfter(now) && !nr.isAfter(next7)) {
        upcoming7++;
      }
    }

    final attempts = store
        .all(store.flashcardAttempts)
        .map(FlashcardAttempt.fromJson)
        .toList();
    final sessions = store
        .all(store.studySessions)
        .map(StudySession.fromJson)
        .toList();

    // 7-day rolling window
    final weekly = <WeeklyStudyDay>[];
    final activeDayKeys = <String>{};
    var totalCorrect = 0;
    var studiedToday = 0;

    for (final a in attempts) {
      final d = DateTime(a.createdAt.year, a.createdAt.month, a.createdAt.day);
      activeDayKeys.add('${d.year}-${d.month}-${d.day}');
      final r = a.selfRating.toLowerCase();
      if (r == 'good' || r == 'easy') {
        totalCorrect++;
      }
      if (!a.createdAt.isBefore(today)) {
        studiedToday++;
      }
    }

    for (var offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final nextDay = day.add(const Duration(days: 1));
      var count = 0;
      var correct = 0;
      for (final a in attempts) {
        if (!a.createdAt.isBefore(day) && a.createdAt.isBefore(nextDay)) {
          count++;
          final r = a.selfRating.toLowerCase();
          if (r == 'good' || r == 'easy') correct++;
        }
      }
      weekly.add(
        WeeklyStudyDay(
          date: day,
          label: DateFormat.E().format(day),
          reviewedCount: count,
          correctCount: correct,
        ),
      );
    }

    // Consecutive-day study streak ending today (or yesterday if not studied yet today)
    var streak = 0;
    var cursor = today;
    String keyOf(DateTime d) => '${d.year}-${d.month}-${d.day}';
    if (!activeDayKeys.contains(keyOf(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (activeDayKeys.contains(keyOf(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final correctRate = attempts.isEmpty
        ? 0.0
        : (totalCorrect / attempts.length) * 100.0;

    return FlashcardAnalyticsSummary(
      totalActiveCards: active,
      archivedCards: archived,
      newCards: newCards,
      learningCards: learning,
      dueToday: dueToday,
      masteredCards: mastered,
      weakCards: weak,
      studiedToday: studiedToday,
      totalSessions: sessions.length,
      correctRatePercent: correctRate,
      studyStreakDays: streak,
      upcomingNext7Days: upcoming7,
      weeklyActivity: weekly,
    );
  }

  Future<void> saveAttempt(FlashcardAttempt attempt) async {
    await store.put(store.flashcardAttempts, attempt.id, attempt.toJson());
    await _saveRemote(kind: 'attempt', payload: attempt.toJson());
  }

  Future<void> saveSession(StudySession session) async {
    await store.put(store.studySessions, session.id, session.toJson());
    await _saveRemote(kind: 'session', payload: session.toJson());
  }

  StudySession? latestSession(String setId) {
    final list = store
        .all(store.studySessions)
        .map(StudySession.fromJson)
        .where((s) => s.flashcardSetId == setId)
        .toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return list.first;
  }

  PendingSyncService get _sync => PendingSyncService(store, remote);

  Future<void> syncPending() => _sync.flush();

  Future<void> _saveRemote({
    required String kind,
    required Map<String, dynamic> payload,
  }) async {
    final table = switch (kind) {
      'set' => 'flashcard_sets',
      'card' => 'flashcards',
      'attempt' => 'flashcard_attempts',
      _ => 'study_sessions',
    };
    await _sync.upsert(table, payload);
    if (kind == 'set') {
      for (final card in cardsFor(
        payload['id'] as String,
        includeArchived: true,
      )) {
        await _sync.upsert('flashcards', card.toJson());
      }
    }
  }
}
