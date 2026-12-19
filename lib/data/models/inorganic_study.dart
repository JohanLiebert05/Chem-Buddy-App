import 'organic_study.dart' show StudyLength, decodeChoices, studyText;

export 'organic_study.dart' show StudyLength, decodeChoices, studyText;

/// Offline, versioned inorganic chemistry teaching content (60 levels, basics → MSc).
class InorganicQuestion {
  const InorganicQuestion(
    this.prompt,
    this.options,
    this.answer,
    this.explanation,
  );

  final String prompt;
  final List<String> options;
  final int answer;
  final String explanation;
}

class InorganicLesson {
  const InorganicLesson({
    required this.number,
    required this.chapter,
    required this.title,
    required this.hook,
    required this.simple,
    required this.reasoning,
    required this.advanced,
    required this.example,
    required this.formula,
    required this.diagram,
    required this.questions,
    required this.examTip,
  });

  final int number;
  final String chapter;
  final String title;
  final String hook;
  final String simple;
  final String reasoning;
  final String advanced;
  final String example;
  final String formula;
  final String diagram;
  final List<InorganicQuestion> questions;
  final String examTip;

  String get id => 'inorganic_${number.toString().padLeft(2, '0')}';
}

class InorganicSession {
  InorganicSession({
    required this.lesson,
    required this.minutes,
    this.phase = 0,
    this.section = 0,
    this.learnSeconds = 0,
    this.practiceSeconds = 0,
    Map<int, int>? answers,
    Map<int, int>? confidence,
    this.reflection = '',
    this.prediction = '',
    this.questionIndex = 0,
  }) : answers = answers ?? {},
       confidence = confidence ?? {};

  final int lesson;
  final int minutes;
  int phase;
  int section;
  int learnSeconds;
  int practiceSeconds;
  int questionIndex;
  String reflection;
  String prediction;
  final Map<int, int> answers;
  final Map<int, int> confidence;

  Map<String, dynamic> toJson() => {
    'lesson': lesson,
    'minutes': minutes,
    'phase': phase,
    'section': section,
    'learn': learnSeconds,
    'practice': practiceSeconds,
    'reflection': reflection,
    'prediction': prediction,
    'questionIndex': questionIndex,
    'confidence': confidence.map((k, v) => MapEntry('$k', v)),
    'answers': answers.map((k, v) => MapEntry('$k', v)),
  };

  static InorganicSession? decode(Object? value) {
    if (value is! Map ||
        value['lesson'] is! int ||
        value['lesson'] < 1 ||
        value['lesson'] > 60 ||
        ![5, 10, 15, 20].contains(value['minutes'])) {
      return null;
    }
    int bounded(String key, int max) =>
        value[key] is int ? (value[key] as int).clamp(0, max) : 0;
    return InorganicSession(
      lesson: value['lesson'] as int,
      minutes: value['minutes'] as int,
      phase: bounded('phase', 1),
      section: bounded('section', 5),
      learnSeconds: bounded('learn', 86400),
      practiceSeconds: bounded('practice', 86400),
      answers: decodeChoices(value['answers']),
      confidence: decodeChoices(value['confidence']),
      prediction: studyText(value['prediction']),
      questionIndex: bounded('questionIndex', 2),
      reflection: studyText(value['reflection']),
    );
  }
}

class InorganicProgress {
  InorganicProgress({
    Map<int, int>? scores,
    Map<String, List<int>>? mistakes,
    Set<String>? days,
    this.session,
    this.activeSeconds = 0,
    this.preferredMinutes = 5,
    this.nextClue = '',
    Map<String, Map<String, dynamic>>? journal,
  }) : scores = scores ?? {},
       mistakes = mistakes ?? {},
       days = days ?? {},
       journal = journal ?? {};

  final Map<int, int> scores;
  final Map<String, List<int>> mistakes;
  final Set<String> days;
  InorganicSession? session;
  int activeSeconds;
  int preferredMinutes;
  String nextClue;
  final Map<String, Map<String, dynamic>> journal;

  InorganicProgress snapshot() => InorganicProgress(
    scores: Map.of(scores),
    mistakes: mistakes.map((k, v) => MapEntry(k, List.of(v))),
    days: Set.of(days),
    session: InorganicSession.decode(session?.toJson()),
    activeSeconds: activeSeconds,
    preferredMinutes: preferredMinutes,
    nextClue: nextClue,
    journal: Map.of(journal),
  );

  int get completed => scores.length;

  int get xp =>
      scores.values.fold(0, (sum, correct) => sum + 40 + correct * 10);

  String get masteryTier {
    if (completed >= 60) return 'MSc Master';
    if (completed >= 45) return 'MSc Candidate';
    if (completed >= 30) return 'Coordination Specialist';
    if (completed >= 15) return 'BSc Intermediate';
    if (completed >= 5) return 'Core Builder';
    return 'Foundation';
  }

  /// Levels where the learner missed questions or flagged low confidence.
  List<int> get weakLessons {
    final ids = <int>[];
    for (final entry in mistakes.entries) {
      final n = int.tryParse(entry.key);
      if (n != null && entry.value.isNotEmpty) ids.add(n);
    }
    ids.sort();
    return ids;
  }

  bool unlocked(int number) => number == 1 || scores.containsKey(number - 1);

  int get nextLevel {
    for (var i = 1; i <= 60; i++) {
      if (!scores.containsKey(i)) return i;
    }
    return 60;
  }

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  int streak(DateTime today) {
    var date = DateTime(today.year, today.month, today.day);
    if (!days.contains(dayKey(date))) {
      date = DateTime(date.year, date.month, date.day - 1);
    }
    var count = 0;
    while (days.contains(dayKey(date))) {
      count++;
      date = DateTime(date.year, date.month, date.day - 1);
    }
    return count;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'scores': scores.map((k, v) => MapEntry('$k', v)),
    'mistakes': mistakes,
    'days': days.toList()..sort(),
    'session': session?.toJson(),
    'activeSeconds': activeSeconds,
    'preferredMinutes': preferredMinutes,
    'nextClue': nextClue,
    'journal': journal,
  };

  factory InorganicProgress.decode(Object? value) {
    if (value is! Map || value['version'] != 1) return InorganicProgress();
    final result = InorganicProgress(
      session: InorganicSession.decode(value['session']),
      preferredMinutes: StudyLength.decode(value['preferredMinutes']).minutes,
      nextClue: studyText(value['nextClue'], max: 500),
      activeSeconds: value['activeSeconds'] is int
          ? (value['activeSeconds'] as int).clamp(0, 100000000)
          : 0,
    );
    if (value['scores'] is Map) {
      for (final entry in (value['scores'] as Map).entries) {
        final n = int.tryParse('${entry.key}');
        if (n != null &&
            n >= 1 &&
            n <= 60 &&
            entry.value is int &&
            entry.value >= 2 &&
            entry.value <= 3) {
          result.scores[n] = entry.value as int;
        }
      }
    }
    if (value['days'] is List) {
      for (final day in value['days']) {
        if (day is String &&
            RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day) &&
            DateTime.tryParse(day) != null) {
          result.days.add(day);
        }
      }
    }
    if (value['mistakes'] is Map) {
      for (final e in (value['mistakes'] as Map).entries) {
        final n = int.tryParse('${e.key}');
        if (n != null && n >= 1 && n <= 60 && e.value is List) {
          result.mistakes['$n'] = (e.value as List)
              .whereType<int>()
              .where((q) => q >= 0 && q < 3)
              .toSet()
              .toList();
        }
      }
    }
    if (value['journal'] is Map) {
      for (final e in (value['journal'] as Map).entries) {
        if (e.key is! String ||
            !RegExp(r'^inorganic_([1-9]|[1-5][0-9]|60)$').hasMatch(e.key) ||
            e.value is! Map) {
          continue;
        }
        final record = e.value as Map;
        result.journal[e.key] = {
          'prediction': studyText(record['prediction']),
          'reflection': studyText(record['reflection']),
          'date': studyText(record['date'], max: 10),
          'confidence': decodeChoices(record['confidence'])
              .map((k, v) => MapEntry('$k', v)),
          'answers': decodeChoices(record['answers'])
              .map((k, v) => MapEntry('$k', v)),
        };
      }
    }
    return result;
  }
}
