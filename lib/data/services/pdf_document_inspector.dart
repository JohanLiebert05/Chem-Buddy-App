import 'dart:typed_data';

import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/pdf_reader_models.dart';

/// Pure-Dart PDF inspector powered by Syncfusion PDF.
///
/// Extracts real metadata, embedded bookmarks/table of contents, and per-page
/// text for instant case-insensitive search with snippets — while gracefully
/// detecting password-protected, empty, or corrupted PDFs.
class PdfDocumentInspector {
  const PdfDocumentInspector._();

  static PdfInspectionResult inspect(
    Uint8List bytes, {
    String? password,
    int maxIndexedPages = 150,
  }) {
    if (bytes.isEmpty) {
      return const PdfInspectionResult(
        metadata: PdfMetadataInfo(pageCount: 0, fileSizeBytes: 0),
        outline: [],
        pageTexts: {},
        errorMessage: 'This PDF file is empty (0 bytes).',
      );
    }

    sf.PdfDocument? doc;
    try {
      doc = sf.PdfDocument(inputBytes: bytes, password: password);
      final pageCount = doc.pages.count;
      if (pageCount <= 0) {
        return PdfInspectionResult(
          metadata: PdfMetadataInfo(
            pageCount: 0,
            fileSizeBytes: bytes.length,
          ),
          outline: const [],
          pageTexts: const {},
          errorMessage: 'This PDF contains no readable pages.',
        );
      }

      final info = doc.documentInformation;
      final metadata = PdfMetadataInfo(
        pageCount: pageCount,
        fileSizeBytes: bytes.length,
        title: info.title.trim(),
        author: info.author.trim(),
        subject: info.subject.trim(),
        keywords: info.keywords.trim(),
        creator: info.creator.trim(),
        producer: info.producer.trim(),
        creationDate: info.creationDate.year > 1970 ? info.creationDate : null,
        modificationDate:
            info.modificationDate.year > 1970 ? info.modificationDate : null,
      );

      // Extract embedded PDF bookmarks / outline tree
      final outline = <PdfOutlineItem>[];
      final pageIndexByRef = <sf.PdfPage, int>{};
      for (var i = 0; i < pageCount; i++) {
        pageIndexByRef[doc.pages[i]] = i + 1;
      }

      void walkBookmarks(sf.PdfBookmarkBase parent, int depth) {
        for (var i = 0; i < parent.count; i++) {
          final bm = parent[i];
          final title = bm.title.trim();
          int? targetPage;
          final destPage = bm.destination?.page;
          if (destPage != null) {
            targetPage = pageIndexByRef[destPage];
          }
          if (title.isNotEmpty) {
            outline.add(
              PdfOutlineItem(
                title: title,
                pageNumber: targetPage,
                depth: depth.clamp(0, 4),
              ),
            );
          }
          if (bm.count > 0 && outline.length < 300) {
            walkBookmarks(bm, depth + 1);
          }
        }
      }

      if (doc.bookmarks.count > 0) {
        walkBookmarks(doc.bookmarks, 0);
      }

      // Extract per-page text for search (capped cleanly for huge documents)
      final pageTexts = <int, String>{};
      final extractor = sf.PdfTextExtractor(doc);
      final pagesToIndex =
          pageCount < maxIndexedPages ? pageCount : maxIndexedPages;
      for (var i = 0; i < pagesToIndex; i++) {
        try {
          final text = extractor.extractText(
            startPageIndex: i,
            endPageIndex: i,
          );
          if (text.trim().isNotEmpty) {
            pageTexts[i + 1] = text;
          }
        } catch (_) {
          // Skip individual image-only or malformed pages without aborting
        }
      }

      return PdfInspectionResult(
        metadata: metadata,
        outline: outline,
        pageTexts: pageTexts,
      );
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('password') ||
          msg.contains('encrypt') ||
          msg.contains('security')) {
        return PdfInspectionResult(
          metadata: PdfMetadataInfo(pageCount: 0, fileSizeBytes: bytes.length),
          outline: const [],
          pageTexts: const {},
          requiresPassword: true,
          errorMessage:
              'This PDF is password-protected. Enter the password to unlock it.',
        );
      }
      return PdfInspectionResult(
        metadata: PdfMetadataInfo(pageCount: 0, fileSizeBytes: bytes.length),
        outline: const [],
        pageTexts: const {},
        errorMessage:
            'Could not read this PDF. The file may be corrupted or use an unsupported format.',
      );
    } finally {
      doc?.dispose();
    }
  }
}

/// Account-isolated persistent repository for PDF highlights, notes, and bookmarks.
class PdfAnnotationRepository {
  PdfAnnotationRepository({required this.store});

  final LocalStore store;
  final _uuid = const Uuid();

  List<PdfAnnotation> forDocument(String docId) {
    final list = store
        .all(store.pdfAnnotations)
        .map(PdfAnnotation.fromJson)
        .where((a) => a.docId == docId)
        .toList();
    list.sort((a, b) {
      final pageCmp = a.pageNumber.compareTo(b.pageNumber);
      if (pageCmp != 0) return pageCmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  Future<PdfAnnotation> add({
    required String docId,
    required int pageNumber,
    required PdfAnnotationType type,
    String text = '',
    String note = '',
    int colorHex = 0xFFFDE047,
  }) async {
    final item = PdfAnnotation(
      id: _uuid.v4(),
      docId: docId,
      pageNumber: pageNumber,
      type: type,
      text: text.trim(),
      note: note.trim(),
      colorHex: colorHex,
      createdAt: DateTime.now(),
    );
    await store.put(store.pdfAnnotations, item.id, item.toJson());
    return item;
  }

  Future<void> update(PdfAnnotation annotation) async {
    await store.put(
      store.pdfAnnotations,
      annotation.id,
      annotation.copyWith(updatedAt: DateTime.now()).toJson(),
    );
  }

  Future<void> delete(String annotationId) async {
    await store.delete(store.pdfAnnotations, annotationId);
  }
}
