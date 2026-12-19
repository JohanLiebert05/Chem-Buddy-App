class IntuitionExperiment {
  const IntuitionExperiment({
    required this.id,
    required this.category,
    required this.title,
    required this.setupSummary,
    required this.reagentBadge,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.motionScene,
    required this.whyItHappens,
    required this.examTrap,
    required this.stageLabels,
  });

  final String id;
  final String category;
  final String title;
  final String setupSummary;
  final String reagentBadge;
  final String question;
  final List<String> options;
  final int correctIndex;

  /// Visual simulator archetype rendered by IntuitionLabMotionCanvas:
  /// - 'bromine_test'
  /// - 'd2o_shake'
  /// - 'chair_e2_lock'
  /// - 'chemo_ketoester'
  /// - 'tollens_mirror'
  /// - 'no2_cooling'
  /// - 'electrocyclic_4pi'
  /// - 'basicity_duel'
  /// - 'neopentyl_wall'
  /// - 'crown_fluoride'
  /// - 'kinetic_enolate'
  /// - 'ir_conjugation'
  /// - 'lucas_test'
  /// - 'iodoform_test'
  /// - 'aniline_fc'
  /// - 'alkyne_stereo'
  /// - 'pinacol_shift'
  /// - 'trans_effect'
  /// - 'cft_shift'
  /// - 'ms_isotope'
  /// - 'j_coupling'
  /// - 'bv_migration'
  /// - 'meso_anti'
  /// - 'common_ion'
  /// - 'hsab_duel'
  /// - 'jahn_teller'
  /// - 'co_backbond'
  /// - 'spin_crossover'
  /// - 'kie_deuterium'
  /// - 'nmr_anisotropy'
  final String motionScene;
  final String whyItHappens;
  final String examTrap;
  final (String, String, String) stageLabels;
}

const List<IntuitionExperiment> intuitionExperiments = [
  IntuitionExperiment(
    id: 'exp_bromine_water',
    category: 'Bench Tests',
    title: 'Bromine Water Drop Test',
    setupSummary:
        'Orange-brown Br₂(aq) is added dropwise to colourless cyclohexene in the dark at 25 °C.',
    reagentBadge: 'Br₂ / H₂O · 25 °C · Dark',
    question: 'What do you observe as each orange drop hits the alkene layer?',
    options: [
      'Instant decolourisation with no HBr gas evolved (halohydrin / anti-addition)',
      'Orange colour persists unchanged unless UV light is switched on',
      'White precipitate forms immediately with brisk CO₂ effervescence',
    ],
    correctIndex: 0,
    motionScene: 'bromine_test',
    whyItHappens:
        'The nucleophilic π bond attacks Br₂ to form a bridged cyclic bromonium ion, which water opens from the opposite face to yield trans-2-bromocyclohexanol—consuming Br₂ immediately without needing radical initiation.',
    examTrap:
        'Confusing alkene addition with alkane radical bromination (which requires hν/heat and evolves HBr mist) or phenol bromination (which gives a white 2,4,6-tribromophenol precipitate).',
    stageLabels: ('Drop poised', 'Bromonium bridge', 'Clear trans-halohydrin'),
  ),
  IntuitionExperiment(
    id: 'exp_d2o_shake',
    category: 'Spectroscopy',
    title: 'The D₂O Shake in ¹H NMR',
    setupSummary:
        'Anhydrous ethanol in CDCl₃ shows a broad OH peak at δ 4.6 ppm, CH₂ at δ 3.7 ppm, and CH₃ at δ 1.2 ppm. Two drops of D₂O are shaken into the tube.',
    reagentBadge: '+ 2 drops D₂O · 400 MHz ¹H NMR',
    question: 'How does the ¹H NMR spectrum transform right after the D₂O shake?',
    options: [
      'All three peaks shift upfield by 1.5 ppm due to solvent polarity',
      'The δ 4.6 ppm OH peak vanishes and any OH–CH₂ splitting collapses cleanly',
      'The CH₃ triplet disappears via rapid keto–enol tautomerisation',
    ],
    correctIndex: 1,
    motionScene: 'd2o_shake',
    whyItHappens:
        'Labile O–H protons exchange rapidly with excess D₂O to form R–OD + HOD. Because deuterium (²H, I = 1) resonates at a completely different Larmor frequency (~61 MHz vs 400 MHz), the OH signal disappears from the ¹H window.',
    examTrap:
        'Forgetting that C–H bonds are non-acidic and do NOT exchange with neutral D₂O—only O–H, N–H, S–H, and COOH signals vanish.',
    stageLabels: ('Before D₂O (R–OH)', 'Proton–Deuterium swap', 'OH signal gone!'),
  ),
  IntuitionExperiment(
    id: 'exp_chair_e2_lock',
    category: 'Mechanisms',
    title: 'The Conformational E2 Lock',
    setupSummary:
        'trans-1-Bromo-4-tert-butylcyclohexane is heated with concentrated NaOEt in EtOH.',
    reagentBadge: 'NaOEt / EtOH · Δ',
    question: 'How fast does E2 elimination proceed compared with the cis diastereomer?',
    options: [
      'Virtually stalled (~500× slower) because Br is locked equatorial with no 180° anti-H',
      'Much faster because both Br and t-Bu sit comfortably equatorial without steric clash',
      'Identical rate because both isomers pass through the same planar carbocation',
    ],
    correctIndex: 0,
    motionScene: 'chair_e2_lock',
    whyItHappens:
        'The bulky tert-butyl group locks the chair (~20 kJ/mol penalty to go axial). In the trans isomer, Br is also forced equatorial—meaning its C–Br σ* orbital is gauche (60°), never anti-periplanar (180°), to every C–H bond on C2/C6.',
    examTrap:
        'Assuming the more stable ground-state conformer reacts faster! E2 demands a strict trans-diaxial (180° anti-periplanar) alignment between H and Br.',
    stageLabels: ('t-Bu locks chair', 'Equatorial C–Br (60°)', 'E2 blocked (no 180° H)'),
  ),
  IntuitionExperiment(
    id: 'exp_chemo_ketoester',
    category: 'Selectivity',
    title: 'Keto-Ester Chemoselectivity Duel',
    setupSummary:
        'Ethyl 4-oxopentanoate (containing both a ketone and an ester) is treated with 1 equiv NaBH₄ in MeOH at 0 °C.',
    reagentBadge: 'NaBH₄ · MeOH · 0 °C',
    question: 'Which functional group reacts with the borohydride nucleophile?',
    options: [
      'Both carbonyls reduce completely to a primary–secondary 1,4-diol',
      'Only the ester reduces because –OEt is a better leaving group than methyl',
      'Exclusively the ketone reduces to a secondary alcohol; the ester stays intact',
    ],
    correctIndex: 2,
    motionScene: 'chemo_ketoester',
    whyItHappens:
        'Lone-pair donation from the ester ethoxy oxygen into C=O π* raises the ester LUMO energy and lowers partial positive charge on carbon. Mild NaBH₄ selectively attacks the lower-energy, unhindered ketone LUMO.',
    examTrap:
        'Mixing up mild NaBH₄ (reduces aldehydes & ketones; spares esters/amides/acids) with fierce LiAlH₄ (reduces both to the diol).',
    stageLabels: ('Reagent approaches', 'Ester LUMO shielded', 'Selective hydroxy-ester'),
  ),
  IntuitionExperiment(
    id: 'exp_neopentyl_wall',
    category: 'Mechanisms',
    title: 'The Neopentyl Sₙ2 Steric Wall',
    setupSummary:
        '1-Bromo-2,2-dimethylpropane (neopentyl bromide, a 1° alkyl halide!) is mixed with NaCN in DMSO at 25 °C.',
    reagentBadge: 'NaCN / DMSO · 25 °C',
    question: 'Neopentyl bromide is technically primary (–CH₂Br). What happens to the Sₙ2 rate?',
    options: [
      'Lightning-fast Sₙ2 (~10⁵× faster than ethyl bromide) since Cα is primary',
      'Extremely sluggish (~10⁻⁵× ethyl bromide)—the β-CMe₃ umbrella blocks the 180° backside',
      'Instant Sₙ1 ionization at 25 °C because DMSO stabilizes primary carbocations',
    ],
    correctIndex: 1,
    motionScene: 'neopentyl_wall',
    whyItHappens:
        'Sₙ2 nucleophiles must approach along the C–Br σ* axis (180° behind bromine). Even though Cα bears two hydrogens, the adjacent quaternary β-tert-butyl group overhangs the exact backside trajectory like a steric wall.',
    examTrap:
        'Memorising "all 1° halides do fast Sₙ2" without checking β-branching! Neopentyl halides are the classic 1° exception.',
    stageLabels: ('CN⁻ lines up 180°', 'Hits β-CMe₃ wall', 'Trajectory deflected'),
  ),
  IntuitionExperiment(
    id: 'exp_electrocyclic_4pi',
    category: 'Selectivity',
    title: 'Light vs Heat: 4π Ring Closure',
    setupSummary:
        '(2E,4E)-Hexa-2,4-diene (4π electrons) undergoes electrocyclic ring closure to 3,4-dimethylcyclobutene under thermal (Δ) vs photochemical (hν) control.',
    reagentBadge: '4π Electrocyclic · Δ vs hν',
    question: 'How does switching from heat (Δ) to UV light (hν) invert the product?',
    options: [
      'Heat rotates termini conrotatory (trans-dimethyl); UV light rotates disrotatory (cis-dimethyl)',
      'Heat gives disrotatory cis-product; UV light breaks the ring into two alkynes',
      'Both give the trans isomer because trans-dimethyl always has less steric strain',
    ],
    correctIndex: 0,
    motionScene: 'electrocyclic_4pi',
    whyItHappens:
        'Under heat, the 4π HOMO (ψ₂, one node) has opposite terminal phases, requiring conrotatory motion for constructive σ overlap (giving trans). UV light excites an electron to ψ₃ (two nodes, matching terminal phases), switching symmetry to disrotatory (cis)!',
    examTrap:
        'Applying thermodynamic steric stability instead of Woodward–Hoffmann frontier orbital symmetry (4n thermal = conrotatory; 4n hν = disrotatory).',
    stageLabels: ('Open (2E,4E)-diene', 'Orbital lobes rotate', 'Stereospecific cyclobutene'),
  ),
  IntuitionExperiment(
    id: 'exp_tollens_mirror',
    category: 'Bench Tests',
    title: 'Tollens’ Silver Mirror Test',
    setupSummary:
        'Ammoniacal silver nitrate [Ag(NH₃)₂]⁺OH⁻ is warmed gently at 50 °C in a clean glass tube with benzaldehyde vs acetophenone.',
    reagentBadge: '[Ag(NH₃)₂]⁺ · OH⁻ · 50 °C',
    question: 'Which tube plates out a reflective metallic silver mirror?',
    options: [
      'Acetophenone, because α-methyl enolisation reduces Ag⁺ faster',
      'Benzaldehyde, because the aldehydic C–H oxidises to benzoate while plating Ag⁰(s)',
      'Neither, because aromatic aldehydes lack α-hydrogens and resist Tollens’ reagent',
    ],
    correctIndex: 1,
    motionScene: 'tollens_mirror',
    whyItHappens:
        'Aldehydes—including aromatic ones like benzaldehyde—are readily oxidised by mild [Ag(NH₃)₂]⁺ to carboxylate anions, reducing Ag(I) to elemental Ag(0) that deposits as a gleaming mirror on clean glass.',
    examTrap:
        'Confusing Tollens’ reagent (works on ALL aldehydes, aliphatic and aromatic!) with Fehling’s/Benedict’s Cu²⁺ solution (which fails on aromatic aldehydes like benzaldehyde).',
    stageLabels: ('Clear [Ag(NH₃)₂]⁺', 'Ag⁺ → Ag⁰ nucleation', 'Reflective silver mirror'),
  ),
  IntuitionExperiment(
    id: 'exp_basicity_duel',
    category: 'Mechanisms',
    title: 'Pyridine vs Pyrrole: Lone-Pair Duel',
    setupSummary:
        'Equimolar pyridine and pyrrole compete for a single equivalent of cold, dilute aqueous H⁺.',
    reagentBadge: '1 equiv cold H₃O⁺ · pKₐH duel',
    question: 'Which nitrogen captures the proton—and why is the gap over 10⁹-fold?',
    options: [
      'Pyrrole protonates instantly on N because 5-membered rings are more electron-rich',
      'Pyridine captures H⁺ cleanly (pKₐH ≈ 5.2); protonating pyrrole destroys its 6π aromaticity',
      'Both protonate equally fast because both nitrogens are sp² hybridised',
    ],
    correctIndex: 1,
    motionScene: 'basicity_duel',
    whyItHappens:
        'Pyridine’s lone pair occupies an in-plane sp² orbital orthogonal to the 6π aromatic sextet, free to bind H⁺ without touching aromaticity. Pyrrole’s lone pair IS part of the 6π Hückel sextet—protonating it breaks aromaticity (pKₐH ≈ −3.8)!',
    examTrap:
        'Seeing "nitrogen with a lone pair" and assuming basicity without asking whether that lone pair is already committed to the 6π aromatic cloud.',
    stageLabels: ('H⁺ approaches both', 'Pyrrole guards 6π cloud', 'Pyridinium wins (10⁹×)'),
  ),
  IntuitionExperiment(
    id: 'exp_no2_cooling',
    category: 'Equilibrium',
    title: 'Cooling a Sealed NO₂ / N₂O₄ Ampoule',
    setupSummary:
        'A sealed glass bulb filled with reddish-brown NO₂(g) in equilibrium with colourless N₂O₄(g) (2 NO₂ ⇌ N₂O₄, ΔH° = −57 kJ/mol) is plunged into an ice bath.',
    reagentBadge: '2 NO₂(g) ⇌ N₂O₄(g) · 0 °C Ice Bath',
    question: 'What happens to the gas colour and paramagnetism as the bulb cools?',
    options: [
      'Darkens to deep brown as gas molecules contract closer together',
      'Fades toward pale straw/colourless and loses paramagnetism as N–N bonds dimerise',
      'Stays constant in colour because total moles in a sealed glass bulb cannot change',
    ],
    correctIndex: 1,
    motionScene: 'no2_cooling',
    whyItHappens:
        'Dimerisation forms a new N–N bond and is exothermic (ΔH° < 0). Cooling shifts the equilibrium toward N₂O₄, pairing up the odd radical electrons on brown paramagnetic NO₂• into diamagnetic colourless N₂O₄.',
    examTrap:
        'Forgetting that bond formation is exothermic: breaking N₂O₄ → 2 NO₂ absorbs heat (darkens in hot water), while cooling drives radical pairing.',
    stageLabels: ('Warm brown NO₂• gas', 'Ice bath extracts heat', 'Pale paired N₂O₄ dimer'),
  ),
  IntuitionExperiment(
    id: 'exp_crown_fluoride',
    category: 'Mechanisms',
    title: 'Unleashing "Naked" Fluoride',
    setupSummary:
        'Solid KF barely reacts with 1-bromooctane in dry acetonitrile. Then a catalytic pinch of 18-crown-6 polyether is added.',
    reagentBadge: 'KF + 18-Crown-6 · Dry MeCN',
    question: 'How does 18-crown-6 transform fluoride’s reactivity?',
    options: [
      'Cages K⁺ inside its 6-oxygen cavity, freeing unsolvated "naked" F⁻ for rapid Sₙ2/E2',
      'Protonates F⁻ into HF so it can hydrogen-bond with the leaving bromide',
      'Slows the reaction down by wrapping around 1-bromooctane’s alkyl chain',
    ],
    correctIndex: 0,
    motionScene: 'crown_fluoride',
    whyItHappens:
        'In protic water, F⁻ is buried in a tight hydrogen-bond cage; in dry MeCN, KF is insoluble lattice rock. 18-Crown-6 selectively chelates K⁺ (perfect cavity match), dragging F⁻ into aprotic solution completely unsolvated and fiercely nucleophilic/basic!',
    examTrap:
        'Applying the protic nucleophilicity trend (I⁻ > Br⁻ > Cl⁻ > F⁻) to an aprotic crown-ether system, where unsolvated F⁻ flips to the top!',
    stageLabels: ('Insoluble KF lattice', '18-Crown-6 cages K⁺', 'Naked F⁻ attacks fast!'),
  ),
  IntuitionExperiment(
    id: 'exp_kinetic_enolate',
    category: 'Selectivity',
    title: 'Kinetic vs Thermodynamic Enolate',
    setupSummary:
        'Unsymmetrical 2-methylcyclohexanone is added slowly to bulky LDA (1.05 equiv) in THF at −78 °C, followed by MeI.',
    reagentBadge: 'LDA · THF · −78 °C → MeI',
    question: 'Where does the new methyl group land—and why?',
    options: [
      'At C2 (giving 2,2-dimethylcyclohexanone) because the more substituted alkene is stabler',
      'At C6 (giving 2,6-dimethylcyclohexanone) via irreversible kinetic deprotonation at the less hindered CH₂',
      'On the carbonyl oxygen exclusively because MeI is a hard electrophile',
    ],
    correctIndex: 1,
    motionScene: 'kinetic_enolate',
    whyItHappens:
        'Bulky lithium diisopropylamide (pKₐH ≈ 36) at −78 °C deprotonates irreversibly without equilibration, plucking the sterically accessible C6 methylene proton fastest to give the kinetic enolate.',
    examTrap:
        'Confusing kinetic control (LDA, THF, −78 °C → less substituted C6 enolate) with thermodynamic equilibration (NaH or KH / excess ketone, 25 °C → more substituted C2 enolate).',
    stageLabels: ('Bulky LDA at −78 °C', 'C6 kinetic enolate forms', '2,6-Dimethyl product'),
  ),
  IntuitionExperiment(
    id: 'exp_ir_conjugation',
    category: 'Spectroscopy',
    title: 'Why Conjugation Drops IR C=O Frequency',
    setupSummary:
        'Compare the IR C=O stretching band of cyclohexanone (1715 cm⁻¹) with conjugated cyclohex-2-en-1-one.',
    reagentBadge: 'FT-IR · ν(C=O) Comparison',
    question: 'Where does the C=O stretch move when a conjugated C=C double bond is introduced?',
    options: [
      'Shifts DOWN to ~1680 cm⁻¹ because resonance gives C=O partial single-bond character',
      'Shifts UP to ~1765 cm⁻¹ because sp² carbons pull electron density inductively',
      'Stays fixed at 1715 cm⁻¹ while only the peak intensity doubles',
    ],
    correctIndex: 0,
    motionScene: 'ir_conjugation',
    whyItHappens:
        'Delocalisation (C=C–C=O ↔ ⁺C–C=C–O⁻) lowers the C=O bond order below 2.0, weakening the force constant k. Since ν ∝ √(k/μ), a softer spring vibrates at a lower wavenumber (~25–35 cm⁻¹ lower)!',
    examTrap:
        'Confusing conjugation (lowers ν by resonance softening of C=O) with ring strain in cyclobutanone/β-lactones (raises ν to 1780+ cm⁻¹ via s-character stiffening).',
    stageLabels: ('Isolated C=O (1715 cm⁻¹)', 'π-Conjugation softens k', 'Shifted to 1680 cm⁻¹'),
  ),
  IntuitionExperiment(
    id: 'exp_lucas_test',
    category: 'Bench Tests',
    title: 'Lucas Test: Alcohol Degree Race',
    setupSummary:
        'Lucas reagent (anhydrous ZnCl₂ in conc. HCl) is mixed at 25 °C with three clear tubes: tert-butanol (3°), propan-2-ol (2°), and ethanol (1°).',
    reagentBadge: 'ZnCl₂ / conc. HCl · 25 °C',
    question: 'Which tube turns cloudy with insoluble alkyl chloride droplets immediately?',
    options: [
      'tert-Butanol (3°) clouds at once via fast Sₙ1; 2° takes ~5 min; 1° stays clear',
      'Ethanol (1°) clouds immediately via fast Sₙ2; 3° never reacts at 25 °C',
      'All three turn cloudy at once because HCl protonates every –OH equally',
    ],
    correctIndex: 0,
    motionScene: 'lucas_test',
    whyItHappens:
        'ZnCl₂ coordinates to oxygen to make –OH a strong leaving group. Because the mechanism is Sₙ1 through a carbocation, rate follows carbocation stability: 3° (instant turbidity) ≫ 2° (minutes) ≫ 1° (no turbidity at room temperature).',
    examTrap:
        'Mixing up Sₙ1 Lucas order (3° > 2° > 1°) with Sₙ2 halide substitution order (1° > 2° > 3°).',
    stageLabels: ('Three clear alcohols', 'ZnCl₂ activates –OH', '3° cloudy · 1° clear'),
  ),
  IntuitionExperiment(
    id: 'exp_iodoform_test',
    category: 'Bench Tests',
    title: 'Iodoform Yellow-Crystal Test',
    setupSummary:
        'Aqueous I₂ and NaOH are warmed with two colourless ketones: propan-2-one (acetone) and pentan-3-one.',
    reagentBadge: 'I₂ / NaOH(aq) · Warm',
    question: 'Which ketone drops a bright yellow precipitate of CHI₃ with a medicinal odour?',
    options: [
      'Pentan-3-one, because ethyl α-groups enolise faster than methyl groups',
      'Propan-2-one (methyl ketone), forming a –CI₃ group that cleaves cleanly to CHI₃(s)',
      'Neither ketone—only aldehydes give a positive iodoform test',
    ],
    correctIndex: 1,
    motionScene: 'iodoform_test',
    whyItHappens:
        'Base exhaustively iodinates the α-methyl group (–COCH₃ → –COCI₃). The electron-withdrawing –CI₃ group then acts as a leaving group when OH⁻ attacks the carbonyl, yielding carboxylate + bright yellow crystalline CHI₃(s).',
    examTrap:
        'Forgetting that ethanol and secondary methyl carbinols (R–CH(OH)CH₃) also pass the test because I₂/NaOH first oxidises them to a methyl carbonyl!',
    stageLabels: ('Two clear ketones', 'Exhaustive –CI₃ iodination', 'Yellow CHI₃(s) precipitates'),
  ),
  IntuitionExperiment(
    id: 'exp_aniline_fc',
    category: 'Mechanisms',
    title: 'Why Aniline Fails Friedel–Crafts',
    setupSummary:
        'Aniline (C₆H₅NH₂, normally strongly activating!) is mixed with CH₃COCl and anhydrous AlCl₃.',
    reagentBadge: 'CH₃COCl / AlCl₃ · CH₂Cl₂',
    question: 'Instead of rapid para-aminoacetophenone formation, what actually happens?',
    options: [
      'Virtually no Friedel–Crafts product—AlCl₃ binds –NH₂ to make a deactivating meta-director',
      'Explosive tri-acylation at both ortho and para positions within seconds',
      'Clean meta-acylation because nitrogen reverses resonance under Lewis acid',
    ],
    correctIndex: 0,
    motionScene: 'aniline_fc',
    whyItHappens:
        'Basic –NH₂ immediately forms a tight Lewis acid–base adduct (Ph–NH₂⁺–AlCl₃⁻). The resulting positive charge on nitrogen strongly withdraws electron density inductively, deactivating the ring against acylium attack.',
    examTrap:
        'Calling aniline "ortho/para activating" blindly in Friedel–Crafts. You must protect –NH₂ as acetanilide (Ac₂O) first, then acylate and hydrolyse!',
    stageLabels: ('Aniline + AlCl₃ meet', 'Adduct locks –NH₂ lone pair', 'Ring deactivated (blocked)'),
  ),
  IntuitionExperiment(
    id: 'exp_lindlar_vs_birch',
    category: 'Selectivity',
    title: 'Alkyne Stereo Switch: Lindlar vs Na/NH₃',
    setupSummary:
        'But-2-yne is split into two flasks: Flask A gets H₂ over poisoned Lindlar catalyst; Flask B gets Na in liquid NH₃.',
    reagentBadge: 'H₂/Lindlar vs Na/NH₃(l)',
    question: 'Which alkene diastereomer dominates in Flask A vs Flask B?',
    options: [
      'Lindlar → trans (E)-but-2-ene; Na/NH₃ → cis (Z)-but-2-ene',
      'Lindlar → cis (Z)-but-2-ene (syn surface); Na/NH₃ → trans (E)-but-2-ene (radical anion)',
      'Both stop cleanly at butane because alkynes cannot stop at the alkene stage',
    ],
    correctIndex: 1,
    motionScene: 'alkyne_stereo',
    whyItHappens:
        'Over poisoned Pd/BaSO₄ (Lindlar), both H atoms deliver simultaneously from the catalyst surface (syn → cis/Z). With dissolving Na/NH₃, single-electron transfer builds a vinyl radical anion whose repulsion drives the two methyl groups trans before protonation (E)!',
    examTrap:
        'Confusing poisoned Lindlar (stops selectively at cis-alkene) with unpoisoned Pd/C (over-reduces straight past the alkene to the alkane).',
    stageLabels: ('Linear but-2-yne', 'Surface syn vs radical anti', 'cis (Z) vs trans (E)'),
  ),
  IntuitionExperiment(
    id: 'exp_pinacol_shift',
    category: 'Mechanisms',
    title: 'Pinacol Shift: Phenyl vs Methyl',
    setupSummary:
        '1,1-Diphenyl-2-methylpropane-1,2-diol is warmed with dilute H₂SO₄.',
    reagentBadge: 'H₂SO₄ / Δ · 1,2-Shift',
    question: 'Which –OH departs first, and which group migrates to give the ketone?',
    options: [
      'The benzylic –OH leaves first; methyl migrates to give a methyl ketone (3,3-diphenylbutan-2-one)',
      'The 3° alkyl –OH leaves; phenyl migrates over methyl via a bridged phenonium TS',
      'Both –OH groups eliminate simultaneously to form a conjugated diene',
    ],
    correctIndex: 0,
    motionScene: 'pinacol_shift',
    whyItHappens:
        'The benzylic C(Ph)₂–OH actually protonates and departs first to give a resonance-stabilised diphenyl carbocation! Then a methyl group shifts from C2 to C1 while the remaining C2–OH forms a C=O oxocarbenium ion.',
    examTrap:
        'Always check WHICH carbocation is stabler FIRST before applying migratory aptitude (Aryl > H > 3° > 2° > 1° > Me)! Departure site controls which groups sit on the migrating carbon.',
    stageLabels: ('Diol protonated in acid', 'Diphenyl cation forms', '1,2-Shift → ketone C=O'),
  ),
  IntuitionExperiment(
    id: 'exp_trans_effect',
    category: 'Inorganic',
    title: 'Pt(II) Trans Effect: Making Cisplatin',
    setupSummary:
        '[PtCl₄]²⁻ reacts sequentially with two equivalents of NH₃ in water.',
    reagentBadge: '[PtCl₄]²⁻ + 2 NH₃ · Pt(II)',
    question: 'Why does adding NH₃ to [PtCl₄]²⁻ produce cis-[PtCl₂(NH₃)₂] instead of the trans isomer?',
    options: [
      'Cl⁻ exerts a stronger trans effect than NH₃, directing the second NH₃ cis to the first',
      'NH₃ is far bulkier than Cl⁻, forcing steric repulsion into a trans geometry',
      'Square-planar Pt(II) rapidly pseudorotation-equilibrates to the cis isomer',
    ],
    correctIndex: 0,
    motionScene: 'trans_effect',
    whyItHappens:
        'After the first NH₃ replaces a Cl⁻ to give [PtCl₃(NH₃)]⁻, the ligands trans to Cl⁻ (namely the other Cl⁻ ligands) are labilised faster than the Cl⁻ trans to NH₃ because Cl⁻ > NH₃ in the trans-effect series. Thus the second NH₃ enters cis!',
    examTrap:
        'To synthesise trans-[PtCl₂(NH₃)₂], you reverse the order: start with [Pt(NH₃)₄]²⁺ and substitute with 2 Cl⁻!',
    stageLabels: ('[PtCl₃(NH₃)]⁻ intermediate', 'Cl⁻ labilises trans-Cl⁻', 'cis-Platin isomer formed'),
  ),
  IntuitionExperiment(
    id: 'exp_crystal_field_color',
    category: 'Inorganic',
    title: 'Deepening Blue: Ligand Field Shift',
    setupSummary:
        'A pale sky-blue solution of [Cu(H₂O)₆]²⁺ is treated with excess aqueous ammonia NH₃(aq).',
    reagentBadge: '[Cu(H₂O)₆]²⁺ + exc. NH₃',
    question: 'What happens to the solution colour and d–d crystal field splitting energy (Δ)?',
    options: [
      'Turns colourless because NH₃ reduces Cu(II) instantly to diamagnetic Cu(I)',
      'Deepens to intense royal blue as stronger-field NH₃ increases Δ and shifts λ_abs shorter',
      'Turns pale green because weaker-field NH₃ decreases Δ toward the infrared',
    ],
    correctIndex: 1,
    motionScene: 'cft_shift',
    whyItHappens:
        'In the spectrochemical series, NH₃ > H₂O. Substituting four equatorial waters gives [Cu(NH₃)₄(H₂O)₂]²⁺ with a larger d–d energy gap (Δ), shifting absorption from near-IR/red toward yellow-orange (~600 nm)—making transmitted light intensely royal blue!',
    examTrap:
        'Remember: complementary colour rule! Increasing Δ shifts absorbed λ shorter (red → orange/yellow), which deepens blue transmitted light.',
    stageLabels: ('Pale [Cu(H₂O)₆]²⁺', 'NH₃ widens Δ gap', 'Royal-blue [Cu(NH₃)₄]²⁺'),
  ),
  IntuitionExperiment(
    id: 'exp_ms_br_doublet',
    category: 'Spectroscopy',
    title: 'Spotting Bromine in Mass Spec (M : M+2)',
    setupSummary:
        'An unknown haloalkane gives two nearly equal molecular-ion peaks at m/z 122 (100%) and m/z 124 (97%) in EI-MS.',
    reagentBadge: 'EI-MS · m/z 122 & 124 (1:1)',
    question: 'Which halogen does this twin M : M+2 signature immediately prove?',
    options: [
      'Exactly one chlorine atom (³⁵Cl : ³⁷Cl ≈ 3 : 1)',
      'Exactly one bromine atom (⁷⁹Br : ⁸¹Br ≈ 50.7% : 49.3% ≈ 1 : 1)',
      'Two iodine atoms, because iodine gives M+2 peaks twice as tall as M',
    ],
    correctIndex: 1,
    motionScene: 'ms_isotope',
    whyItHappens:
        'Naturally occurring bromine consists of nearly equal abundances of ⁷⁹Br (50.7%) and ⁸¹Br (49.3%), creating unmistakable 1 : 1 twin peaks separated by 2 m/z units. By contrast, one chlorine gives a 3 : 1 M : M+2 ratio.',
    examTrap:
        'Iodine (¹²⁷I) and fluorine (¹⁹F) are monoisotopic! They show NO M+2 halogen doublet—instead look for a massive gap of Δm = 127 for iodine.',
    stageLabels: ('Compare M & M+2', '3:1 (Cl) vs 1:1 (Br)', '1× Br confirmed!'),
  ),
  IntuitionExperiment(
    id: 'exp_alkene_j_coupling',
    category: 'Spectroscopy',
    title: 'Reading E/Z Alkenes from ³J Coupling',
    setupSummary:
        'Two alkene isomers show vicinal vinylic doublets in 400 MHz ¹H NMR: Isomer X has J = 15.8 Hz; Isomer Y has J = 10.2 Hz.',
    reagentBadge: '¹H NMR · ³J_HH Karplus Rule',
    question: 'Which isomer is trans (E) and why is its splitting wider?',
    options: [
      'Isomer X (15.8 Hz) is trans (E)—its 180° dihedral angle maximises orbital overlap',
      'Isomer Y (10.2 Hz) is trans (E)—smaller distance lowers spin–spin coupling',
      '³J_HH cannot distinguish E and Z alkenes; only NOE or X-ray can',
    ],
    correctIndex: 0,
    motionScene: 'j_coupling',
    whyItHappens:
        'By the Karplus relationship, vicinal ³J_HH coupling peaks at 180° (anti/trans, ~12–18 Hz) where C–H bonding/antibonding orbitals align collinearly, compared with 0° (syn/cis, ~6–12 Hz).',
    examTrap:
        'Watch for ring size: small cyclic cis alkenes (cyclohexene/cyclopentene) drop as low as 6–9 Hz, while geminal =CH₂ couplings are tiny (0–3 Hz).',
    stageLabels: ('Compare dihedral φ', 'φ = 0° (cis) vs 180° (trans)', '15.8 Hz → (E)-alkene'),
  ),
  IntuitionExperiment(
    id: 'exp_baeyer_villiger',
    category: 'Selectivity',
    title: 'Baeyer–Villiger Migratory Aptitude',
    setupSummary:
        'Acetophenone (Ph–CO–CH₃) is treated with mCPBA in buffered CH₂Cl₂.',
    reagentBadge: 'mCPBA / NaHCO₃ · CH₂Cl₂',
    question: 'Where does the new oxygen atom insert during the Criegee rearrangement?',
    options: [
      'Between C=O and CH₃, giving methyl benzoate (Ph–CO–OCH₃)',
      'Between C=O and Ph, giving phenyl acetate (CH₃–CO–OPh)',
      'At the para position of benzene, giving 4-hydroxyacetophenone',
    ],
    correctIndex: 1,
    motionScene: 'bv_migration',
    whyItHappens:
        'In the Baeyer–Villiger oxidation, the group best able to stabilise partial positive charge in the migration transition state shifts to oxygen: H > 3° > cyclohexyl > 2° ≈ Ph > 1° > Me. Phenyl beats methyl cleanly!',
    examTrap:
        'Forgetting that migrating groups retain 100% stereochemical configuration—and that electron-rich aryl rings migrate even faster than unsubstituted phenyl.',
    stageLabels: ('Criegee intermediate', 'Phenyl migrates > Methyl', 'Phenyl acetate ester'),
  ),
  IntuitionExperiment(
    id: 'exp_meso_vs_dl',
    category: 'Stereochemistry',
    title: 'Anti-Addition: meso vs Racemic (±)',
    setupSummary:
        'Br₂ adds strictly anti across trans-but-2-ene in CCl₄ (dark).',
    reagentBadge: 'trans-But-2-ene + Br₂',
    question: 'What stereoisomeric product mixture forms from trans-but-2-ene + Br₂?',
    options: [
      'A single achiral meso-(2R,3S)-2,3-dibromobutane (optically inactive)',
      'A 50:50 racemic pair of (2R,3R) and (2S,3S) enantiomers',
      'Only the single pure enantiomer (2R,3R)-2,3-dibromobutane',
    ],
    correctIndex: 0,
    motionScene: 'meso_anti',
    whyItHappens:
        'Use the TAM shortcut: Trans + Anti = Meso! Opening the cyclic bromonium ion from opposite faces places the two bromines and two methyls symmetrically across an internal mirror plane (or inversion center), yielding achiral meso-2,3-dibromobutane.',
    examTrap:
        'Cis-but-2-ene + Br₂ (anti) gives the racemic (±) pair—remember TAM / CAM: Trans+Anti=Meso, Cis+Anti=Racemic!',
    stageLabels: ('trans-Alkene → bromonium', 'Anti-attack opens bridge', 'Mirror-symmetric meso'),
  ),
  IntuitionExperiment(
    id: 'exp_common_ion_agcl',
    category: 'Equilibrium',
    title: 'Common-Ion Crash of AgCl(s)',
    setupSummary:
        'A few drops of concentrated NaCl(aq) are added to a saturated, clear supernatant over solid AgCl(s).',
    reagentBadge: 'AgCl(s) ⇌ Ag⁺ + Cl⁻ · +NaCl',
    question: 'What happens instantaneously inside the saturated solution?',
    options: [
      'More AgCl(s) dissolves because added Na⁺ ion-pairs pull Cl⁻ away',
      'Fine white AgCl(s) precipitates as Q_sp = [Ag⁺][Cl⁻] exceeds K_sp',
      'Nothing changes because K_sp depends strictly on temperature alone',
    ],
    correctIndex: 1,
    motionScene: 'common_ion',
    whyItHappens:
        'Although K_sp itself stays constant at fixed T, spiking [Cl⁻] raises the instantaneous ion product Q_sp above K_sp. By Le Chatelier’s principle, equilibrium shifts sharply left, precipitating white AgCl(s) until [Ag⁺][Cl⁻] = K_sp again.',
    examTrap:
        'Confusing "K_sp stays constant" with "solubility stays constant"! Added common ion always lowers molar solubility.',
    stageLabels: ('Saturated Q = K_sp', 'NaCl spikes [Cl⁻] (Q > K)', 'White AgCl(s) crashes out'),
  ),
  IntuitionExperiment(
    id: 'exp_hsab_duel',
    category: 'Inorganic',
    title: 'HSAB Selectivity: Ag⁺ vs Al³⁺',
    setupSummary:
        'Equimolar aqueous Ag⁺ (soft Lewis acid) and Al³⁺ (hard Lewis acid) compete in water for added I⁻ (soft base) vs F⁻ (hard base).',
    reagentBadge: 'Pearson HSAB · Ag⁺ / Al³⁺',
    question: 'Which thermodynamically favoured pairing forms instantaneously?',
    options: [
      'Al³⁺ tightly locks I⁻ while Ag⁺ stays hydrated as [AgF₆]⁵⁻',
      'Hard Al³⁺ pairs with hard F⁻ ([AlF₆]³⁻); soft Ag⁺ crashes out as yellow AgI(s)',
      'Both ions bind F⁻ equally because fluoride is always the strongest ligand',
    ],
    correctIndex: 1,
    motionScene: 'hsab_duel',
    whyItHappens:
        'By Pearson’s HSAB principle, hard acids (small, high charge, low polarisability: Al³⁺) prefer hard bases (F⁻, electrostatic binding), whereas soft acids (large, polarisable d¹⁰: Ag⁺) form strongly covalent bonds with soft bases (I⁻), giving insoluble yellow AgI(s).',
    examTrap:
        'Ranking halides purely by electronegativity or size without matching acid–base hardness/softness (which flips halide stability: [AlF₆]³⁻ ≫ [AlI₆]³⁻ vs AgI ≪ AgF solubility).',
    stageLabels: ('Mixed ions in water', 'Hard–Hard & Soft–Soft sort', '[AlF₆]³⁻ + yellow AgI(s)'),
  ),
  IntuitionExperiment(
    id: 'exp_jahn_teller',
    category: 'Inorganic',
    title: 'Jahn–Teller Elongation in Cu(II)',
    setupSummary:
        'X-ray crystallography measures the six Cu–O bond lengths of octahedral [Cu(H₂O)₆]²⁺ (d⁹: t₂g⁶ eg³).',
    reagentBadge: 'Cu(II) d⁹ · Octahedral Distortion',
    question: 'What bond-length geometry is actually observed in the crystal?',
    options: [
      'All six Cu–O bonds are strictly identical at 2.00 Å by perfect Oh symmetry',
      'Four short equatorial bonds (~1.97 Å) and two long axial bonds (~2.30 Å) — z-out',
      'Two linear Cu–O bonds at 1.80 Å with four waters expelled into solution',
    ],
    correctIndex: 1,
    motionScene: 'jahn_teller',
    whyItHappens:
        'Because the degenerate eg orbitals are unevenly occupied (three electrons across d_z² and d_x²−y²), the Jahn–Teller theorem forces distortion. Placing two electrons in d_z² and one in d_x²−y² shields the z-axis ligands more strongly, elongating both axial bonds and lowering total electronic energy!',
    examTrap:
        'Weak Jahn–Teller distortions happen with uneven t₂g (e.g., d¹/d²), but STRONG distortions occur with uneven eg occupation: d⁹ (Cu²⁺), high-spin d⁴ (Cr²⁺, Mn³⁺), and low-spin d⁷.',
    stageLabels: ('Ideal Oh (eg degenerate)', 'z-Axis shields ligands', '4 short eq · 2 long ax'),
  ),
  IntuitionExperiment(
    id: 'exp_co_backbond',
    category: 'Inorganic',
    title: 'π-Backbonding & Metal Carbonyl IR',
    setupSummary:
        'FT-IR tracks the C≡O stretch across three species: free CO (2143 cm⁻¹), neutral [Cr(CO)₆], and anionic [Fe(CO)₄]²⁻.',
    reagentBadge: 'FT-IR · ν(CO) Backbonding Probe',
    question: 'Which species exhibits the LOWEST C–O stretching frequency—and why?',
    options: [
      'Free CO, because it carries no heavy metal atom pulling on carbon',
      '[Fe(CO)₄]²⁻ (~1790 cm⁻¹): its 2− charge drives maximum dπ → CO π* backbonding',
      '[Cr(CO)₆], because six CO ligands squeeze the bond order above three',
    ],
    correctIndex: 1,
    motionScene: 'co_backbond',
    whyItHappens:
        'Electron-rich low-valent metals push filled dπ electron density directly into the empty antibonding π* orbitals of CO. Increasing π* occupancy strengthens the M–C bond but weakens the C≡O bond order—dropping ν(CO) sharply from 2143 cm⁻¹ to ~2000 ([Cr(CO)₆]) to ~1790 cm⁻¹ ([Fe(CO)₄]²⁻)!',
    examTrap:
        'Remember the inverse bond-order shift: stronger M→CO π-backbonding = STRONGER M–C bond, WEAKER C–O bond, and LOWER ν(CO) cm⁻¹.',
    stageLabels: ('Free CO (2143 cm⁻¹)', 'Cr⁰(CO)₆ (~2000 cm⁻¹)', '[Fe²⁻(CO)₄] (~1790 cm⁻¹)'),
  ),
  IntuitionExperiment(
    id: 'exp_spin_crossover',
    category: 'Inorganic',
    title: 'Spin Switch in Fe(II) d⁶ Complexes',
    setupSummary:
        'Compare magnetic moments on a Gouy balance for [Fe(H₂O)₆]²⁺ vs [Fe(CN)₆]⁴⁻ (both Fe(II), d⁶ octahedral).',
    reagentBadge: 'Fe(II) d⁶ · Δ_o vs P',
    question: 'How do their unpaired electron counts and magnetism compare?',
    options: [
      '[Fe(H₂O)₆]²⁺ is high-spin (4 unpaired, μ ≈ 4.9 BM); [Fe(CN)₆]⁴⁻ is low-spin diamagnetic (0 unpaired)',
      'Both are diamagnetic because six d electrons always fill three pairs first',
      '[Fe(CN)₆]⁴⁻ is strongly paramagnetic because CN⁻ adds extra electrons into eg',
    ],
    correctIndex: 0,
    motionScene: 'spin_crossover',
    whyItHappens:
        'Weak-field H₂O gives Δ_o < P (pairing energy), so electrons occupy eg before pairing: t₂g⁴ eg² (n = 4, μ_so = √24 ≈ 4.90 BM). Strong-field π-acceptor CN⁻ produces Δ_o ≫ P, collapsing all six electrons into t₂g⁶ eg⁰ (n = 0, diamagnetic, CFSE = −2.4 Δ_o)!',
    examTrap:
        'Never predict magnetism from metal oxidation state alone—ligand field strength (spectrochemical series) and Δ_o vs P determine spin state.',
    stageLabels: ('d⁶ electrons placed', 'Compare Δ_o vs P', 'HS (4.9 BM) vs LS (0 BM)'),
  ),
  IntuitionExperiment(
    id: 'exp_kie_deuterium',
    category: 'Mechanisms',
    title: 'Deuterium Isotope Effect (k_H / k_D)',
    setupSummary:
        'Two identical flasks run E2 elimination with NaOEt: Flask A uses Ph–CH₂–CH₂Br; Flask B uses β-dideuterated Ph–CD₂–CH₂Br.',
    reagentBadge: 'E2 · k_H / k_D ≈ 6.5 (25 °C)',
    question: 'What kinetic isotope effect is observed—and what does it prove?',
    options: [
      'Identical rates (k_H/k_D ≈ 1.0) because deuterium has the same nuclear charge as H',
      'Deuterated flask reacts ~6–7× slower (primary KIE), proving C–H cleavage occurs in the RDS',
      'Deuterated flask reacts 6× faster because heavier D stabilises the transition state',
    ],
    correctIndex: 1,
    motionScene: 'kie_deuterium',
    whyItHappens:
        'A C–D bond has lower zero-point vibrational energy (ZPE) than a C–H bond because of deuterium’s larger reduced mass. Breaking it requires extra activation energy (~4–5 kJ/mol more), slowing concerted E2 elimination dramatically (primary KIE = 2–8)—direct proof that C–H(D) breaks in the rate-determining step!',
    examTrap:
        'An Sₙ1 solvolysis or electrophilic aromatic nitration (where C–H breaks AFTER the RDS) shows k_H / k_D ≈ 1.0 (no primary KIE).',
    stageLabels: ('ZPE gap: C–H > C–D', 'E2 transition state', 'k_H / k_D ≈ 6.5× slower!'),
  ),
  IntuitionExperiment(
    id: 'exp_nmr_anisotropy',
    category: 'Spectroscopy',
    title: 'Why Alkyne ≡C–H Hides Upfield',
    setupSummary:
        'Rank the ¹H NMR chemical shifts of an sp C–H (propyne), sp² alkene =C–H, and aldehyde –CHO proton.',
    reagentBadge: '¹H NMR · Magnetic Anisotropy',
    question: 'Why does terminal alkyne ≡C–H resonate at δ ~2.5 ppm—far upfield of alkene =C–H (δ ~5.5 ppm)?',
    options: [
      'Alkyne sp carbons are less electronegative than sp² carbons, pushing H upfield',
      'Circulating π-cylinder electrons induce a local magnetic field opposing B₀ right along the ≡C–H axis',
      'Triple bonds absorb RF energy directly, canceling half the chemical shift scale',
    ],
    correctIndex: 1,
    motionScene: 'nmr_anisotropy',
    whyItHappens:
        'Even though an sp carbon is MORE electronegative (50% s-character, which normally deshields H!), the cylindrical π-electron cloud circulates around the C≡C axis in B₀ and generates a diamagnetic shielding cone directly over the terminal proton—pulling it sharply upfield to δ 1.8–3.0 ppm!',
    examTrap:
        'Relying solely on electronegativity predicts δ(≡C–H) > δ(=C–H)—completely backwards! Magnetic anisotropy dominates both alkyne shielding (δ ~2.5) and aldehyde/aromatic deshielding (δ 7.2 / 9.8).',
    stageLabels: ('B₀ aligns π-electrons', 'Diamagnetic shielding cone', '≡C–H δ 2.5 vs =CH δ 5.5'),
  ),
];
