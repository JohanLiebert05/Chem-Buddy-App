import 'package:uuid/uuid.dart';

import '../../core/constants/seed_data.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/attendance_math.dart';
import '../local/local_store.dart';
import '../models/library_models.dart';
import '../models/models.dart';
import '../models/pdf_study_models.dart';
import '../models/timetable_entry.dart';
import '../remote/notification_service.dart';
import '../remote/supabase_service.dart';
import '../services/timetable_parser_service.dart';
import '../services/gemini_orchestrator.dart';
import '../services/pending_sync_service.dart';

class ChemRepository {
  ChemRepository({
    required this.store,
    required this.remote,
    required this.notifications,
  });

  final LocalStore store;
  final SupabaseService remote;
  final NotificationService notifications;
  final _uuid = const Uuid();
  PendingSyncService get sync => PendingSyncService(store, remote);

  UserProfile profile() {
    final json = store.getProfile();
    return json == null ? const UserProfile() : UserProfile.fromJson(json);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await store.saveProfile(profile.toJson());
    final uid = remote.userId ?? profile.id;
    if (uid != null) {
      await sync.upsert('profiles', {
        'id': uid,
        'full_name': profile.fullName,
        'university': profile.university,
        'semester': profile.semester,
      });
    }
  }

  List<Subject> subjects() =>
      store.all(store.subjects).map(Subject.fromJson).toList();

  Future<void> upsertSubject(Subject subject) async {
    await store.put(store.subjects, subject.id, subject.toJson());
    final uid = remote.userId;
    if (uid != null) {
      await sync.upsert('subjects', {
        'id': subject.id,
        'user_id': uid,
        'name': subject.name,
        'code': subject.code,
        'teacher': subject.teacher,
        'color_hex': subject.colorHex.toRadixString(16),
        'is_elective': subject.isElective,
      });
    }
  }

  Future<void> deleteSubject(String id) async {
    await store.delete(store.subjects, id);
    await sync.remove('subjects', id);
  }

  Future<void> seedSubjects(
    List<SeedSubject> selected, {
    String electiveName = 'Open Elective',
  }) async {
    var i = 0;
    for (final seed in selected) {
      final subject = Subject(
        id: _uuid.v4(),
        name: seed.isElective ? electiveName : seed.name,
        code: seed.code,
        isElective: seed.isElective,
        colorHex: AppColors.subjectPalette[i % AppColors.subjectPalette.length]
            .toARGB32(),
      );
      await upsertSubject(subject);
      i++;
    }
  }

  List<TimetableSlot> timetable() =>
      store.all(store.timetable).map(TimetableSlot.fromJson).toList()
        ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

  List<TimetableSlot> slotsFor(DateTime day) {
    final all = timetable();
    final entries = timetableEntries();
    if (entries.isNotEmpty) {
      final dayEntries = entries
          .where((e) => e.weekdayNumber == day.weekday)
          .toList();
      if (dayEntries.isNotEmpty) {
        final subList = subjects();
        final slotMap = {for (final s in all) s.id: s};
        return dayEntries.map((e) {
          if (slotMap.containsKey(e.id)) {
            return slotMap[e.id]!;
          }
          Subject? sub;
          for (final s in subList) {
            if (s.code.isNotEmpty &&
                s.code.toUpperCase() == e.subjectCode.trim().toUpperCase()) {
              sub = s;
              break;
            }
            if (s.name.isNotEmpty &&
                s.name.toUpperCase() == e.subject.trim().toUpperCase()) {
              sub = s;
              break;
            }
          }
          return TimetableSlot(
            id: e.id,
            subjectId: sub?.id ?? e.id,
            weekday: e.weekdayNumber,
            startMinutes: e.startMinutes,
            endMinutes: e.endMinutes <= e.startMinutes
                ? e.startMinutes + 60
                : e.endMinutes,
            room: e.room.isNotEmpty ? e.room : e.teacherName,
          );
        }).toList()..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      }
    }
    return all.where((s) => s.weekday == day.weekday).toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
  }

  /// Remaining scheduled classes over the next ~4 weeks, from the real timetable.
  int remainingClasses({String? subjectId}) {
    var slots = timetable();
    final entries = timetableEntries();
    if (entries.isNotEmpty) {
      if (slots.isEmpty) {
        if (subjectId != null) {
          final sub = subjects().where((s) => s.id == subjectId).firstOrNull;
          final count = entries
              .where(
                (e) =>
                    (sub != null &&
                        sub.code.isNotEmpty &&
                        e.subjectCode.toUpperCase() ==
                            sub.code.toUpperCase()) ||
                    (sub != null &&
                        sub.name.isNotEmpty &&
                        e.subject.toUpperCase() == sub.name.toUpperCase()),
              )
              .length;
          return count * 4;
        }
        return entries.length * 4;
      }
      final ids = entries.map((e) => e.id).toSet();
      slots = slots.where((e) => ids.contains(e.id)).toList();
    }
    if (subjectId != null) {
      slots = slots.where((s) => s.subjectId == subjectId).toList();
    }
    return slots.length * 4;
  }

  List<AttendanceRecord> attendance() =>
      store.all(store.attendance).map(AttendanceRecord.fromJson).toList();

  AttendanceRecord? recordFor({
    required String slotId,
    required DateTime date,
  }) {
    final key = _dayKey(date);
    for (final r in attendance()) {
      if (r.slotId == slotId && _dayKey(r.date) == key) {
        return r;
      }
    }
    return null;
  }

  Future<void> markAttendance({
    required String subjectId,
    required DateTime date,
    required AttendanceStatus status,
    String? slotId,
  }) async {
    final existing = attendance().where((r) {
      return r.subjectId == subjectId &&
          _dayKey(r.date) == _dayKey(date) &&
          r.slotId == slotId;
    }).toList();
    final id = existing.isNotEmpty ? existing.first.id : _uuid.v4();
    final now = DateTime.now();
    final record = AttendanceRecord(
      id: id,
      subjectId: subjectId,
      date: DateTime(date.year, date.month, date.day),
      status: status,
      slotId: slotId,
      markedAt: now,
    );
    await store.put(store.attendance, record.id, record.toJson());
    final uid = remote.userId;
    if (uid != null) {
      await sync.upsert('attendance_records', {
        'id': record.id,
        'user_id': uid,
        'subject_id': subjectId,
        'date': _dayKey(date),
        'status': status.name,
        'slot_id': slotId,
        'marked_at': now.toIso8601String(),
      });
    }
  }

  Future<void> markAllForDate({
    required DateTime date,
    required AttendanceStatus status,
  }) async {
    final slots = slotsFor(date);
    for (final slot in slots) {
      await markAttendance(
        subjectId: slot.subjectId,
        date: date,
        status: status,
        slotId: slot.id,
      );
    }
  }

  TimetableSlot? nextUpcomingSlot(DateTime now) {
    final slots = slotsFor(now);
    if (slots.isEmpty) {
      return null;
    }
    final nowMinutes = now.hour * 60 + now.minute;
    for (final slot in slots) {
      if (slot.endMinutes > nowMinutes) {
        return slot;
      }
    }
    return null;
  }

  SubjectAttendanceStats statsFor(String subjectId) {
    final rows = attendance().where((r) => r.subjectId == subjectId);
    return SubjectAttendanceStats(
      present: rows.where((r) => r.status == AttendanceStatus.present).length,
      absent: rows.where((r) => r.status == AttendanceStatus.absent).length,
      postponed: rows
          .where((r) => r.status == AttendanceStatus.postponed)
          .length,
      excused: rows.where((r) => r.status == AttendanceStatus.excused).length,
    );
  }

  SubjectAttendanceStats overallStats() {
    final rows = attendance();
    return SubjectAttendanceStats(
      present: rows.where((r) => r.status == AttendanceStatus.present).length,
      absent: rows.where((r) => r.status == AttendanceStatus.absent).length,
      postponed: rows
          .where((r) => r.status == AttendanceStatus.postponed)
          .length,
      excused: rows.where((r) => r.status == AttendanceStatus.excused).length,
    );
  }

  int streak() {
    final presents =
        attendance()
            .where((r) => r.status == AttendanceStatus.present)
            .map((r) => _dayKey(r.date))
            .toSet()
            .toList()
          ..sort();
    if (presents.isEmpty) {
      return 0;
    }
    var count = 0;
    var cursor = DateTime.now();
    while (presents.contains(_dayKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    if (count == 0 && presents.contains(_dayKey(cursor))) {
      // yesterday start
    }
    if (count == 0) {
      cursor = DateTime.now().subtract(const Duration(days: 1));
      while (presents.contains(_dayKey(cursor))) {
        count++;
        cursor = cursor.subtract(const Duration(days: 1));
      }
    }
    return count;
  }

  List<double> lastSevenDayPercents() {
    final now = DateTime.now();
    return List.generate(7, (i) {
      final day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: 6 - i));
      final rows = attendance().where((r) => _dayKey(r.date) == _dayKey(day));
      final counted = rows.where(
        (r) =>
            r.status == AttendanceStatus.present ||
            r.status == AttendanceStatus.absent,
      );
      if (counted.isEmpty) {
        return 0;
      }
      final present = counted
          .where((r) => r.status == AttendanceStatus.present)
          .length;
      return present / counted.length * 100;
    });
  }

  List<AcademicEvent> events() {
    final list = store.all(store.events).map(AcademicEvent.fromJson).toList();
    list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return list;
  }

  Future<void> upsertEvent(AcademicEvent event) async {
    await store.put(store.events, event.id, event.toJson());
    await notifications.scheduleEvent(event);
    final uid = remote.userId;
    if (uid != null) {
      await sync.upsert('academic_events', {
        'id': event.id,
        'user_id': uid,
        'subject_id': event.subjectId,
        'title': event.title,
        'type': event.type.name,
        'due_date': _dayKey(event.dueDate),
        'description': event.description,
        'completed': event.completed,
      });
    }
  }

  Future<void> deleteEvent(String id) async {
    await store.delete(store.events, id);
    await notifications.cancel(id);
    await sync.remove('academic_events', id);
  }

  List<NoteItem> notes() {
    final list = store.all(store.notes).map(NoteItem.fromJson).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> upsertNote(NoteItem note) async {
    await store.put(store.notes, note.id, note.toJson());
    final uid = remote.userId;
    if (uid != null) {
      await sync.upsert('notes', {
        'id': note.id,
        'user_id': uid,
        'subject_id': note.subjectId,
        'title': note.title,
        'body': note.body,
        'updated_at': note.updatedAt.toIso8601String(),
      });
    }
  }

  Future<void> deleteNote(String id) async {
    await store.delete(store.notes, id);
    await sync.remove('notes', id);
  }

  Future<void> applyScannedTimetable(List<TimetableEntry> entries) async {
    await store.timetable.clear();
    await store.timetableEntries.clear();
    for (final entry in entries) {
      if (entry.subjectCode.trim().isEmpty &&
          entry.subject.trim().isEmpty &&
          entry.teacherName.trim().isEmpty) {
        continue;
      }
      await upsertTimetableEntry(entry);
    }
  }

  Future<void> applyPresetTimetable(TimetablePreset preset) async {
    await applyScannedTimetable(preset.entries);
  }

  List<TimetableEntry> timetableEntries() {
    var list = store
        .all(store.timetableEntries)
        .map(TimetableEntry.fromJson)
        .toList();
    if (list.isEmpty) {
      final defaultEntries = TimetableParserService.getOrganicPresetEntries();
      for (final entry in defaultEntries) {
        store.put(store.timetableEntries, entry.id, entry.toJson());
        final code = entry.subjectCode.trim().toUpperCase();
        var subject = subjects()
            .where((s) => s.code.toUpperCase() == code)
            .firstOrNull;
        if (subject == null) {
          subject = Subject(
            id: _uuid.v4(),
            name: entry.subject.trim().isNotEmpty
                ? entry.subject.trim()
                : (code.isEmpty ? 'Class' : code),
            code: code.isEmpty ? 'SCAN' : code,
            teacher: entry.teacherName,
            colorHex: AppColors
                .subjectPalette[subjects().length %
                    AppColors.subjectPalette.length]
                .toARGB32(),
          );
          store.put(store.subjects, subject.id, subject.toJson());
        }
        final slot = TimetableSlot(
          id: entry.id,
          subjectId: subject.id,
          weekday: entry.weekdayNumber,
          startMinutes: entry.startMinutes,
          endMinutes: entry.endMinutes <= entry.startMinutes
              ? entry.startMinutes + 60
              : entry.endMinutes,
          room: entry.room.isNotEmpty ? entry.room : entry.teacherName,
        );
        store.put(store.timetable, slot.id, slot.toJson());
      }
      list = store
          .all(store.timetableEntries)
          .map(TimetableEntry.fromJson)
          .toList();
    }
    list.sort((a, b) {
      final d = a.weekdayNumber.compareTo(b.weekdayNumber);
      if (d != 0) {
        return d;
      }
      return a.startMinutes.compareTo(b.startMinutes);
    });
    return list;
  }

  Future<void> upsertTimetableEntry(TimetableEntry entry) async {
    await store.put(store.timetableEntries, entry.id, entry.toJson());
    final subject = await _matchOrCreateSubject(entry);
    final slot = TimetableSlot(
      id: entry.id,
      subjectId: subject.id,
      weekday: entry.weekdayNumber,
      startMinutes: entry.startMinutes,
      endMinutes: entry.endMinutes <= entry.startMinutes
          ? entry.startMinutes + 60
          : entry.endMinutes,
      room: entry.room.isNotEmpty ? entry.room : entry.teacherName,
    );
    await store.put(store.timetable, slot.id, slot.toJson());
  }

  Future<void> deleteTimetableEntry(String id) async {
    await store.delete(store.timetableEntries, id);
    await store.delete(store.timetable, id);
  }

  Future<Subject> _matchOrCreateSubject(TimetableEntry entry) async {
    final code = entry.subjectCode.trim().toUpperCase();
    for (final subject in subjects()) {
      if (subject.code.toUpperCase() == code ||
          (code.isNotEmpty && subject.name.toUpperCase().contains(code))) {
        if (entry.teacherName.isNotEmpty && subject.teacher.isEmpty) {
          await upsertSubject(subject.copyWith(teacher: entry.teacherName));
          return subject.copyWith(teacher: entry.teacherName);
        }
        return subject;
      }
    }
    final created = Subject(
      id: _uuid.v4(),
      name: entry.subject.trim().isNotEmpty
          ? entry.subject.trim()
          : (code.isEmpty ? 'Class' : code),
      code: code.isEmpty ? 'SCAN' : code,
      teacher: entry.teacherName,
      colorHex: AppColors
          .subjectPalette[subjects().length % AppColors.subjectPalette.length]
          .toARGB32(),
    );
    await upsertSubject(created);
    return created;
  }

  List<PdfDoc> pdfs() {
    final list = store.all(store.pdfs).map(PdfDoc.fromJson).toList();
    list.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    return list;
  }

  Future<void> upsertPdf(PdfDoc doc) =>
      store.put(store.pdfs, doc.id, doc.toJson());

  Future<void> deletePdf(String id) => store.delete(store.pdfs, id);

  List<FlashcardDraft> flashcards() {
    final list = store
        .all(store.flashcards)
        .map(FlashcardDraft.fromJson)
        .toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> upsertFlashcard(FlashcardDraft card) =>
      store.put(store.flashcards, card.id, card.toJson());

  Future<void> deleteFlashcard(String id) => store.delete(store.flashcards, id);

  List<AppReminder> reminders() {
    final list = store.all(store.reminders).map(AppReminder.fromJson).toList();
    list.sort((a, b) => a.when.compareTo(b.when));
    return list;
  }

  Future<void> upsertReminder(AppReminder reminder) =>
      store.put(store.reminders, reminder.id, reminder.toJson());

  Future<void> deleteReminder(String id) => store.delete(store.reminders, id);

  NotificationPrefs notificationPrefs() {
    final raw = store.settings.get('notifications');
    if (raw is Map) {
      return NotificationPrefs.fromJson(Map<String, dynamic>.from(raw));
    }
    return const NotificationPrefs();
  }

  Future<void> saveNotificationPrefs(NotificationPrefs prefs) =>
      store.settings.put('notifications', prefs.toJson());

  Future<void> enterGuest() async {
    final setup = profile();
    final setupSubjects = !setup.loggedIn && setup.id == null
        ? subjects()
        : <Subject>[];
    if (remote.userId != null) {
      await remote.signOut();
    }
    GeminiOrchestrator.instance.clearCache();
    await HiveBoxes.switchAccount('guest:local');
    final saved = profile();
    if (subjects().isEmpty) {
      for (final subject in setupSubjects) {
        await store.put(store.subjects, subject.id, subject.toJson());
      }
    }
    await store.saveProfile(
      UserProfile(
        fullName: saved.fullName.isEmpty ? 'Guest' : saved.fullName,
        university: saved.university.isEmpty
            ? setup.university
            : saved.university,
        semester: saved.university.isEmpty ? setup.semester : saved.semester,
        loggedIn: true,
        onboarded: true,
        isGuest: true,
      ).toJson(),
    );
  }

  Future<void> loginLocal({
    required String registerNumber,
    required String name,
    String role = 'student',
  }) async {
    final account = remote.userId != null
        ? 'user:${remote.userId}'
        : 'local:${registerNumber.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}';
    await HiveBoxes.switchAccount(account, registerNumber: registerNumber);
    GeminiOrchestrator.instance.clearCache();
    final current = profile();
    String resolvedName = name.trim();
    bool isRollNumber(String s) =>
        RegExp(r'^[0-9A-Za-z]{2,4}\d{2,8}$').hasMatch(s) ||
        RegExp(r'^\d+$').hasMatch(s);

    if (resolvedName.isEmpty || isRollNumber(resolvedName)) {
      if (current.fullName.trim().isNotEmpty &&
          !isRollNumber(current.fullName.trim()) &&
          current.fullName.trim() != registerNumber.trim()) {
        resolvedName = current.fullName.trim();
      } else if (registerNumber.trim().isNotEmpty &&
          !RegExp(r'^\d+$').hasMatch(registerNumber.trim())) {
        resolvedName = registerNumber.trim();
      } else {
        resolvedName = isRollNumber(name.trim()) ? '' : name.trim();
      }
    }

    if (resolvedName.isEmpty) {
      resolvedName = 'Student';
    }

    await saveProfile(
      current.copyWith(
        registerNumber: registerNumber.isNotEmpty
            ? registerNumber
            : '2024MSC001',
        fullName: resolvedName,
        role: role,
        isGuest: false,
        loggedIn: true,
        onboarded: true,
        id: remote.userId ?? current.id ?? _uuid.v4(),
      ),
    );
  }

  Future<String?> loginRemote(
    String registerNumber,
    String password, {
    required bool signUp,
    required String name,
  }) async {
    if (!remote.configured) {
      await loginLocal(registerNumber: registerNumber, name: name);
      return null;
    }
    try {
      if (signUp) {
        await remote.signUpWithRegisterNumber(name, registerNumber, password);
      } else {
        await remote.signInWithRegisterNumber(registerNumber, password);
      }

      String role = 'student';
      String resolvedName = name.trim();
      final remoteProfile = await remote.fetchProfile();
      if (remoteProfile != null) {
        if (remoteProfile['role'] != null) {
          role = remoteProfile['role'] as String;
        }
        if (resolvedName.isEmpty && remoteProfile['full_name'] != null) {
          final rName = (remoteProfile['full_name'] as String).trim();
          if (rName.isNotEmpty) {
            resolvedName = rName;
          }
        }
      }

      await loginLocal(
        registerNumber: registerNumber,
        name: resolvedName,
        role: role,
      );
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> logout() async {
    await remote.signOut();
    final current = profile();
    await store.saveProfile(current.copyWith(loggedIn: false).toJson());
    GeminiOrchestrator.instance.clearCache();
    await HiveBoxes.switchAccount('guest');
    await store.saveProfile(const UserProfile(onboarded: true).toJson());
  }

  // --- Tutorial & First-Time Onboarding State ---
  bool hasCompletedTutorial() {
    try {
      return store.appTutorialState.get('completed', defaultValue: false) ==
          true;
    } catch (_) {
      return false;
    }
  }

  int tutorialStep() {
    try {
      final raw = store.appTutorialState.get('step', defaultValue: 0);
      return raw is int ? raw : 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> setTutorialStep(int step) async {
    await store.appTutorialState.put('step', step);
  }

  Future<void> setTutorialCompleted(bool completed) async {
    await store.appTutorialState.put('completed', completed);
    if (completed) {
      await store.appTutorialState.put('step', 0);
      await store.appTutorialState.put(
        'completed_at',
        DateTime.now().toIso8601String(),
      );
    }
  }

  // --- PDF Study Persistence ---
  PdfSummary? getPdfSummary(String docId) {
    final raw = store.pdfSummaries.get(docId);
    if (raw is Map) {
      return PdfSummary.fromJson(Map<String, dynamic>.from(raw));
    }
    return null;
  }

  Future<void> savePdfSummary(PdfSummary summary) => store.put(
    store.pdfSummaries,
    summary.docId.isNotEmpty ? summary.docId : summary.id,
    summary.toJson(),
  );

  List<ImportantTopic> getPdfTopics(String docId) {
    final raw = store.pdfTopics.get(docId);
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => ImportantTopic.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }

  Future<void> savePdfTopics(String docId, List<ImportantTopic> topics) =>
      store.pdfTopics.put(docId, topics.map((t) => t.toJson()).toList());

  List<ChemistryQuiz> getPdfQuizzes(String docId) {
    final all = store
        .all(store.pdfQuizzes)
        .map(ChemistryQuiz.fromJson)
        .toList();
    if (docId.isEmpty) {
      return all;
    }
    return all.where((q) => q.docId == docId).toList();
  }

  Future<void> saveQuiz(ChemistryQuiz quiz) =>
      store.put(store.pdfQuizzes, quiz.id, quiz.toJson());

  List<QuizResult> getQuizResults(String? quizId) {
    final all = store.all(store.quizResults).map(QuizResult.fromJson).toList();
    all.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    if (quizId == null) {
      return all;
    }
    return all.where((r) => r.quizId == quizId).toList();
  }

  Future<void> saveQuizResult(QuizResult result) =>
      store.put(store.quizResults, result.id, result.toJson());

  String newId() => _uuid.v4();

  String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
