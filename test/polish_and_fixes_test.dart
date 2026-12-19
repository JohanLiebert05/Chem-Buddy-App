import 'dart:io';

import 'package:chem_buddy/data/local/local_store.dart';
import 'package:chem_buddy/data/models/beta_analytics_models.dart';
import 'package:chem_buddy/presentation/providers/app_providers.dart';
import 'package:chem_buddy/presentation/screens/beginner_tutorial_dialog.dart';
import 'package:chem_buddy/presentation/widgets/newsletter_hero_art.dart';
import 'package:chem_buddy/presentation/widgets/organic_study_background.dart';
import 'package:chem_buddy/services/reaction_predictor_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('chembuddy_polish_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    Hive.init(tempDir.path);
    await HiveBoxes.openAll();
  });

  group('1. Newsletter Image Quality & URL Upgrade Helpers', () {
    test('upgrades low-res RSS thumbnail URLs and flags tiny icons', () {
      expect(
        NewsletterHeroArt.upgradeImageUrl(
          'https://scx1.b-cdn.net/csz/news/tmb/2026/sample.jpg',
        ),
        'https://scx1.b-cdn.net/csz/news/800/2026/sample.jpg',
      );
      expect(
        NewsletterHeroArt.upgradeImageUrl(
          'https://example.org/wp-content/uploads/molecule-150x150.jpg',
        ),
        'https://example.org/wp-content/uploads/molecule.jpg',
      );
      expect(
        NewsletterHeroArt.upgradeImageUrl(
          'https://example.org/photo.jpg?w=200&q=80',
        ),
        'https://example.org/photo.jpg?w=1080&q=80',
      );
      expect(
        NewsletterHeroArt.isLikelyLowResThumbnail(
          'https://www.gravatar.com/avatar/abc.png',
        ),
        isTrue,
      );
      expect(
        NewsletterHeroArt.isLikelyLowResThumbnail(
          'https://nature.com/articles/hero-chemistry.jpg',
        ),
        isFalse,
      );
    });
  });

  group('2. Beta Release Notes Original ChemBuddy Branding', () {
    test('contains zero third-party product comparisons', () {
      for (final note in AppVersionConfig.releaseNotes) {
        final lower = note.toLowerCase();
        expect(lower.contains('apple'), isFalse, reason: note);
        expect(lower.contains('google drive'), isFalse, reason: note);
        expect(lower.contains('edge-inspired'), isFalse, reason: note);
      }
      expect(AppVersionConfig.releaseNotes.length, greaterThanOrEqualTo(5));
    });
  });

  group('3. First-Time Walkthrough & Mid-Tour Resume Reliability', () {
    test(
      'persists mid-tour step and completes setTutorialCompleted cleanly without error',
      () async {
        await LocalStore().clearAll();
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final ctrl = container.read(appControllerProvider.notifier);
        expect(ctrl.hasCompletedTutorial(), isFalse);
        expect(ctrl.tutorialStep(), 0);

        await ctrl.setTutorialStep(3);
        expect(ctrl.tutorialStep(), 3);

        await ctrl.setTutorialCompleted(true);
        expect(ctrl.hasCompletedTutorial(), isTrue);
        expect(ctrl.tutorialStep(), 0);
      },
    );

    testWidgets(
      'BeginnerTutorialDialog restores saved mid-tour step on reopen',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.runAsync(
          () => container.read(appControllerProvider.notifier).setTutorialStep(3),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () => BeginnerTutorialDialog.show(ctx),
                    child: const Text('Open Tour'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open Tour'));
        await tester.pump(const Duration(milliseconds: 300));

        // Restored at step 4 / 7 (0-indexed 3)
        expect(find.text('4 / 7'), findsOneWidget);
        expect(
          find.text('Could not save tour progress. Please try again.'),
          findsNothing,
        );
      },
    );
  });

  group('4. Redesigned Chemistry Section Backgrounds', () {
    for (final sectionTheme in ChemistrySectionTheme.values) {
      testWidgets('renders ${sectionTheme.name} background cleanly in dark mode', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: ChemistrySectionBackground(
              theme: sectionTheme,
              child: Scaffold(
                backgroundColor: Colors.transparent,
                body: Center(child: Text('Section: ${sectionTheme.name}')),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Section: ${sectionTheme.name}'), findsOneWidget);
      });
    }
  });

  group('5. Reaction Predictor Offline/Fallback Reliability', () {
    test('predictFullReaction succeeds offline with product SMILES and SVG', () async {
      final pred = await ReactionPredictorService.instance.predictFullReaction(
        reactantsSmiles: 'c1ccccc1',
        reagents: 'HNO3 / H2SO4',
      );
      expect(pred.success, isTrue);
      expect(pred.majorProduct, isNotNull);
      expect(pred.majorProduct!.smiles.isNotEmpty, isTrue);
      expect(pred.majorProduct!.svgData, contains('<svg'));
      expect(pred.error?.toLowerCase().contains('gemini'), isNot(true));
      expect(pred.error?.toLowerCase().contains('api key'), isNot(true));
    });
  });
}
