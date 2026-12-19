import 'dart:math' as math;

/// Exact CFSE, spin-state, and Jahn–Teller calculator for d¹–d¹⁰ ions.
class CfseCalculatorResult {
  const CfseCalculatorResult({
    required this.dElectrons,
    required this.isOctahedral,
    required this.strongField,
    required this.configuration,
    required this.cfseDelta,
    required this.cfseDq,
    required this.pairingTerms,
    required this.unpairedElectrons,
    required this.spinOnlyBm,
    required this.jahnTeller,
    required this.note,
  });

  final int dElectrons;
  final bool isOctahedral;
  final bool strongField;
  final String configuration;
  final double cfseDelta;
  final double cfseDq;
  final int pairingTerms;
  final int unpairedElectrons;
  final double spinOnlyBm;
  final String jahnTeller;
  final String note;

  static CfseCalculatorResult compute({
    required int dElectrons,
    bool isOctahedral = true,
    bool strongField = false,
  }) {
    final d = dElectrons.clamp(0, 10);
    if (!isOctahedral) {
      // Tetrahedral Δ_t ≈ 4/9 Δ_o, almost always high-spin (weak-field).
      final lower = math.min<int>(d, 2) + (d > 5 ? math.min<int>(d - 5, 2) : 0);
      final upper = d - lower;
      final cfse = -0.6 * lower + 0.4 * upper;
      final unpaired = _unpairedFromSlots(lower, 2) + _unpairedFromSlots(upper, 3);
      final mu = math.sqrt(unpaired * (unpaired + 2));
      final jt = (upper == 1 || upper == 2 || upper == 4 || upper == 5)
          ? 'Strong (uneven t₂)'
          : (lower == 1 || lower == 3)
              ? 'Weak (uneven e)'
              : 'None';
      return CfseCalculatorResult(
        dElectrons: d,
        isOctahedral: false,
        strongField: false,
        configuration: 'e${_sup(lower)} t₂${_sup(upper)}',
        cfseDelta: cfse,
        cfseDq: cfse * 10,
        pairingTerms: 0,
        unpairedElectrons: unpaired,
        spinOnlyBm: mu,
        jahnTeller: jt,
        note:
            'Δ_t ≈ 4/9 Δ_o is usually smaller than pairing energy P, so tetrahedral complexes are normally high-spin.',
      );
    }

    int t2g;
    int eg;
    int pairing = 0;
    if (strongField) {
      t2g = math.min(d, 6);
      eg = math.max(0, d - 6);
      // Pairing energy relative to the high-spin state
      final hsT2g = math.min<int>(d, 3) + math.max<int>(0, math.min<int>(d - 5, 3));
      final hsEg = d - hsT2g;
      final lsPairs = _pairCount(t2g, 3) + _pairCount(eg, 2);
      final hsPairs = _pairCount(hsT2g, 3) + _pairCount(hsEg, 2);
      pairing = math.max(0, lsPairs - hsPairs);
    } else {
      t2g = math.min<int>(d, 3) + math.max<int>(0, math.min<int>(d - 5, 3));
      eg = d - t2g;
    }

    final cfse = -0.4 * t2g + 0.6 * eg;
    final unpaired = _unpairedFromSlots(t2g, 3) + _unpairedFromSlots(eg, 2);
    final mu = math.sqrt(unpaired * (unpaired + 2));
    final jt = (eg == 1 || eg == 3)
        ? 'Strong (uneven e_g)'
        : (t2g == 1 || t2g == 2 || t2g == 4 || t2g == 5)
            ? 'Weak (uneven t₂g)'
            : 'None';

    final note = switch (d) {
      0 || 10 => 'Symmetric filled/empty shell: CFSE = 0, diamagnetic.',
      5 => strongField
          ? 'Low-spin d⁵ still has 1 unpaired electron (e.g., [Fe(CN)₆]³⁻, ≈1.73 BM).'
          : 'Half-filled spherical symmetry: high-spin d⁵ has zero CFSE (e.g., Mn²⁺, Fe³⁺).',
      6 => strongField
          ? 'Maximum CFSE (−2.4 Δ_o)! Low-spin d⁶ complexes like [Co(NH₃)₆]³⁺ are famously inert.'
          : 'High-spin d⁶ (e.g., [Fe(H₂O)₆]²⁺): weak CFSE (−0.4 Δ_o), 4 unpaired electrons.',
      9 => 'Classic strong Jahn–Teller distortion (z-out elongation in Cu²⁺ octahedral complexes).',
      _ => strongField
          ? 'Strong-field ligand forces Δ_o > P (low-spin where d⁴–d⁷ applies).'
          : 'Weak-field ligand keeps Δ_o < P (high-spin occupancy following Hund’s rule).',
    };

    return CfseCalculatorResult(
      dElectrons: d,
      isOctahedral: true,
      strongField: strongField && d >= 4 && d <= 7,
      configuration: 't₂g${_sup(t2g)} eg${_sup(eg)}',
      cfseDelta: cfse,
      cfseDq: cfse * 10,
      pairingTerms: pairing,
      unpairedElectrons: unpaired,
      spinOnlyBm: mu,
      jahnTeller: jt,
      note: note,
    );
  }

  static int _pairCount(int electrons, int orbitals) =>
      math.max(0, electrons - orbitals);

  static int _unpairedFromSlots(int electrons, int orbitals) {
    if (electrons <= orbitals) return electrons;
    return math.max(0, 2 * orbitals - electrons);
  }

  static String _sup(int n) {
    const map = ['⁰', '¹', '²', '³', '⁴', '⁵', '⁶', '⁷', '⁸', '⁹'];
    return '$n'.split('').map((c) => map[int.parse(c)]).join();
  }
}

/// Neutral-method / ionic-equivalent 18-electron organometallic counter.
class EighteenElectronPreset {
  const EighteenElectronPreset({
    required this.formula,
    required this.metalGroup,
    required this.charge,
    required this.twoElectronLigands,
    required this.oneElectronLigands,
    required this.cpLigands,
    required this.mmBonds,
    required this.contextNote,
  });

  final String formula;
  final int metalGroup;
  final int charge;
  final int twoElectronLigands; // CO, PR3, alkenes, NH3, etc.
  final int oneElectronLigands; // H, CH3, Cl, Br (neutral method = 1e-)
  final int cpLigands; // eta5-C5H5 (neutral method = 5e-)
  final int mmBonds;
  final String contextNote;
}

const eighteenElectronPresets = <EighteenElectronPreset>[
  EighteenElectronPreset(
    formula: 'Cr(CO)₆',
    metalGroup: 6,
    charge: 0,
    twoElectronLigands: 6,
    oneElectronLigands: 0,
    cpLigands: 0,
    mmBonds: 0,
    contextNote: 'Classic octahedral 18e⁻ metal carbonyl; inert & sublimable.',
  ),
  EighteenElectronPreset(
    formula: 'Fe(CO)₅',
    metalGroup: 8,
    charge: 0,
    twoElectronLigands: 5,
    oneElectronLigands: 0,
    cpLigands: 0,
    mmBonds: 0,
    contextNote: 'Trigonal bipyramidal fluxional 18e⁻ carbonyl (Berry pseudorotation).',
  ),
  EighteenElectronPreset(
    formula: 'Fe(η⁵-C₅H₅)₂ (Ferrocene)',
    metalGroup: 8,
    charge: 0,
    twoElectronLigands: 0,
    oneElectronLigands: 0,
    cpLigands: 2,
    mmBonds: 0,
    contextNote: 'Prototypical sandwich complex; remarkably stable aromatic Cp rings.',
  ),
  EighteenElectronPreset(
    formula: 'Mn₂(CO)₁₀ (per Mn)',
    metalGroup: 7,
    charge: 0,
    twoElectronLigands: 5,
    oneElectronLigands: 0,
    cpLigands: 0,
    mmBonds: 1,
    contextNote: 'Each Mn gets 17e⁻ from 7 + 5(2) and completes 18e⁻ via one Mn–Mn σ bond.',
  ),
  EighteenElectronPreset(
    formula: 'IrCl(CO)(PPh₃)₂ (Vaska)',
    metalGroup: 9,
    charge: 0,
    twoElectronLigands: 3,
    oneElectronLigands: 1,
    cpLigands: 0,
    mmBonds: 0,
    contextNote: '16e⁻ square-planar d⁸ complex — prime template for oxidative addition!',
  ),
  EighteenElectronPreset(
    formula: '[Co(CO)₄]⁻',
    metalGroup: 9,
    charge: -1,
    twoElectronLigands: 4,
    oneElectronLigands: 0,
    cpLigands: 0,
    mmBonds: 0,
    contextNote: 'Active nucleophilic carbonylation catalyst intermediate.',
  ),
  EighteenElectronPreset(
    formula: '[PtCl₄]²⁻',
    metalGroup: 10,
    charge: -2,
    twoElectronLigands: 0,
    oneElectronLigands: 4,
    cpLigands: 0,
    mmBonds: 0,
    contextNote: 'Classic 16e⁻ d⁸ square-planar complex (stabilised by low-lying empty p_z).',
  ),
];

class EighteenElectronResult {
  const EighteenElectronResult({
    required this.total,
    required this.verdict,
    required this.breakdown,
  });

  final int total;
  final String verdict;
  final String breakdown;

  /// Uses the neutral (covalent) electron-counting convention.
  static EighteenElectronResult compute({
    required int metalGroup,
    required int charge,
    required int twoElectronLigands,
    required int oneElectronLigands,
    required int cpLigands,
    required int mmBonds,
  }) {
    final total = metalGroup -
        charge +
        twoElectronLigands * 2 +
        oneElectronLigands +
        cpLigands * 5 +
        mmBonds;
    final verdict = total == 18
        ? '18e⁻ · Coordinatively saturated & stable'
        : total == 16
            ? '16e⁻ · Common for d⁸ square-planar / catalytic oxidative addition'
            : total < 18
                ? '$total e⁻ · Electron-deficient (Lewis acidic / seeks ligand)'
                : '$total e⁻ · Electron-rich (exceeds 18e⁻; watch antibonding e_g*)';
    final parts = <String>[
      'M($metalGroup)',
      if (twoElectronLigands > 0) '$twoElectronLigands×2e⁻',
      if (oneElectronLigands > 0) '$oneElectronLigands×1e⁻',
      if (cpLigands > 0) '$cpLigands×Cp(5e⁻)',
      if (mmBonds > 0) '$mmBonds×M–M(1e⁻)',
      if (charge != 0) 'charge(${charge < 0 ? "+${-charge}" : "-$charge"})',
    ];
    return EighteenElectronResult(
      total: total,
      verdict: verdict,
      breakdown: '${parts.join(' + ')} = $total e⁻',
    );
  }
}

/// Polyhedral Skeletal Electron Pair Theory (Wade–Mingos / PSEPT) classifier.
class WadePreset {
  const WadePreset(this.formula, this.vertices, this.skeletalElectronPairs, this.note);
  final String formula;
  final int vertices;
  final int skeletalElectronPairs;
  final String note;
}

const wadePresets = <WadePreset>[
  WadePreset('B₆H₆²⁻', 6, 7, '6 BH units (6×2 = 12e⁻) + 2− = 14e⁻ → 7 SEP (n+1 = closo octahedron)'),
  WadePreset('B₁₂H₁₂²⁻', 12, 13, 'Iconic 12-vertex icosahedral closo borane (13 SEP = n+1)'),
  WadePreset('B₅H₉', 5, 7, '5 BH (10e⁻) + 4 bridging H (4e⁻) = 14e⁻ → 7 SEP (n+2 = nido square pyramid)'),
  WadePreset('B₄H₁₀', 4, 7, '4 BH (8e⁻) + 6 extra H (6e⁻) = 14e⁻ → 7 SEP (n+3 = arachno butterfly)'),
  WadePreset('C₂B₁₀H₁₂', 12, 13, 'Carborane: each CH contributes 3e⁻ (= BH⁻), so 13 SEP = closo icosahedron'),
];

class WadeClusterResult {
  const WadeClusterResult({
    required this.className,
    required this.parentPolyhedron,
    required this.ruleFormula,
  });

  final String className;
  final String parentPolyhedron;
  final String ruleFormula;

  static WadeClusterResult classify({
    required int vertices,
    required int skeletalElectronPairs,
  }) {
    final diff = skeletalElectronPairs - vertices;
    return switch (diff) {
      0 => WadeClusterResult(
          className: 'Capped closo',
          parentPolyhedron: '${vertices - 1}-vertex closo + 1 cap',
          ruleFormula: 'n SEP (n = $vertices)',
        ),
      1 => WadeClusterResult(
          className: 'closo',
          parentPolyhedron: '$vertices-vertex closed deltahedron',
          ruleFormula: 'n + 1 SEP (n = $vertices)',
        ),
      2 => WadeClusterResult(
          className: 'nido (nest)',
          parentPolyhedron: '${vertices + 1}-vertex deltahedron minus 1 vertex',
          ruleFormula: 'n + 2 SEP (n = $vertices)',
        ),
      3 => WadeClusterResult(
          className: 'arachno (web)',
          parentPolyhedron: '${vertices + 2}-vertex deltahedron minus 2 vertices',
          ruleFormula: 'n + 3 SEP (n = $vertices)',
        ),
      4 => WadeClusterResult(
          className: 'hypho',
          parentPolyhedron: '${vertices + 3}-vertex deltahedron minus 3 vertices',
          ruleFormula: 'n + 4 SEP (n = $vertices)',
        ),
      _ => WadeClusterResult(
          className: diff < 0 ? 'Super-closo / hyper-closo' : 'Open / extended cluster',
          parentPolyhedron: 'Outside standard n to n+4 Wade range',
          ruleFormula: '$skeletalElectronPairs SEP for n = $vertices',
        ),
    };
  }
}

/// Curated symmetry / point-group reference entries for rapid MSc lookup.
class PointGroupEntry {
  const PointGroupEntry({
    required this.example,
    required this.pointGroup,
    required this.keyElements,
    required this.polar,
    required this.chiral,
    required this.mutualExclusion,
  });

  final String example;
  final String pointGroup;
  final String keyElements;
  final bool polar;
  final bool chiral;
  final bool mutualExclusion;
}

const pointGroupReference = <PointGroupEntry>[
  PointGroupEntry(
    example: 'CO₂, CS₂, [I₃]⁻',
    pointGroup: 'D∞h',
    keyElements: 'C∞, ∞C₂, σh, i',
    polar: false,
    chiral: false,
    mutualExclusion: true,
  ),
  PointGroupEntry(
    example: 'CO, HCl, NO',
    pointGroup: 'C∞v',
    keyElements: 'C∞, ∞σv (no i)',
    polar: true,
    chiral: false,
    mutualExclusion: false,
  ),
  PointGroupEntry(
    example: 'H₂O, SO₂, cis-[MA₄B₂]',
    pointGroup: 'C₂v',
    keyElements: 'C₂, 2σv (no σh, no i)',
    polar: true,
    chiral: false,
    mutualExclusion: false,
  ),
  PointGroupEntry(
    example: 'NH₃, PCl₃, fac-[MA₃B₃]',
    pointGroup: 'C₃v',
    keyElements: 'C₃, 3σv',
    polar: true,
    chiral: false,
    mutualExclusion: false,
  ),
  PointGroupEntry(
    example: 'BF₃, CO₃²⁻, PF₅ (D₃h)',
    pointGroup: 'D₃h',
    keyElements: 'C₃, 3C₂, σh, 3σv',
    polar: false,
    chiral: false,
    mutualExclusion: false,
  ),
  PointGroupEntry(
    example: '[PtCl₄]²⁻, XeF₄, trans-[MA₄B₂]',
    pointGroup: 'D₄h',
    keyElements: 'C₄, 4C₂, σh, i',
    polar: false,
    chiral: false,
    mutualExclusion: true,
  ),
  PointGroupEntry(
    example: 'CH₄, [Ni(CO)₄], [CoCl₄]²⁻',
    pointGroup: 'Td',
    keyElements: '4C₃, 3C₂, 3S₄, 6σd (no i)',
    polar: false,
    chiral: false,
    mutualExclusion: false,
  ),
  PointGroupEntry(
    example: 'SF₆, [Cr(CO)₆], [Fe(CN)₆]⁴⁻',
    pointGroup: 'Oh',
    keyElements: '3C₄, 4C₃, 6C₂, i',
    polar: false,
    chiral: false,
    mutualExclusion: true,
  ),
  PointGroupEntry(
    example: '[Co(en)₃]³⁺ (Λ or Δ)',
    pointGroup: 'D₃',
    keyElements: 'C₃, 3C₂ (no σ, no i, no Sₙ)',
    polar: false,
    chiral: true,
    mutualExclusion: false,
  ),
  PointGroupEntry(
    example: 'Ferrocene (staggered)',
    pointGroup: 'D₅d',
    keyElements: 'C₅, 5C₂, 5σd, S₁₀, i',
    polar: false,
    chiral: false,
    mutualExclusion: true,
  ),
];
