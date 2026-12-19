/// Original, editorially written explainers for the Newsletter "CURIOUS" hub.
///
/// Add a new topic by appending a [CuriousRead] to [curiousReads]; the list,
/// search, filters, related-reads and bookmarks pick it up automatically.
class CuriousRead {
  const CuriousRead({
    required this.id,
    required this.title,
    required this.tag,
    required this.emoji,
    required this.published,
    required this.intro,
    required this.science,
    required this.chemical,
    required this.formulas,
    required this.applications,
    required this.didYouKnow,
    required this.takeaways,
    required this.references,
    this.related = const [],
    this.smiles,
    this.structureCaption,
    this.heroAsset,
    this.author = 'ChemBuddy Editorial Desk',
  });

  final String id;
  final String title;
  final String tag;
  final String emoji;
  final DateTime published;
  final String intro;
  final List<String> science;
  final List<String> chemical;

  /// Monospace equation / structure lines shown in the Chemical Perspective.
  final List<String> formulas;
  final List<String> applications;
  final List<String> didYouKnow;
  final List<String> takeaways;
  final List<String> references;
  final List<String> related;
  final String? smiles;
  final String? structureCaption;
  final String? heroAsset;
  final String author;

  int get readMinutes {
    final words = [intro, ...science, ...chemical, ...applications, ...didYouKnow, ...takeaways]
        .join(' ')
        .split(RegExp(r'\s+'))
        .length;
    return (words / 200).ceil().clamp(2, 20);
  }

  String get searchText => [
    title, tag, intro, ...science, ...chemical, ...applications,
  ].join(' ').toLowerCase();
}

const curiousTags = <String>[
  'All',
  'Materials',
  'Biochemistry',
  'Medicinal',
  'Physical',
  'Everyday',
  'Light & Colour',
];

List<CuriousRead> relatedCuriousReads(CuriousRead current, {int limit = 3}) {
  final byId = {for (final r in curiousReads) r.id: r};
  final picks = <CuriousRead>[];
  for (final id in current.related) {
    final hit = byId[id];
    if (hit != null && hit.id != current.id) picks.add(hit);
  }
  if (picks.length < limit) {
    for (final r in curiousReads) {
      if (r.id == current.id || picks.any((p) => p.id == r.id)) continue;
      if (r.tag == current.tag) picks.add(r);
      if (picks.length >= limit) break;
    }
  }
  if (picks.length < limit) {
    for (final r in curiousReads) {
      if (r.id == current.id || picks.any((p) => p.id == r.id)) continue;
      picks.add(r);
      if (picks.length >= limit) break;
    }
  }
  return picks.take(limit).toList();
}

final curiousReads = <CuriousRead>[
  CuriousRead(
    id: 'cur_gold_colour',
    title: 'Why is gold gold? A relativistic twist on colour',
    tag: 'Light & Colour',
    emoji: '🪙',
    heroAsset: 'assets/newsletter/cur_gold_colour.jpg',
    published: DateTime(2026, 12, 1),
    intro:
        'Silver is silvery-white, copper is reddish, yet gold alone among the common metals looks yellow. The reason is not a quirk of gold atoms alone – it comes from Einstein’s special relativity acting inside the atom.',
    science: [
      'A metal’s colour depends on which wavelengths its electrons absorb and which are reflected. In silver, electrons can only be excited by ultraviolet light, so all visible wavelengths are reflected equally and we see a neutral, bright silver.',
      'In gold, blue light (about 2.4 eV) has just enough energy to promote electrons from the filled 5d band into the half-filled 6s band. Blue is absorbed, red and yellow are reflected, so gold looks yellow.',
    ],
    chemical: [
      'Gold has 79 protons. Its inner 1s electrons move at a large fraction of the speed of light, which makes them heavier (relativistic mass increase) and pulls their orbitals closer to the nucleus – the relativistic contraction.',
      'The contracted s orbitals shield the nucleus more effectively, so the 5d orbitals expand and rise in energy. The result is a 5d→6s gap small enough for blue light to bridge. For silver, the equivalent 4d→5s gap is much larger.',
      'The same effect explains why gold is so unreactive (a stabilised 6s orbital), why it forms Au–Au “aurophilic” interactions, and why caesium auride (Cs⁺Au⁻) can exist.',
    ],
    formulas: [
      'Au:  [Xe] 4f¹⁴ 5d¹⁰ 6s¹',
      'hν (blue, ≈2.4 eV) + Au(5d) → Au(6s)   blue absorbed',
      'Ag: 4d→5s gap ≈ 3.7 eV (UV)   ⇒ no visible absorption',
    ],
    applications: [
      'Gold nanoparticles change colour with size (red to purple) and are used in lateral-flow tests and photothermal research.',
      'Corrosion-free gold contacts keep electronics reliable for decades.',
      'Understanding relativistic effects guides computational design of heavy-element catalysts.',
    ],
    didYouKnow: [
      'Without relativistic effects, gold would look silvery like silver.',
      'Mercury is a liquid at room temperature partly for related relativistic reasons.',
      'Colloidal gold in medieval stained glass gives the deep ruby red colour.',
    ],
    takeaways: [
      'Colour = which wavelengths are absorbed by electronic transitions.',
      'In gold, a relativistically narrowed 5d→6s gap absorbs blue light.',
      'Relativity is a chemistry tool for heavy elements, not just physics.',
    ],
    references: [
      'Pyykkö, P. “Relativistic effects in structural chemistry.” Chem. Rev. 1988, 88, 563–594.',
      'Atkins, P.; de Paula, J. Physical Chemistry (Oxford University Press) – chapters on atomic structure.',
    ],
    related: ['cur_glow', 'cur_diamond'],
  ),
  CuriousRead(
    id: 'cur_onion_tears',
    title: 'Why do onions make us cry?',
    tag: 'Biochemistry',
    emoji: '🧅',
    heroAsset: 'assets/newsletter/cur_onion_tears.jpg',
    published: DateTime(2026, 11, 24),
    intro:
        'Cutting an onion triggers a rapid enzymatic cascade that ends with a volatile irritant reaching your eyes. The chemistry is a neat example of a plant’s defence system.',
    science: [
      'Intact onion cells keep sulfur-containing compounds (S-1-propenyl-L-cysteine sulfoxide) separate from the enzyme alliinase. Cutting breaks the compartments and lets them mix.',
      'Alliinase converts the substrate to sulfenic acids. A second enzyme, lachrymatory factor synthase (LFS), rearranges 1-propenylsulfenic acid into syn-propanethial-S-oxide, a volatile gas that dissolves in the water of your tear film.',
    ],
    chemical: [
      'The irritant activates TRPA1 ion channels on sensory nerve endings in the cornea, signalling “irritation” to the brain and triggering reflex tearing.',
      'Before LFS was identified, the pathway was thought to be spontaneous. Researchers in Japan showed that silencing LFS produced onions that make far less of the tear-inducing compound.',
      'Chilling an onion slows enzyme activity and cutting under running water dissolves the gas before it reaches your eyes – both are rate and solubility effects.',
    ],
    formulas: [
      'R–S(O)–CH=CH–CH₃  --alliinase-->  CH₃CH=CH–SOH (sulfenic acid)',
      'CH₃CH=CH–SOH  --LFS-->  CH₃CH₂CH=S=O  (syn-propanethial-S-oxide)',
      'CH₃CH₂CH=S=O + H₂O (tear film) → irritant sulfur acids',
    ],
    applications: [
      'Tear-reduced onion varieties were developed using knowledge of the LFS enzyme.',
      'TRPA1 research informs pain and itch drug discovery.',
      'Sulfur-compound flavour chemistry is central to food science.',
    ],
    didYouKnow: [
      'A sharp, well-honed knife ruptures fewer cells and releases less irritant.',
      'Garlic, leeks and shallots share the alliinase chemistry but give different sulfur products.',
      'The same family of reactions creates garlic’s allicin.',
    ],
    takeaways: [
      'Cutting mixes enzyme and substrate that are kept apart in intact cells.',
      'LFS builds the volatile lachrymator syn-propanethial-S-oxide.',
      'Cold, running water and sharp knives reduce the effect.',
    ],
    references: [
      'Imai, S. et al. “Plant biochemistry: an onion enzyme that makes the eyes water.” Nature 2002, 419, 685.',
      'Eady, C. C. et al. “Silencing onion lachrymatory factor synthase causes a significant change in the sulfur secondary metabolite profile.” Plant Physiol. 2008, 147, 2096–2106.',
    ],
    related: ['cur_caffeine', 'cur_perfume_free'],
  ),
  CuriousRead(
    id: 'cur_diamond',
    title: 'What makes diamond so hard?',
    tag: 'Materials',
    emoji: '💎',
    heroAsset: 'assets/newsletter/cur_diamond.jpg',
    published: DateTime(2026, 11, 17),
    intro:
        'Diamond and graphite are both pure carbon, yet one scratches every other natural material and the other is soft enough to write with. The difference is purely how the atoms are bonded.',
    science: [
      'Every carbon in diamond is bonded to four neighbours in a rigid, three-dimensional tetrahedral network. There are no weak planes, so to scratch diamond you must break very strong covalent bonds in every direction.',
      'In graphite each carbon bonds to three neighbours in flat sheets, with only weak van der Waals forces between sheets, so layers slide easily.',
    ],
    chemical: [
      'Carbon in diamond is sp³ hybridised with a C–C bond length of about 154 pm and a bond energy of roughly 350 kJ mol⁻¹, repeated through the whole crystal.',
      'Graphite carbons are sp² hybridised with delocalised π electrons – which is why graphite conducts electricity while diamond is an excellent insulator.',
      'Diamond is metastable at room pressure; converting to graphite is thermodynamically allowed but kinetically blocked by a very large activation barrier.',
    ],
    formulas: [
      'Diamond: C(sp³)–C(sp³), tetrahedral 109.5°',
      'Graphite: C(sp²), trigonal planar 120°, layers ≈ 335 pm apart',
      'C(diamond) → C(graphite)   ΔH° ≈ −1.9 kJ mol⁻¹ (kinetically hindered)',
    ],
    applications: [
      'Diamond-tipped cutting and drilling tools in mining and manufacturing.',
      'Synthetic diamond windows and heat spreaders for lasers and electronics.',
      'Nitrogen-vacancy centres in diamond are used in quantum sensing.',
    ],
    didYouKnow: [
      'Lab-grown diamond is chemically the same material as mined diamond.',
      'Diamond is very hard but brittle – it can still cleave along crystal planes.',
      'High-temperature, high-pressure and chemical vapour deposition are the two main synthesis routes.',
    ],
    takeaways: [
      'Same element, different bonding network, completely different properties.',
      'Hardness comes from a continuous covalent sp³ network.',
      'Diamond is metastable, not thermodynamically permanent.',
    ],
    references: [
      'Callister, W. D.; Rethwisch, D. G. Materials Science and Engineering: An Introduction (Wiley).',
      'Clayden, J.; Greeves, N.; Warren, S. Organic Chemistry, 2nd ed. (Oxford University Press) – hybridisation.',
    ],
    related: ['cur_gold_colour', 'cur_ice_floats'],
  ),
  CuriousRead(
    id: 'cur_caffeine',
    title: 'How does caffeine keep you awake?',
    tag: 'Biochemistry',
    emoji: '☕',
    heroAsset: 'assets/newsletter/cur_caffeine.jpg',
    published: DateTime(2026, 11, 10),
    intro:
        'Caffeine does not give you energy; it blocks a tiredness signal. Its molecular shape is similar enough to adenosine to fool the brain’s receptors.',
    science: [
      'While you are awake, neurons burn ATP and adenosine accumulates in the brain. Adenosine binds A₁ and A₂A receptors and slows neural activity, producing sleepiness.',
      'Caffeine (1,3,7-trimethylxanthine) fits the same receptors but does not activate them. It is a competitive antagonist: with the receptors occupied, adenosine’s “slow down” message is not received.',
    ],
    chemical: [
      'Caffeine is a purine alkaloid; its fused imidazole–pyrimidinedione core resembles the adenine part of adenosine, which is the basis of the mimicry.',
      'Blocking A₂A receptors on striatal neurons increases dopamine signalling, contributing to improved alertness and mood.',
      'Caffeine is metabolised mainly in the liver by CYP1A2 through N-demethylation to paraxanthine, theobromine and theophylline – which is why its half-life varies between people.',
    ],
    formulas: [
      'Caffeine: C₈H₁₀N₄O₂  (M = 194.19 g mol⁻¹)',
      'Adenosine + A₂A receptor → ↓ neuronal firing',
      'Caffeine + A₂A receptor → receptor blocked (competitive antagonism)',
    ],
    applications: [
      'Caffeine is used clinically for apnoea of prematurity in newborns.',
      'Xanthine derivatives are templates in respiratory and cardiovascular drug design.',
      'Decaffeination uses supercritical CO₂ extraction – an example of green solvent technology.',
    ],
    didYouKnow: [
      'Caffeine is the most widely consumed psychoactive substance in the world.',
      'Caffeine masks sleep pressure; adenosine keeps building up and can “crash” when caffeine clears.',
      'Theobromine in chocolate is a close structural cousin of caffeine.',
    ],
    takeaways: [
      'Caffeine is a receptor antagonist, not an energy source.',
      'Structural similarity to adenosine explains its action.',
      'Liver enzymes control how long it lasts.',
    ],
    references: [
      'Fredholm, B. B. et al. “Actions of caffeine in the brain with special reference to factors that contribute to its widespread use.” Pharmacol. Rev. 1999, 51, 83–133.',
      'Patrick, G. L. An Introduction to Medicinal Chemistry (Oxford University Press).',
    ],
    smiles: 'CN1C=NC2=C1C(=O)N(C(=O)N2C)C',
    structureCaption: 'Caffeine (1,3,7-trimethylxanthine) — purine core mimics adenosine',
    related: ['cur_onion_tears', 'cur_medicine_discovery', 'cur_sunscreen'],
  ),
  CuriousRead(
    id: 'cur_ice_floats',
    title: 'Why does ice float on water?',
    tag: 'Physical',
    emoji: '🧊',
    heroAsset: 'assets/newsletter/cur_ice_floats.jpg',
    published: DateTime(2026, 11, 3),
    intro:
        'Most solids are denser than their liquids. Ice is a rare exception – and life in lakes and oceans depends on it.',
    science: [
      'In liquid water, hydrogen bonds constantly break and re-form, letting molecules pack fairly closely. When water freezes, each molecule locks into four hydrogen bonds with its neighbours.',
      'That arrangement is an open, hexagonal lattice with empty channels. Ice therefore occupies about 9% more volume than the same mass of liquid, giving a density of ≈ 0.917 g cm⁻³ versus 1.000 g cm⁻³ for water at 4 °C.',
    ],
    chemical: [
      'Each H₂O acts as two hydrogen-bond donors and two acceptors in a nearly tetrahedral geometry (H–O–H ≈ 104.5° in the isolated molecule, ≈ 109.5° in the lattice).',
      'Water’s density maximum at 4 °C results from two competing effects: normal thermal contraction on cooling, and the growth of open, ice-like local structure below 4 °C.',
      'Pauling’s “ice rules” also explain ice’s residual entropy at absolute zero: oxygen positions are ordered, but hydrogen positions are not.',
    ],
    formulas: [
      'H₂O(l) ⇌ H₂O(s)   ΔH_fus = +6.01 kJ mol⁻¹',
      'O–H···O hydrogen bond ≈ 20 kJ mol⁻¹ (×4 per molecule in ice)',
      'ρ(ice, 0 °C) ≈ 0.917 g cm⁻³ ;  ρ(water, 4 °C) = 1.000 g cm⁻³',
    ],
    applications: [
      'Floating ice insulates lakes so aquatic life survives winter.',
      'Frost heave and pipe bursting are engineering consequences of the volume expansion.',
      'Freeze–thaw weathering shapes rocks and soils.',
    ],
    didYouKnow: [
      'Cold, dense 4 °C water sinks, which drives seasonal mixing in lakes.',
      'There are more than a dozen crystalline phases of ice at different pressures.',
      'Water is not the only substance that expands on freezing – silicon and bismuth do too.',
    ],
    takeaways: [
      'Four hydrogen bonds per molecule create an open ice lattice.',
      'Lower density follows from that open structure.',
      'This anomaly protects aquatic ecosystems.',
    ],
    references: [
      'Pauling, L. “The structure and entropy of ice and of other crystals with some randomness of atomic arrangement.” J. Am. Chem. Soc. 1935, 57, 2680–2684.',
      'Atkins, P.; de Paula, J. Physical Chemistry (Oxford University Press) – intermolecular forces.',
    ],
    related: ['cur_diamond', 'cur_fireworks'],
  ),
  CuriousRead(
    id: 'cur_fireworks',
    title: 'The chemistry of fireworks',
    tag: 'Everyday',
    emoji: '🎆',
    heroAsset: 'assets/newsletter/cur_fireworks.jpg',
    published: DateTime(2026, 10, 27),
    intro:
        'A firework shell is a miniature chemical factory: fuel, oxidiser, binder and colour agents packed so they burn in a precise sequence.',
    science: [
      'Black powder (potassium nitrate, charcoal, sulfur) lifts the shell and lights fuses. Inside, “stars” of pressed composition burn to produce colour and sparkle.',
      'Colour comes from light emitted when metal atoms or molecules are thermally excited and then relax. Each species emits characteristic wavelengths.',
    ],
    chemical: [
      'The oxidiser (e.g. KNO₃, KClO₄) supplies oxygen so the fuel burns violently without air. Metals and salts are added only for the colour they emit.',
      'Strontium salts give red (SrCl and SrOH emitters), barium salts green (BaCl), copper salts blue (CuCl emission – the hardest colour because CuCl decomposes at high temperature), sodium gives yellow, and calcium orange.',
      'Chlorine donors help form the emitting monochlorides; too hot a flame destroys them, which is why a good blue is difficult.',
    ],
    formulas: [
      '2 KNO₃ + 3 C + S → K₂S + N₂ + 3 CO₂   (idealised black powder)',
      'Sr²⁺ → SrCl* → SrCl + hν (≈ 640 nm, red)',
      'Ba²⁺ → BaCl* → BaCl + hν (≈ 520 nm, green)',
    ],
    applications: [
      'Flame tests in qualitative analysis use the same emission principle.',
      'Atomic emission spectroscopy quantifies metals in water, soil and food.',
      'Pyrotechnic chemistry informs safer signal flares and airbag gas generators.',
    ],
    didYouKnow: [
      'Perchlorate-free “green” fireworks are being developed to reduce pollution.',
      'The classic star shape comes from how stars are arranged around the central burst charge.',
      'Gunpowder was invented in China, and its use in fireworks predates its military use in Europe.',
    ],
    takeaways: [
      'Fireworks combine fuel, oxidiser and colour emitters.',
      'Colour is atomic/molecular emission, the same principle as a flame test.',
      'Controlling temperature is the key to pure colours.',
    ],
    references: [
      'Russell, M. S. The Chemistry of Fireworks, 2nd ed. (Royal Society of Chemistry, 2009).',
      'Shimizu, T. Fireworks: The Art, Science and Technique (Pyrotechnica Publications).',
    ],
    related: ['cur_glow', 'cur_gold_colour'],
  ),
  CuriousRead(
    id: 'cur_sunscreen',
    title: 'How does sunscreen protect your skin?',
    tag: 'Everyday',
    emoji: '🧴',
    heroAsset: 'assets/newsletter/cur_sunscreen.jpg',
    published: DateTime(2026, 10, 20),
    intro:
        'Sunscreens work by turning harmful ultraviolet radiation into harmless heat, or by scattering and reflecting it away from your skin.',
    science: [
      'UVB (280–315 nm) causes sunburn and direct DNA damage; UVA (315–400 nm) penetrates deeper, ages skin and contributes indirectly to damage via reactive oxygen species.',
      'Organic (“chemical”) filters absorb UV and relax without chemical change. Mineral filters such as zinc oxide and titanium dioxide absorb and scatter UV.',
    ],
    chemical: [
      'Organic filters like avobenzone have conjugated π systems whose HOMO–LUMO gap matches UV photon energies. After absorption, rapid internal conversion releases the energy as heat.',
      'Avobenzone exists mainly as an enol; UV can convert it toward the keto form, which absorbs less. This photo-instability is why formulations add photostabilisers such as octocrylene.',
      'Zinc oxide is a wide-bandgap semiconductor (≈ 3.3 eV, corresponding to ≈ 375 nm), so it absorbs UV and is transparent to visible light when particles are small.',
    ],
    formulas: [
      'E = hc/λ ;  λ = 310 nm → E ≈ 4.0 eV',
      'Filter + hν → Filter* → Filter + heat   (internal conversion)',
      'ZnO band gap ≈ 3.3 eV  ⇒  absorbs λ < ≈ 375 nm',
    ],
    applications: [
      'SPF measures protection mainly against UVB; “broad spectrum” labels indicate UVA protection too.',
      'UV-absorbing additives protect plastics, paints and wood coatings.',
      'The same photophysics underlies organic solar cells and OLED materials.',
    ],
    didYouKnow: [
      'SPF 30 blocks roughly 97% of UVB and SPF 50 roughly 98% – not double.',
      'Regulations differ by country, so approved filters vary worldwide.',
      'Applying too little product gives far lower protection than the SPF on the label.',
    ],
    takeaways: [
      'Conjugated organic filters absorb UV and release heat.',
      'Mineral filters absorb and scatter UV.',
      'Photostability and enough thickness of application both matter.',
    ],
    references: [
      'U.S. Food & Drug Administration. “Sunscreen: How to Help Protect Your Skin from the Sun.” fda.gov consumer information.',
      'Atkins, P.; de Paula, J. Physical Chemistry – molecular spectroscopy and photochemistry.',
    ],
    related: ['cur_glow', 'cur_caffeine'],
  ),
  CuriousRead(
    id: 'cur_glow',
    title: 'What makes some molecules glow?',
    tag: 'Light & Colour',
    emoji: '✨',
    heroAsset: 'assets/newsletter/cur_glow.jpg',
    published: DateTime(2026, 10, 13),
    intro:
        'Fireflies, glow sticks, highlighter pens and jellyfish all emit light, but through different chemistry. Knowing which is which is a classic exam favourite.',
    science: [
      'Fluorescence: a molecule absorbs a photon, jumps to an excited singlet state and emits a longer-wavelength photon within nanoseconds. Highlighter dyes do this.',
      'Phosphorescence: the excited molecule crosses into a triplet state; the emission is spin-forbidden and slow, so glow-in-the-dark materials keep shining for seconds to hours.',
      'Chemiluminescence and bioluminescence: a chemical reaction itself produces an excited product that emits light without needing prior illumination.',
    ],
    chemical: [
      'Glow sticks use an oxalate ester reacting with hydrogen peroxide to form a high-energy 1,2-dioxetanedione intermediate. It transfers energy to a fluorescent dye that emits the visible colour.',
      'Firefly light comes from luciferase oxidising luciferin with ATP and O₂, forming an excited oxyluciferin with high quantum efficiency.',
      'Green fluorescent protein (GFP) holds a chromophore formed from three amino-acid residues. Its discovery and development as a biological marker was recognised by the 2008 Nobel Prize in Chemistry.',
    ],
    formulas: [
      'S₀ + hν → S₁ → S₀ + hν′   (fluorescence, λ′ > λ)',
      'S₁ ⇢ T₁ → S₀ + hν′         (phosphorescence, slow)',
      'Oxalate ester + H₂O₂ → 2 CO₂ + energy → dye* → dye + hν',
    ],
    applications: [
      'GFP tags let biologists watch proteins inside living cells.',
      'Luminol detects trace blood in forensic work through chemiluminescence.',
      'OLED displays rely on efficient phosphorescent and fluorescent emitters.',
    ],
    didYouKnow: [
      'Many cultures’ “cold light” is almost all light and very little heat.',
      'Tonic water glows blue under UV because of quinine.',
      'Roughly three-quarters of deep-sea animals are thought to produce light.',
    ],
    takeaways: [
      'Fluorescence is fast, phosphorescence slow, chemiluminescence needs no incoming light.',
      'Energy-transfer dyes set the colour in glow sticks.',
      'Glowing molecules are now essential research tools.',
    ],
    references: [
      'Shimomura, O. “The discovery of aequorin and green fluorescent protein.” Nobel Lecture, 2008; also J. Microsc. 2005, 217, 3–15.',
      'Valeur, B.; Berberan-Santos, M. Molecular Fluorescence: Principles and Applications (Wiley-VCH).',
    ],
    related: ['cur_fireworks', 'cur_sunscreen', 'cur_oscillating_reactions'],
  ),
  CuriousRead(
    id: 'cur_perfume_free',
    title: 'The chemistry behind perfumes and fragrances',
    tag: 'Everyday',
    emoji: '🌸',
    heroAsset: 'assets/newsletter/cur_perfume_free.jpg',
    published: DateTime(2026, 12, 6),
    intro:
        'A perfume unfolds in waves—bright citrus first, warm florals next, woody amber hours later. That timeline is pure physical and organic chemistry: vapour pressure, molecular weight, and stereochemistry.',
    science: [
      'Perfumers sort aroma molecules into three volatility tiers: top notes (light, small molecules that evaporate in 15–30 minutes), heart notes (medium volatility forming the perfume’s core), and base notes (large, low-volatility molecules that linger for hours).',
      'Your nose detects molecules via G-protein-coupled olfactory receptors. Even mirror-image enantiomers can activate different receptors, giving completely distinct smells.',
    ],
    chemical: [
      'Top notes are commonly monoterpenes (limonene, linalool) or light esters (ethyl acetate, isoamyl acetate). Their weak intermolecular forces produce high vapour pressure.',
      'Heart notes include aromatic aldehydes, rose alcohols (geraniol, citronellol), and lactones. Base notes such as vanillin, coumarin, and macrocyclic musks have higher molar mass and polar groups that anchor the blend to skin.',
      'Fixatives slow the evaporation rate of lighter ingredients via van der Waals interactions and hydrogen bonding—lowering effective vapour pressure (Raoult’s law behaviour in non-ideal blends).',
    ],
    formulas: [
      'Vanillin: C₈H₈O₃  (4-hydroxy-3-methoxybenzaldehyde)',
      '(R)-(−)-Carvone → spearmint   |   (S)-(+)-Carvone → caraway',
      'Clausius–Clapeyron:  ln(P₂/P₁) = −(ΔH_vap/R)(1/T₂ − 1/T₁)',
    ],
    applications: [
      'Fine perfumery, food flavourings, and household scent encapsulation.',
      'Chiral GC–MS separates aroma enantiomers to verify authenticity vs synthetic adulteration.',
      'Green chemistry is replacing rare animal fixatives with biotech-derived ambroxan and biodegradable esters.',
    ],
    didYouKnow: [
      'Isoamyl acetate is the ester behind ripe banana aroma—a classic undergraduate Fischer esterification lab.',
      'Two enantiomers of carvone differ only in 3D handedness yet smell like spearmint vs caraway seeds.',
      'Higher skin warmth raises vapour pressure, changing how quickly top notes lift off.',
    ],
    takeaways: [
      'Volatility (molar mass & IMFs) creates top, heart, and base perfume notes.',
      'Stereochemistry matters—olfactory receptors are chiral proteins.',
      'Esters, terpenes, aldehydes, and musks power modern fragrance design.',
    ],
    references: [
      'Sell, C. S. The Chemistry of Fragrances: From Perfumer to Consumer, 2nd ed. (Royal Society of Chemistry, 2006).',
      'Turin, L. The Secret of Scent (Faber & Faber) – accessible introduction to molecular olfaction.',
    ],
    smiles: 'COc1cc(C=O)ccc1O',
    structureCaption: 'Vanillin — classic aromatic aldehyde base note with H-bonding –OH',
    related: ['cur_onion_tears', 'cur_household_chem'],
  ),
  CuriousRead(
    id: 'cur_medicine_discovery',
    title: 'How do chemists design life-saving medicines?',
    tag: 'Medicinal',
    emoji: '💊',
    heroAsset: 'assets/newsletter/cur_medicine_discovery.jpg',
    published: DateTime(2026, 12, 10),
    intro:
        'Turning a wild idea into an approved pill takes 10–15 years and thousands of synthesised analogues. Behind every tablet lies a precise game of molecular shape, polarity, and metabolic survival.',
    science: [
      'Drug discovery begins by validating a biological target—usually a protein enzyme or receptor implicated in disease. Chemists screen huge libraries for “hit” molecules that bind weakly, then iteratively optimise them into potent, selective “leads”.',
      'A molecule that binds tightly in a petri dish can still fail in humans if it cannot cross gut membranes, gets cleared too fast by liver enzymes, or hits off-target heart channels.',
    ],
    chemical: [
      'Structure–Activity Relationships (SAR) systematically tweak functional groups—swapping H for F to block metabolic oxidation, adding bioisosteres (like tetrazole for –COOH), or rigidifying rings to reduce the entropic penalty of binding.',
      'Lipinski’s Rule of Five guides oral bioavailability: MW ≤ 500, cLogP ≤ 5, H-bond donors ≤ 5, and H-bond acceptors ≤ 10.',
      'Because proteins are chiral, drug enantiomers can differ drastically in efficacy and toxicity—driving asymmetric catalysis and chiral chromatography across the pharmaceutical industry.',
    ],
    formulas: [
      'ΔG_bind = ΔH_bind − TΔS_bind = −RT ln K_d',
      'Aspirin (acetylsalicylic acid): C₉H₈O₄  (covalent COX inhibitor)',
      'Lipinski: MW ≤ 500 · cLogP ≤ 5 · HBD ≤ 5 · HBA ≤ 10',
    ],
    applications: [
      'Targeted kinase inhibitors, antibiotics, antivirals, and monoclonal antibody–drug conjugates (ADCs).',
      'AI structure prediction and docking accelerate early hit discovery and toxicity screening.',
      'Prodrugs (like ester derivatives) mask polar groups temporarily to boost intestinal absorption.',
    ],
    didYouKnow: [
      'Aspirin modifies its COX enzyme target irreversibly by transferring an acetyl group onto a serine –OH.',
      'Adding a single fluorine atom can sometimes extend a drug’s half-life in the body by tenfold.',
      'Most candidate molecules entering clinical trials still fail—often for safety or efficacy rather than synthesis.',
    ],
    takeaways: [
      'Medicinal chemistry balances potency, selectivity, absorption, and metabolism.',
      'SAR and bioisosteres turn weak hits into clinical drugs.',
      'Binding free energy links hydrogen bonds, hydrophobic packing, and entropy.',
    ],
    references: [
      'Patrick, G. L. An Introduction to Medicinal Chemistry, 7th ed. (Oxford University Press, 2023).',
      'Lipinski, C. A. et al. “Experimental and computational approaches to estimate solubility and permeability.” Adv. Drug Deliv. Rev. 1997, 23, 3–25.',
    ],
    smiles: 'CC(=O)Oc1ccccc1C(=O)O',
    structureCaption: 'Aspirin — acetylates Ser530 in COX-1/COX-2 enzymes',
    related: ['cur_caffeine', 'cur_sunscreen'],
  ),
  CuriousRead(
    id: 'cur_household_chem',
    title: 'The hidden chemistry inside everyday household products',
    tag: 'Everyday',
    emoji: '🧼',
    heroAsset: 'assets/newsletter/cur_household_chem.jpg',
    published: DateTime(2026, 12, 13),
    intro:
        'Under the kitchen sink sits a practical chemistry lab: surfactants that dissolve grease in water, weak acids that strip limescale, and oxidisers that must never be mixed.',
    science: [
      'Oil and water repel each other, so plain water rinses right past greasy dishes. Soap molecules bridge both worlds: a long nonpolar hydrocarbon tail buries itself inside grease droplets while a charged polar head faces water.',
      'Above the critical micelle concentration (CMC), soap self-assembles into spherical micelles that trap oil in the core and wash cleanly down the drain.',
    ],
    chemical: [
      'Hard water contains Ca²⁺ and Mg²⁺ ions that precipitate ordinary carboxylate soaps as scum. Modern detergents swap in sulfonate heads and add chelators (citrate or EDTA) to keep calcium soluble.',
      'Baking soda (NaHCO₃) is amphoteric: reacting with vinegar (acetic acid) releases CO₂ bubbles rapidly. In baking, thermal decomposition plus mild acid creates fluffy cake crumb.',
      'Bleach (aqueous NaOCl) MUST NEVER be mixed with ammonia or acidic cleaners: acid releases toxic Cl₂(g), while ammonia forms hazardous chloramines (NH₂Cl / NCl₃).',
    ],
    formulas: [
      'NaHCO₃ + CH₃COOH → CH₃COONa + H₂O + CO₂(g)',
      'OCl⁻ + Cl⁻ + 2 H⁺ → Cl₂(g) + H₂O   (DANGER: never mix bleach + acid)',
      'NH₃ + NaOCl → NH₂Cl + NaOH   (DANGER: toxic chloramines)',
    ],
    applications: [
      'Biodegradable plant-derived surfactants and cold-water laundry enzymes cut energy use.',
      'Weak organic acids (citric, acetic) remove CaCO₃ kettle scale via protonation.',
      'Safety data sheets (SDS) rely on acid–base and redox chemistry to prevent domestic hazards.',
    ],
    didYouKnow: [
      'The term “saponification” comes from the Latin sapo (soap)—base-catalysed hydrolysis of triglycerides.',
      'A tiny drop of dish soap destroys the lipid envelope of many viruses by breaking up their oily membranes.',
      'Sodium bicarbonate works as a mild fridge deodoriser by neutralising volatile acidic odour molecules.',
    ],
    takeaways: [
      'Amphiphilic micelles allow water to carry away nonpolar oils and grease.',
      'Chelators defeat hard-water ions that otherwise precipitate soap.',
      'Redox/acid-base awareness explains why bleach must never mix with ammonia or acids.',
    ],
    references: [
      'Zumdahl, S. S.; DeCoste, D. J. Chemical Principles (Cengage Learning) – intermolecular forces & redox.',
      'CDC / NIOSH “Cleaning Products Safety Fact Sheet” – bleach incompatibility guidance.',
    ],
    related: ['cur_perfume_free', 'cur_ice_floats'],
  ),
  CuriousRead(
    id: 'cur_oscillating_reactions',
    title: 'Strange reactions: chemical clocks that pulse with time',
    tag: 'Physical',
    emoji: '⏳',
    heroAsset: 'assets/newsletter/cur_oscillating_reactions.jpg',
    published: DateTime(2026, 12, 16),
    intro:
        'Most reactions slide smoothly toward a boring equilibrium and stop. Yet a handful of reactions cycle rhythmically between colours like a beating chemical heart—completely obeying the second law of thermodynamics.',
    science: [
      'In the classic Belousov–Zhabotinsky (BZ) reaction, a solution oscillates repeatedly between amber, clear, and electric blue—and even forms concentric rotating spiral waves in a shallow dish.',
      'The secret is autocatalysis paired with delayed negative feedback: one intermediate accelerates its own creation until a second pathway shuts it down and resets the cycle.',
    ],
    chemical: [
      'In the BZ system, bromate (BrO₃⁻) oxidises malonic acid catalysed by a redox pair such as ferroin (Fe²⁺ red / Fe³⁺ blue) or Ce³⁺/Ce⁴⁺. HBrO₂ drives rapid autocatalytic bursts, while bromide ion (Br⁻) acts as an inhibitor switch.',
      'Crucially, total Gibbs free energy (G) still decreases monotonically over time—the oscillations happen ONLY while the system sits far from equilibrium.',
      'When reactants deplete, the clock runs down and rests permanently at thermodynamic equilibrium.',
    ],
    formulas: [
      'Autocatalysis:  A + X → 2 X   (positive feedback surge)',
      'Reset inhibition:  X + Y → P   (shuts surge down, lets cycle repeat)',
      'Second Law:  dG_total/dt < 0   always, even while [X](t) oscillates',
    ],
    applications: [
      'Mathematical reaction–diffusion models (Turing patterns) explain animal stripes, coral ridges, and spiral waves.',
      'Cardiac arrhythmia models adapt excitable-wave mathematics first mapped with BZ dishes.',
      'Analytical chemistry uses iodine-clock kinetics to measure trace catalysts with high sensitivity.',
    ],
    didYouKnow: [
      'Boris Belousov’s 1951 discovery was initially rejected by journals whose reviewers thought oscillations violated thermodynamics.',
      'Ilya Prigogine received the 1977 Nobel Prize in Chemistry partly for explaining far-from-equilibrium dissipative structures.',
      'The Briggs–Rauscher oscillator flips cleanly between clear, amber, and deep starch-iodine dark blue!',
    ],
    takeaways: [
      'Oscillating reactions do not break the second law—they consume free energy continuously.',
      'Autocatalysis + delayed negative feedback creates chemical rhythm.',
      'The same maths bridges chemistry, biology, and pattern formation.',
    ],
    references: [
      'Field, R. J.; Körös, E.; Noyes, R. M. “Oscillations in chemical systems. II. Thorough analysis of temporal oscillation in the bromate–cerium–malonic acid system.” J. Am. Chem. Soc. 1972, 94, 8649–8664.',
      'Epstein, I. R.; Pojman, J. A. An Introduction to Nonlinear Chemical Dynamics (Oxford University Press).',
    ],
    related: ['cur_glow', 'cur_fireworks'],
  ),
  CuriousRead(
    id: 'cur_spicy_chili',
    title: 'Why do chilies feel fiery hot without burning you?',
    tag: 'Biochemistry',
    emoji: '🌶️',
    heroAsset: 'assets/newsletter/cur_spicy_chili.jpg',
    published: DateTime(2026, 12, 17),
    intro:
        'A red chili does not raise your mouth’s temperature by even a tenth of a degree—yet your brain panics as if you sipped boiling tea. That illusion is pure molecular hijacking of an ion channel.',
    science: [
      'Capsaicin, the pungent alkaloid in Capsicum peppers, binds tightly to TRPV1 receptors on sensory nerve endings. Normally, TRPV1 opens only above ~43 °C (or in acidic conditions) to warn you of actual burns.',
      'By locking TRPV1 open at body temperature (37 °C), capsaicin floods the nerve with Ca²⁺ and Na⁺ ions, sending an identical "burning heat" electrical signal straight to the brain.',
    ],
    chemical: [
      'Capsaicin contains a polar vanilloid head (matching the receptor pocket) attached via an amide bond to a long hydrophobic acyl tail. That nonpolar tail makes it virtually insoluble in water!',
      'Drinking plain water merely spreads capsaicin across more receptors. Cold milk works because casein micelle proteins surround and emulsify hydrophobic capsaicin molecules, carrying them cleanly away.',
      'The Scoville scale (SHU) quantifies capsaicinoid concentration—pure capsaicin sits near 16 million SHU, while bell peppers lack the synthesis gene altogether.',
    ],
    formulas: [
      'Capsaicin: C₁₈H₂₇NO₃  (8-methyl-N-vanillyl-6-nonenamide)',
      'TRPV1 (closed, 37 °C) + capsaicin → TRPV1 (open, Ca²⁺/Na⁺ influx → heat signal)',
      'Nonpolar tail + water → insoluble  |  + casein micelles (milk) → emulsified',
    ],
    applications: [
      'Topical capsaicin patches desensitise overactive pain nerves in neuropathy and arthritis.',
      'Birds possess a mutated TRPV1 channel insensitive to capsaicin, letting them disperse chili seeds undamaged.',
      'HPLC assays have replaced human taste panels for accurate Scoville potency testing in food science.',
    ],
    didYouKnow: [
      'The fiery sensation is mostly concentrated in the pale inner placenta ribs—not the seeds themselves.',
      'Wasabi and mustard activate a different channel (TRPA1—the same target hit by raw onions!).',
      'Repeated exposure temporarily depletes substance P neurotransmitter, building chilli tolerance.',
    ],
    takeaways: [
      'Capsaicin mimics physical heat by opening TRPV1 ion channels at 37 °C.',
      'Its greasy hydrophobic tail explains why water fails and milk or oil relieves the burn.',
      'Pain-channel pharmacology bridges food chemistry and analgesic medicine.',
    ],
    references: [
      'Caterina, M. J. et al. “The capsaicin receptor: a heat-activated ion channel in the pain pathway.” Nature 1997, 389, 816–824.',
      'Julius, D. Nobel Lecture in Physiology or Medicine, 2021 (Temperature & Touch Receptors).',
    ],
    smiles: 'COc1cc(CNC(=O)CCCCC=CC(C)C)ccc1O',
    structureCaption: 'Capsaicin — polar vanilloid head + hydrophobic alkenyl tail',
    related: ['cur_onion_tears', 'cur_coffee_maillard', 'cur_medicine_discovery'],
  ),
  CuriousRead(
    id: 'cur_petrichor',
    title: 'Petrichor: why rain on dry soil smells so unforgettable',
    tag: 'Everyday',
    emoji: '🌧️',
    heroAsset: 'assets/newsletter/cur_petrichor.jpg',
    published: DateTime(2026, 12, 18),
    intro:
        'Moments before and after the first monsoon shower strikes sun-baked Indian soil, an unmistakable earthy scent fills the air. Scientists coined its name—"petrichor"—and traced it to trace molecules detected at parts per trillion.',
    science: [
      'During dry spells, soil-dwelling Streptomyces bacteria synthesise geosmin, while plants exude waxy volatile oils that coat dry rocks and clay. When raindrops hit porous soil, they trap tiny air pockets that fizz upward and pop into fine aerosols.',
      'High-speed cameras show those bursting micro-bubbles catapult geosmin and plant oils directly into the breeze at nose level—releasing the scent most strongly during gentle or moderate rain.',
    ],
    chemical: [
      'Geosmin (trans-1,10-dimethyl-trans-9-decalol) is a bicyclic sesquiterpene alcohol whose tertiary –OH and rigid decalin framework fit olfactory receptors with extraordinary affinity: humans smell it down to ~5 parts per trillion!',
      'Before rain arrives, lightning discharges split atmospheric O₂ into atomic oxygen, generating trace ozone (O₃) whose sharp, crisp scent rides downdrafts ahead of the storm.',
      'Geosmin is unstable in strong acid—adding lemon juice or vinegar breaks down its earthy off-flavour in beetroot and freshwater fish via acid-catalysed dehydration!',
    ],
    formulas: [
      'Geosmin: C₁₂H₂₂O  (trans-1,10-dimethyl-trans-9-decalol)',
      'Lightning: O₂ —(discharge)→ 2 O•  ;  O• + O₂ → O₃ (fresh pre-rain ozone)',
      'Human odour threshold for geosmin ≈ 5 ppt (≈ 5 × 10⁻¹² g/L)',
    ],
    applications: [
      'Understanding aerosol fizzing explains how soil microbes and plant spores travel during rainstorms.',
      'Perfumers use trace geosmin and mitti attar (traditional Indian Kannauj baked-earth distillate!) in niche fragrances.',
      'Water-treatment plants monitor geosmin with GC–MS and activated carbon to prevent earthy taste in tap water.',
    ],
    didYouKnow: [
      'The word "petrichor" comes from Greek petra (stone) + ichor (mythical blood of the gods), coined in Nature in 1964.',
      'Traditional mitti attar made in Kannauj, Uttar Pradesh captures the exact monsoon-earth aroma by distilling baked clay into sandalwood oil.',
      'Camels and desert animals may use geosmin sensitivity to locate distant water sources.',
    ],
    takeaways: [
      'Petrichor combines bacterial geosmin, plant oils, and storm-generated ozone.',
      'Bursting raindrop micro-bubbles launch aerosolised molecules directly into air.',
      'Human noses detect geosmin at remarkable parts-per-trillion levels.',
    ],
    references: [
      'Bear, I. J.; Thomas, R. G. “Nature of argillaceous odour.” Nature 1964, 201, 993–995.',
      'Joung, Y. S.; Buie, C. R. “Aerosol generation by raindrop impact on soil.” Nat. Commun. 2015, 6, 6083.',
    ],
    related: ['cur_perfume_free', 'cur_coffee_maillard'],
  ),
  CuriousRead(
    id: 'cur_rust_patina',
    title: 'Why iron crumbles into rust while copper turns emerald green',
    tag: 'Materials',
    emoji: '🛡️',
    heroAsset: 'assets/newsletter/cur_rust_patina.jpg',
    published: DateTime(2026, 12, 18),
    intro:
        'Leave iron outdoors and it eats itself alive into flaky red dust. Leave copper or aluminium outdoors and they develop thin mineral skins that protect the metal underneath for centuries—including the ancient Delhi Iron Pillar.',
    science: [
      'Corrosion is a spontaneous electrochemical cell on a wet metal surface. Iron oxidises at anodic spots (Fe → Fe²⁺ + 2 e⁻) while dissolved O₂ reduces at cathodic spots (O₂ + 2 H₂O + 4 e⁻ → 4 OH⁻).',
      'Rust (hydrated Fe₂O₃·xH₂O) expands hugely compared to metallic iron, cracking and flaking off so fresh metal keeps exposing to air and water until the beam collapses.',
    ],
    chemical: [
      'Copper reacts slowly with O₂, CO₂, moisture, and trace SO₂ to form a tightly bonded, insoluble emerald patina—chiefly basic copper carbonate Cu₂(OH)₂CO₃ (malachite-like) and brochantite.',
      'Aluminium forms a transparent, dense Al₂O₃ layer just a few nanometres thick (passivation), blocking further diffusion of O₂.',
      'India’s famous 1,600-year-old Delhi Iron Pillar resists rust because its high-phosphorus wrought iron forms a protective crystalline hydrogen-phosphate/oxide film (misawite) during dry–wet Delhi seasons!',
    ],
    formulas: [
      'Rusting: 4 Fe + 3 O₂ + 2x H₂O → 2 Fe₂O₃·xH₂O  (porous, flakes off)',
      'Copper patina: 2 Cu + O₂ + CO₂ + H₂O → Cu₂(OH)₂CO₃  (dense shield)',
      'Pilling–Bedworth ratio: V_oxide / V_metal ≈ 1–2 → protective film',
    ],
    applications: [
      'Sacrificial zinc galvanising and magnesium anodes protect ships, bridges, and underground pipelines.',
      'Stainless steel adds >10.5% Cr to create a self-healing invisible Cr₂O₃ passivation layer.',
      'Cultural-heritage conservation balances cleaning vs preserving protective historic bronze patinas.',
    ],
    didYouKnow: [
      'Salt water speeds up rusting dramatically because dissolved Na⁺/Cl⁻ ions boost electrolyte conductivity between micro-anodes and cathodes.',
      'The Statue of Liberty took roughly 20–30 years to transform from shiny copper-brown to its iconic sea-green patina.',
      'The 7.2 m Iron Pillar near Qutub Minar in Delhi has stood over 1,600 years with remarkably minimal corrosion.',
    ],
    takeaways: [
      'Corrosion is an electrochemical redox cell driven by water and oxygen.',
      'Porous rust spalls off continuously; dense patina/oxide layers passivate and shield metal.',
      'Alloying (Cr in steel, P in ancient Delhi iron) and sacrificial anodes halt destructive oxidation.',
    ],
    references: [
      'Balasubramaniam, R. “On the corrosion resistance of the Delhi iron pillar.” Corros. Sci. 2000, 42, 2103–2129.',
      'Atkins, P. et al. Shriver & Atkins’ Inorganic Chemistry (Oxford University Press) – corrosion & passivation.',
    ],
    related: ['cur_diamond', 'cur_gold_colour'],
  ),
  CuriousRead(
    id: 'cur_coffee_maillard',
    title: 'Maillard chemistry: why toast, roasted coffee & biryani smell irresistible',
    tag: 'Everyday',
    emoji: '🍞',
    heroAsset: 'assets/newsletter/cur_coffee_maillard.jpg',
    published: DateTime(2026, 12, 18),
    intro:
        'Boiled bread dough smells pale and bland; bake it above 140 °C and hundreds of roasty, nutty, golden-brown aroma molecules explode to life. That magic kitchen cascade is the Maillard reaction.',
    science: [
      'Named after French chemist Louis-Camille Maillard (1912), the reaction starts when a reducing sugar (like glucose or fructose) condenses with the free amino group (–NH₂) of an amino acid or protein.',
      'Above ~130–160 °C, unstable intermediates rearrange, fragment, and polymerise into both volatile aroma compounds (pyrazines, furans, thiophenes) and brown polymeric pigments called melanoidins.',
    ],
    chemical: [
      'Step 1 forms an imine (Schiff base) that tautomerises via the Amadori rearrangement into a 1-amino-1-deoxy-2-ketose.',
      'Subsequent dehydration, Strecker degradation (amino acid + α-dicarbonyl → Strecker aldehyde + CO₂), and aldol-like condensations build nutty pyrazines, caramel-like furanones, and rich roasted notes.',
      'High pH accelerates the reaction because unprotonated –NH₂ is far more nucleophilic than –NH₃⁺—which is why pretzels are dipped in alkali and chefs add a pinch of baking soda to caramelise onions faster!',
    ],
    formulas: [
      'R–CHO (reducing sugar) + H₂N–R′ → R–CH=N–R′ + H₂O   (Schiff base)',
      'Schiff base → Amadori product → dicarbonyls → pyrazines + melanoidins',
      'Higher pH → more free –NH₂ → faster browning (requires T > ~130 °C)',
    ],
    applications: [
      'Coffee roasting, artisan baking, roasted spices, malting, and savoury Indian tadka/biryani depth.',
      'Food chemists control temperature & moisture to maximise flavour while minimising unwanted acrylamide (from asparagine + sugar above 170 °C).',
      'The exact same glycation chemistry happens slowly at 37 °C in blood—measured clinically as HbA1c!',
    ],
    didYouKnow: [
      'Boiling water stays capped at 100 °C, which is why boiled vegetables never brown—you need dry heat above ~140 °C.',
      'Caramelisation involves sugars ONLY; the Maillard reaction specifically requires both sugars AND amino groups.',
      'Roasting coffee beans generates over 800 distinct volatile aroma molecules!',
    ],
    takeaways: [
      'Maillard browning links reducing sugars and free amino acids into hundreds of flavour molecules.',
      'Mildly alkaline pH and dry heat (>130 °C) accelerate the cascade dramatically.',
      'It bridges kitchen aroma, food safety (acrylamide), and medical HbA1c diagnostics.',
    ],
    references: [
      'Belitz, H.-D.; Grosch, W.; Schieberle, P. Food Chemistry, 4th ed. (Springer) – Maillard reaction.',
      'Mottram, D. S. “The Maillard reaction: source of flavour in thermally processed foods.” Flavours and Fragrances (Springer, 2007).',
    ],
    related: ['cur_caffeine', 'cur_perfume_free', 'cur_spicy_chili'],
  ),
  CuriousRead(
    id: 'cur_superconductors',
    title: 'Superconductors & levitating magnets: zero resistance explained',
    tag: 'Physical',
    emoji: '🧲',
    heroAsset: 'assets/newsletter/cur_superconductors.jpg',
    published: DateTime(2026, 12, 18),
    intro:
        'Cool certain ceramic oxides or metal alloys below a critical temperature T_c and electrical resistance vanishes—not "very tiny", literally ZERO. Even stranger, they shove magnetic fields straight out and float magnets in mid-air.',
    science: [
      'In ordinary metals, electrons scatter off vibrating lattice ions (phonons), wasting energy as heat. Below T_c in conventional superconductors, lattice vibrations gently couple two electrons into a correlated "Cooper pair".',
      'Cooper pairs behave as bosons that condense into a single macroscopic quantum wave moving together seamlessly without scattering. Simultaneously, surface supercurrents completely expel internal magnetic flux—the Meissner effect.',
    ],
    chemical: [
      'Conventional BCS superconductors (Nb₃Sn, NbTi, MgB₂) rely on electron–phonon coupling and need liquid helium (~4 K).',
      'High-T_c cuprates like YBCO (YBa₂Cu₃O₇₋δ, T_c ≈ 93 K) operate above liquid nitrogen’s boiling point (77 K)! Their layered perovskite-like CuO₂ planes control mixed Cu²⁺/Cu³⁺ oxidation states tuned delicately by oxygen vacancies δ.',
      'Solid-state chemists search for new superconducting hydrides, iron pnictides, and kagome lattices using band structure and bond-valence engineering.',
    ],
    formulas: [
      'R = 0  for T < T_c   |   B_inside = 0   (Meissner diamagnetism)',
      'YBCO: YBa₂Cu₃O₇₋δ   (T_c ≈ 93 K > 77 K liquid N₂!)',
      'BCS pairing: e⁻(k↑) + e⁻(−k↓) via phonon exchange → Cooper pair',
    ],
    applications: [
      'Hospital MRI scanners and 400–1200 MHz high-field NMR magnets used by chemists worldwide.',
      'Particle accelerators (CERN LHC) and next-generation maglev high-speed trains.',
      'Superconducting qubits and ultra-low-loss power transmission prototypes.',
    ],
    didYouKnow: [
      'A current launched inside a closed superconducting ring can circulate for years with zero battery!',
      'Every high-field NMR spectrometer in chemistry labs runs superconducting Nb₃Sn/NbTi coils bathed in liquid helium.',
      'Magnetic flux pinning in Type-II superconductors locks a magnet suspended both ABOVE and BELOW a chilled YBCO puck.',
    ],
    takeaways: [
      'Superconductivity merges zero resistance with active magnetic-field expulsion (Meissner effect).',
      'Cooper pairs move as a coherent quantum fluid immune to ordinary scattering.',
      'Solid-state chemistry (YBCO oxygen tuning, NbTi alloys) powers modern MRI and NMR magnets.',
    ],
    references: [
      'Bednorz, J. G.; Müller, K. A. “Possible high T_c superconductivity in the Ba–La–Cu–O system.” Z. Phys. B 1986, 64, 189–193.',
      'West, A. R. Solid State Chemistry and Its Applications, 2nd ed. (Wiley).',
    ],
    related: ['cur_diamond', 'cur_ice_floats', 'cur_gold_colour'],
  ),
  CuriousRead(
    id: 'cur_indigo_colour',
    title: 'From ancient India to blue jeans: the chemistry of indigo dye',
    tag: 'Light & Colour',
    emoji: '👖',
    heroAsset: 'assets/newsletter/cur_indigo_colour.jpg',
    published: DateTime(2026, 12, 18),
    intro:
        'Indigo—literally named "from India" (Greek indikon)—is one of humanity’s oldest organic dyes. Yet blue indigo powder does not even dissolve in water! How do cotton jeans turn permanently blue?',
    science: [
      'Indigo is a vat dye. To dye fabric, dyers chemically reduce insoluble deep-blue indigo into a pale yellow-green, water-soluble form called leuco-indigo ("white indigo") in alkaline solution.',
      'Once cotton yarn soaks up leuco-indigo, workers lift it into open air. Atmospheric O₂ swiftly re-oxidises leuco-indigo back into insoluble deep-blue crystals trapped mechanically inside the cotton fibres!',
    ],
    chemical: [
      'Indigo’s intense absorption (~613 nm orange-red → rich blue reflection) comes from a remarkably short cross-conjugated H-chromophore: two electron-donating –NH– groups paired across a central C=C bond with two electron-withdrawing C=O groups.',
      'Intermolecular N–H···O=C hydrogen bonds lock planar indigo molecules into rigid crystals, making it insoluble in water and highly lightfast.',
      'In 1880 Adolf von Baeyer elucidated indigo’s structure, launching modern synthetic organic dye chemistry—and later winning the 1905 Nobel Prize in Chemistry.',
    ],
    formulas: [
      'Indigo: C₁₆H₁₀N₂O₂   (trans, λ_max ≈ 613 nm, insoluble blue)',
      'Indigo (blue) + 2e⁻ + 2OH⁻ ⇌ Leuco-indigo (pale yellow, water-soluble)',
      'Leuco-indigo + ½O₂ (air) → Indigo(s) trapped inside cellulose fibres',
    ],
    applications: [
      'Global denim production (billions of pairs dyed using continuous redox vat baths).',
      'Modern green chemistry replaces toxic dithionite/aniline steps with electrochemical reduction and engineered enzymatic biosynthesis.',
      'Tyrian purple (6,6′-dibromoindigo) and indigo semiconductors are now studied in biodegradable organic electronics!',
    ],
    didYouKnow: [
      'Indigofera tinctoria cultivated in India supplied the world’s prized "blue gold" for millennia before synthetic routes arrived.',
      'Because indigo only sits on the outer fibre surface, jeans fade organically with washing—unlike reactive dyes.',
      'Simply swapping two H atoms for Br creates ancient royal Tyrian purple (6,6′-dibromoindigo).',
    ],
    takeaways: [
      'Indigo binds cotton via a clever redox vat cycle: reduce (soluble) → soak → air-oxidise (insoluble).',
      'Its compact donor–acceptor H-chromophore delivers vivid blue colour at surprisingly low molecular weight.',
      'Green indigo synthesis brings India’s heritage molecule into sustainable materials science.',
    ],
    references: [
      'Zollinger, H. Color Chemistry: Syntheses, Properties, and Applications of Organic Dyes and Pigments, 3rd ed. (Wiley-VCH).',
      'Christie, R. M. Colour Chemistry, 2nd ed. (Royal Society of Chemistry, 2015).',
    ],
    smiles: 'O=C1Nc2ccccc2C1=C1C(=O)Nc2ccccc21',
    structureCaption: 'trans-Indigo — push–pull H-chromophore stabilised by intramolecular H-bonds',
    related: ['cur_gold_colour', 'cur_glow', 'cur_fireworks'],
  ),
];
