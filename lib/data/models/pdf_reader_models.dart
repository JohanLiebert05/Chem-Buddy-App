/// Persistent annotation types supported inside ChemBuddy's PDF Viewer.
enum PdfAnnotationType { highlight, note, bookmark }

/// Persistent per-document PDF highlight, page note, or user bookmark.
class PdfAnnotation {
  const PdfAnnotation({
    required this.id,
    required this.docId,
    required this.pageNumber,
    required this.type,
    required this.createdAt,
    this.text = '',
    this.note = '',
    this.colorHex = 0xFFFDE047, // Warm amber-yellow highlighter default
    this.updatedAt,
  });

  final String id;
  final String docId;

  /// 1-based page number inside the PDF.
  final int pageNumber;
  final PdfAnnotationType type;

  /// Quoted or highlighted excerpt from the page.
  final String text;

  /// User's note or comment attached to this highlight / page.
  final String note;

  /// Highlight color ARGB int.
  final int colorHex;
  final DateTime createdAt;
  final DateTime? updatedAt;

  PdfAnnotation copyWith({
    int? pageNumber,
    PdfAnnotationType? type,
    String? text,
    String? note,
    int? colorHex,
    DateTime? updatedAt,
  }) {
    return PdfAnnotation(
      id: id,
      docId: docId,
      pageNumber: pageNumber ?? this.pageNumber,
      type: type ?? this.type,
      text: text ?? this.text,
      note: note ?? this.note,
      colorHex: colorHex ?? this.colorHex,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'doc_id': docId,
    'page_number': pageNumber,
    'type': type.name,
    'text': text,
    'note': note,
    'color_hex': colorHex,
    'created_at': createdAt.toIso8601String(),
    'updated_at': (updatedAt ?? createdAt).toIso8601String(),
  };

  factory PdfAnnotation.fromJson(Map<String, dynamic> json) {
    final rawType = '${json['type'] ?? 'note'}';
    final type = PdfAnnotationType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => PdfAnnotationType.note,
    );
    return PdfAnnotation(
      id: '${json['id'] ?? ''}',
      docId: '${json['doc_id'] ?? json['docId'] ?? ''}',
      pageNumber: (json['page_number'] as num?)?.toInt() ?? 1,
      type: type,
      text: '${json['text'] ?? ''}',
      note: '${json['note'] ?? ''}',
      colorHex: (json['color_hex'] as num?)?.toInt() ?? 0xFFFDE047,
      createdAt:
          DateTime.tryParse('${json['created_at'] ?? ''}') ?? DateTime.now(),
      updatedAt: DateTime.tryParse('${json['updated_at'] ?? ''}'),
    );
  }
}

/// Real embedded PDF bookmark / Table of Contents entry.
class PdfOutlineItem {
  const PdfOutlineItem({
    required this.title,
    required this.pageNumber,
    this.depth = 0,
  });

  final String title;

  /// 1-based page number (null if outline destination does not resolve to a page).
  final int? pageNumber;
  final int depth;
}

/// A single in-document search hit with context snippet.
class PdfSearchMatch {
  const PdfSearchMatch({
    required this.pageNumber,
    required this.matchIndexOnPage,
    required this.snippet,
    required this.matchedText,
  });

  /// 1-based page number.
  final int pageNumber;
  final int matchIndexOnPage;
  final String snippet;
  final String matchedText;
}

/// Extracted PDF document metadata.
class PdfMetadataInfo {
  const PdfMetadataInfo({
    required this.pageCount,
    required this.fileSizeBytes,
    this.title = '',
    this.author = '',
    this.subject = '',
    this.keywords = '',
    this.creator = '',
    this.producer = '',
    this.creationDate,
    this.modificationDate,
  });

  final int pageCount;
  final int fileSizeBytes;
  final String title;
  final String author;
  final String subject;
  final String keywords;
  final String creator;
  final String producer;
  final DateTime? creationDate;
  final DateTime? modificationDate;
}

/// Result of inspecting a PDF's metadata, outline, and page text index.
class PdfInspectionResult {
  const PdfInspectionResult({
    required this.metadata,
    required this.outline,
    required this.pageTexts,
    this.requiresPassword = false,
    this.errorMessage,
  });

  final PdfMetadataInfo metadata;
  final List<PdfOutlineItem> outline;

  /// 1-based pageNumber -> extracted text for fast case-insensitive search.
  final Map<int, String> pageTexts;
  final bool requiresPassword;
  final String? errorMessage;

  List<PdfSearchMatch> search(String rawQuery, {bool caseSensitive = false}) {
    final q = rawQuery.trim();
    if (q.isEmpty) return const [];
    final needle = caseSensitive ? q : q.toLowerCase();
    final matches = <PdfSearchMatch>[];

    final sortedPages = pageTexts.keys.toList()..sort();
    for (final pageNum in sortedPages) {
      final rawText = pageTexts[pageNum] ?? '';
      if (rawText.isEmpty) continue;
      final normalized = rawText.replaceAll(RegExp(r'\s+'), ' ').trim();
      final haystack = caseSensitive ? normalized : normalized.toLowerCase();
      var start = 0;
      var localIdx = 0;
      while (true) {
        final hit = haystack.indexOf(needle, start);
        if (hit < 0) break;
        final ctxStart = (hit - 48).clamp(0, normalized.length);
        final ctxEnd = (hit + needle.length + 64).clamp(0, normalized.length);
        final prefix = ctxStart > 0 ? '…' : '';
        final suffix = ctxEnd < normalized.length ? '…' : '';
        final snippet = '$prefix${normalized.substring(ctxStart, ctxEnd)}$suffix';
        matches.add(
          PdfSearchMatch(
            pageNumber: pageNum,
            matchIndexOnPage: localIdx,
            snippet: snippet,
            matchedText: normalized.substring(hit, hit + needle.length),
          ),
        );
        localIdx++;
        start = hit + needle.length;
        if (matches.length >= 250) return matches;
      }
    }
    return matches;
  }
}
