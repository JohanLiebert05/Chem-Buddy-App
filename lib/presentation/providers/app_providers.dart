import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/seed_data.dart';
import '../../core/utils/attendance_math.dart';
import '../../data/local/local_store.dart';
import '../../data/models/library_models.dart';
import '../../data/models/models.dart';
import '../../data/models/pdf_study_models.dart';
import '../../data/models/smart_flashcard.dart';
import '../../data/models/timetable_entry.dart';
import '../../data/remote/notification_service.dart';
import '../../data/remote/supabase_service.dart';
import '../../data/repositories/chem_repository.dart';
import '../../data/services/daily_focus_service.dart';
import '../../data/services/flashcard_service.dart';
import '../../data/services/pdf_ai_study_service.dart';
import '../../data/services/pdf_library_service.dart';
import '../../data/services/study_analytics_service.dart';
import '../../data/services/study_session_service.dart';
import '../../data/services/timetable_parser_service.dart';

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

final chemRepositoryProvider = Provider<ChemRepository>((ref) {
  return ChemRepository(
    store: ref.watch(localStoreProvider),
    remote: SupabaseService.instance,
    notifications: NotificationService.instance,
  );
});

final appControllerProvider = NotifierProvider<AppController, AppState>(
  AppController.new,
);

final pdfAiStudyServiceProvider = Provider<PdfAiStudyService>((ref) {
  return PdfAiStudyService(
    store: ref.watch(localStoreProvider),
    remote: SupabaseService.instance,
  );
});

final flashcardServiceProvider = Provider<FlashcardService>((ref) {
  return FlashcardService(store: ref.watch(localStoreProvider));
});

final dailyFocusServiceProvider = Provider<DailyFocusService>((ref) {
  return DailyFocusService(ref.watch(localStoreProvider));
});

final studySessionServiceProvider = Provider<StudySessionService>((ref) {
  return StudySessionService(
    ref.watch(localStoreProvider),
    ref.watch(dailyFocusServiceProvider),
  );
});

final studyAnalyticsServiceProvider = Provider<StudyAnalyticsService>((ref) {
  return StudyAnalyticsService(ref.watch(localStoreProvider));
});

final shellTabProvider = StateProvider<int>((ref) => 0);

/// Memoized attendance summary — recomputes whenever any attendance record or schedule changes.
final overallAttendanceStatsProvider = Provider<SubjectAttendanceStats>((ref) {
  ref.watch(_analyticsEpochProvider);
  ref.watch(
    appControllerProvider.select(
      (s) => (
        s.attendance.length,
        s.subjects.length,
        s.slots.length,
        s.entries.length,
      ),
    ),
  );
  return ref.read(chemRepositoryProvider).overallStats();
});

/// Memoized study streak — recomputes cleanly on every attendance update.
final studyStreakProvider = Provider<int>((ref) {
  ref.watch(_analyticsEpochProvider);
  ref.watch(appControllerProvider.select((s) => s.attendance.length));
  return ref.read(chemRepositoryProvider).streak();
});

/// Counter bumped whenever controller reloads so Hive-backed derived providers stay fresh.
final _analyticsEpochProvider = StateProvider<int>((ref) => 0);

/// Memoized analytics summary shared across Home & Profile without per-build Hive parsing.
final studyAnalyticsSummaryProvider = Provider<StudyAnalyticsSummary>((ref) {
  ref.watch(_analyticsEpochProvider);
  final streak = ref.watch(studyStreakProvider);
  return ref
      .watch(studyAnalyticsServiceProvider)
      .computeSummary(streakDays: streak);
});

/// Memoized active incomplete flashcard session for Home resume card.
final incompleteFlashcardSessionProvider =
    Provider<(StudySession, SmartFlashcardSet)?>((ref) {
      ref.watch(_analyticsEpochProvider);
      ref.watch(appControllerProvider.select((s) => s.flashcards.length));
      final localStore = ref.watch(localStoreProvider);
      StudySession? incompleteSession;
      for (final raw in localStore.studySessions.values) {
        if (raw is Map && raw['completed'] != true) {
          incompleteSession = StudySession.fromJson(
            Map<String, dynamic>.from(raw),
          );
          break;
        }
      }
      if (incompleteSession == null) return null;
      final rawSet = localStore.smartSets.get(incompleteSession.flashcardSetId);
      if (rawSet is Map) {
        return (
          incompleteSession,
          SmartFlashcardSet.fromJson(Map<String, dynamic>.from(rawSet)),
        );
      }
      for (final item in localStore.smartSets.values) {
        if (item is Map && item['id'] == incompleteSession.flashcardSetId) {
          return (
            incompleteSession,
            SmartFlashcardSet.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      return null;
    });

class AppState {
  const AppState({
    required this.profile,
    required this.subjects,
    required this.attendance,
    required this.slots,
    required this.entries,
    required this.events,
    required this.notes,
    required this.pdfs,
    required this.flashcards,
    required this.reminders,
    required this.notificationPrefs,
  });

  final UserProfile profile;
  final List<Subject> subjects;
  final List<AttendanceRecord> attendance;
  final List<TimetableSlot> slots;
  final List<TimetableEntry> entries;
  final List<AcademicEvent> events;
  final List<NoteItem> notes;
  final List<PdfDoc> pdfs;
  final List<FlashcardDraft> flashcards;
  final List<AppReminder> reminders;
  final NotificationPrefs notificationPrefs;
}

class AppController extends Notifier<AppState> {
  ChemRepository get _repo => ref.read(chemRepositoryProvider);

  @override
  AppState build() {
    NotificationService.onAttendanceMarked = () {
      reload();
    };
    ref.onDispose(() {
      NotificationService.onAttendanceMarked = null;
    });
    final initial = _snapshot();
    // Reschedule notifications in background without re-deserializing all Hive boxes twice
    Future.microtask(() => _syncAndReschedule(initial));
    return initial;
  }

  AppState _snapshot() {
    return AppState(
      profile: _repo.profile(),
      subjects: _repo.subjects(),
      attendance: _repo.attendance(),
      slots: _repo.timetable(),
      entries: _repo.timetableEntries(),
      events: _repo.events(),
      notes: _repo.notes(),
      pdfs: _repo.pdfs(),
      flashcards: _repo.flashcards(),
      reminders: _repo.reminders(),
      notificationPrefs: _repo.notificationPrefs(),
    );
  }

  Future<void> reload() async {
    final next = _snapshot();
    state = next;
    ref.read(_analyticsEpochProvider.notifier).state++;
    await _syncAndReschedule(next);
  }

  Future<void> _syncAndReschedule(AppState current) async {
    try {
      await _repo.sync.flush();
    } catch (e) {
      debugPrint('[AppController] Background sync flush skipped: $e');
    }

    try {
      final localStore = _repo.store;
      final smartCards = localStore
          .all(localStore.smartCards)
          .map(SmartFlashcard.fromJson)
          .toList();
      final flashcardSets = localStore
          .all(localStore.smartSets)
          .map(SmartFlashcardSet.fromJson)
          .toList();

      // Map subject attendance stats by id, code, and name for precise notification banter
      final Map<String, SubjectAttendanceStats> subjectStats = {};
      for (final s in current.subjects) {
        final stats = _repo.statsFor(s.id);
        subjectStats[s.id] = stats;
        if (s.code.trim().isNotEmpty) {
          subjectStats[s.code.trim().toUpperCase()] = stats;
        }
        if (s.name.trim().isNotEmpty) {
          subjectStats[s.name.trim().toUpperCase()] = stats;
        }
      }
      final overallStats = _repo.overallStats();

      await NotificationService.instance.resync(
        prefs: current.profile.loggedIn
            ? current.notificationPrefs
            : current.notificationPrefs.copyWith(enabled: false),
        entries: current.entries,
        events: current.events,
        reminders: current.reminders,
        subjects: current.subjects,
        flashcardSets: flashcardSets,
        smartCards: smartCards,
        subjectStats: subjectStats,
        overallStats: overallStats,
      );
    } catch (e) {
      debugPrint('[AppController] Notification resync skipped: $e');
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _repo.saveProfile(profile);
    await reload();
  }

  Future<void> completeOnboarding({
    required String university,
    required int semester,
    required List<SeedSubject> selectedSeeds,
    String electiveName = 'Open Elective',
  }) async {
    await _repo.saveProfile(
      _repo.profile().copyWith(
        university: university,
        semester: semester,
        onboarded: true,
      ),
    );
    if (_repo.subjects().isEmpty) {
      await _repo.seedSubjects(selectedSeeds, electiveName: electiveName);
    }
    await reload();
  }

  Future<String?> authenticate({
    required String registerNumber,
    required String password,
    required String name,
    required bool signUp,
  }) async {
    if (!SupabaseService.instance.configured) {
      await _repo.loginLocal(registerNumber: registerNumber, name: name);
      await reload();
      return null;
    }
    final error = await _repo.loginRemote(
      registerNumber,
      password,
      signUp: signUp,
      name: name,
    );
    if (error == null) {
      final p = _repo.profile();
      await _repo.saveProfile(
        p.copyWith(fullName: name.isEmpty ? p.fullName : name),
      );
    }
    await reload();
    return error;
  }

  Future<void> enterGuest() async {
    await _repo.enterGuest();
    await reload();
  }

  Future<void> logout() async {
    await _repo.logout();
    await reload();
  }

  Future<void> mark({
    required String subjectId,
    required DateTime date,
    required AttendanceStatus status,
    String? slotId,
  }) async {
    await _repo.markAttendance(
      subjectId: subjectId,
      date: date,
      status: status,
      slotId: slotId,
    );
    await reload();
  }

  Future<void> markAllForDate({
    required DateTime date,
    required AttendanceStatus status,
  }) async {
    await _repo.markAllForDate(date: date, status: status);
    await reload();
  }

  Future<void> applyScannedTimetable(List<TimetableEntry> entries) async {
    await _repo.applyScannedTimetable(entries);
    await reload();
  }

  Future<void> applyPresetTimetable(TimetablePreset preset) async {
    await _repo.applyPresetTimetable(preset);
    await reload();
  }

  Future<void> saveTimetableEntry(TimetableEntry entry) async {
    await _repo.upsertTimetableEntry(entry);
    await reload();
  }

  Future<void> deleteTimetableEntry(String id) async {
    await _repo.deleteTimetableEntry(id);
    await reload();
  }

  Future<void> saveSubject(Subject subject) async {
    await _repo.upsertSubject(subject);
    await reload();
  }

  Future<void> deleteSubject(String id) async {
    await _repo.deleteSubject(id);
    await reload();
  }

  Future<void> saveEvent(AcademicEvent event) async {
    await _repo.upsertEvent(event);
    await reload();
  }

  Future<void> deleteEvent(String id) async {
    await _repo.deleteEvent(id);
    await reload();
  }

  Future<void> saveNote(NoteItem note) async {
    await _repo.upsertNote(note);
    await reload();
  }

  Future<void> deleteNote(String id) async {
    await _repo.deleteNote(id);
    await reload();
  }

  Future<void> savePdf(PdfDoc doc) async {
    await _repo.upsertPdf(doc);
    await reload();
  }

  Future<void> deletePdf(String id) async {
    final match = state.pdfs.where((d) => d.id == id);
    if (match.isNotEmpty) {
      await PdfLibraryService.instance.deleteFile(match.first.localPath);
    }
    await _repo.deletePdf(id);
    await reload();
  }

  Future<void> saveFlashcard(FlashcardDraft card) async {
    await _repo.upsertFlashcard(card);
    await reload();
  }

  Future<void> deleteFlashcard(String id) async {
    await _repo.deleteFlashcard(id);
    await reload();
  }

  Future<void> saveReminder(AppReminder reminder) async {
    await _repo.upsertReminder(reminder);
    await reload();
  }

  Future<void> deleteReminder(String id) async {
    await _repo.deleteReminder(id);
    await NotificationService.instance.cancel(id);
    await reload();
  }

  Future<void> saveNotificationPrefs(NotificationPrefs prefs) async {
    await _repo.saveNotificationPrefs(prefs);
    await reload();
  }

  bool hasCompletedTutorial() => _repo.hasCompletedTutorial();

  int tutorialStep() => _repo.tutorialStep();

  Future<void> setTutorialStep(int step) async {
    await _repo.setTutorialStep(step);
  }

  Future<void> setTutorialCompleted(bool completed) async {
    await _repo.setTutorialCompleted(completed);
    final next = _snapshot();
    state = next;
    ref.read(_analyticsEpochProvider.notifier).state++;
    unawaited(_syncAndReschedule(next));
  }

  Future<void> savePdfSummary(PdfSummary summary) async {
    await _repo.savePdfSummary(summary);
    await reload();
  }

  Future<void> savePdfTopics(String docId, List<ImportantTopic> topics) async {
    await _repo.savePdfTopics(docId, topics);
    await reload();
  }

  Future<void> saveQuiz(ChemistryQuiz quiz) async {
    await _repo.saveQuiz(quiz);
    await reload();
  }

  Future<void> saveQuizResult(QuizResult result) async {
    await _repo.saveQuizResult(result);
    await reload();
  }
}
