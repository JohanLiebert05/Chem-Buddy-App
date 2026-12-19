import 'dart:io';

import 'package:chem_buddy/data/local/local_store.dart';
import 'package:chem_buddy/data/models/beta_analytics_models.dart';
import 'package:chem_buddy/data/services/beta_analytics_service.dart';
import 'package:chem_buddy/presentation/screens/admin/admin_analytics_screen.dart';
import 'package:chem_buddy/presentation/screens/beta_feedback_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('chembuddy_analytics_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    Hive.init(tempDir.path);
    await HiveBoxes.openAll();
  });

  group('Beta Analytics, Privacy Opt-Out, Feedback & Admin Access Control', () {
    test(
      'records first open, strips sensitive keys, tracks features, submits feedback, and blocks non-admin snapshot access',
      () async {
        await LocalStore().clearAll();
        final svc = BetaAnalyticsService.instance;
        await svc.setAnalyticsEnabled(true);
        await svc.startSession();
        await svc.track(
          'pdf_viewed',
          feature: 'pdf_viewer',
          metadata: {
            'pages': 12,
            'password': 'should-be-stripped',
            'pdf_text': 'private-content',
          },
        );
        await svc.track('flashcard_opened', feature: 'flashcards');
        await svc.track('exam_project_created', feature: 'exam_intelligence');

        // Verify sensitive keys were stripped from persisted event metadata
        final stored = LocalStore()
            .all(LocalStore().analyticsEvents)
            .map(AnalyticsEventRecord.fromJson)
            .toList();
        final pdfEv = stored.firstWhere((e) => e.eventName == 'pdf_viewed');
        expect(pdfEv.metadata.containsKey('password'), isFalse);
        expect(pdfEv.metadata.containsKey('pdf_text'), isFalse);
        expect(pdfEv.metadata['pages'], 12);

        // Submit tester feedback
        final fb = await svc.submitFeedback(
          category: FeedbackCategory.bug,
          title: 'PDF zoom test',
          message: 'Works smoothly on Android',
        );
        expect(fb.status, FeedbackStatus.open);

        // Non-admin MUST be rejected!
        await expectLater(
          () => svc.loadAdminSnapshot(isAdmin: false),
          throwsA(isA<StateError>()),
        );

        // Verified admin receives real aggregated snapshot
        final snap = await svc.loadAdminSnapshot(isAdmin: true, rangeDays: 30);
        expect(snap.firstAppOpens, greaterThanOrEqualTo(1));
        expect(snap.featureRankings.isNotEmpty, isTrue);
        expect(snap.feedbackItems.length, 1);

        // Opt-out disables new tracking
        await svc.setAnalyticsEnabled(false);
        final beforeCount = LocalStore().analyticsEvents.length;
        await svc.track('newsletter_opened', feature: 'newsletter');
        expect(LocalStore().analyticsEvents.length, beforeCount);
        await svc.setAnalyticsEnabled(true);
      },
    );

    testWidgets(
      'AdminAnalyticsScreen denies access to non-admin students',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: AdminAnalyticsScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Admin Access Required'), findsOneWidget);
      },
    );

    testWidgets(
      'BetaFeedbackScreen displays current beta version, release notes, and privacy toggle',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: BetaFeedbackScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.textContaining('v${AppVersionConfig.versionName}'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('Send Beta Feedback'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Send Beta Feedback'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Share Anonymous Beta Usage Analytics'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('Share Anonymous Beta Usage Analytics'),
          findsOneWidget,
        );
      },
    );
  });
}
