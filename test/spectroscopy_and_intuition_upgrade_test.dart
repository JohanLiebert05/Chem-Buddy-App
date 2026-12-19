import 'package:chem_buddy/core/chemistry/spectroscopy_structure_svg.dart';
import 'package:chem_buddy/core/chemistry/spectrum_svg_renderer.dart';
import 'package:chem_buddy/data/services/intuition_lab_catalog.dart';
import 'package:chem_buddy/data/services/spectroscopy_service.dart';
import 'package:chem_buddy/presentation/screens/intuition_lab_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Spectroscopy Hub upgraded intelligence', () {
    test('IR range matching catches aldehyde Fermi doublet, aromatic C=C, and nitro bands', () {
      final result = SpectroscopyService.analyzeSpectraStructured(
        formula: 'C7H5NO3',
        irPeaks: const [2725, 2820, 1700, 1525, 1350, 1595],
      );
      final irStep = result.steps.firstWhere((s) => s.stepNumber == 2);
      expect(irStep.content, contains('Aldehyde C-H (Fermi resonance)'));
      expect(irStep.content, contains('Aromatic C=C ring stretch'));
      expect(irStep.content, contains('Nitro group (NO2)'));
    });

    test('MS neutral-loss analyzer enforces stoichiometric guards & checks Nitrogen rule', () {
      final f = SpectroscopyService.parseFormula('C8H8O');
      final losses = SpectroscopyService.analyzeNeutralLosses(f, const [120, 105, 77]);
      expect(losses.any((l) => l.contains('Δ = 15')), isTrue);
      expect(losses.any((l) => l.contains('Δ = 43')), isTrue);
      final nRule = SpectroscopyService.nitrogenRuleMessage(f, const [120, 105, 77]);
      expect(nRule, contains('even'));

      // On C3H7Br (0 O), Δ=43 must NOT claim acyl radical!
      final brFormula = SpectroscopyService.parseFormula('C3H7Br');
      final brLosses = SpectroscopyService.analyzeNeutralLosses(brFormula, const [122, 43]);
      expect(brLosses.any((l) => l.contains('⁷⁹Br')), isTrue);
      expect(brLosses.any((l) => l.contains('acyl')), isFalse);
    });

    test('Cross-spectral contradiction and DEPT hydrogen budget warnings fire accurately', () {
      final f = SpectroscopyService.parseFormula('C4H8O');
      final report = SpectroscopyService.runSanityChecks(
        formula: f,
        irPeaks: const [1715],
        nmrPeaks: const [9.8],
        nmr13CPeaks: const [29.0, 21.0],
        carbonSignals: const [
          CarbonSignal(shift: 29.0, deptType: CarbonDeptType.ch3),
          CarbonSignal(shift: 21.0, deptType: CarbonDeptType.ch3),
          CarbonSignal(shift: 18.0, deptType: CarbonDeptType.ch3),
        ],
      );
      expect(
        report.items.any((i) => i.title.contains('IR Carbonyl Without')),
        isTrue,
      );
      expect(
        report.items.any((i) => i.title.contains('Formyl ¹H Without')),
        isTrue,
      );
      expect(
        report.items.any((i) => i.title.contains('DEPT Hydrogen Budget')),
        isTrue,
      );
    });

    test('J-coupling trans/cis, ethyl spin-system pair, and D2O exchangeable diagnostics run', () {
      final result = SpectroscopyService.analyzeSpectraStructured(
        formula: 'C4H8O2',
        nmr1HPeaks: const [1.26, 4.12, 5.40, 6.95],
        protonSignals: const [
          ProtonSignal(shift: 1.26, multiplicity: 't', integration: 3, couplingJ: 7.1),
          ProtonSignal(shift: 4.12, multiplicity: 'q', integration: 2, couplingJ: 7.1),
          ProtonSignal(shift: 5.40, multiplicity: 'br s', integration: 1, isExchangeable: true),
          ProtonSignal(shift: 6.95, multiplicity: 'd', integration: 1, couplingJ: 15.8),
        ],
      );
      final hStep = result.steps.firstWhere((s) => s.stepNumber == 3);
      expect(hStep.content, contains('D₂O-exchangeable'));
      expect(hStep.content, contains('triplet–quartet pair'));
      expect(hStep.content, contains('trans (E) alkene'));
    });

    test('Peak-to-atom SVG highlight emits amber markers in spectrum and structure SVGs', () {
      final spectrumSvg = SpectrumSvgRenderer.render(
        technique: SpectrumTechnique.proton,
        observed: const [SpectrumSignal(position: 2.60)],
        highlightedPosition: 2.60,
      );
      expect(spectrumSvg, contains('#F59E0B'));
      expect(spectrumSvg, contains('<circle'));

      final acetophenone = SpectroscopyService.curatedCompoundDatabase
          .firstWhere((e) => e.commonName == 'Acetophenone');
      final structure = SpectroscopyStructureSvg.depict(
        acetophenone,
        highlightedAtomIndices: const {1, 2},
      );
      expect(structure.svg, isNotNull);
      expect(structure.svg, contains('#F59E0B'));
    });
  });

  group('Intuition Lab widget', () {
    testWidgets('predicts outcome, reveals motion slider & exam trap, and advances cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(home: IntuitionLabScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('What happens next?'), findsOneWidget);
      expect(find.text(intuitionExperiments.first.title), findsWidgets);

      final opt0 = find.byKey(const ValueKey('intuition-option-0'));
      await tester.scrollUntilVisible(
        opt0,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(opt0);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('intuition-motion-slider')), findsOneWidget);
      expect(find.textContaining('Exam Trap:'), findsOneWidget);
      expect(find.textContaining('Spot-on chemical intuition!'), findsOneWidget);

      final nextBtn = find.byKey(const ValueKey('intuition-next-button'));
      await tester.scrollUntilVisible(
        nextBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(nextBtn);
      await tester.pumpAndSettle();

      expect(find.text(intuitionExperiments[1].title), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
