import 'dart:math' as math;

import 'pericyclic_service.dart';

/// Exact analytical Hückel Molecular Orbital level for a linear conjugated polyene.
class HuckelMoLevel {
  const HuckelMoLevel({
    required this.index, // 1..N (k = 1 is lowest bonding)
    required this.energyBeta, // (E - alpha) / beta = 2 * cos(k*pi / (N+1))
    required this.coefficients, // normalized c_{k,r} for r = 1..N
    required this.electrons, // 0, 1, or 2
    required this.isHomo,
    required this.isLumo,
    required this.isSomo,
  });

  final int index;
  final double energyBeta;
  final List<double> coefficients;
  final int electrons;
  final bool isHomo;
  final bool isLumo;
  final bool isSomo;

  int get nodes => index - 1;
  bool get isMirrorSymmetric => nodes.isEven;
  String get symmetryLabel =>
      isMirrorSymmetric ? 'Mirror (m) symmetric' : 'C₂ axis symmetric';
  bool get terminalSamePhase =>
      coefficients.first * coefficients.last > 0;
  String get energyLabel {
    final absB = energyBeta.abs().toStringAsFixed(3);
    if (energyBeta.abs() < 1e-4) return 'α (non-bonding)';
    return energyBeta > 0 ? 'α + $absB β' : 'α − $absB β';
  }
}

/// Complete exact Hückel MO spectrum for a linear conjugated chain of [carbons] p-orbitals.
class HuckelPolyeneResult {
  const HuckelPolyeneResult({
    required this.carbons,
    required this.charge,
    required this.piElectrons,
    required this.levels,
    required this.homoIndex,
    required this.lumoIndex,
    required this.somoIndex,
  });

  final int carbons;
  final int charge;
  final int piElectrons;
  final List<HuckelMoLevel> levels;
  final int? homoIndex;
  final int? lumoIndex;
  final int? somoIndex;

  double get homoLumoGapBeta {
    if (homoIndex == null || lumoIndex == null) return 0;
    final h = levels[homoIndex! - 1].energyBeta;
    final l = levels[lumoIndex! - 1].energyBeta;
    return (h - l).abs();
  }

  String get systemName => switch ((carbons, charge)) {
    (2, 0) => 'Ethene (2π)',
    (3, 1) => 'Allyl Cation (2π)',
    (3, 0) => 'Allyl Radical (3π)',
    (3, -1) => 'Allyl Anion (4π)',
    (4, 0) => '1,3-Butadiene (4π)',
    (5, 1) => 'Pentadienyl Cation (4π)',
    (5, 0) => 'Pentadienyl Radical (5π)',
    (5, -1) => 'Pentadienyl Anion (6π)',
    (6, 0) => '1,3,5-Hexatriene (6π)',
    (7, 1) => 'Heptatrienyl Cation (6π)',
    (7, -1) => 'Heptatrienyl Anion (8π)',
    (8, 0) => '1,3,5,7-Octatetraene (8π)',
    _ => '$carbons-Carbon Polyene ($piElectronsπ)',
  };

  /// Exact closed-form Hückel solution for linear conjugated chains.
  static HuckelPolyeneResult solve({required int carbons, int charge = 0}) {
    final n = carbons.clamp(2, 8);
    final piE = (n - charge).clamp(0, 2 * n);
    var remaining = piE;
    final raw = <({int k, double e, List<double> c, int occ})>[];
    for (var k = 1; k <= n; k++) {
      final e = 2.0 * math.cos(k * math.pi / (n + 1));
      final norm = math.sqrt(2.0 / (n + 1));
      final coeffs = [
        for (var r = 1; r <= n; r++) norm * math.sin(k * r * math.pi / (n + 1)),
      ];
      final occ = remaining >= 2 ? 2 : (remaining == 1 ? 1 : 0);
      remaining = math.max(0, remaining - occ);
      raw.add((k: k, e: e, c: coeffs, occ: occ));
    }

    int? homoIdx;
    int? lumoIdx;
    int? somoIdx;
    for (final lvl in raw) {
      if (lvl.occ == 1) {
        somoIdx = lvl.k;
      } else if (lvl.occ == 2) {
        homoIdx = lvl.k;
      } else {
        lumoIdx ??= lvl.k;
      }
    }

    final levels = [
      for (final lvl in raw)
        HuckelMoLevel(
          index: lvl.k,
          energyBeta: lvl.e,
          coefficients: lvl.c,
          electrons: lvl.occ,
          isHomo: lvl.k == (somoIdx ?? homoIdx),
          isLumo: lvl.k == lumoIdx,
          isSomo: lvl.k == somoIdx,
        ),
    ];

    return HuckelPolyeneResult(
      carbons: n,
      charge: charge,
      piElectrons: piE,
      levels: levels,
      homoIndex: somoIdx ?? homoIdx,
      lumoIndex: lumoIdx,
      somoIndex: somoIdx,
    );
  }
}

/// Result of applying the generalized Woodward–Hoffmann (4q+2)s + (4r)a rule.
class GeneralizedWhResult {
  const GeneralizedWhResult({
    required this.totalElectrons,
    required this.antarafacialCount,
    required this.isThermal,
    required this.isSymmetryAllowed,
    required this.isGeometricallyFeasible,
    required this.topology,
    required this.summary,
    required this.caveat,
  });

  final int totalElectrons;
  final int antarafacialCount;
  final bool isThermal;
  final bool isSymmetryAllowed;
  final bool isGeometricallyFeasible;
  final String topology;
  final String summary;
  final String caveat;

  static GeneralizedWhResult evaluate({
    required int totalElectrons,
    required int antarafacialCount,
    required bool isThermal,
    String reactionClass = 'Pericyclic',
  }) {
    final mod4 = totalElectrons % 4;
    final evenAntara = antarafacialCount.isEven;
    final huckelThermalAllowed = (mod4 == 2 && evenAntara) || (mod4 == 0 && !evenAntara);
    final allowed = isThermal ? huckelThermalAllowed : !huckelThermalAllowed;
    final topology = evenAntara
        ? 'Hückel TS (${evenAntara ? 'even' : 'odd'} antarafacial = 0 / even phase inversions)'
        : 'Möbius TS ($antarafacialCount antarafacial = odd phase inversion)';

    final strainedAntara = antarafacialCount > 0 && totalElectrons <= 6;
    final feasible = allowed && !strainedAntara;

    final summary = allowed
        ? 'Symmetry-ALLOWED under ${isThermal ? 'thermal (Δ)' : 'photochemical (hν)'} conditions via $topology.'
        : 'Symmetry-FORBIDDEN under ${isThermal ? 'thermal (Δ)' : 'photochemical (hν)'} conditions via $topology.';

    final caveat = strainedAntara && allowed
        ? 'Geometric strain alert: an antarafacial component on a small ≤6e⁻ system ($reactionClass) is rarely accessible thermally—expect stepwise/radical pathways or ketene [2s+2a].'
        : allowed
            ? 'Geometrically accessible pathway when orbital overlap is maintained.'
            : 'Switch between Δ and hν, or change suprafacial/antarafacial participation (odd/even parity).';

    return GeneralizedWhResult(
      totalElectrons: totalElectrons,
      antarafacialCount: antarafacialCount,
      isThermal: isThermal,
      isSymmetryAllowed: allowed,
      isGeometricallyFeasible: feasible,
      topology: topology,
      summary: summary,
      caveat: caveat,
    );
  }
}

enum AlkeneGeometry { ee, ez, zz }

extension AlkeneGeometryLabel on AlkeneGeometry {
  String get label => switch (this) {
    AlkeneGeometry.ee => '(E,E)',
    AlkeneGeometry.ez => '(E,Z)',
    AlkeneGeometry.zz => '(Z,Z)',
  };
}

class ElectrocyclicStereoResult {
  const ElectrocyclicStereoResult({
    required this.electrons,
    required this.isConrotatory,
    required this.productCis,
    required this.symmetryElement,
    required this.mnemonic,
    required this.exampleOutcome,
    required this.orbitalNotes,
  });

  final int electrons;
  final bool isConrotatory;
  final bool productCis;
  final String symmetryElement;
  final String mnemonic;
  final String exampleOutcome;
  final String orbitalNotes;

  String get modeName => isConrotatory ? 'Conrotatory' : 'Disrotatory';
  String get productLabel => productCis ? 'cis (syn)' : 'trans (anti)';

  static ElectrocyclicStereoResult solve({
    required int electrons,
    required AlkeneGeometry geometry,
    required bool isThermal,
  }) {
    final is4n = electrons % 4 == 0;
    final conrotatory = is4n ? isThermal : !isThermal;
    // Outward/inward parity:
    // (E,E) and (Z,Z) behave identically: Disrotatory -> cis, Conrotatory -> trans.
    // (E,Z) reverses: Disrotatory -> trans, Conrotatory -> cis.
    final sameEndGeometry = geometry != AlkeneGeometry.ez;
    final cis = sameEndGeometry ? !conrotatory : conrotatory;
    final sym = conrotatory ? 'C₂ axis' : 'Mirror plane (m)';
    final mnemonic = conrotatory
        ? (sameEndGeometry ? 'Same ends + Conrotatory → trans (ODC / SCT)' : 'Opposite (E,Z) + Conrotatory → cis')
        : (sameEndGeometry ? 'Same ends + Disrotatory → cis (ODC)' : 'Opposite (E,Z) + Disrotatory → trans');

    final systemLabel = switch (electrons) {
      2 => 'Allyl cation → Cyclopropyl cation',
      4 => 'Substituted 1,3-butadiene → Cyclobutene',
      6 => 'Substituted 1,3,5-hexatriene → Cyclohexa-1,3-diene',
      _ => 'Substituted octatetraene → Cyclooctatriene',
    };

    return ElectrocyclicStereoResult(
      electrons: electrons,
      isConrotatory: conrotatory,
      productCis: cis,
      symmetryElement: sym,
      mnemonic: mnemonic,
      exampleOutcome: '$systemLabel: ${geometry.label} gives ${cis ? 'cis' : 'trans'}-disubstituted ring.',
      orbitalNotes: is4n
          ? (isThermal
              ? '4n thermal: HOMO has opposite terminal lobe phases on the same face → conrotatory closure achieves constructive overlap.'
              : '4n photochemical: promoted SOMO has matching terminal phases → disrotatory closure achieves constructive overlap.')
          : (isThermal
              ? '4n+2 thermal: HOMO has matching terminal lobe phases on the same face → disrotatory closure achieves constructive overlap.'
              : '4n+2 photochemical: promoted SOMO has opposite terminal phases → conrotatory closure achieves constructive overlap.'),
    );
  }
}

enum DieneSubstituent { neutral, c1Edg, c2Edg, c1Ewg }

extension DieneSubstituentLabel on DieneSubstituent {
  String get label => switch (this) {
    DieneSubstituent.neutral => 'Unsubstituted',
    DieneSubstituent.c1Edg => '1-EDG (–OMe / –Me)',
    DieneSubstituent.c2Edg => '2-EDG (–OMe / –Me)',
    DieneSubstituent.c1Ewg => '1-EWG (–CO₂Me)',
  };
}

enum DienophileSubstituent { neutral, ewg, edg }

extension DienophileSubstituentLabel on DienophileSubstituent {
  String get label => switch (this) {
    DienophileSubstituent.neutral => 'Ethene (unsubstituted)',
    DienophileSubstituent.ewg => 'EWG (–CHO / –CN / –CO₂Me)',
    DienophileSubstituent.edg => 'EDG (Enol ether –OR)',
  };
}

class DielsAlderFmoResult {
  const DielsAlderFmoResult({
    required this.demandType,
    required this.dominantInteraction,
    required this.regioisomer,
    required this.endoPreferred,
    required this.rateAssessment,
    required this.coefficientSummary,
    required this.dieneHomoEnergy,
    required this.dieneLumoEnergy,
    required this.dienophileHomoEnergy,
    required this.dienophileLumoEnergy,
    required this.largeDieneTerminal, // 1 or 4 (0 = equal)
    required this.largeDienophileCarbon, // 1 = beta, 2 = alpha (0 = equal)
  });

  final String demandType;
  final String dominantInteraction;
  final String regioisomer;
  final bool endoPreferred;
  final String rateAssessment;
  final String coefficientSummary;
  final double dieneHomoEnergy; // normalized 0..1 vertical scale (higher = higher energy)
  final double dieneLumoEnergy;
  final double dienophileHomoEnergy;
  final double dienophileLumoEnergy;
  final int largeDieneTerminal;
  final int largeDienophileCarbon;

  static DielsAlderFmoResult analyze({
    required DieneSubstituent diene,
    required DienophileSubstituent dienophile,
  }) {
    final isInverse =
        diene == DieneSubstituent.c1Ewg && dienophile == DienophileSubstituent.edg;
    final isNeutral = diene == DieneSubstituent.neutral && dienophile == DienophileSubstituent.neutral;

    final dHomo = switch (diene) {
      DieneSubstituent.c1Edg || DieneSubstituent.c2Edg => 0.48,
      DieneSubstituent.c1Ewg => 0.24,
      DieneSubstituent.neutral => 0.36,
    };
    final dLumo = switch (diene) {
      DieneSubstituent.c1Edg || DieneSubstituent.c2Edg => 0.86,
      DieneSubstituent.c1Ewg => 0.62,
      DieneSubstituent.neutral => 0.74,
    };
    final pHomo = switch (dienophile) {
      DienophileSubstituent.edg => 0.46,
      DienophileSubstituent.ewg => 0.16,
      DienophileSubstituent.neutral => 0.30,
    };
    final pLumo = switch (dienophile) {
      DienophileSubstituent.edg => 0.90,
      DienophileSubstituent.ewg => 0.56,
      DienophileSubstituent.neutral => 0.78,
    };

    if (isInverse) {
      return DielsAlderFmoResult(
        demandType: 'Inverse Electron-Demand Diels–Alder (IEDDA)',
        dominantInteraction: 'LUMO(diene) ↔ HOMO(dienophile)',
        regioisomer: '1,2-"ortho" Cycloadduct',
        endoPreferred: false,
        rateAssessment: 'Fast (EWG lowers diene LUMO; EDG raises dienophile HOMO)',
        coefficientSummary:
            'In the electron-poor diene LUMO, C4 carries the largest coefficient; in the electron-rich enol ether HOMO, the unsubstituted β-carbon dominates → C4–β bond leads, yielding the 1,2-"ortho" product.',
        dieneHomoEnergy: dHomo,
        dieneLumoEnergy: dLumo,
        dienophileHomoEnergy: pHomo,
        dienophileLumoEnergy: pLumo,
        largeDieneTerminal: 4,
        largeDienophileCarbon: 1,
      );
    }

    if (isNeutral) {
      return DielsAlderFmoResult(
        demandType: 'Neutral Diels–Alder [4πs + 2πs]',
        dominantInteraction: 'HOMO(diene) ↔ LUMO(dienophile)',
        regioisomer: 'Symmetrical (single cyclohexene product)',
        endoPreferred: false,
        rateAssessment: 'Sluggish — wide HOMO/LUMO gap requires high temperature',
        coefficientSummary:
            'Both components are symmetric (|c₁| = |c₄| and |c_α| = |c_β|). Adding an EDG to the diene and an EWG (or Lewis acid) to the dienophile slashes the frontier orbital energy gap.',
        dieneHomoEnergy: dHomo,
        dieneLumoEnergy: dLumo,
        dienophileHomoEnergy: pHomo,
        dienophileLumoEnergy: pLumo,
        largeDieneTerminal: 0,
        largeDienophileCarbon: 0,
      );
    }

    final isOrtho = diene == DieneSubstituent.c1Edg;
    final isPara = diene == DieneSubstituent.c2Edg;
    final regio = isOrtho
        ? '1,2-"ortho" Major (C4 of diene bonds to β-carbon of dienophile)'
        : (isPara
            ? '1,4-"para" Major (C1 of diene bonds to β-carbon of dienophile)'
            : (diene == DieneSubstituent.c1Ewg && dienophile == DienophileSubstituent.ewg
                ? '1,2-"ortho" disfavoured (mismatched electronics — slow!)'
                : 'Regiochemistry set by largest HOMO–LUMO terminal overlap'));

    final coeffText = isOrtho
        ? '1-EDG polarises the diene HOMO so |c₄| > |c₁|. EWG polarises the dienophile LUMO so |c_β| > |c_α|. Large–large pairing (C4–β) gives the 1,2-"ortho" isomer—never the 1,3-"meta"!'
        : (isPara
            ? '2-EDG polarises the diene HOMO so |c₁| > |c₄|. EWG polarises the dienophile LUMO so |c_β| > |c_α|. Large–large pairing (C1–β) gives the 1,4-"para" isomer cleanly!'
            : 'Match the largest terminal HOMO coefficient with the largest LUMO coefficient (Klopman–Salem equation).');

    return DielsAlderFmoResult(
      demandType: 'Normal Electron-Demand Diels–Alder (NEDDA)',
      dominantInteraction: 'HOMO(diene) ↔ LUMO(dienophile)',
      regioisomer: regio,
      endoPreferred: dienophile == DienophileSubstituent.ewg,
      rateAssessment: (diene == DieneSubstituent.c1Edg || diene == DieneSubstituent.c2Edg) &&
              dienophile == DienophileSubstituent.ewg
          ? 'Very Fast — narrowest HOMO(diene) / LUMO(dienophile) gap!'
          : 'Moderate (add Lewis acid catalyst to further lower dienophile LUMO)',
      coefficientSummary: coeffText,
      dieneHomoEnergy: dHomo,
      dieneLumoEnergy: dLumo,
      dienophileHomoEnergy: pHomo,
      dienophileLumoEnergy: pLumo,
      largeDieneTerminal: isOrtho ? 4 : (isPara ? 1 : 0),
      largeDienophileCarbon: dienophile == DienophileSubstituent.ewg ? 1 : 0,
    );
  }
}

/// Complete MSc Woodward–Hoffmann selection rule catalog (12 rules).
const List<WoodwardHoffmannRule> extendedSelectionRules = [
  ...PericyclicService.selectionRules,
  WoodwardHoffmannRule(
    reactionType: 'Electrocyclic',
    electronCount: '2π (Allyl cation)',
    thermalMode: 'Disrotatory (Allowed, m symmetry)',
    photochemicalMode: 'Conrotatory (Allowed, C₂)',
    homoSymmetry: 'Ψ₁ has zero nodes (+, +, +); thermal disrotation matches terminal phases (4n+2 with n = 0).',
  ),
  WoodwardHoffmannRule(
    reactionType: 'Electrocyclic',
    electronCount: '8π (Octatetraene)',
    thermalMode: 'Conrotatory (Allowed, C₂)',
    photochemicalMode: 'Disrotatory (Allowed, m)',
    homoSymmetry: '4n rule (n = 2): HOMO is Ψ₄ (3 nodes, antisymmetric across mirror plane).',
  ),
  WoodwardHoffmannRule(
    reactionType: 'Cycloaddition',
    electronCount: '[6+4] (10π electrons)',
    thermalMode: 'Suprafacial-Suprafacial [6s+4s] (Allowed)',
    photochemicalMode: 'Forbidden suprafacially',
    homoSymmetry: '10π = 4(2)+2 Hückel aromatic TS; famously favours the EXO isomer (no endo secondary overlap)!',
  ),
  WoodwardHoffmannRule(
    reactionType: 'Sigmatropic Shift',
    electronCount: '[1,7]-H Shift (8 electrons)',
    thermalMode: 'Antarafacial (Allowed & feasible in open chain)',
    photochemicalMode: 'Suprafacial (Allowed)',
    homoSymmetry: '8e⁻ Möbius TS; flexible heptatrienyl helix permits antarafacial shift (e.g. previtamin D₃ → vitamin D₃).',
  ),
  WoodwardHoffmannRule(
    reactionType: 'Sigmatropic Shift',
    electronCount: '[2,3]-Wittig (6 electrons)',
    thermalMode: 'Suprafacial-Suprafacial [2s+3s] (Allowed)',
    photochemicalMode: 'Forbidden thermally→photo',
    homoSymmetry: 'Anionic 6-electron 5-membered envelope Hückel TS (3π allyl anion + 2σ + lone pair).',
  ),
];
