import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../local/local_store.dart';
import '../models/inorganic_study.dart';

/// Account-scoped offline storage for Basics of Inorganic Chemistry progress.
/// Uses independent keys from Organic Study Mode so both courses stay separate.
class InorganicProgressRepository {
  static final completions = ValueNotifier<int>(0);

  InorganicProgressRepository({
    required this.read,
    required this.write,
    bool Function()? currentAccount,
    this.accountChanges,
  }) : currentAccount = currentAccount ?? _always;

  final Object? Function() read;
  final Future<void> Function(Map<String, dynamic>) write;
  final bool Function() currentAccount;
  final Listenable? accountChanges;

  static bool _always() => true;

  factory InorganicProgressRepository.hive() {
    final account = HiveBoxes.activeAccount;
    final box = HiveBoxes.box(HiveBoxes.settings);
    final control = Hive.box(HiveBoxes.accountControl);
    Map<String, dynamic>? lastJournal;
    return InorganicProgressRepository(
      read: () {
        final raw = box.get('inorganic_study_v1');
        if (raw is! Map) return raw;
        return {
          ...raw,
          'journal':
              box.get('inorganic_study_journal_v1') ?? raw['journal'] ?? {},
        };
      },
      write: (data) async {
        final journal = Map<String, dynamic>.from(data['journal'] as Map);
        final checkpoint = Map<String, dynamic>.from(data)..remove('journal');
        final updates = <String, dynamic>{'inorganic_study_v1': checkpoint};
        if (lastJournal == null || !mapEquals(lastJournal, journal)) {
          updates['inorganic_study_journal_v1'] = journal;
        }
        await box.putAll(updates);
        lastJournal = journal;
      },
      currentAccount: () =>
          account == HiveBoxes.activeAccount &&
          control.get('active') == account,
      accountChanges: control.listenable(keys: ['active']),
    );
  }

  InorganicProgress load() =>
      currentAccount() ? InorganicProgress.decode(read()) : InorganicProgress();

  Future<void> save(InorganicProgress value) {
    if (!currentAccount()) {
      return Future.error(
        StateError('The study account changed. Reopen Inorganic Study Mode.'),
      );
    }
    return write(value.toJson());
  }

  Future<int> finish(
    InorganicProgress progress,
    InorganicSession session,
    InorganicLesson lesson,
    DateTime now,
  ) async {
    if (session.lesson != lesson.number ||
        session.answers.length != lesson.questions.length ||
        !progress.unlocked(lesson.number)) {
      throw StateError('Complete the unlocked lesson first.');
    }
    final wrong = <int>[];
    for (var i = 0; i < lesson.questions.length; i++) {
      if (session.answers[i] != lesson.questions[i].answer) wrong.add(i);
    }
    final correct = lesson.questions.length - wrong.length;
    final next = InorganicProgress.decode(progress.toJson());
    next.mistakes['${lesson.number}'] = {
      ...wrong,
      ...session.confidence.entries
          .where((e) => e.value < 2)
          .map((e) => e.key),
    }.toList()..sort();

    next.journal['inorganic_${lesson.number}'] = {
      'prediction': session.prediction,
      'reflection': session.reflection,
      'date': InorganicProgress.dayKey(now),
      'confidence': session.confidence.map((k, v) => MapEntry('$k', v)),
      'answers': session.answers.map((k, v) => MapEntry('$k', v)),
    };
    if (correct >= 2) {
      final previous = next.scores[lesson.number] ?? 0;
      if (correct > previous) next.scores[lesson.number] = correct;
      next.days.add(InorganicProgress.dayKey(now));
    }
    next.session = null;
    await save(next);

    progress.scores
      ..clear()
      ..addAll(next.scores);
    progress.days
      ..clear()
      ..addAll(next.days);
    progress.mistakes
      ..clear()
      ..addAll(next.mistakes);
    progress.journal
      ..clear()
      ..addAll(next.journal);
    progress.session = null;
    completions.value++;
    return correct;
  }
}
