import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/exam_intelligence_models.dart';
import '../remote/supabase_service.dart';

/// Account-isolated repository + strict 2-papers-per-day testing phase quota
/// for ChemBuddy Exam Intelligence.
class ExamIntelligenceRepository {
  ExamIntelligenceRepository({LocalStore? store, SupabaseService? remote})
    : _store = store ?? LocalStore(),
      _remote = remote ?? SupabaseService.instance;

  final LocalStore _store;
  final SupabaseService _remote;
  final _uuid = const Uuid();

  /// Testing-phase daily paper generation limit.
  static const int maxPapersPerDay = 2;

  /// Explicit notice shown across the Exam Intelligence dashboard & generator.
  static const String testingPhaseNotice =
      'We are still in the testing phase — only 2 question papers per day are allowed.';

  String _dayKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  /// Number of predicted question papers generated today for this account.
  int papersGeneratedToday([DateTime? now]) {
    final raw = _store.examIntelligenceQuota.get(_dayKey(now));
    if (raw is int) return raw;
    if (raw is Map && raw['count'] is num) {
      return (raw['count'] as num).toInt();
    }
    return 0;
  }

  /// Remaining question papers allowed today (0..2).
  int remainingPapersToday([DateTime? now]) {
    final rem = maxPapersPerDay - papersGeneratedToday(now);
    return rem < 0 ? 0 : rem;
  }

  bool canGeneratePapers(int requestedCount, [DateTime? now]) {
    return requestedCount > 0 && requestedCount <= remainingPapersToday(now);
  }

  /// Atomically records generated papers against today's 2-paper limit.
  Future<void> recordGeneratedPapers(int count, [DateTime? now]) async {
    if (count <= 0) return;
    final key = _dayKey(now);
    final next = papersGeneratedToday(now) + count;
    await _store.examIntelligenceQuota.put(key, {
      'date': key,
      'count': next,
      'updated_at': (now ?? DateTime.now()).toIso8601String(),
    });
  }

  List<ExamIntelligenceProject> listProjects() {
    final list = _store
        .all(_store.examIntelligenceProjects)
        .map(ExamIntelligenceProject.fromJson)
        .toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  ExamIntelligenceProject? getProject(String id) {
    final raw = _store.examIntelligenceProjects.get(id);
    if (raw is! Map) return null;
    return ExamIntelligenceProject.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<ExamIntelligenceProject> createProject({
    required String examName,
    required String subject,
    String university = '',
    String degree = 'MSc Chemistry',
    String semester = 'Semester 1',
    int? targetYear,
    int totalMarks = 70,
    int durationMinutes = 180,
    String syllabusText = '',
    String patternNotes = '',
  }) async {
    final now = DateTime.now();
    final project = ExamIntelligenceProject(
      id: _uuid.v4(),
      userId: _remote.userId,
      examName: examName.trim().isEmpty
          ? '$subject Semester Examination'
          : examName.trim(),
      subject: subject.trim().isEmpty ? 'Chemistry' : subject.trim(),
      university: university.trim(),
      degree: degree.trim().isEmpty ? 'MSc Chemistry' : degree.trim(),
      semester: semester.trim().isEmpty ? 'Semester 1' : semester.trim(),
      targetYear: targetYear ?? now.year,
      totalMarks: totalMarks.clamp(20, 200),
      durationMinutes: durationMinutes.clamp(30, 360),
      syllabusText: syllabusText.trim(),
      patternNotes: patternNotes.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await saveProject(project);
    return project;
  }

  Future<void> saveProject(ExamIntelligenceProject project) async {
    final stamped = project.copyWith(updatedAt: DateTime.now());
    await _store.put(
      _store.examIntelligenceProjects,
      stamped.id,
      stamped.toJson(),
    );
  }

  Future<void> deleteProject(String id) async {
    await _store.delete(_store.examIntelligenceProjects, id);
  }
}
