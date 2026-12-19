import 'package:chem_buddy/data/services/pericyclic_intelligence.dart';
import 'package:chem_buddy/presentation/screens/pericyclic_hub_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pericyclic intelligence math engine', () {
    test('Exact Hückel linear polyene MO energies, nodes & symmetries match textbook', () {
      // 1,3-Butadiene (N = 4, 4 pi electrons):
      // E1 = alpha + 1.618 beta, E2 = alpha + 0.618 beta (HOMO, C2),
      // E3 = alpha - 0.618 beta (LUMO, m), E4 = alpha - 1.618 beta.
      final butadiene = HuckelPolyeneResult.solve(carbons: 4);
      expect(butadiene.piElectrons, 4);
      expect(butadiene.homoIndex, 2);
      expect(butadiene.lumoIndex, 3);
      expect(butadiene.levels[0].energyBeta, closeTo(1.618, 0.002));
      expect(butadiene.levels[1].energyBeta, closeTo(0.618, 0.002));
      expect(butadiene.levels[1].isMirrorSymmetric, isFalse);
      expect(butadiene.levels[1].terminalSamePhase, isFalse);
      expect(butadiene.levels[2].energyBeta, closeTo(-0.618, 0.002));
      expect(butadiene.levels[2].isMirrorSymmetric, isTrue);
      expect(butadiene.homoLumoGapBeta, closeTo(1.236, 0.003));

      // Allyl radical (N = 3, 3 pi electrons): SOMO at non-bonding Psi2 (c2 = 0!)
      final allyl = HuckelPolyeneResult.solve(carbons: 3);
      expect(allyl.somoIndex, 2);
      expect(allyl.levels[1].energyBeta, closeTo(0.0, 0.0001));
      expect(allyl.levels[1].coefficients[1].abs(), lessThan(0.001));
    });

    test('Generalized Woodward–Hoffmann (4q+2)s + (4r)a parity & feasibility', () {
      final da = GeneralizedWhResult.evaluate(totalElectrons: 6, antarafacialCount: 0, isThermal: true);
      expect(da.isSymmetryAllowed, isTrue);
      expect(da.isGeometricallyFeasible, isTrue);

      final twoPlusTwoThermal = GeneralizedWhResult.evaluate(totalElectrons: 4, antarafacialCount: 0, isThermal: true);
      expect(twoPlusTwoThermal.isSymmetryAllowed, isFalse);

      final twoPlusTwoPhoto = GeneralizedWhResult.evaluate(totalElectrons: 4, antarafacialCount: 0, isThermal: false);
      expect(twoPlusTwoPhoto.isSymmetryAllowed, isTrue);

      final shift13ThermalAntara = GeneralizedWhResult.evaluate(totalElectrons: 4, antarafacialCount: 1, isThermal: true);
      expect(shift13ThermalAntara.isSymmetryAllowed, isTrue);
      expect(shift13ThermalAntara.isGeometricallyFeasible, isFalse);

      final shift17ThermalAntara = GeneralizedWhResult.evaluate(totalElectrons: 8, antarafacialCount: 1, isThermal: true);
      expect(shift17ThermalAntara.isSymmetryAllowed, isTrue);
      expect(shift17ThermalAntara.isGeometricallyFeasible, isTrue);
    });

    test('Electrocyclic stereochemistry solver computes exact cis/trans outcomes', () {
      final ee4Thermal = ElectrocyclicStereoResult.solve(
        electrons: 4,
        geometry: AlkeneGeometry.ee,
        isThermal: true,
      );
      expect(ee4Thermal.isConrotatory, isTrue);
      expect(ee4Thermal.productCis, isFalse); // trans

      final ee4Photo = ElectrocyclicStereoResult.solve(
        electrons: 4,
        geometry: AlkeneGeometry.ee,
        isThermal: false,
      );
      expect(ee4Photo.isConrotatory, isFalse);
      expect(ee4Photo.productCis, isTrue); // cis

      final eze6Thermal = ElectrocyclicStereoResult.solve(
        electrons: 6,
        geometry: AlkeneGeometry.ee,
        isThermal: true,
      );
      expect(eze6Thermal.isConrotatory, isFalse);
      expect(eze6Thermal.productCis, isTrue);
    });

    test('Diels–Alder FMO detects ortho, para, and inverse electron-demand', () {
      final ortho = DielsAlderFmoResult.analyze(
        diene: DieneSubstituent.c1Edg,
        dienophile: DienophileSubstituent.ewg,
      );
      expect(ortho.regioisomer, contains('1,2-"ortho"'));
      expect(ortho.endoPreferred, isTrue);

      final para = DielsAlderFmoResult.analyze(
        diene: DieneSubstituent.c2Edg,
        dienophile: DienophileSubstituent.ewg,
      );
      expect(para.regioisomer, contains('1,4-"para"'));

      final iedda = DielsAlderFmoResult.analyze(
        diene: DieneSubstituent.c1Ewg,
        dienophile: DienophileSubstituent.edg,
      );
      expect(iedda.demandType, contains('Inverse'));
    });

    test('Extended selection rules matrix contains 12 rules', () {
      expect(extendedSelectionRules.length, 12);
    });
  });

  group('PericyclicHubScreen mobile UI & workbench tabs', () {
    testWidgets('switches across all 3 FMO workbench modes & Selection Rules without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const MaterialApp(home: PericyclicHubScreen()));
      await tester.pumpAndSettle();

      // From the StudyHubShell overview, tap the FMO Predictor card.
      await tester.tap(find.byKey(const ValueKey('FMO Predictor')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fmo-mode-wh')), findsOneWidget);

      final activeList = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable();

      await tester.scrollUntilVisible(
        find.textContaining('Predicted Mode:'),
        220,
        scrollable: activeList,
      );
      expect(find.textContaining('Predicted Mode:'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('fmo-mode-da')),
        -220,
        scrollable: activeList,
      );
      await tester.tap(find.byKey(const ValueKey('fmo-mode-da')));
      await tester.pumpAndSettle();
      expect(find.text('Diels–Alder FMO & Regioselectivity'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Predicted Regioisomer:'),
        220,
        scrollable: activeList,
      );
      expect(find.textContaining('1,2-"ortho"'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('fmo-mode-huckel')),
        -220,
        scrollable: activeList,
      );
      await tester.tap(find.byKey(const ValueKey('fmo-mode-huckel')));
      await tester.pumpAndSettle();
      expect(find.text('Exact Hückel Linear Polyene MO Solver'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('HOMO–LUMO gap'),
        220,
        scrollable: activeList,
      );
      expect(find.textContaining('HOMO–LUMO gap'), findsOneWidget);

      final rulesChip = find.text('Selection rules');
      await tester.ensureVisible(rulesChip);
      await tester.tap(rulesChip);
      await tester.pumpAndSettle();
      expect(find.text('Dewar–Evans–Zimmerman Rule'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
