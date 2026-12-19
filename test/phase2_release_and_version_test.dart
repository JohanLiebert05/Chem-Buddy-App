import 'dart:convert';
import 'dart:io';

import 'package:chem_buddy/core/widgets/remote_version_gate.dart';
import 'package:chem_buddy/data/local/local_store.dart';
import 'package:chem_buddy/data/models/beta_release_models.dart';
import 'package:chem_buddy/data/services/beta_analytics_service.dart';
import 'package:chem_buddy/data/services/beta_release_service.dart';
import 'package:chem_buddy/presentation/screens/beta_download_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

Uint8List _buildValidMockApkBytes({String extraPayload = 'v1'}) {
  final header = <int>[0x50, 0x4B, 0x03, 0x04];
  final body = utf8.encode(
    'AndroidManifest.xml\x00com.chembuddy.chem_buddy\x00$extraPayload'
    '${'X' * 1200}',
  );
  return Uint8List.fromList([...header, ...body]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('chembuddy_phase2_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    Hive.init(tempDir.path);
    await HiveBoxes.openAll();
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Phase 2 — APK Validation, Admin Auth & Release Workflow', () {
    test('validates real APK headers + AndroidManifest and rejects corrupt files', () {
      final svc = BetaReleaseService.instance;

      final good = svc.validateApkBytes(
        _buildValidMockApkBytes(),
        filename: 'ChemBuddy-v1.0.0.apk',
      );
      expect(good.isValid, isTrue);
      expect(good.sha256Checksum.length, 64);

      final wrongExt = svc.validateApkBytes(
        _buildValidMockApkBytes(),
        filename: 'ChemBuddy.zip',
      );
      expect(wrongExt.isValid, isFalse);

      final badMagic = svc.validateApkBytes(
        Uint8List.fromList(utf8.encode('NOT_A_ZIP_AndroidManifest.xml' * 80)),
        filename: 'broken.apk',
      );
      expect(badMagic.isValid, isFalse);

      final missingManifest = svc.validateApkBytes(
        Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, ...List.filled(1400, 65)]),
        filename: 'nomanifest.apk',
      );
      expect(missingManifest.isValid, isFalse);
    });

    test('blocks non-admin from uploading, publishing, policy updates, and invitations', () async {
      final svc = BetaReleaseService.instance;
      final apk = _buildValidMockApkBytes();

      await expectLater(
        () => svc.uploadDraftRelease(
          isAdmin: false,
          apkBytes: apk,
          filename: 'ChemBuddy-v1.0.0.apk',
          versionName: '1.0.0',
          versionCode: 41,
          releaseNotes: 'Unauthorized attempt',
        ),
        throwsStateError,
      );

      await expectLater(
        () => svc.publishRelease(isAdmin: false, releaseId: 'any-id'),
        throwsStateError,
      );

      await expectLater(
        () => svc.updateVersionPolicy(
          isAdmin: false,
          policy: RemoteVersionPolicy.defaults(),
        ),
        throwsStateError,
      );

      await expectLater(
        () => svc.addInvitation(
          isAdmin: false,
          name: 'Student A',
          contact: '+91 99999 00000',
        ),
        throwsStateError,
      );

      expect(svc.listInvitations(isAdmin: false), isEmpty);
    });

    test('end-to-end v1.0.0 -> download -> v1.1.0 mandatory update & tester separation', () async {
      await LocalStore().clearAll();
      final svc = BetaReleaseService.instance;

      // 1. Upload draft v1.0.0 (must NOT auto-publish)
      final draft100 = await svc.uploadDraftRelease(
        isAdmin: true,
        apkBytes: _buildValidMockApkBytes(extraPayload: 'build-41'),
        filename: 'ChemBuddy-v1.0.0.apk',
        versionName: '1.0.0',
        versionCode: 41,
        releaseNotes: 'Initial WhatsApp Beta',
      );
      expect(draft100.status, AppReleaseStatus.draft);
      expect(await svc.fetchLatestPublishedRelease(), isNull);

      // 2. Explicit publish v1.0.0
      final pub100 = await svc.publishRelease(
        isAdmin: true,
        releaseId: draft100.id,
        makeMandatory: false,
      );
      expect(pub100.status, AppReleaseStatus.published);
      final latestAfter100 = await svc.fetchLatestPublishedRelease();
      expect(latestAfter100?.versionName, '1.0.0');

      // 3. WhatsApp announcement & share URI
      final msg = svc.buildWhatsAppAnnouncement(
        versionName: pub100.versionName,
        downloadUrl: 'https://chembuddy.app/beta/download',
        releaseNotes: pub100.releaseNotes,
      );
      expect(msg, contains('Version: 1.0.0'));
      expect(msg, contains('https://chembuddy.app/beta/download'));
      final waUri = svc.buildWhatsAppShareUri(msg);
      expect(waUri.host, 'wa.me');

      // 4. Download request increments downloadRequestsCount separately from app installs
      await svc.requestSignedDownloadUrl(releaseId: pub100.id);
      final refreshed100 = svc.listReleases(isAdmin: true).firstWhere(
        (r) => r.id == pub100.id,
      );
      expect(refreshed100.downloadRequestsCount, 1);

      // 5. Manual WhatsApp tester invitation does NOT fabricate an installation
      final inv = await svc.addInvitation(
        isAdmin: true,
        name: 'Aarav Sharma',
        contact: '+91 98765 43210',
      );
      expect(svc.listInvitations(isAdmin: true).length, 1);
      final snapBeforeInstall = await BetaAnalyticsService.instance
          .loadAdminSnapshot(isAdmin: true);
      expect(snapBeforeInstall.firstAppOpens, 0);
      await svc.removeInvitation(isAdmin: true, id: inv.id);
      expect(svc.listInvitations(isAdmin: true), isEmpty);

      // 6. Publish v1.1.0 with mandatoryUpdate = true
      final draft110 = await svc.uploadDraftRelease(
        isAdmin: true,
        apkBytes: _buildValidMockApkBytes(extraPayload: 'build-42'),
        filename: 'ChemBuddy-v1.1.0.apk',
        versionName: '1.1.0',
        versionCode: 42,
        releaseNotes: 'Critical chemistry parser fix',
      );
      final pub110 = await svc.publishRelease(
        isAdmin: true,
        releaseId: draft110.id,
        makeMandatory: true,
      );
      expect(pub110.status, AppReleaseStatus.published);

      // Old v1.0.0 should now be archived automatically
      final old100 = svc.listReleases(isAdmin: true).firstWhere(
        (r) => r.id == pub100.id,
      );
      expect(old100.status, AppReleaseStatus.archived);

      // Policy should enforce mandatory update for build 41 and pass build 42
      final policy = await svc.fetchVersionPolicy();
      expect(policy.mandatoryUpdate, isTrue);
      expect(policy.minSupportedVersionCode, 42);

      final check41 = svc.evaluateVersion(
        installedVersionCode: 41,
        installedVersionName: '1.0.0',
        policy: policy,
      );
      expect(check41.outcome, VersionCheckOutcome.mandatoryUpdate);

      final check42 = svc.evaluateVersion(
        installedVersionCode: 42,
        installedVersionName: '1.1.0',
        policy: policy,
      );
      expect(check42.outcome, VersionCheckOutcome.upToDate);
    });
  });

  group('Phase 2 — Beta Download Page & Remote Version Gate UI', () {
    testWidgets('BetaDownloadScreen displays latest published v1.1.0 release', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: BetaDownloadScreen()));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('ChemBuddy Beta Download'), findsOneWidget);
      expect(find.textContaining('v1.1.0'), findsWidgets);
      expect(find.text('Download ChemBuddy APK'), findsOneWidget);
    });

    testWidgets('RemoteVersionGate blocks outdated v1.0.0 and allows v1.1.0', (
      tester,
    ) async {
      // Outdated installation (build 41 < minSupportedVersionCode 42)
      await tester.pumpWidget(
        const MaterialApp(
          home: RemoteVersionGate(
            installedVersionCodeOverride: 41,
            installedVersionNameOverride: '1.0.0',
            child: Scaffold(body: Text('APP_HOME_CONTENT')),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.text('APP_HOME_CONTENT'), findsNothing);

      // Updated installation (build 42 >= minSupportedVersionCode 42)
      await tester.pumpWidget(
        const MaterialApp(
          home: RemoteVersionGate(
            installedVersionCodeOverride: 42,
            installedVersionNameOverride: '1.1.0',
            child: Scaffold(body: Text('APP_HOME_CONTENT')),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('APP_HOME_CONTENT'), findsOneWidget);
      expect(find.text('Update Required'), findsNothing);
    });
  });
}
