/// Categories of uploaded source documents inside an Exam Intelligence project.
enum ExamDocCategory {
  previousYearPaper('Previous-Year Paper'),
  answerKey('Answer Key / Solutions'),
  studyMaterial('Notes / Textbook'),
  syllabus('Official Syllabus');

  const ExamDocCategory(this.label);
  final String label;
}

/// Real multi-stage document processing states (never faked).
enum DocProcessingStage {
  uploaded('Uploaded'),
  extracting('Extracting document'),
  recognizingQuestions('Recognizing questions'),
  extractingMarks('Extracting marks'),
  identifyingTopics('Identifying topics'),
  verifying('Verifying extraction'),
  completed('Completed'),
  failed('Failed');

  const DocProcessingStage(this.label);
  final String label;
}

enum ExamQuestionType {
  mcq('Multiple Choice'),
  veryShort('Very Short Answer'),
  shortAnswer('Short Answer'),
  longAnswer('Long Answer'),
  numerical('Numerical Problem'),
  derivation('Derivation'),
  explainWithReasons('Explain with Reasons'),
  reactionMechanism('Reaction Mechanism'),
  diagramBased('Diagram-Based'),
  fillInBlank('Fill in the Blanks');

  const ExamQuestionType(this.label);
  final String label;
}

enum HistoricalPriority {
  veryHigh('Very High Historical Priority'),
  high('High Historical Priority'),
  moderate('Moderate Historical Priority'),
  lower('Lower Historical Priority');

  const HistoricalPriority(this.label);
  final String label;
}

enum EvidenceLevel {
  strong('Strong Historical Evidence'),
  moderate('Moderate Historical Evidence'),
  limited('Limited Historical Evidence');

  const EvidenceLevel(this.label);
  final String label;
}

enum QuestionOrigin {
  exactHistorical('Exact Historical Question'),
  adaptedHistorical('Adapted Historical Question'),
  syllabusGenerated('Newly Generated Syllabus Question');

  const QuestionOrigin(this.label);
  final String label;
}

/// Six distinct examination-paper generation strategies.
enum PaperStrategy {
  highPriorityPredicted(
    'PAPER 01',
    'High-Priority Predicted Paper',
    'Focuses on concepts with the strongest multi-year historical evidence and marks weight.',
  ),
  historicalPattern(
    'PAPER 02',
    'Historical Examination Pattern',
    'Mirrors the exact section structure, marks split, and question-type mix of past papers.',
  ),
  conceptualUnderstanding(
    'PAPER 03',
    'Conceptual Understanding Paper',
    'Emphasizes deep chemical reasoning, explain-with-reasons, and application questions.',
  ),
  completeSyllabus(
    'PAPER 04',
    'Complete Syllabus Coverage',
    'Balances the full official syllabus, including less-frequently tested high-value units.',
  ),
  advancedChallenging(
    'PAPER 05',
    'Advanced & Challenging Paper',
    'Targets analytical problems, multi-step reaction mechanisms, and rigorous numericals.',
  ),
  comprehensiveMock(
    'PAPER 06',
    'Comprehensive Mock Examination',
    'Combines recurring historical patterns, core fundamentals, and mixed exam formats.',
  );

  const PaperStrategy(this.code, this.title, this.description);
  final String code;
  final String title;
  final String description;
}

class QuestionSourceRef {
  const QuestionSourceRef({
    required this.docId,
    required this.docFilename,
    required this.pageNumber,
    this.examYear,
    this.questionNumber = '',
  });

  final String docId;
  final String docFilename;
  final int pageNumber;
  final int? examYear;
  final String questionNumber;

  Map<String, dynamic> toJson() => {
    'doc_id': docId,
    'doc_filename': docFilename,
    'page_number': pageNumber,
    'exam_year': examYear,
    'question_number': questionNumber,
  };

  factory QuestionSourceRef.fromJson(Map<String, dynamic> json) =>
      QuestionSourceRef(
        docId: '${json['doc_id'] ?? ''}',
        docFilename: '${json['doc_filename'] ?? ''}',
        pageNumber: (json['page_number'] as num?)?.toInt() ?? 1,
        examYear: (json['exam_year'] as num?)?.toInt(),
        questionNumber: '${json['question_number'] ?? ''}',
      );
}

class ExamDocument {
  const ExamDocument({
    required this.id,
    required this.projectId,
    required this.filename,
    required this.localPath,
    required this.category,
    required this.fileSizeBytes,
    required this.uploadedAt,
    this.pageCount = 0,
    this.stage = DocProcessingStage.uploaded,
    this.errorMessage,
    this.inferredYear,
    this.extractedPageTexts = const {},
  });

  final String id;
  final String projectId;
  final String filename;
  final String localPath;
  final ExamDocCategory category;
  final int fileSizeBytes;
  final DateTime uploadedAt;
  final int pageCount;
  final DocProcessingStage stage;
  final String? errorMessage;
  final int? inferredYear;

  /// 1-based pageNumber -> extracted text (cached so documents are not re-parsed unnecessarily).
  final Map<int, String> extractedPageTexts;

  ExamDocument copyWith({
    ExamDocCategory? category,
    int? pageCount,
    DocProcessingStage? stage,
    String? errorMessage,
    bool clearError = false,
    int? inferredYear,
    Map<int, String>? extractedPageTexts,
  }) {
    return ExamDocument(
      id: id,
      projectId: projectId,
      filename: filename,
      localPath: localPath,
      category: category ?? this.category,
      fileSizeBytes: fileSizeBytes,
      uploadedAt: uploadedAt,
      pageCount: pageCount ?? this.pageCount,
      stage: stage ?? this.stage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      inferredYear: inferredYear ?? this.inferredYear,
      extractedPageTexts: extractedPageTexts ?? this.extractedPageTexts,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'project_id': projectId,
    'filename': filename,
    'local_path': localPath,
    'category': category.name,
    'file_size_bytes': fileSizeBytes,
    'uploaded_at': uploadedAt.toIso8601String(),
    'page_count': pageCount,
    'stage': stage.name,
    'error_message': errorMessage,
    'inferred_year': inferredYear,
    'extracted_page_texts': extractedPageTexts.map(
      (k, v) => MapEntry('$k', v),
    ),
  };

  factory ExamDocument.fromJson(Map<String, dynamic> json) {
    final rawPages = json['extracted_page_texts'];
    final pageMap = <int, String>{};
    if (rawPages is Map) {
      for (final entry in rawPages.entries) {
        final p = int.tryParse('${entry.key}');
        if (p != null) pageMap[p] = '${entry.value}';
      }
    }
    return ExamDocument(
      id: '${json['id'] ?? ''}',
      projectId: '${json['project_id'] ?? ''}',
      filename: '${json['filename'] ?? ''}',
      localPath: '${json['local_path'] ?? ''}',
      category: ExamDocCategory.values.firstWhere(
        (e) => e.name == '${json['category']}',
        orElse: () => ExamDocCategory.previousYearPaper,
      ),
      fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt() ?? 0,
      uploadedAt:
          DateTime.tryParse('${json['uploaded_at'] ?? ''}') ?? DateTime.now(),
      pageCount: (json['page_count'] as num?)?.toInt() ?? 0,
      stage: DocProcessingStage.values.firstWhere(
        (e) => e.name == '${json['stage']}',
        orElse: () => DocProcessingStage.uploaded,
      ),
      errorMessage: json['error_message'] as String?,
      inferredYear: (json['inferred_year'] as num?)?.toInt(),
      extractedPageTexts: pageMap,
    );
  }
}

class ExtractedExamQuestion {
  const ExtractedExamQuestion({
    required this.id,
    required this.projectId,
    required this.docId,
    required this.docFilename,
    required this.questionNumber,
    required this.text,
    required this.marks,
    required this.type,
    required this.chapter,
    required this.topic,
    required this.pageNumber,
    this.examYear,
    this.section = 'Section A',
    this.subquestions = const [],
    this.concepts = const [],
    this.equations = const [],
    this.needsReview = false,
    this.reviewNote = '',
  });

  final String id;
  final String projectId;
  final String docId;
  final String docFilename;
  final int? examYear;
  final String questionNumber;
  final String section;
  final String text;
  final List<String> subquestions;
  final int marks;
  final ExamQuestionType type;
  final String chapter;
  final String topic;
  final List<String> concepts;
  final List<String> equations;
  final int pageNumber;
  final bool needsReview;
  final String reviewNote;

  Map<String, dynamic> toJson() => {
    'id': id,
    'project_id': projectId,
    'doc_id': docId,
    'doc_filename': docFilename,
    'exam_year': examYear,
    'question_number': questionNumber,
    'section': section,
    'text': text,
    'subquestions': subquestions,
    'marks': marks,
    'type': type.name,
    'chapter': chapter,
    'topic': topic,
    'concepts': concepts,
    'equations': equations,
    'page_number': pageNumber,
    'needs_review': needsReview,
    'review_note': reviewNote,
  };

  factory ExtractedExamQuestion.fromJson(Map<String, dynamic> json) =>
      ExtractedExamQuestion(
        id: '${json['id'] ?? ''}',
        projectId: '${json['project_id'] ?? ''}',
        docId: '${json['doc_id'] ?? ''}',
        docFilename: '${json['doc_filename'] ?? ''}',
        examYear: (json['exam_year'] as num?)?.toInt(),
        questionNumber: '${json['question_number'] ?? 'Q1'}',
        section: '${json['section'] ?? 'Section A'}',
        text: '${json['text'] ?? ''}',
        subquestions: (json['subquestions'] as List? ?? [])
            .map((e) => '$e')
            .toList(),
        marks: (json['marks'] as num?)?.toInt() ?? 5,
        type: ExamQuestionType.values.firstWhere(
          (e) => e.name == '${json['type']}',
          orElse: () => ExamQuestionType.shortAnswer,
        ),
        chapter: '${json['chapter'] ?? 'General Chemistry'}',
        topic: '${json['topic'] ?? 'Core Concepts'}',
        concepts: (json['concepts'] as List? ?? []).map((e) => '$e').toList(),
        equations: (json['equations'] as List? ?? []).map((e) => '$e').toList(),
        pageNumber: (json['page_number'] as num?)?.toInt() ?? 1,
        needsReview: json['needs_review'] as bool? ?? false,
        reviewNote: '${json['review_note'] ?? ''}',
      );
}

class RepeatedQuestionCluster {
  const RepeatedQuestionCluster({
    required this.canonicalConcept,
    required this.representativeQuestion,
    required this.occurrences,
    required this.yearsAppeared,
    required this.totalMarks,
    required this.questionTypes,
    required this.sourceRefs,
  });

  final String canonicalConcept;
  final String representativeQuestion;
  final int occurrences;
  final List<int> yearsAppeared;
  final int totalMarks;
  final List<ExamQuestionType> questionTypes;
  final List<QuestionSourceRef> sourceRefs;

  Map<String, dynamic> toJson() => {
    'canonical_concept': canonicalConcept,
    'representative_question': representativeQuestion,
    'occurrences': occurrences,
    'years_appeared': yearsAppeared,
    'total_marks': totalMarks,
    'question_types': questionTypes.map((e) => e.name).toList(),
    'source_refs': sourceRefs.map((e) => e.toJson()).toList(),
  };

  factory RepeatedQuestionCluster.fromJson(Map<String, dynamic> json) =>
      RepeatedQuestionCluster(
        canonicalConcept: '${json['canonical_concept'] ?? ''}',
        representativeQuestion: '${json['representative_question'] ?? ''}',
        occurrences: (json['occurrences'] as num?)?.toInt() ?? 1,
        yearsAppeared: (json['years_appeared'] as List? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        totalMarks: (json['total_marks'] as num?)?.toInt() ?? 0,
        questionTypes: (json['question_types'] as List? ?? [])
            .map(
              (e) => ExamQuestionType.values.firstWhere(
                (t) => t.name == '$e',
                orElse: () => ExamQuestionType.shortAnswer,
              ),
            )
            .toList(),
        sourceRefs: (json['source_refs'] as List? ?? [])
            .whereType<Map>()
            .map((e) => QuestionSourceRef.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class TopicTrendStat {
  const TopicTrendStat({
    required this.topic,
    required this.chapter,
    required this.appearances,
    required this.yearsAppeared,
    required this.totalMarks,
    required this.averageMarks,
    required this.trendLabel,
    required this.commonFormats,
    required this.sourceRefs,
    this.mostRecentYear,
  });

  final String topic;
  final String chapter;
  final int appearances;
  final List<int> yearsAppeared;
  final int totalMarks;
  final double averageMarks;
  final int? mostRecentYear;
  final String trendLabel;
  final List<ExamQuestionType> commonFormats;
  final List<QuestionSourceRef> sourceRefs;

  Map<String, dynamic> toJson() => {
    'topic': topic,
    'chapter': chapter,
    'appearances': appearances,
    'years_appeared': yearsAppeared,
    'total_marks': totalMarks,
    'average_marks': averageMarks,
    'most_recent_year': mostRecentYear,
    'trend_label': trendLabel,
    'common_formats': commonFormats.map((e) => e.name).toList(),
    'source_refs': sourceRefs.map((e) => e.toJson()).toList(),
  };

  factory TopicTrendStat.fromJson(Map<String, dynamic> json) => TopicTrendStat(
    topic: '${json['topic'] ?? ''}',
    chapter: '${json['chapter'] ?? ''}',
    appearances: (json['appearances'] as num?)?.toInt() ?? 0,
    yearsAppeared: (json['years_appeared'] as List? ?? [])
        .map((e) => (e as num).toInt())
        .toList(),
    totalMarks: (json['total_marks'] as num?)?.toInt() ?? 0,
    averageMarks: (json['average_marks'] as num?)?.toDouble() ?? 0.0,
    mostRecentYear: (json['most_recent_year'] as num?)?.toInt(),
    trendLabel: '${json['trend_label'] ?? 'Consistent'}',
    commonFormats: (json['common_formats'] as List? ?? [])
        .map(
          (e) => ExamQuestionType.values.firstWhere(
            (t) => t.name == '$e',
            orElse: () => ExamQuestionType.shortAnswer,
          ),
        )
        .toList(),
    sourceRefs: (json['source_refs'] as List? ?? [])
        .whereType<Map>()
        .map((e) => QuestionSourceRef.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

class HistoricalAnalysisReport {
  const HistoricalAnalysisReport({
    required this.analyzedAt,
    required this.totalPapers,
    required this.yearsCovered,
    required this.totalQuestions,
    required this.repeatedClusters,
    required this.topicStats,
    required this.chapterMarks,
    required this.sectionMarks,
    required this.typeDistribution,
    required this.uncoveredSyllabusTopics,
  });

  final DateTime analyzedAt;
  final int totalPapers;
  final List<int> yearsCovered;
  final int totalQuestions;
  final List<RepeatedQuestionCluster> repeatedClusters;
  final List<TopicTrendStat> topicStats;
  final Map<String, int> chapterMarks;
  final Map<String, int> sectionMarks;
  final Map<String, int> typeDistribution;
  final List<String> uncoveredSyllabusTopics;

  Map<String, dynamic> toJson() => {
    'analyzed_at': analyzedAt.toIso8601String(),
    'total_papers': totalPapers,
    'years_covered': yearsCovered,
    'total_questions': totalQuestions,
    'repeated_clusters': repeatedClusters.map((e) => e.toJson()).toList(),
    'topic_stats': topicStats.map((e) => e.toJson()).toList(),
    'chapter_marks': chapterMarks,
    'section_marks': sectionMarks,
    'type_distribution': typeDistribution,
    'uncovered_syllabus_topics': uncoveredSyllabusTopics,
  };

  factory HistoricalAnalysisReport.fromJson(Map<String, dynamic> json) =>
      HistoricalAnalysisReport(
        analyzedAt:
            DateTime.tryParse('${json['analyzed_at'] ?? ''}') ?? DateTime.now(),
        totalPapers: (json['total_papers'] as num?)?.toInt() ?? 0,
        yearsCovered: (json['years_covered'] as List? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        totalQuestions: (json['total_questions'] as num?)?.toInt() ?? 0,
        repeatedClusters: (json['repeated_clusters'] as List? ?? [])
            .whereType<Map>()
            .map(
              (e) =>
                  RepeatedQuestionCluster.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
        topicStats: (json['topic_stats'] as List? ?? [])
            .whereType<Map>()
            .map((e) => TopicTrendStat.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        chapterMarks: (json['chapter_marks'] as Map? ?? {}).map(
          (k, v) => MapEntry('$k', (v as num).toInt()),
        ),
        sectionMarks: (json['section_marks'] as Map? ?? {}).map(
          (k, v) => MapEntry('$k', (v as num).toInt()),
        ),
        typeDistribution: (json['type_distribution'] as Map? ?? {}).map(
          (k, v) => MapEntry('$k', (v as num).toInt()),
        ),
        uncoveredSyllabusTopics:
            (json['uncovered_syllabus_topics'] as List? ?? [])
                .map((e) => '$e')
                .toList(),
      );
}

class ProbableQuestion {
  const ProbableQuestion({
    required this.id,
    required this.question,
    required this.chapter,
    required this.topic,
    required this.suggestedMarks,
    required this.type,
    required this.priority,
    required this.evidenceLevel,
    required this.origin,
    required this.reason,
    required this.relatedHistoricalQuestions,
    required this.yearsAppeared,
    required this.sourceRefs,
  });

  final String id;
  final String question;
  final String chapter;
  final String topic;
  final int suggestedMarks;
  final ExamQuestionType type;
  final HistoricalPriority priority;
  final EvidenceLevel evidenceLevel;
  final QuestionOrigin origin;
  final String reason;
  final List<String> relatedHistoricalQuestions;
  final List<int> yearsAppeared;
  final List<QuestionSourceRef> sourceRefs;

  Map<String, dynamic> toJson() => {
    'id': id,
    'question': question,
    'chapter': chapter,
    'topic': topic,
    'suggested_marks': suggestedMarks,
    'type': type.name,
    'priority': priority.name,
    'evidence_level': evidenceLevel.name,
    'origin': origin.name,
    'reason': reason,
    'related_historical_questions': relatedHistoricalQuestions,
    'years_appeared': yearsAppeared,
    'source_refs': sourceRefs.map((e) => e.toJson()).toList(),
  };

  factory ProbableQuestion.fromJson(Map<String, dynamic> json) =>
      ProbableQuestion(
        id: '${json['id'] ?? ''}',
        question: '${json['question'] ?? ''}',
        chapter: '${json['chapter'] ?? ''}',
        topic: '${json['topic'] ?? ''}',
        suggestedMarks: (json['suggested_marks'] as num?)?.toInt() ?? 5,
        type: ExamQuestionType.values.firstWhere(
          (e) => e.name == '${json['type']}',
          orElse: () => ExamQuestionType.shortAnswer,
        ),
        priority: HistoricalPriority.values.firstWhere(
          (e) => e.name == '${json['priority']}',
          orElse: () => HistoricalPriority.moderate,
        ),
        evidenceLevel: EvidenceLevel.values.firstWhere(
          (e) => e.name == '${json['evidence_level']}',
          orElse: () => EvidenceLevel.moderate,
        ),
        origin: QuestionOrigin.values.firstWhere(
          (e) => e.name == '${json['origin']}',
          orElse: () => QuestionOrigin.adaptedHistorical,
        ),
        reason: '${json['reason'] ?? ''}',
        relatedHistoricalQuestions:
            (json['related_historical_questions'] as List? ?? [])
                .map((e) => '$e')
                .toList(),
        yearsAppeared: (json['years_appeared'] as List? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        sourceRefs: (json['source_refs'] as List? ?? [])
            .whereType<Map>()
            .map((e) => QuestionSourceRef.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class GeneratedExamQuestion {
  const GeneratedExamQuestion({
    required this.number,
    required this.section,
    required this.question,
    required this.marks,
    required this.type,
    required this.topic,
    required this.origin,
    required this.suggestedAnswer,
    required this.markingScheme,
    this.internalChoice,
    this.equations = const [],
  });

  final String number;
  final String section;
  final String question;
  final int marks;
  final ExamQuestionType type;
  final String topic;
  final QuestionOrigin origin;
  final String? internalChoice;
  final String suggestedAnswer;
  final List<String> markingScheme;
  final List<String> equations;

  Map<String, dynamic> toJson() => {
    'number': number,
    'section': section,
    'question': question,
    'marks': marks,
    'type': type.name,
    'topic': topic,
    'origin': origin.name,
    'internal_choice': internalChoice,
    'suggested_answer': suggestedAnswer,
    'marking_scheme': markingScheme,
    'equations': equations,
  };

  factory GeneratedExamQuestion.fromJson(Map<String, dynamic> json) =>
      GeneratedExamQuestion(
        number: '${json['number'] ?? 'Q1'}',
        section: '${json['section'] ?? 'Section A'}',
        question: '${json['question'] ?? ''}',
        marks: (json['marks'] as num?)?.toInt() ?? 5,
        type: ExamQuestionType.values.firstWhere(
          (e) => e.name == '${json['type']}',
          orElse: () => ExamQuestionType.shortAnswer,
        ),
        topic: '${json['topic'] ?? ''}',
        origin: QuestionOrigin.values.firstWhere(
          (e) => e.name == '${json['origin']}',
          orElse: () => QuestionOrigin.adaptedHistorical,
        ),
        internalChoice: json['internal_choice'] as String?,
        suggestedAnswer: '${json['suggested_answer'] ?? ''}',
        markingScheme: (json['marking_scheme'] as List? ?? [])
            .map((e) => '$e')
            .toList(),
        equations: (json['equations'] as List? ?? []).map((e) => '$e').toList(),
      );
}

class GeneratedExamPaper {
  const GeneratedExamPaper({
    required this.id,
    required this.projectId,
    required this.paperIndex,
    required this.strategy,
    required this.title,
    required this.university,
    required this.subject,
    required this.totalMarks,
    required this.durationMinutes,
    required this.instructions,
    required this.questions,
    required this.generatedAt,
    this.modelUsed = 'deterministic-hybrid',
    this.inferredAssumptions = const [],
  });

  final String id;
  final String projectId;
  final int paperIndex;
  final PaperStrategy strategy;
  final String title;
  final String university;
  final String subject;
  final int totalMarks;
  final int durationMinutes;
  final List<String> instructions;
  final List<GeneratedExamQuestion> questions;
  final DateTime generatedAt;
  final String modelUsed;
  final List<String> inferredAssumptions;

  int get computedTotalMarks =>
      questions.fold<int>(0, (sum, q) => sum + q.marks);

  Map<String, dynamic> toJson() => {
    'id': id,
    'project_id': projectId,
    'paper_index': paperIndex,
    'strategy': strategy.name,
    'title': title,
    'university': university,
    'subject': subject,
    'total_marks': totalMarks,
    'duration_minutes': durationMinutes,
    'instructions': instructions,
    'questions': questions.map((e) => e.toJson()).toList(),
    'generated_at': generatedAt.toIso8601String(),
    'model_used': modelUsed,
    'inferred_assumptions': inferredAssumptions,
  };

  factory GeneratedExamPaper.fromJson(Map<String, dynamic> json) =>
      GeneratedExamPaper(
        id: '${json['id'] ?? ''}',
        projectId: '${json['project_id'] ?? ''}',
        paperIndex: (json['paper_index'] as num?)?.toInt() ?? 1,
        strategy: PaperStrategy.values.firstWhere(
          (e) => e.name == '${json['strategy']}',
          orElse: () => PaperStrategy.highPriorityPredicted,
        ),
        title: '${json['title'] ?? 'Predicted Practice Paper'}',
        university: '${json['university'] ?? ''}',
        subject: '${json['subject'] ?? ''}',
        totalMarks: (json['total_marks'] as num?)?.toInt() ?? 70,
        durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 180,
        instructions: (json['instructions'] as List? ?? [])
            .map((e) => '$e')
            .toList(),
        questions: (json['questions'] as List? ?? [])
            .whereType<Map>()
            .map(
              (e) =>
                  GeneratedExamQuestion.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
        generatedAt:
            DateTime.tryParse('${json['generated_at'] ?? ''}') ??
            DateTime.now(),
        modelUsed: '${json['model_used'] ?? 'deterministic-hybrid'}',
        inferredAssumptions: (json['inferred_assumptions'] as List? ?? [])
            .map((e) => '$e')
            .toList(),
      );
}

class ExamAttemptRecord {
  const ExamAttemptRecord({
    required this.id,
    required this.projectId,
    required this.paperId,
    required this.paperTitle,
    required this.startedAt,
    required this.submittedAt,
    required this.durationSeconds,
    required this.answers,
    required this.questionScores,
    required this.totalEstimatedMarks,
    required this.maxMarks,
    required this.weakTopics,
    required this.recommendedRevision,
  });

  final String id;
  final String projectId;
  final String paperId;
  final String paperTitle;
  final DateTime startedAt;
  final DateTime submittedAt;
  final int durationSeconds;
  final Map<String, String> answers;
  final Map<String, double> questionScores;
  final double totalEstimatedMarks;
  final int maxMarks;
  final List<String> weakTopics;
  final List<String> recommendedRevision;

  double get percentage =>
      maxMarks > 0 ? (totalEstimatedMarks / maxMarks) * 100.0 : 0.0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'project_id': projectId,
    'paper_id': paperId,
    'paper_title': paperTitle,
    'started_at': startedAt.toIso8601String(),
    'submitted_at': submittedAt.toIso8601String(),
    'duration_seconds': durationSeconds,
    'answers': answers,
    'question_scores': questionScores,
    'total_estimated_marks': totalEstimatedMarks,
    'max_marks': maxMarks,
    'weak_topics': weakTopics,
    'recommended_revision': recommendedRevision,
  };

  factory ExamAttemptRecord.fromJson(Map<String, dynamic> json) =>
      ExamAttemptRecord(
        id: '${json['id'] ?? ''}',
        projectId: '${json['project_id'] ?? ''}',
        paperId: '${json['paper_id'] ?? ''}',
        paperTitle: '${json['paper_title'] ?? ''}',
        startedAt:
            DateTime.tryParse('${json['started_at'] ?? ''}') ?? DateTime.now(),
        submittedAt:
            DateTime.tryParse('${json['submitted_at'] ?? ''}') ??
            DateTime.now(),
        durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
        answers: (json['answers'] as Map? ?? {}).map(
          (k, v) => MapEntry('$k', '$v'),
        ),
        questionScores: (json['question_scores'] as Map? ?? {}).map(
          (k, v) => MapEntry('$k', (v as num).toDouble()),
        ),
        totalEstimatedMarks:
            (json['total_estimated_marks'] as num?)?.toDouble() ?? 0.0,
        maxMarks: (json['max_marks'] as num?)?.toInt() ?? 70,
        weakTopics: (json['weak_topics'] as List? ?? [])
            .map((e) => '$e')
            .toList(),
        recommendedRevision: (json['recommended_revision'] as List? ?? [])
            .map((e) => '$e')
            .toList(),
      );
}

class ExamIntelligenceProject {
  const ExamIntelligenceProject({
    required this.id,
    required this.examName,
    required this.subject,
    required this.university,
    required this.degree,
    required this.semester,
    required this.targetYear,
    required this.totalMarks,
    required this.durationMinutes,
    required this.createdAt,
    required this.updatedAt,
    this.userId,
    this.syllabusText = '',
    this.patternNotes = '',
    this.documents = const [],
    this.extractedQuestions = const [],
    this.analysis,
    this.probableQuestions = const [],
    this.generatedPapers = const [],
    this.attempts = const [],
  });

  final String id;
  final String? userId;
  final String examName;
  final String subject;
  final String university;
  final String degree;
  final String semester;
  final int targetYear;
  final int totalMarks;
  final int durationMinutes;
  final String syllabusText;
  final String patternNotes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ExamDocument> documents;
  final List<ExtractedExamQuestion> extractedQuestions;
  final HistoricalAnalysisReport? analysis;
  final List<ProbableQuestion> probableQuestions;
  final List<GeneratedExamPaper> generatedPapers;
  final List<ExamAttemptRecord> attempts;

  ExamIntelligenceProject copyWith({
    String? examName,
    String? subject,
    String? university,
    String? degree,
    String? semester,
    int? targetYear,
    int? totalMarks,
    int? durationMinutes,
    String? syllabusText,
    String? patternNotes,
    DateTime? updatedAt,
    List<ExamDocument>? documents,
    List<ExtractedExamQuestion>? extractedQuestions,
    HistoricalAnalysisReport? analysis,
    List<ProbableQuestion>? probableQuestions,
    List<GeneratedExamPaper>? generatedPapers,
    List<ExamAttemptRecord>? attempts,
  }) {
    return ExamIntelligenceProject(
      id: id,
      userId: userId,
      examName: examName ?? this.examName,
      subject: subject ?? this.subject,
      university: university ?? this.university,
      degree: degree ?? this.degree,
      semester: semester ?? this.semester,
      targetYear: targetYear ?? this.targetYear,
      totalMarks: totalMarks ?? this.totalMarks,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      syllabusText: syllabusText ?? this.syllabusText,
      patternNotes: patternNotes ?? this.patternNotes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      documents: documents ?? this.documents,
      extractedQuestions: extractedQuestions ?? this.extractedQuestions,
      analysis: analysis ?? this.analysis,
      probableQuestions: probableQuestions ?? this.probableQuestions,
      generatedPapers: generatedPapers ?? this.generatedPapers,
      attempts: attempts ?? this.attempts,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'exam_name': examName,
    'subject': subject,
    'university': university,
    'degree': degree,
    'semester': semester,
    'target_year': targetYear,
    'total_marks': totalMarks,
    'duration_minutes': durationMinutes,
    'syllabus_text': syllabusText,
    'pattern_notes': patternNotes,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'documents': documents.map((e) => e.toJson()).toList(),
    'extracted_questions': extractedQuestions.map((e) => e.toJson()).toList(),
    'analysis': analysis?.toJson(),
    'probable_questions': probableQuestions.map((e) => e.toJson()).toList(),
    'generated_papers': generatedPapers.map((e) => e.toJson()).toList(),
    'attempts': attempts.map((e) => e.toJson()).toList(),
  };

  factory ExamIntelligenceProject.fromJson(Map<String, dynamic> json) =>
      ExamIntelligenceProject(
        id: '${json['id'] ?? ''}',
        userId: json['user_id'] as String?,
        examName: '${json['exam_name'] ?? 'Semester Examination'}',
        subject: '${json['subject'] ?? 'Chemistry'}',
        university: '${json['university'] ?? ''}',
        degree: '${json['degree'] ?? 'MSc Chemistry'}',
        semester: '${json['semester'] ?? 'Sem 1'}',
        targetYear: (json['target_year'] as num?)?.toInt() ?? DateTime.now().year,
        totalMarks: (json['total_marks'] as num?)?.toInt() ?? 70,
        durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 180,
        syllabusText: '${json['syllabus_text'] ?? ''}',
        patternNotes: '${json['pattern_notes'] ?? ''}',
        createdAt:
            DateTime.tryParse('${json['created_at'] ?? ''}') ?? DateTime.now(),
        updatedAt:
            DateTime.tryParse('${json['updated_at'] ?? ''}') ?? DateTime.now(),
        documents: (json['documents'] as List? ?? [])
            .whereType<Map>()
            .map((e) => ExamDocument.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        extractedQuestions: (json['extracted_questions'] as List? ?? [])
            .whereType<Map>()
            .map(
              (e) =>
                  ExtractedExamQuestion.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
        analysis: json['analysis'] is Map
            ? HistoricalAnalysisReport.fromJson(
                Map<String, dynamic>.from(json['analysis'] as Map),
              )
            : null,
        probableQuestions: (json['probable_questions'] as List? ?? [])
            .whereType<Map>()
            .map(
              (e) => ProbableQuestion.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
        generatedPapers: (json['generated_papers'] as List? ?? [])
            .whereType<Map>()
            .map(
              (e) => GeneratedExamPaper.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
        attempts: (json['attempts'] as List? ?? [])
            .whereType<Map>()
            .map(
              (e) => ExamAttemptRecord.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList(),
      );
}
