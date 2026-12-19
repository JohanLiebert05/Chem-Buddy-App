import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

import '../models/exam_intelligence_models.dart';

/// Generates real, professionally typeset university examination PDFs and
/// linked Answer Key PDFs using Syncfusion PDF.
class ExamPdfGenerator {
  const ExamPdfGenerator._();

  static String _pdfSafeText(String input) {
    // Standard Helvetica PDF font uses WinAnsi; map common chemistry Unicode
    // cleanly so no missing-glyph boxes appear in generated PDFs.
    return input
        .replaceAll('→', ' -> ')
        .replaceAll('⇌', ' <=> ')
        .replaceAll('↔', ' <-> ')
        .replaceAll('Δ', 'Delta ')
        .replaceAll('π', 'pi')
        .replaceAll('σ', 'sigma')
        .replaceAll('α', 'alpha')
        .replaceAll('β', 'beta')
        .replaceAll('γ', 'gamma')
        .replaceAll('λ', 'lambda')
        .replaceAll('μ', 'u')
        .replaceAll('ν', 'nu')
        .replaceAll('—', ' - ')
        .replaceAll('–', '-')
        .replaceAll('•', '*')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('…', '...')
        .replaceAll('₀', '0')
        .replaceAll('₁', '1')
        .replaceAll('₂', '2')
        .replaceAll('₃', '3')
        .replaceAll('₄', '4')
        .replaceAll('₅', '5')
        .replaceAll('₆', '6')
        .replaceAll('₇', '7')
        .replaceAll('₈', '8')
        .replaceAll('₉', '9')
        .replaceAll('⁰', '0')
        .replaceAll('¹', '1')
        .replaceAll('²', '2')
        .replaceAll('³', '3')
        .replaceAll('⁴', '4')
        .replaceAll('⁵', '5')
        .replaceAll('⁶', '6')
        .replaceAll('⁷', '7')
        .replaceAll('⁸', '8')
        .replaceAll('⁹', '9')
        .replaceAll('⁺', '+')
        .replaceAll('⁻', '-');
  }

  /// Generates a single professionally formatted predicted Question Paper PDF.
  static Uint8List generateQuestionPaperPdf(GeneratedExamPaper paper) {
    final doc = sf.PdfDocument();
    doc.documentInformation.title = _pdfSafeText(paper.title);
    doc.documentInformation.author = 'ChemBuddy Exam Intelligence';
    doc.documentInformation.subject = _pdfSafeText(paper.subject);
    _appendQuestionPaper(doc, paper);
    _stampFooters(doc, _pdfSafeText('${paper.subject} | ${paper.strategy.code}'));
    final bytes = Uint8List.fromList(doc.saveSync());
    doc.dispose();
    return bytes;
  }

  /// Generates a separate detailed Answer Key + Suggested Marking Scheme PDF.
  static Uint8List generateAnswerKeyPdf(GeneratedExamPaper paper) {
    final doc = sf.PdfDocument();
    doc.documentInformation.title = _pdfSafeText('${paper.title} - Answer Key');
    doc.documentInformation.author = 'ChemBuddy Exam Intelligence';
    doc.documentInformation.subject = _pdfSafeText(paper.subject);
    _appendAnswerKey(doc, paper);
    _stampFooters(
      doc,
      _pdfSafeText('${paper.subject} | ${paper.strategy.code} Answer Key'),
    );
    final bytes = Uint8List.fromList(doc.saveSync());
    doc.dispose();
    return bytes;
  }

  /// Generates a combined PDF containing multiple predicted question papers.
  static Uint8List generateCombinedPapersPdf(List<GeneratedExamPaper> papers) {
    final doc = sf.PdfDocument();
    doc.documentInformation.title = 'ChemBuddy Combined Predicted Question Papers';
    doc.documentInformation.author = 'ChemBuddy Exam Intelligence';
    for (final p in papers) {
      _appendQuestionPaper(doc, p);
    }
    _stampFooters(doc, 'ChemBuddy Exam Intelligence | Combined Practice Papers');
    final bytes = Uint8List.fromList(doc.saveSync());
    doc.dispose();
    return bytes;
  }

  /// Generates a combined PDF containing all linked Answer Keys.
  static Uint8List generateCombinedAnswerKeysPdf(
    List<GeneratedExamPaper> papers,
  ) {
    final doc = sf.PdfDocument();
    doc.documentInformation.title = 'ChemBuddy Combined Answer Keys';
    doc.documentInformation.author = 'ChemBuddy Exam Intelligence';
    for (final p in papers) {
      _appendAnswerKey(doc, p);
    }
    _stampFooters(doc, 'ChemBuddy Exam Intelligence | Combined Answer Keys');
    final bytes = Uint8List.fromList(doc.saveSync());
    doc.dispose();
    return bytes;
  }

  static void _appendQuestionPaper(
    sf.PdfDocument doc,
    GeneratedExamPaper paper,
  ) {
    var page = doc.pages.add();
    final pageW = page.getClientSize().width;
    final pageH = page.getClientSize().height;
    const marginX = 36.0;
    const bottomLimit = 52.0;
    final contentW = pageW - (marginX * 2);

    final fUni = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      14,
      style: sf.PdfFontStyle.bold,
    );
    final fTitle = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      11.5,
      style: sf.PdfFontStyle.bold,
    );
    final fSec = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      11,
      style: sf.PdfFontStyle.bold,
    );
    final fBody = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 10);
    final fBold = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      10,
      style: sf.PdfFontStyle.bold,
    );
    final fSmall = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 8.5);
    final ink = sf.PdfSolidBrush(sf.PdfColor(18, 24, 38));
    final muted = sf.PdfSolidBrush(sf.PdfColor(85, 96, 115));
    final accent = sf.PdfSolidBrush(sf.PdfColor(58, 52, 180));
    final rulePen = sf.PdfPen(sf.PdfColor(190, 198, 214), width: 0.8);

    double y = 26;

    void ensureSpace(double needed) {
      if (y + needed > pageH - bottomLimit) {
        page = doc.pages.add();
        y = 30;
      }
    }

    // University Header Banner
    page.graphics.drawRectangle(
      pen: sf.PdfPen(sf.PdfColor(79, 70, 229), width: 1.0),
      brush: sf.PdfSolidBrush(sf.PdfColor(246, 248, 255)),
      bounds: Rect.fromLTWH(marginX, y, contentW, 74),
    );
    page.graphics.drawString(
      _pdfSafeText(paper.university.toUpperCase()),
      fUni,
      brush: ink,
      bounds: Rect.fromLTWH(marginX + 10, y + 10, contentW - 20, 20),
      format: sf.PdfStringFormat(alignment: sf.PdfTextAlignment.center),
    );
    page.graphics.drawString(
      _pdfSafeText('${paper.subject} — ${paper.title}'),
      fTitle,
      brush: accent,
      bounds: Rect.fromLTWH(marginX + 10, y + 32, contentW - 20, 18),
      format: sf.PdfStringFormat(alignment: sf.PdfTextAlignment.center),
    );
    final durHrs = (paper.durationMinutes / 60).toStringAsFixed(1);
    page.graphics.drawString(
      _pdfSafeText(
        'Max. Marks: ${paper.computedTotalMarks}   |   Duration: ${paper.durationMinutes} min ($durHrs hrs)   |   Date: ${DateFormat.yMMMd().format(paper.generatedAt)}',
      ),
      fSmall,
      brush: muted,
      bounds: Rect.fromLTWH(marginX + 10, y + 52, contentW - 20, 16),
      format: sf.PdfStringFormat(alignment: sf.PdfTextAlignment.center),
    );
    y += 88;

    // General Instructions
    page.graphics.drawString(
      'GENERAL INSTRUCTIONS:',
      fSmall,
      brush: ink,
      bounds: Rect.fromLTWH(marginX, y, contentW, 14),
    );
    y += 14;
    for (final inst in paper.instructions) {
      final safe = _pdfSafeText('* $inst');
      final measured = fSmall.measureString(
        safe,
        layoutArea: Size(contentW - 8, 200),
      );
      ensureSpace(measured.height + 6);
      page.graphics.drawString(
        safe,
        fSmall,
        brush: muted,
        bounds: Rect.fromLTWH(marginX + 6, y, contentW - 8, measured.height + 4),
      );
      y += measured.height + 3;
    }
    y += 8;
    page.graphics.drawLine(rulePen, Offset(marginX, y), Offset(marginX + contentW, y));
    y += 14;

    // Sections & Questions
    String lastSection = '';
    for (final q in paper.questions) {
      if (q.section != lastSection) {
        lastSection = q.section;
        ensureSpace(34);
        page.graphics.drawString(
          _pdfSafeText(q.section.toUpperCase()),
          fSec,
          brush: accent,
          bounds: Rect.fromLTWH(marginX, y, contentW, 18),
        );
        y += 18;
        page.graphics.drawLine(
          rulePen,
          Offset(marginX, y),
          Offset(marginX + contentW, y),
        );
        y += 10;
      }

      final qLine = _pdfSafeText('${q.number}. ${q.question}');
      final marksTag = '[${q.marks} Marks]';
      final textW = contentW - 72;
      final measured = fBody.measureString(
        qLine,
        layoutArea: Size(textW, 400),
      );
      final blockHeight =
          measured.height + (q.internalChoice != null ? 38 : 14);
      ensureSpace(blockHeight);

      page.graphics.drawString(
        qLine,
        fBody,
        brush: ink,
        bounds: Rect.fromLTWH(marginX, y, textW, measured.height + 6),
      );
      page.graphics.drawString(
        marksTag,
        fBold,
        brush: accent,
        bounds: Rect.fromLTWH(marginX + textW + 4, y, 68, 16),
        format: sf.PdfStringFormat(alignment: sf.PdfTextAlignment.right),
      );
      y += measured.height + 6;

      if (q.internalChoice != null && q.internalChoice!.trim().isNotEmpty) {
        final orText = _pdfSafeText('OR   ${q.internalChoice!}');
        final orMeasured = fSmall.measureString(
          orText,
          layoutArea: Size(textW - 14, 240),
        );
        ensureSpace(orMeasured.height + 8);
        page.graphics.drawString(
          orText,
          fSmall,
          brush: muted,
          bounds: Rect.fromLTWH(
            marginX + 14,
            y,
            textW - 14,
            orMeasured.height + 4,
          ),
        );
        y += orMeasured.height + 6;
      }
      y += 6;
    }
  }

  static void _appendAnswerKey(sf.PdfDocument doc, GeneratedExamPaper paper) {
    var page = doc.pages.add();
    final pageW = page.getClientSize().width;
    final pageH = page.getClientSize().height;
    const marginX = 36.0;
    const bottomLimit = 52.0;
    final contentW = pageW - (marginX * 2);

    final fHeader = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      13,
      style: sf.PdfFontStyle.bold,
    );
    final fBold = sf.PdfStandardFont(
      sf.PdfFontFamily.helvetica,
      10,
      style: sf.PdfFontStyle.bold,
    );
    final fBody = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 9.5);
    final fSmall = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 8.5);
    final ink = sf.PdfSolidBrush(sf.PdfColor(18, 24, 38));
    final muted = sf.PdfSolidBrush(sf.PdfColor(85, 96, 115));
    final accent = sf.PdfSolidBrush(sf.PdfColor(16, 128, 92));
    final rulePen = sf.PdfPen(sf.PdfColor(200, 208, 220), width: 0.7);

    double y = 26;

    void ensureSpace(double needed) {
      if (y + needed > pageH - bottomLimit) {
        page = doc.pages.add();
        y = 30;
      }
    }

    page.graphics.drawString(
      _pdfSafeText('SUGGESTED ANSWER KEY & MARKING SCHEME'),
      fHeader,
      brush: accent,
      bounds: Rect.fromLTWH(marginX, y, contentW, 20),
    );
    y += 20;
    page.graphics.drawString(
      _pdfSafeText(
        '${paper.subject} | ${paper.title} | Total Marks: ${paper.computedTotalMarks} (Suggested AI/rubric scheme — not an official university scheme)',
      ),
      fSmall,
      brush: muted,
      bounds: Rect.fromLTWH(marginX, y, contentW, 18),
    );
    y += 22;
    page.graphics.drawLine(rulePen, Offset(marginX, y), Offset(marginX + contentW, y));
    y += 12;

    for (final q in paper.questions) {
      final headerStr = _pdfSafeText(
        '${q.number} (${q.marks} Marks) — ${q.topic} [${q.origin.label}]',
      );
      final ansStr = _pdfSafeText(q.suggestedAnswer);
      final rubricStr = _pdfSafeText(
        'Suggested Marking Scheme:\n${q.markingScheme.map((r) => '  * $r').join('\n')}',
      );

      final mAns = fBody.measureString(ansStr, layoutArea: Size(contentW, 500));
      final mRub = fSmall.measureString(
        rubricStr,
        layoutArea: Size(contentW, 300),
      );
      ensureSpace(22 + mAns.height + mRub.height + 16);

      page.graphics.drawString(
        headerStr,
        fBold,
        brush: ink,
        bounds: Rect.fromLTWH(marginX, y, contentW, 16),
      );
      y += 17;
      page.graphics.drawString(
        ansStr,
        fBody,
        brush: ink,
        bounds: Rect.fromLTWH(marginX, y, contentW, mAns.height + 4),
      );
      y += mAns.height + 6;
      page.graphics.drawString(
        rubricStr,
        fSmall,
        brush: muted,
        bounds: Rect.fromLTWH(marginX, y, contentW, mRub.height + 4),
      );
      y += mRub.height + 10;
      page.graphics.drawLine(
        rulePen,
        Offset(marginX, y),
        Offset(marginX + contentW, y),
      );
      y += 10;
    }
  }

  static void _stampFooters(sf.PdfDocument doc, String footerLeft) {
    final total = doc.pages.count;
    final fFooter = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 8);
    final muted = sf.PdfSolidBrush(sf.PdfColor(110, 120, 138));
    for (var i = 0; i < total; i++) {
      final p = doc.pages[i];
      final size = p.getClientSize();
      p.graphics.drawString(
        footerLeft,
        fFooter,
        brush: muted,
        bounds: Rect.fromLTWH(36, size.height - 26, size.width - 140, 14),
      );
      p.graphics.drawString(
        'Page ${i + 1} of $total',
        fFooter,
        brush: muted,
        bounds: Rect.fromLTWH(size.width - 104, size.height - 26, 68, 14),
        format: sf.PdfStringFormat(alignment: sf.PdfTextAlignment.right),
      );
    }
  }
}
