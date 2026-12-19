/// UI and persistence states for a Smart Flashcard in a study session.
enum FlashcardUiState {
  unanswered,
  answering,
  submitted,
  revealed,
  easy,
  difficult,
  skipped,
  completed,
}

/// Anki / SM-2 Spaced Repetition card lifecycle states.
enum FlashcardSrState {
  newCard, // Never reviewed
  learning, // Currently in short learning steps
  review, // Graduated to day-based interval reviews
  mature, // Retained over multiple reviews (interval >= 21 days)
  lapse, // Previously learned, but forgotten (Again pressed)
}

/// Anki-style 4-button recall rating choices.
enum FlashcardRating {
  again, // "I didn't remember"
  hard, // "I remembered, but with difficulty"
  good, // "I remembered normally"
  easy, // "I remembered immediately"
}

/// Concept difficulty level for filtering and adaptive study.
enum FlashcardDifficulty { easy, medium, hard }

/// Distinct study modes for focused flashcard sessions.
enum ReviewMode {
  all,
  difficult, // Weak / lapsed cards
  skipped,
  due, // Due-today cards
  newCards, // Learn mode (new cards)
  spacedRepetition, // Daily SM-2 revision queue
  randomPractice, // Shuffled practice mode
  testMode, // Graded test mode (scores accuracy without hints)
}

/// Age-based cleanup filter presets for deleting older flashcards safely.
enum FlashcardAgeFilter {
  olderThan7Days,
  olderThan30Days,
  olderThan90Days,
  olderThan6Months,
  customRange,
}

class SmartFlashcardSet {
  const SmartFlashcardSet({
    required this.id,
    required this.title,
    required this.sourceFileName,
    required this.topic,
    required this.cardCount,
    required this.createdAt,
    this.subject = '',
    this.updatedAt,
    this.userId,
  });

  final String id;
  final String? userId;
  final String title;
  final String sourceFileName;
  final String topic;
  final String subject;
  final int cardCount;
  final DateTime createdAt;
  final DateTime? updatedAt;

  SmartFlashcardSet copyWith({
    String? title,
    String? sourceFileName,
    String? topic,
    String? subject,
    int? cardCount,
    DateTime? updatedAt,
  }) {
    return SmartFlashcardSet(
      id: id,
      userId: userId,
      title: title ?? this.title,
      sourceFileName: sourceFileName ?? this.sourceFileName,
      topic: topic ?? this.topic,
      subject: subject ?? this.subject,
      cardCount: cardCount ?? this.cardCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'title': title,
    'source_file_name': sourceFileName,
    'topic': topic,
    'subject': subject,
    'card_count': cardCount,
    'created_at': createdAt.toIso8601String(),
    'updated_at': (updatedAt ?? createdAt).toIso8601String(),
  };

  factory SmartFlashcardSet.fromJson(Map<String, dynamic> json) =>
      SmartFlashcardSet(
        id: json['id'] as String,
        userId: json['user_id'] as String? ?? json['userId'] as String?,
        title: json['title'] as String? ?? 'Flashcards',
        sourceFileName:
            (json['source_file_name'] ?? json['sourceFileName'] ?? '')
                as String,
        topic: json['topic'] as String? ?? '',
        subject: json['subject'] as String? ?? '',
        cardCount:
            json['card_count'] as int? ?? json['cardCount'] as int? ?? 0,
        createdAt:
            DateTime.tryParse(
              '${json['created_at'] ?? json['createdAt'] ?? ''}',
            ) ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(
          '${json['updated_at'] ?? json['updatedAt'] ?? ''}',
        ),
      );
}

/// Chemistry flashcard formats spanning Q&A, definitions, formulas, fill-in-the-blank,
/// mechanisms, comparisons, applications, and multiple-choice revision.
enum FlashcardType {
  recall, // Basic Q&A
  definition, // Core chemical definition
  formula, // Formula / numerical law
  fillInBlank, // Cloze / fill-in-the-blank
  mechanism, // Reaction & curved-arrow mechanism
  comparison, // Concept comparison
  application, // Real-world / synthetic application
  multipleChoice, // Multiple-choice revision card
  understanding, // Conceptual why/how
  examQuestion, // University exam rubric
}

extension FlashcardTypeLabel on FlashcardType {
  String get displayLabel => switch (this) {
    FlashcardType.recall => 'Q&A',
    FlashcardType.definition => 'Definition',
    FlashcardType.formula => 'Formula',
    FlashcardType.fillInBlank => 'Fill-in-Blank',
    FlashcardType.mechanism => 'Reaction',
    FlashcardType.comparison => 'Comparison',
    FlashcardType.application => 'Application',
    FlashcardType.multipleChoice => 'MCQ',
    FlashcardType.understanding => 'Concept',
    FlashcardType.examQuestion => 'Exam',
  };
}

class SmartFlashcard {
  const SmartFlashcard({
    required this.id,
    required this.setId,
    required this.question,
    required this.answer,
    required this.position,
    this.topic = '',
    this.subject = '',
    this.explanation = '',
    this.difficulty = FlashcardDifficulty.medium,
    this.choices = const [],
    this.keyTerms = const [],
    this.status = FlashcardUiState.unanswered,
    this.lastUserAnswer = '',
    this.nextReviewAt,
    this.easeFactor = 2.5,
    this.intervalDays = 0,
    this.srState = FlashcardSrState.newCard,
    this.repetitionCount = 0,
    this.lapseCount = 0,
    this.lastReviewedAt,
    this.createdAt,
    this.updatedAt,
    this.isArchived = false,
    this.sourceBacklink = '',
    this.pageNumber,
    this.sourceSnippet = '',
    this.cardType = FlashcardType.understanding,
    this.isStrictPdfGrounded = false,
  });

  final String id;
  final String setId;
  final String question;
  final String answer;
  final String topic;
  final String subject;
  final String explanation;
  final FlashcardDifficulty difficulty;
  final List<String> choices;
  final List<String> keyTerms;
  final int position;
  final FlashcardUiState status;
  final String lastUserAnswer;
  final DateTime? nextReviewAt;
  final double easeFactor;
  final int intervalDays;
  final FlashcardSrState srState;
  final int repetitionCount;
  final int lapseCount;
  final DateTime? lastReviewedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isArchived;
  final String sourceBacklink;
  final int? pageNumber;
  final String sourceSnippet;
  final FlashcardType cardType;
  final bool isStrictPdfGrounded;

  bool get isNew =>
      srState == FlashcardSrState.newCard &&
      repetitionCount == 0 &&
      lastReviewedAt == null;
  bool get isLearning =>
      srState == FlashcardSrState.learning || srState == FlashcardSrState.lapse;
  bool get isMature => srState == FlashcardSrState.mature || intervalDays >= 21;
  bool get isWeak =>
      srState == FlashcardSrState.lapse ||
      lapseCount > 0 ||
      status == FlashcardUiState.difficult ||
      easeFactor < 2.0;

  bool get isDue {
    if (isArchived || isNew) {
      return false;
    }
    if (nextReviewAt == null) {
      return true;
    }
    return !nextReviewAt!.isAfter(DateTime.now());
  }

  /// Effective timestamp used by age-based cleanup filters.
  DateTime get effectiveCreatedAt =>
      createdAt ?? lastReviewedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  SmartFlashcard copyWith({
    String? setId,
    String? question,
    String? answer,
    String? topic,
    String? subject,
    String? explanation,
    FlashcardDifficulty? difficulty,
    List<String>? choices,
    int? position,
    FlashcardUiState? status,
    String? lastUserAnswer,
    List<String>? keyTerms,
    DateTime? nextReviewAt,
    double? easeFactor,
    int? intervalDays,
    FlashcardSrState? srState,
    int? repetitionCount,
    int? lapseCount,
    DateTime? lastReviewedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isArchived,
    String? sourceBacklink,
    int? pageNumber,
    String? sourceSnippet,
    FlashcardType? cardType,
    bool? isStrictPdfGrounded,
  }) {
    return SmartFlashcard(
      id: id,
      setId: setId ?? this.setId,
      question: question ?? this.question,
      answer: answer ?? this.answer,
      position: position ?? this.position,
      topic: topic ?? this.topic,
      subject: subject ?? this.subject,
      explanation: explanation ?? this.explanation,
      difficulty: difficulty ?? this.difficulty,
      choices: choices ?? this.choices,
      keyTerms: keyTerms ?? this.keyTerms,
      status: status ?? this.status,
      lastUserAnswer: lastUserAnswer ?? this.lastUserAnswer,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      easeFactor: easeFactor ?? this.easeFactor,
      intervalDays: intervalDays ?? this.intervalDays,
      srState: srState ?? this.srState,
      repetitionCount: repetitionCount ?? this.repetitionCount,
      lapseCount: lapseCount ?? this.lapseCount,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isArchived: isArchived ?? this.isArchived,
      sourceBacklink: sourceBacklink ?? this.sourceBacklink,
      pageNumber: pageNumber ?? this.pageNumber,
      sourceSnippet: sourceSnippet ?? this.sourceSnippet,
      cardType: cardType ?? this.cardType,
      isStrictPdfGrounded: isStrictPdfGrounded ?? this.isStrictPdfGrounded,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'set_id': setId,
    'question': question,
    'answer': answer,
    'topic': topic,
    'subject': subject,
    'explanation': explanation,
    'card_difficulty': difficulty.name,
    'choices': choices,
    'key_terms': keyTerms,
    'difficulty': status.name,
    'status': status.name,
    'position': position,
    'last_user_answer': lastUserAnswer,
    'next_review_at': nextReviewAt?.toIso8601String(),
    'ease_factor': easeFactor,
    'interval_days': intervalDays,
    'sr_state': srState.name,
    'repetition_count': repetitionCount,
    'lapse_count': lapseCount,
    'last_reviewed_at': lastReviewedAt?.toIso8601String(),
    'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
    'updated_at': (updatedAt ?? createdAt ?? DateTime.now()).toIso8601String(),
    'is_archived': isArchived,
    'source_backlink': sourceBacklink,
    'page_number': pageNumber,
    'source_snippet': sourceSnippet,
    'card_type': cardType.name,
    'is_strict_pdf_grounded': isStrictPdfGrounded,
  };

  factory SmartFlashcard.fromJson(Map<String, dynamic> json) {
    final rawStatus = '${json['status'] ?? json['difficulty'] ?? 'unanswered'}';
    final status = FlashcardUiState.values.firstWhere(
      (e) => e.name == rawStatus,
      orElse: () => FlashcardUiState.unanswered,
    );

    final rawSrState = json['sr_state'] as String?;
    FlashcardSrState srState;
    if (rawSrState != null) {
      srState = FlashcardSrState.values.firstWhere(
        (e) => e.name == rawSrState,
        orElse: () => FlashcardSrState.newCard,
      );
    } else {
      final interval = json['interval_days'] as int? ?? 0;
      final nextRev = json['next_review_at'] != null
          ? DateTime.tryParse('${json['next_review_at']}')
          : null;
      if (nextRev != null && interval > 0) {
        srState = interval >= 21
            ? FlashcardSrState.mature
            : FlashcardSrState.review;
      } else {
        srState = FlashcardSrState.newCard;
      }
    }

    final rawKeyTerms = json['key_terms'] ?? json['keyTerms'];
    List<String> keyTerms = const [];
    if (rawKeyTerms is List) {
      keyTerms = rawKeyTerms
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawChoices = json['choices'];
    List<String> choices = const [];
    if (rawChoices is List) {
      choices = rawChoices
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawType = '${json['card_type'] ?? json['cardType'] ?? 'understanding'}';
    final cardType = FlashcardType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => FlashcardType.understanding,
    );

    final rawDiff = '${json['card_difficulty'] ?? 'medium'}';
    final difficulty = FlashcardDifficulty.values.firstWhere(
      (e) => e.name == rawDiff,
      orElse: () => FlashcardDifficulty.medium,
    );

    return SmartFlashcard(
      id: json['id'] as String,
      setId: json['set_id'] as String? ?? json['setId'] as String? ?? '',
      question: json['question'] as String? ?? '',
      answer: json['answer'] as String? ?? '',
      topic: json['topic'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      explanation: json['explanation'] as String? ?? '',
      difficulty: difficulty,
      choices: choices,
      keyTerms: keyTerms,
      position: json['position'] as int? ?? 0,
      status: status,
      lastUserAnswer:
          json['last_user_answer'] as String? ??
          json['lastUserAnswer'] as String? ??
          '',
      nextReviewAt: json['next_review_at'] != null
          ? DateTime.tryParse('${json['next_review_at']}')
          : null,
      easeFactor: (json['ease_factor'] as num?)?.toDouble() ?? 2.5,
      intervalDays: json['interval_days'] as int? ?? 0,
      srState: srState,
      repetitionCount: json['repetition_count'] as int? ?? 0,
      lapseCount: json['lapse_count'] as int? ?? 0,
      lastReviewedAt: json['last_reviewed_at'] != null
          ? DateTime.tryParse('${json['last_reviewed_at']}')
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse('${json['created_at']}')
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse('${json['updated_at']}')
          : null,
      isArchived: (json['is_archived'] ?? json['isArchived']) as bool? ?? false,
      sourceBacklink:
          json['source_backlink'] as String? ??
          json['sourceBacklink'] as String? ??
          '',
      pageNumber: json['page_number'] as int? ?? json['pageNumber'] as int?,
      sourceSnippet:
          (json['source_snippet'] ?? json['sourceSnippet'] ?? '') as String,
      cardType: cardType,
      isStrictPdfGrounded:
          (json['is_strict_pdf_grounded'] ?? json['isStrictPdfGrounded'])
              as bool? ??
          false,
    );
  }
}

class ReviewSchedulePreview {
  const ReviewSchedulePreview({
    required this.againLabel,
    required this.hardLabel,
    required this.goodLabel,
    required this.easyLabel,
  });

  final String againLabel;
  final String hardLabel;
  final String goodLabel;
  final String easyLabel;
}

class FlashcardAttempt {
  const FlashcardAttempt({
    required this.id,
    required this.flashcardId,
    required this.userAnswer,
    required this.selfRating,
    required this.createdAt,
    this.userId,
  });

  final String id;
  final String flashcardId;
  final String? userId;
  final String userAnswer;
  final String selfRating;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'flashcard_id': flashcardId,
    'user_id': userId,
    'user_answer': userAnswer,
    'self_rating': selfRating,
    'created_at': createdAt.toIso8601String(),
  };

  factory FlashcardAttempt.fromJson(Map<String, dynamic> json) =>
      FlashcardAttempt(
        id: json['id'] as String? ?? '',
        flashcardId:
            (json['flashcard_id'] ?? json['flashcardId'] ?? '') as String,
        userId: json['user_id'] as String? ?? json['userId'] as String?,
        userAnswer: (json['user_answer'] ?? json['userAnswer'] ?? '') as String,
        selfRating: (json['self_rating'] ?? json['selfRating'] ?? '') as String,
        createdAt:
            DateTime.tryParse(
              '${json['created_at'] ?? json['createdAt'] ?? ''}',
            ) ??
            DateTime.now(),
      );
}

class StudySession {
  const StudySession({
    required this.id,
    required this.flashcardSetId,
    required this.currentPosition,
    required this.completed,
    required this.startedAt,
    this.userId,
    this.completedAt,
    this.reviewMode = 'all',
  });

  final String id;
  final String? userId;
  final String flashcardSetId;
  final int currentPosition;
  final bool completed;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String reviewMode;

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'flashcard_set_id': flashcardSetId,
    'current_position': currentPosition,
    'completed': completed,
    'started_at': startedAt.toIso8601String(),
    'completed_at': completedAt?.toIso8601String(),
    'review_mode': reviewMode,
  };

  factory StudySession.fromJson(Map<String, dynamic> json) => StudySession(
    id: json['id'] as String,
    userId: json['user_id'] as String?,
    flashcardSetId:
        json['flashcard_set_id'] as String? ??
        json['flashcardSetId'] as String? ??
        '',
    currentPosition: json['current_position'] as int? ?? 0,
    completed: json['completed'] as bool? ?? false,
    startedAt:
        DateTime.tryParse('${json['started_at'] ?? ''}') ?? DateTime.now(),
    completedAt: DateTime.tryParse('${json['completed_at'] ?? ''}'),
    reviewMode: json['review_mode'] as String? ?? 'all',
  );
}

class GeneratedCard {
  const GeneratedCard({
    required this.question,
    required this.answer,
    required this.topic,
    this.subject = '',
    this.explanation = '',
    this.difficulty = FlashcardDifficulty.medium,
    this.choices = const [],
    this.keyTerms = const [],
    this.pageNumber,
    this.sourceSnippet = '',
    this.cardType = FlashcardType.understanding,
    this.isStrictPdfGrounded = false,
  });

  final String question;
  final String answer;
  final String topic;
  final String subject;
  final String explanation;
  final FlashcardDifficulty difficulty;
  final List<String> choices;
  final List<String> keyTerms;
  final int? pageNumber;
  final String sourceSnippet;
  final FlashcardType cardType;
  final bool isStrictPdfGrounded;
}

class WeeklyStudyDay {
  const WeeklyStudyDay({
    required this.date,
    required this.label,
    required this.reviewedCount,
    required this.correctCount,
  });

  final DateTime date;
  final String label;
  final int reviewedCount;
  final int correctCount;
}

class FlashcardAnalyticsSummary {
  const FlashcardAnalyticsSummary({
    required this.totalActiveCards,
    required this.archivedCards,
    required this.newCards,
    required this.learningCards,
    required this.dueToday,
    required this.masteredCards,
    required this.weakCards,
    required this.studiedToday,
    required this.totalSessions,
    required this.correctRatePercent,
    required this.studyStreakDays,
    required this.upcomingNext7Days,
    required this.weeklyActivity,
  });

  final int totalActiveCards;
  final int archivedCards;
  final int newCards;
  final int learningCards;
  final int dueToday;
  final int masteredCards;
  final int weakCards;
  final int studiedToday;
  final int totalSessions;
  final double correctRatePercent;
  final int studyStreakDays;
  final int upcomingNext7Days;
  final List<WeeklyStudyDay> weeklyActivity;
}
