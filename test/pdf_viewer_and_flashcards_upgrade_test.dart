import 'dart:io';

import 'package:chem_buddy/data/local/local_store.dart';
import 'package:chem_buddy/data/models/pdf_reader_models.dart';
import 'package:chem_buddy/data/models/smart_flashcard.dart';
import 'package:chem_buddy/data/services/flashcard_service.dart';
import 'package:chem_buddy/data/services/pdf_document_inspector.dart';
import 'package:chem_buddy/presentation/screens/smart_flashcards_hub.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;

Uint8List _buildSampleChemistryPdf() {
  final doc = sf.PdfDocument();
  doc.documentInformation.title = 'Organic Reaction Mechanisms';
  doc.documentInformation.author = 'ChemBuddy Faculty';
  doc.documentInformation.subject = 'MSc Organic Chemistry';

  final font = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 14);
  final p1 = doc.pages.add();
  p1.graphics.drawString(
    'Chapter 1: Aromaticity and Huckel 4n+2 Rule. Benzene has 6 pi electrons.',
    font,
  );
  final p2 = doc.pages.add();
  p2.graphics.drawString(
    'Chapter 2: Diels-Alder [4+2] Cycloaddition is thermally allowed suprafacially.',
    font,
  );
  final p3 = doc.pages.add();
  p3.graphics.drawString(
    'Chapter 3: SN2 backside attack proceeds with Walden inversion and benzene solvent.',
    font,
  );

  final bm1 = doc.bookmarks.add('Chapter 1: Aromaticity');
  bm1.destination = sf.PdfDestination(p1);
  final bm2 = doc.bookmarks.add('Chapter 2: Diels-Alder');
  bm2.destination = sf.PdfDestination(p2);

  final bytes = Uint8List.fromList(doc.saveSync());
  doc.dispose();
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('chembuddy_pdf_fc_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    Hive.init(tempDir.path);
    await HiveBoxes.openAll();
  });

  setUp(() async {
    await LocalStore().clearAll();
  });

  tearDownAll(() async {
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PDF Document Inspector & Persistent Annotations', () {
    test(
      'extracts metadata, embedded bookmarks/TOC, and case-insensitive search snippets',
      () {
        final bytes = _buildSampleChemistryPdf();
        final result = PdfDocumentInspector.inspect(bytes);

        expect(result.errorMessage, isNull);
        expect(result.requiresPassword, isFalse);
        expect(result.metadata.pageCount, 3);
        expect(result.metadata.title, 'Organic Reaction Mechanisms');
        expect(result.metadata.author, 'ChemBuddy Faculty');
        expect(result.outline.length, 2);
        expect(result.outline.first.title, 'Chapter 1: Aromaticity');
        expect(result.outline.first.pageNumber, 1);
        expect(result.outline[1].pageNumber, 2);

        final matches = result.search('BENZENE');
        expect(matches.length, 2);
        expect(matches.first.pageNumber, 1);
        expect(matches.last.pageNumber, 3);
        expect(matches.first.snippet.toLowerCase(), contains('benzene'));

        expect(result.search('nonexistent_xyz_molecule'), isEmpty);
      },
    );

    test('handles empty and corrupted PDF bytes gracefully', () {
      final empty = PdfDocumentInspector.inspect(Uint8List(0));
      expect(empty.errorMessage, isNotNull);

      final corrupt = PdfDocumentInspector.inspect(
        Uint8List.fromList([1, 2, 3, 4, 5, 6]),
      );
      expect(corrupt.errorMessage, isNotNull);
    });

    test('persists, updates, and deletes PDF annotations across reloads', () async {
      final repo = PdfAnnotationRepository(store: LocalStore());
      final created = await repo.add(
        docId: 'doc-1',
        pageNumber: 2,
        type: PdfAnnotationType.highlight,
        text: 'Diels-Alder [4+2] Cycloaddition',
        note: 'Key pericyclic rule',
        colorHex: 0xFF67E8F9,
      );

      var loaded = repo.forDocument('doc-1');
      expect(loaded.length, 1);
      expect(loaded.first.note, 'Key pericyclic rule');

      await repo.update(created.copyWith(note: 'Updated exam note'));
      loaded = repo.forDocument('doc-1');
      expect(loaded.first.note, 'Updated exam note');

      await repo.delete(created.id);
      expect(repo.forDocument('doc-1'), isEmpty);
    });
  });

  group('Intelligent Flashcard Service — Management, Age Cleanup & Analytics', () {
    test(
      'supports individual deletion, bulk deletion, age-based cleanup with deck protection, archive/restore, move, duplicate & export',
      () async {
        final service = FlashcardService(store: LocalStore());
        final now = DateTime(2026, 12, 19, 10, 0);

        final deckA = await service.createDeck(
          title: 'Organic Deck',
          topic: 'Organic',
        );
        final deckB = await service.createDeck(
          title: 'Inorganic Deck',
          topic: 'Inorganic',
        );

        Future<SmartFlashcard> putCard({
          required String id,
          required String setId,
          required String q,
          required int daysAgo,
        }) async {
          final card = SmartFlashcard(
            id: id,
            setId: setId,
            question: q,
            answer: 'Answer for $q',
            topic: 'Chemistry',
            position: 0,
            createdAt: now.subtract(Duration(days: daysAgo)),
          );
          await service.updateCard(card);
          return card;
        }

        await putCard(id: 'c1', setId: deckA.id, q: 'Recent 2d card', daysAgo: 2);
        await putCard(id: 'c2', setId: deckA.id, q: 'Old 45d card', daysAgo: 45);
        await putCard(id: 'c3', setId: deckA.id, q: 'Ancient 200d card', daysAgo: 200);
        await putCard(id: 'c4', setId: deckB.id, q: 'Protected 120d card', daysAgo: 120);

        // 1. Preview older than 30 days scoped to deckA only -> protects deckB!
        final preview30A = service.previewOlderCards(
          filter: FlashcardAgeFilter.olderThan30Days,
          setId: deckA.id,
          nowOverride: now,
        );
        expect(preview30A.map((c) => c.id).toSet(), {'c2', 'c3'});

        // 2. Delete older than 90 days in deckA -> removes c3 only
        final deleted90 = await service.deleteOlderCards(
          filter: FlashcardAgeFilter.olderThan90Days,
          setId: deckA.id,
          nowOverride: now,
        );
        expect(deleted90, 1);
        expect(service.cardsFor(deckA.id).map((c) => c.id).toSet(), {'c1', 'c2'});
        expect(service.cardsFor(deckB.id).map((c) => c.id).toSet(), {'c4'});

        // 3. Archive & restore
        await service.setCardArchived('c2', true);
        expect(service.cardsFor(deckA.id).map((c) => c.id).toSet(), {'c1'});
        expect(service.archivedCards(deckA.id).map((c) => c.id).toSet(), {'c2'});
        await service.setCardArchived('c2', false);
        expect(service.cardsFor(deckA.id).map((c) => c.id).toSet(), {'c1', 'c2'});

        // 4. Duplicate & move
        final dup = await service.duplicateCard('c1');
        expect(dup, isNotNull);
        await service.moveCardToDeck(dup!.id, deckB.id);
        expect(service.cardsFor(deckB.id).length, 2);

        // 5. Individual delete + bulk delete
        expect(await service.deleteCard(dup.id), isTrue);
        expect(await service.deleteCards(['c2']), 1);
        expect(service.cardsFor(deckA.id).length, 1);

        // 6. Export CSV & JSON
        final csv = service.exportCardsAsCsv();
        expect(csv, contains('Question,Answer,Explanation'));
        expect(csv, contains('Recent 2d card'));
        final jsonStr = service.exportCardsAsJson();
        expect(jsonStr, contains('"app": "ChemBuddy"'));

        // 7. SM-2 rating + real analytics (zero fake data)
        await service.applyRating('c1', FlashcardRating.good);
        await service.saveAttempt(
          FlashcardAttempt(
            id: 'att-1',
            flashcardId: 'c1',
            userAnswer: 'correct',
            selfRating: 'good',
            createdAt: now,
          ),
        );
        final analytics = service.getAnalyticsSummary(nowOverride: now);
        expect(analytics.studiedToday, 1);
        expect(analytics.correctRatePercent, 100.0);
        expect(analytics.studyStreakDays, 1);
        expect(analytics.weeklyActivity.length, 7);
      },
    );

    testWidgets(
      'SmartFlashcardsPage renders Decks, Manage Cards, Delete Older dialog, and Analytics cleanly',
      (tester) async {
        await tester.runAsync(() async {
          final service = FlashcardService(store: LocalStore());
          final deck = await service.createDeck(title: 'Spectroscopy');
          await service.updateCard(
            SmartFlashcard(
              id: 'w1',
              setId: deck.id,
              question: 'What causes the aldehyde Fermi doublet in IR?',
              answer:
                  'Fermi resonance between C-H stretch and overtone of C-H bend.',
              topic: 'IR Spectroscopy',
              position: 0,
              createdAt: DateTime.now().subtract(const Duration(days: 40)),
            ),
          );
        });

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: SmartFlashcardsPage()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Intelligent Revision Queue'), findsOneWidget);
        expect(find.text('Delete Older Cards'), findsOneWidget);

        // Open Delete Older Flashcards dialog and verify live preview
        await tester.tap(find.text('Delete Older Cards'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Delete Older Flashcards'), findsOneWidget);
        expect(find.textContaining('Preview: 1 matching card'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pump(const Duration(milliseconds: 250));

        // Switch to Manage Cards and Analytics tabs
        await tester.tap(find.text('Manage Cards'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.text('What causes the aldehyde Fermi doublet in IR?'),
          findsOneWidget,
        );

        await tester.tap(find.text('Analytics'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Weekly Study Activity'), findsOneWidget);
      },
    );
  });
}
