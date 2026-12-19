import 'dart:convert';

import 'package:chem_buddy/data/models/inorganic_study.dart';
import 'package:chem_buddy/data/services/inorganic_curriculum.dart';
import 'package:chem_buddy/data/services/inorganic_intelligence.dart';
import 'package:chem_buddy/data/services/inorganic_progress_repository.dart';
import 'package:chem_buddy/presentation/screens/inorganic_study_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemRepo {
  Map<String, dynamic>? raw;
  late final repo = InorganicProgressRepository(
    read: () => raw,
    write: (data) async {
      raw = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
    },
  );
}

void main() {
  group('Basics of Inorganic Chemistry curriculum & solvers', () {
    test('contains 60 unique levels across 12 chapters with 180 valid MCQs', () {
      expect(inorganicChapters.length, 12);
      expect(inorganicLessons.length, 60);
      final ids = inorganicLessons.map((l) => l.id).toSet();
      expect(ids.length, 60);
      for (var i = 0; i < inorganicLessons.length; i++) {
        final l = inorganicLessons[i];
        expect(l.number, i + 1);
        expect(l.title, isNotEmpty);
        expect(l.simple, isNotEmpty);
        expect(l.reasoning, isNotEmpty);
        expect(l.advanced, isNotEmpty);
        expect(l.formula, isNotEmpty);
        expect(l.examTip, isNotEmpty);
        expect(l.questions.length, 3);
        for (final q in l.questions) {
          expect(q.options.length, 3);
          expect(q.answer, inInclusiveRange(0, 2));
          expect(q.explanation, isNotEmpty);
        }
      }
    });

    test('CFSE calculator matches inorganic textbook values', () {
      final hsD5 = CfseCalculatorResult.compute(dElectrons: 5, strongField: false);
      expect(hsD5.cfseDelta, closeTo(0.0, 0.001));
      expect(hsD5.unpairedElectrons, 5);
      expect(hsD5.spinOnlyBm, closeTo(5.92, 0.02));

      final lsD6 = CfseCalculatorResult.compute(dElectrons: 6, strongField: true);
      expect(lsD6.cfseDelta, closeTo(-2.4, 0.001));
      expect(lsD6.unpairedElectrons, 0);
      expect(lsD6.pairingTerms, 2);

      final cuD9 = CfseCalculatorResult.compute(dElectrons: 9, strongField: false);
      expect(cuD9.jahnTeller, contains('Strong'));

      final tdD6 = CfseCalculatorResult.compute(dElectrons: 6, isOctahedral: false);
      expect(tdD6.configuration, 'e³ t₂³');
      expect(tdD6.cfseDelta, closeTo(-0.6, 0.001));
    });

    test('18-electron rule and Wade cluster classifiers return exact categories', () {
      final cr = eighteenElectronPresets[0];
      expect(
        EighteenElectronResult.compute(
          metalGroup: cr.metalGroup,
          charge: cr.charge,
          twoElectronLigands: cr.twoElectronLigands,
          oneElectronLigands: cr.oneElectronLigands,
          cpLigands: cr.cpLigands,
          mmBonds: cr.mmBonds,
        ).total,
        18,
      );
      final vaska = eighteenElectronPresets[4];
      expect(
        EighteenElectronResult.compute(
          metalGroup: vaska.metalGroup,
          charge: vaska.charge,
          twoElectronLigands: vaska.twoElectronLigands,
          oneElectronLigands: vaska.oneElectronLigands,
          cpLigands: vaska.cpLigands,
          mmBonds: vaska.mmBonds,
        ).total,
        16,
      );
      expect(WadeClusterResult.classify(vertices: 6, skeletalElectronPairs: 7).className, 'closo');
      expect(WadeClusterResult.classify(vertices: 5, skeletalElectronPairs: 7).className, contains('nido'));
      expect(WadeClusterResult.classify(vertices: 4, skeletalElectronPairs: 7).className, contains('arachno'));
    });

    test('InorganicProgressRepository persists scores, weak spots & unlocks Level 2', () async {
      final mem = _MemRepo();
      final progress = mem.repo.load();
      final l1 = inorganicLessons[0];
      final session = InorganicSession(
        lesson: 1,
        minutes: 5,
        answers: {
          0: l1.questions[0].answer,
          1: l1.questions[1].answer,
          2: (l1.questions[2].answer + 1) % 3,
        },
        confidence: {0: 2, 1: 1, 2: 0},
      );
      final score = await mem.repo.finish(progress, session, l1, DateTime(2026, 12, 18));
      expect(score, 2);
      final reloaded = mem.repo.load();
      expect(reloaded.completed, 1);
      expect(reloaded.unlocked(2), isTrue);
      expect(reloaded.weakLessons, [1]);
    });
  });

  group('InorganicStudyScreen mobile UI', () {
    testWidgets('switches workbench tools & completes Level 1 without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final mem = _MemRepo();
      await tester.pumpWidget(MaterialApp(home: InorganicStudyScreen(repository: mem.repo)));
      await tester.pumpAndSettle();

      expect(find.text('Basics of Inorganic Chemistry'), findsOneWidget);
      final list = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('inorg-tab-18e')),
        220,
        scrollable: list,
      );
      await tester.tap(find.byKey(const ValueKey('inorg-tab-18e')));
      await tester.pumpAndSettle();
      expect(find.textContaining('18e⁻'), findsWidgets);

      await tester.ensureVisible(find.byKey(const ValueKey('inorg-tab-wade')));
      await tester.tap(find.byKey(const ValueKey('inorg-tab-wade')));
      await tester.pumpAndSettle();
      expect(find.textContaining('closo'), findsWidgets);

      await tester.ensureVisible(find.byKey(const ValueKey('inorg-tab-pg')));
      await tester.tap(find.byKey(const ValueKey('inorg-tab-pg')));
      await tester.pumpAndSettle();
      expect(find.text('D₄h'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('inorganic-continue-btn')),
        -300,
        scrollable: list,
      );
      await tester.tap(find.byKey(const ValueKey('inorganic-continue-btn')));
      await tester.pumpAndSettle();

      expect(find.text('Level 1 of 60'), findsOneWidget);
      expect(find.text('Core Idea'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
