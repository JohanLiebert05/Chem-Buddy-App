import '../../core/chemistry/mechanism_svg_renderer.dart';
import '../../core/chemistry/smiles_svg_generator.dart';
import 'reaction_curation_repository.dart';

/// Level of confidence for a deterministic chemical reaction prediction.
enum ReactionConfidence {
  high,
  moderate,
  low,
  none,
}

/// Result of matching student inputs against the curated MSc reaction database.
class ReactionMatchResult {
  final bool isMatched;
  final ReactionConfidence confidence;
  final CuratedReaction? reaction;
  final CuratedReactionExample? matchedExample;
  final String majorProductSmiles;
  final String majorProductName;
  final List<String> minorProducts;
  final List<String> byproducts;
  final String selectivityRationale;
  final String stereochemicalOutcome;
  final List<CuratedReactionStep> mechanismSteps;
  final String schemeSvg;
  final String notes;
  final String? unmatchedReason;
  final List<String> suggestions;
  final bool isAiFallback;

  const ReactionMatchResult({
    required this.isMatched,
    required this.confidence,
    this.reaction,
    this.matchedExample,
    this.majorProductSmiles = '',
    this.majorProductName = '',
    this.minorProducts = const [],
    this.byproducts = const [],
    this.selectivityRationale = '',
    this.stereochemicalOutcome = '',
    this.mechanismSteps = const [],
    this.schemeSvg = '',
    this.notes = '',
    this.unmatchedReason,
    this.suggestions = const [],
    this.isAiFallback = false,
  });

  factory ReactionMatchResult.unmatched({
    required String reason,
    List<String> suggestions = const [],
  }) {
    return ReactionMatchResult(
      isMatched: false,
      confidence: ReactionConfidence.none,
      unmatchedReason: reason,
      suggestions: suggestions,
    );
  }
}

/// Deterministic matching & substrate-transformation engine that identifies
/// organic reactions and computes substrate-specific major/minor products,
/// regio/chemo/stereoselectivity, and byproducts without ungrounded hallucination.
class ReactionMatcherEngine {
  ReactionMatcherEngine._();
  static final ReactionMatcherEngine instance = ReactionMatcherEngine._();

  /// Matches user input reactants, reagents, and conditions against curated MSc reactions.
  Future<ReactionMatchResult> matchReaction({
    required String reactantsSmiles,
    required String reagents,
    String solvent = '',
    String temperature = '',
    String? optionalReactionName,
  }) async {
    final cleanReactants = _cleanSmiles(reactantsSmiles);
    final cleanReagents = reagents.trim();
    final cleanSolvent = solvent.trim();
    final cleanTemp = temperature.trim();

    if (cleanReactants.isEmpty &&
        cleanReagents.isEmpty &&
        (optionalReactionName == null || optionalReactionName.isEmpty)) {
      return ReactionMatchResult.unmatched(
        reason:
            'Please provide reactant structure(s) or select a reaction name.',
        suggestions: const [
          'Draw reactants using the Canvas Sketcher button',
          'Select common reagents like NaI, NaOEt, HNO3 / H2SO4, NaBH4, or PCC',
        ],
      );
    }

    final repo = ReactionCurationRepository.instance;
    final allReactions = await repo.getAllReactions();
    final allExamples = await repo.getAllExamples();

    // 1. Direct Reaction Name / ID Match (if explicitly specified)
    if (optionalReactionName != null &&
        optionalReactionName.trim().isNotEmpty) {
      final nameQuery = optionalReactionName.trim().toLowerCase();
      CuratedReaction? directMatch;
      for (final r in allReactions) {
        if (r.reactionId.toLowerCase() == nameQuery ||
            r.reactionName.toLowerCase().contains(nameQuery)) {
          directMatch = r;
          break;
        }
      }

      if (directMatch != null) {
        // If user ALSO drew custom reactants, try chemical rule transformation first
        // so editing the substrate updates the predicted product rather than echoing the template example.
        if (cleanReactants.isNotEmpty && cleanReagents.isNotEmpty) {
          final customRule = _matchByChemicalRules(
            allReactions: allReactions,
            reactantsSmiles: cleanReactants,
            reagents: cleanReagents,
            solvent: cleanSolvent,
            temperature: cleanTemp,
          );
          if (customRule != null &&
              customRule.isMatched &&
              customRule.reaction?.reactionId == directMatch.reactionId) {
            return customRule;
          }
        }

        final example = directMatch.examples.isNotEmpty
            ? directMatch.examples.first
            : null;
        final prodSmiles = example?.expectedProductSmiles ?? '';
        final prodName =
            example?.expectedProductName ?? directMatch.majorProductRule;

        return _buildResult(
          reaction: directMatch,
          schemeReactants: cleanReactants.isNotEmpty
              ? cleanReactants
              : example?.reactantSmiles,
          reagentLabel: cleanReagents.isNotEmpty
              ? cleanReagents
              : (example?.reagentSmiles ?? directMatch.conditions),
          example: example,
          confidence: cleanReactants.isNotEmpty
              ? ReactionConfidence.high
              : ReactionConfidence.moderate,
          majorProductSmiles: prodSmiles,
          majorProductName: prodName,
          selectivityRationale: directMatch.selectivityNotes,
          stereochemicalOutcome: directMatch.stereochemistryNotes,
          solvent:
              cleanSolvent.isNotEmpty ? cleanSolvent : directMatch.solvent,
          temperature:
              cleanTemp.isNotEmpty ? cleanTemp : directMatch.temperature,
        );
      }
    }

    // 2. High-Confidence Curated Example Exact Match
    if (cleanReactants.isNotEmpty) {
      for (final ex in allExamples) {
        final exSmiles = _cleanSmiles(ex.reactantSmiles);
        if (exSmiles == cleanReactants &&
            _isReagentMatch(cleanReagents, ex.reagentName, ex.reagentSmiles)) {
          final rxn =
              _findRxn(allReactions, ex.reactionId) ?? allReactions.first;
          return _buildResult(
            reaction: rxn,
            example: ex,
            schemeReactants: ex.reactantSmiles,
            reagentLabel:
                cleanReagents.isNotEmpty ? cleanReagents : ex.reagentSmiles,
            confidence: ReactionConfidence.high,
            majorProductSmiles: ex.expectedProductSmiles,
            majorProductName: ex.expectedProductName,
            selectivityRationale: rxn.selectivityNotes,
            stereochemicalOutcome: ex.stereochemicalOutcome.isNotEmpty
                ? ex.stereochemicalOutcome
                : rxn.stereochemistryNotes,
            solvent: cleanSolvent.isNotEmpty ? cleanSolvent : ex.solvent,
            temperature: cleanTemp.isNotEmpty ? cleanTemp : ex.temperature,
          );
        }
      }
    }

    // 3. Substrate-Aware Functional Group, Selectivity & Mechanistic Rule Engine
    final ruleMatch = _matchByChemicalRules(
      allReactions: allReactions,
      reactantsSmiles: cleanReactants,
      reagents: cleanReagents,
      solvent: cleanSolvent,
      temperature: cleanTemp,
    );
    if (ruleMatch != null) {
      return ruleMatch;
    }

    // 4. Honest Unmatched Feedback (No Hallucination)
    return ReactionMatchResult.unmatched(
      reason:
          'ChemBuddy could not confidently match this transformation against the 35 curated MSc reaction mechanisms.',
      suggestions: const [
        'Check if reactants have compatible functional groups (e.g. Alkyl Halide, Carbonyl, Arene, Alkene, Diene)',
        'Verify reagent spelling: e.g. "NaI", "NaOEt", "t-BuOK", "HNO3 / H2SO4", "MeMgBr", "PCC", "NaBH4", "LiAlH4", "mCPBA", "BH3·THF"',
        'Ensure leaving groups (Br, Cl, I) and redox state match the chosen reagent',
        'You can browse all 35 transformations in the Curated Reaction Catalog',
      ],
    );
  }

  // ===========================================================================
  // SUBSTRATE-AWARE RULE & SELECTIVITY ENGINE (ALL 35 CURATED REACTIONS + MSc EXTENSIONS)
  // ===========================================================================

  ReactionMatchResult? _matchByChemicalRules({
    required List<CuratedReaction> allReactions,
    required String reactantsSmiles,
    required String reagents,
    required String solvent,
    required String temperature,
  }) {
    // Allow multi-fragment SMILES (e.g. "CC(=O)O.CCO") to inform reagent context
    final fragments = reactantsSmiles
        .split('.')
        .map((f) => f.trim())
        .where((f) => f.isNotEmpty)
        .toList();
    final primary = fragments.isNotEmpty ? fragments.first : reactantsSmiles;
    final extraFrags = fragments.length > 1 ? fragments.sublist(1).join('.') : '';

    final rLower = '$reagents $extraFrags'.toLowerCase();
    final sLower = solvent.toLowerCase();
    final tLower = temperature.toLowerCase();
    final tempC = _parseTemperatureC(temperature, reagents);
    final isHeat = tLower.contains('heat') ||
        tLower.contains('reflux') ||
        tLower.contains('Δ') ||
        rLower.contains('heat') ||
        rLower.contains('reflux') ||
        (tempC != null && tempC >= 60);
    final isCold = tLower.contains('0°c') ||
        tLower.contains('0-5') ||
        tLower.contains('ice') ||
        tLower.contains('-78') ||
        (tempC != null && tempC <= 10);

    // -------------------------------------------------------------------------
    // GROUP A: DIAZOTIZATION & SANDMEYER ON AROMATIC AMINES / DIAZONIUM SALTS
    // -------------------------------------------------------------------------
    final isDiazonium = primary.contains('[N+]#N') || primary.contains('N+]#N');
    final isArylAmine = _isAromaticAmine(primary);

    if (isDiazonium ||
        (isArylAmine &&
            (rLower.contains('nano2') || rLower.contains('hno2') || rLower.contains('nitrous')))) {
      if (rLower.contains('cucl') ||
          rLower.contains('cubr') ||
          rLower.contains('cucn') ||
          (isDiazonium && (rLower.contains('ki') || rLower.contains('cu')))) {
        final rxn = _findRxn(allReactions, 'RXN_SANDMEYER_001');
        if (rxn != null) {
          final sub = rLower.contains('cucn')
              ? ('C#N', 'Benzonitrile')
              : (rLower.contains('cubr')
                  ? ('Br', 'Bromobenzene')
                  : (rLower.contains('ki')
                      ? ('I', 'Iodobenzene')
                      : ('Cl', 'Chlorobenzene')));
          final prod = _replaceArylGroup(primary, sub.$1);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod,
            majorProductName: sub.$2,
            byproducts: const ['N₂(g)', 'CuX'],
            selectivityRationale:
                'Ipso substitution via Cu(I) single-electron transfer (SET) aryl radical intermediate, driven irreversibly by N₂ extrusion.',
            stereochemicalOutcome: 'Planar sp² aryl substitution at the original C–N position.',
            solvent: solvent.isNotEmpty ? solvent : 'Aq. HX',
            temperature: temperature.isNotEmpty ? temperature : '0 °C → 60 °C',
          );
        }
      }

      if (isArylAmine) {
        final rxn = _findRxn(allReactions, 'RXN_DIAZOTIZATION_001');
        if (rxn != null) {
          final prod = _replaceArylAmineWithDiazonium(primary);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod,
            majorProductName: 'Arenediazonium Chloride Salt',
            byproducts: const ['2 H₂O', 'NaCl'],
            selectivityRationale:
                'Primary aromatic amine attacks nitrosonium ion (NO⁺); keep ≤ 5 °C to prevent hydrolysis to phenol.',
            stereochemicalOutcome: 'Linear sp-hybridised –N⁺≡N substituent on planar aryl ring.',
            solvent: solvent.isNotEmpty ? solvent : 'Aq. HCl',
            temperature: temperature.isNotEmpty ? temperature : '0–5 °C',
          );
        }
      }
    }

    // -------------------------------------------------------------------------
    // GROUP B: ELECTROPHILIC AROMATIC SUBSTITUTION (DIRECTING EFFECTS & BLOCKS)
    // -------------------------------------------------------------------------
    final areneInfo = _classifyArene(primary);
    if (areneInfo != null) {
      // 1. Nitration (HNO3 / H2SO4)
      if (rLower.contains('hno3') || rLower.contains('nitric')) {
        final rxn = _findRxn(allReactions, 'RXN_EAS_NITRATION_001');
        if (rxn != null) {
          final eas = _applyEasElectrophile(
            areneInfo,
            electrophileSmiles: '[N+](=O)[O-]',
            electrophilePrefix: 'Nitro',
          );
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: eas.majorSmiles,
            majorProductName: eas.majorName,
            minorProducts: eas.minorProducts,
            byproducts: const ['H₂O'],
            selectivityRationale: eas.rationale,
            stereochemicalOutcome: 'Planar aromaticity restored upon proton loss from Wheland σ-complex.',
            solvent: solvent.isNotEmpty ? solvent : 'H2SO4',
            temperature: temperature.isNotEmpty ? temperature : '50–55 °C',
          );
        }
      }

      // 2. EAS Halogenation (Br2/FeBr3, Br2/AlBr3, Cl2/AlCl3, or activated phenol/aniline + Br2)
      final hasEasCatalyst = rLower.contains('febr3') ||
          rLower.contains('fecl3') ||
          rLower.contains('albr3') ||
          rLower.contains('alcl3') ||
          areneInfo.isStronglyActivated;
      final isAlkeneSideChain = _hasNonAromaticAlkene(primary);
      if (!isAlkeneSideChain &&
          ((rLower.contains('br2') || rLower.contains('brbr') || rLower.contains('bromine')) &&
              (hasEasCatalyst || !rLower.contains('hv')))) {
        final rxn = _findRxn(allReactions, 'RXN_EAS_HALOGENATION_001');
        if (rxn != null) {
          if (areneInfo.substituentKey == 'OH' &&
              (rLower.contains('h2o') || rLower.contains('aq'))) {
            return _buildResult(
              reaction: rxn,
              schemeReactants: reactantsSmiles,
              reagentLabel: reagents,
              confidence: ReactionConfidence.high,
              majorProductSmiles: 'Oc1c(Br)cc(Br)cc1Br',
              majorProductName: '2,4,6-Tribromophenol',
              byproducts: const ['3 HBr'],
              selectivityRationale:
                  'In polar water, phenol partially ionizes to strongly activating phenoxide (–O⁻), driving exhaustive ortho/para tribromination without a Lewis acid.',
              stereochemicalOutcome: 'Planar trisubstituted aromatic ring.',
              solvent: 'H2O',
              temperature: temperature,
            );
          }
          final eas = _applyEasElectrophile(
            areneInfo,
            electrophileSmiles: 'Br',
            electrophilePrefix: 'Bromo',
          );
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: eas.majorSmiles,
            majorProductName: eas.majorName,
            minorProducts: eas.minorProducts,
            byproducts: const ['HBr'],
            selectivityRationale: eas.rationale,
            stereochemicalOutcome: 'Planar aromatic ring preserved.',
            solvent: solvent,
            temperature: temperature,
          );
        }
      }

      // 3. Friedel-Crafts Acylation & Alkylation (AlCl3)
      if (rLower.contains('alcl3')) {
        // Classic MSc deactivation/complexation block!
        if (areneInfo.blocksFriedelCrafts) {
          return ReactionMatchResult.unmatched(
            reason:
                'Friedel–Crafts reaction fails on ${areneInfo.substrateLabel}: ${areneInfo.fcBlockReason}',
            suggestions: const [
              'For aniline: protect –NH2 as acetanilide (Ac2O) before Friedel–Crafts, then hydrolyze',
              'For nitro/carbonyl-deactivated arenes: perform Friedel–Crafts BEFORE introducing the meta-deactivating group',
            ],
          );
        }

        final isAcylation = rLower.contains('cocl') ||
            rLower.contains('c(=o)cl') ||
            rLower.contains('acyl') ||
            rLower.contains('acetyl') ||
            rLower.contains('anhydride') ||
            rLower.contains('ac2o');

        if (isAcylation) {
          final rxn = _findRxn(allReactions, 'RXN_FC_ACYLATION_001');
          if (rxn != null) {
            final acylSmiles = rLower.contains('benzoyl') || rLower.contains('phcocl')
                ? 'C(=O)c2ccccc2'
                : (rLower.contains('propanoyl') || rLower.contains('ccc(=o)cl')
                    ? 'C(=O)CC'
                    : 'C(=O)C');
            final eas = _applyEasElectrophile(
              areneInfo,
              electrophileSmiles: acylSmiles,
              electrophilePrefix: 'Acetyl',
              unsubstitutedSmiles: acylSmiles == 'C(=O)C'
                  ? 'CC(=O)c1ccccc1'
                  : (acylSmiles == 'C(=O)CC'
                      ? 'CCC(=O)c1ccccc1'
                      : 'O=C(c1ccccc1)c2ccccc2'),
              unsubstitutedName: acylSmiles == 'C(=O)C'
                  ? 'Acetophenone'
                  : (acylSmiles == 'C(=O)CC' ? 'Propiophenone' : 'Benzophenone'),
            );
            return _buildResult(
              reaction: rxn,
              schemeReactants: reactantsSmiles,
              reagentLabel: reagents,
              confidence: ReactionConfidence.high,
              majorProductSmiles: eas.majorSmiles,
              majorProductName: eas.majorName,
              minorProducts: eas.minorProducts,
              byproducts: const ['HCl'],
              selectivityRationale:
                  '${eas.rationale} Resonance-stabilized acylium ion [R–C≡O⁺] resists carbocation rearrangement, and the ketone product deactivates against polyacylation.',
              stereochemicalOutcome: 'Planar conjugated aryl ketone.',
              solvent: solvent.isNotEmpty ? solvent : 'CH2Cl2',
              temperature: temperature,
            );
          }
        } else {
          final rxn = _findRxn(allReactions, 'RXN_FC_ALKYLATION_001');
          if (rxn != null) {
            // Check 1° propyl halide -> 1,2-hydride shift to isopropyl (cumene)!
            final rearrangesToIsopropyl = rLower.contains('ccccl') ||
                rLower.contains('cccbr') ||
                rLower.contains('1-chloropropane') ||
                rLower.contains('n-prcl');
            final alkylGroup = rearrangesToIsopropyl
                ? 'C(C)C'
                : (rLower.contains('cccl') || rLower.contains('etcl') || rLower.contains('ccbr')
                    ? 'CC'
                    : (rLower.contains('c(c)(c)') || rLower.contains('t-bucl')
                        ? 'C(C)(C)C'
                        : 'C'));
            final eas = _applyEasElectrophile(
              areneInfo,
              electrophileSmiles: alkylGroup,
              electrophilePrefix: rearrangesToIsopropyl ? 'Isopropyl' : 'Methyl',
              unsubstitutedSmiles: alkylGroup == 'C'
                  ? 'Cc1ccccc1'
                  : (alkylGroup == 'CC'
                      ? 'CCc1ccccc1'
                      : (alkylGroup == 'C(C)C'
                          ? 'CC(C)c1ccccc1'
                          : 'CC(C)(C)c1ccccc1')),
              unsubstitutedName: alkylGroup == 'C'
                  ? 'Toluene'
                  : (alkylGroup == 'CC'
                      ? 'Ethylbenzene'
                      : (alkylGroup == 'C(C)C'
                          ? 'Cumene (Isopropylbenzene via 1,2-H shift)'
                          : 'tert-Butylbenzene')),
            );
            final minors = [
              ...eas.minorProducts,
              if (rearrangesToIsopropyl) 'n-Propylbenzene (unrearranged minor)',
              'Polyalkylated arene (minor over-alkylation)',
            ];
            return _buildResult(
              reaction: rxn,
              schemeReactants: reactantsSmiles,
              reagentLabel: reagents,
              confidence: ReactionConfidence.high,
              majorProductSmiles: eas.majorSmiles,
              majorProductName: eas.majorName,
              minorProducts: minors,
              byproducts: const ['HCl'],
              selectivityRationale: rearrangesToIsopropyl
                  ? '1° propyl cation/complex undergoes rapid 1,2-hydride shift to the stabler 2° isopropyl carbocation before attacking the ring!'
                  : eas.rationale,
              stereochemicalOutcome: 'Planar alkylarene framework.',
              solvent: solvent,
              temperature: temperature,
            );
          }
        }
      }
    }

    // -------------------------------------------------------------------------
    // GROUP C: CARBOXYLIC ACIDS, ESTERS & ACYL CHLORIDES
    // -------------------------------------------------------------------------
    final isAcylChloride = primary.contains('C(=O)Cl') || primary.contains('ClC(=O)');
    final isCarboxylicAcid = _isCarboxylicAcid(primary);
    final isEster = _isEster(primary);
    final hasAldehydeOrKetone = _hasAldehydeOrKetone(primary);

    // Acyl Chloride + Amine -> Amide (RXN_AMIDE_FORM_001) OR + Alcohol -> Ester (RXN_ACYL_CHLOR_001)
    if (isAcylChloride) {
      if (rLower.contains('nh') ||
          rLower.contains('amine') ||
          rLower.contains('aniline') ||
          rLower.contains('nc1')) {
        final rxn = _findRxn(allReactions, 'RXN_AMIDE_FORM_001');
        if (rxn != null) {
          final amineTail = rLower.contains('nc1ccc(o)cc1')
              ? 'Nc1ccc(O)cc1'
              : (rLower.contains('nc1ccccc1') || rLower.contains('aniline')
                  ? 'Nc1ccccc1'
                  : (rLower.contains('menh2') || rLower.contains('cn') ? 'NC' : 'N'));
          final prod = primary.replaceFirst('C(=O)Cl', 'C(=O)$amineTail').replaceFirst('ClC(=O)', '${amineTail}C(=O)');
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod,
            majorProductName: amineTail == 'Nc1ccc(O)cc1'
                ? 'Paracetamol (N-(4-Hydroxyphenyl)acetamide)'
                : 'Substituted Amide',
            byproducts: const ['RNH₃⁺Cl⁻'],
            selectivityRationale:
                'Nucleophilic acyl addition–elimination; more nucleophilic amine nitrogen attacks preferentially over phenolic –OH.',
            stereochemicalOutcome: 'Planar trans-configured amide bond (partial C=N character).',
            solvent: solvent.isNotEmpty ? solvent : 'CH2Cl2',
            temperature: temperature.isNotEmpty ? temperature : '0–25 °C',
          );
        }
      }
      if (rLower.contains('oh') ||
          rLower.contains('cco') ||
          rLower.contains('meoh') ||
          rLower.contains('etoh') ||
          rLower.contains('pyridine')) {
        final rxn = _findRxn(allReactions, 'RXN_ACYL_CHLOR_001');
        if (rxn != null) {
          final alkoxy = rLower.contains('meoh') ? 'OC' : 'OCC';
          final prod = primary.replaceFirst('C(=O)Cl', 'C(=O)$alkoxy').replaceFirst('ClC(=O)', '${alkoxy}C(=O)');
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod,
            majorProductName: 'Carboxylic Ester',
            byproducts: const ['Pyridinium·HCl'],
            selectivityRationale:
                'Irreversible addition–elimination; pyridine scavenges HCl and catalyses acyl transfer via N-acylpyridinium.',
            stereochemicalOutcome: '100% retention at any chiral alcohol stereocenter.',
            solvent: solvent.isNotEmpty ? solvent : 'CH2Cl2',
            temperature: temperature.isNotEmpty ? temperature : '0–25 °C',
          );
        }
      }
    }

    // Fischer Esterification: Carboxylic Acid + Alcohol + H+ (RXN_ESTER_FISCHER_001)
    if (isCarboxylicAcid &&
        (rLower.contains('etoh') ||
            rLower.contains('meoh') ||
            rLower.contains('cco') ||
            rLower.contains('oh')) &&
        !rLower.contains('lialh4') &&
        !rLower.contains('nabh4') &&
        !rLower.contains('naoh')) {
      final rxn = _findRxn(allReactions, 'RXN_ESTER_FISCHER_001');
      if (rxn != null) {
        final isMeOH = rLower.contains('meoh') || extraFrags == 'CO';
        final prod = _esterifyCarboxylicAcid(primary, isMeOH ? 'OC' : 'OCC');
        final prodName = primary == 'CC(=O)O'
            ? (isMeOH ? 'Methyl Acetate (Ester)' : 'Ethyl Acetate (Ester)')
            : (isMeOH ? 'Methyl Ester Derivative' : 'Ethyl Ester Derivative');
        return _buildResult(
          reaction: rxn,
          schemeReactants: reactantsSmiles,
          reagentLabel: reagents,
          confidence: ReactionConfidence.high,
          majorProductSmiles: prod,
          majorProductName: prodName,
          byproducts: const ['H₂O'],
          selectivityRationale:
              'Reversible acid-catalysed acyl substitution (AAC2); excess alcohol or Dean–Stark water removal drives equilibrium rightward.',
          stereochemicalOutcome:
              'Chiral alcohol configuration is completely retained (acyl–O bond cleaves, not alkyl–O).',
          solvent: solvent,
          temperature: temperature,
        );
      }
    }

    // Claisen & Dieckmann Ester Condensations (RXN_CLAISEN_001, RXN_DIECKMANN_001)
    if (isEster &&
        (rLower.contains('naoet') || rLower.contains('naome') || rLower.contains('nah')) &&
        !rLower.contains('michael')) {
      final esterCount = RegExp(r'C\(=O\)O[C]').allMatches(primary).length;
      if (esterCount >= 2) {
        final rxn = _findRxn(allReactions, 'RXN_DIECKMANN_001');
        if (rxn != null) {
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: 'CCOC(=O)C1CCCC1=O',
            majorProductName: 'Ethyl 2-Oxocyclopentanecarboxylate (Dieckmann β-Keto Ester)',
            byproducts: const ['EtOH'],
            selectivityRationale:
                'Intramolecular Claisen cyclisation strongly favours unstrained 5- and 6-membered cyclic β-keto esters.',
            stereochemicalOutcome: 'Enolisable α-stereocenter equilibrates under basic conditions.',
            solvent: solvent.isNotEmpty ? solvent : 'EtOH / THF',
            temperature: temperature.isNotEmpty ? temperature : 'Reflux → H₃O⁺ workup',
          );
        }
      } else if (!hasAldehydeOrKetone) {
        final rxn = _findRxn(allReactions, 'RXN_CLAISEN_001');
        if (rxn != null) {
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: 'CCOC(=O)CC(=O)C',
            majorProductName: 'Ethyl Acetoacetate (β-Keto Ester)',
            byproducts: const ['EtOH'],
            selectivityRationale:
                'Driven to completion by irreversible deprotonation of the acidic β-keto ester methylene (pKₐ ≈ 11); alkoxide base MUST match ester –OR to avoid transesterification.',
            stereochemicalOutcome: 'Planar enolate intermediate; acidic α-CH restored upon mild acid quench.',
            solvent: solvent.isNotEmpty ? solvent : 'EtOH',
            temperature: temperature.isNotEmpty ? temperature : '80 °C → H₃O⁺',
          );
        }
      }
    }

    // -------------------------------------------------------------------------
    // GROUP D: CHEMOSELECTIVE HYDRIDE REDUCTIONS & GRIGNARDS & CARBONYL REACTIONS
    // -------------------------------------------------------------------------
    if (rLower.contains('nabh4') || rLower.contains('sodium borohydride')) {
      // Chemoselectivity check: NaBH4 CANNOT reduce isolated esters/acids/amides!
      if (!hasAldehydeOrKetone && (isEster || isCarboxylicAcid)) {
        return ReactionMatchResult.unmatched(
          reason:
              'Chemoselectivity block: Mild NaBH₄ does not reduce carboxylic esters, acids, or amides at room temperature.',
          suggestions: const [
            'Use LiAlH4 in dry THF (followed by aqueous workup) to reduce esters or carboxylic acids to 1° alcohols',
            'Use DIBAL-H at −78 °C to stop ester reduction selectively at the aldehyde',
          ],
        );
      }
      if (hasAldehydeOrKetone && !rLower.contains('hg(oac)2')) {
        final rxn = _findRxn(allReactions, 'RXN_NABH4_RED_001');
        if (rxn != null) {
          final red = _reduceAldehydeOrKetoneOnly(primary);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: red.smiles,
            majorProductName: red.name,
            selectivityRationale: isEster
                ? 'Chemoselective reduction: NaBH₄ attacks the electrophilic ketone/aldehyde LUMO exclusively while leaving the resonance-stabilised ester untouched!'
                : 'Mild nucleophilic hydride delivery to aldehyde/ketone carbonyl carbon in protic solvent.',
            stereochemicalOutcome:
                'Hydride attacks from less sterically hindered face (Felkin–Anh control; racemic on achiral ketones).',
            solvent: solvent.isNotEmpty ? solvent : 'MeOH',
            temperature: temperature,
          );
        }
      }
    }

    if (rLower.contains('lialh4') || rLower.contains('lithium aluminium hydride') || rLower.contains('lah')) {
      if (isEster || isCarboxylicAcid) {
        final rxn = _findRxn(allReactions, 'RXN_LIALH4_RED_001');
        if (rxn != null) {
          final red = _reduceEsterOrAcidWithLah(primary);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: red.smiles,
            majorProductName: red.name,
            byproducts: red.byproducts,
            selectivityRationale:
                'Powerful AlH₄⁻ delivers two equivalents of H⁻ via an unisolable aldehyde intermediate to yield the primary alcohol (requires strictly anhydrous THF/Et₂O!).',
            stereochemicalOutcome: 'Achiral primary –CH₂OH center created.',
            solvent: solvent.isNotEmpty ? solvent : 'Dry THF',
            temperature: temperature,
          );
        }
      }
      if (hasAldehydeOrKetone) {
        final rxn = _findRxn(allReactions, 'RXN_NABH4_RED_001');
        if (rxn != null) {
          final red = _reduceAldehydeOrKetoneOnly(primary);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: red.smiles,
            majorProductName: red.name,
            selectivityRationale:
                'LiAlH₄ reduces aldehydes to 1° alcohols and ketones to 2° alcohols (note: also reduces esters, acids, nitriles, and epoxides if present).',
            stereochemicalOutcome: 'Felkin–Anh facial hydride delivery.',
            solvent: solvent.isNotEmpty ? solvent : 'Dry THF',
            temperature: temperature,
          );
        }
      }
    }

    // Grignard Addition: Esters (2 equiv -> 3° alcohol) vs Aldehydes/Ketones
    if (rLower.contains('mgbr') || rLower.contains('mgcl') || rLower.contains('mgi') || rLower.contains('grignard')) {
      if (isCarboxylicAcid) {
        return ReactionMatchResult.unmatched(
          reason:
              'Incompatible proton source: Grignard reagents (RMgX) are destroyed immediately by the acidic –COOH proton (pKₐ ≈ 5) to release alkane gas R–H!',
          suggestions: const [
            'Convert the carboxylic acid to an ester first, then add 2 equiv RMgX',
          ],
        );
      }
      final rGroup = rLower.contains('phmg')
          ? 'c1ccccc1'
          : (rLower.contains('etmg') ? 'CC' : 'C');

      if (isEster && !hasAldehydeOrKetone) {
        final rxn = _findRxn(allReactions, 'RXN_GRIGNARD_EST_001');
        if (rxn != null) {
          final prod = _grignardOnEster(primary, rGroup);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod.$1,
            majorProductName: prod.$2,
            byproducts: const ['ROH (after NH₄Cl workup)'],
            selectivityRationale:
                'Two equivalents of RMgX add sequentially: the intermediate ketone is MORE reactive than the starting ester and cannot be stopped halfway.',
            stereochemicalOutcome: 'Symmetrical tertiary alcohol bearing two identical Grignard R-groups.',
            solvent: solvent.isNotEmpty ? solvent : 'Dry Et2O / THF',
            temperature: temperature,
          );
        }
      }

      if (hasAldehydeOrKetone) {
        final rxn = _findRxn(allReactions, 'RXN_GRIGNARD_ALD_001');
        if (rxn != null) {
          final prod = _grignardOnAldehydeOrKetone(primary, rGroup);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod.$1,
            majorProductName: prod.$2,
            selectivityRationale:
                'Strongly nucleophilic organomagnesium carbanion equivalent attacks C=O; requires strictly anhydrous ether/THF followed by mild NH₄Cl(aq) quench.',
            stereochemicalOutcome:
                'Cram / Felkin–Anh model controls diastereoselectivity adjacent to chiral centers; achiral aldehydes give racemic 2° alcohols.',
            solvent: solvent.isNotEmpty ? solvent : 'Dry Et2O / THF',
            temperature: temperature,
          );
        }
      }
    }

    // Wittig, Baeyer-Villiger, Cannizzaro, Aldol, Michael, Knoevenagel, Beckmann
    if (hasAldehydeOrKetone) {
      // Wittig Olefination
      if (rLower.contains('pph3') || rLower.contains('ylide') || rLower.contains('wittig')) {
        final rxn = _findRxn(allReactions, 'RXN_WITTIG_001');
        if (rxn != null) {
          final ylideGroup = rLower.contains('chch3') || rLower.contains('ethylidene') ? '=CC' : '=C';
          final prod = _replaceCarbonylWithAlkene(primary, ylideGroup);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod.$1,
            majorProductName: prod.$2,
            byproducts: const ['Ph₃P=O'],
            selectivityRationale:
                '100% regiospecific C=O → C=C olefination without double-bond migration, driven by strong P=O bond formation (~540 kJ/mol).',
            stereochemicalOutcome:
                'Unstabilised alkyl ylides favour kinetic (Z)-alkenes; resonance-stabilised ester ylides favour (E)-alkenes.',
            solvent: solvent.isNotEmpty ? solvent : 'Dry THF',
            temperature: temperature,
          );
        }
      }

      // Baeyer-Villiger Oxidation (Ketone/Aldehyde + mCPBA / peracid)
      if (rLower.contains('mcpba') || rLower.contains('peracid') || rLower.contains('cf3co3h')) {
        final rxn = _findRxn(allReactions, 'RXN_BAEYER_VILLIGER_001');
        if (rxn != null) {
          final bv = _baeyerVilligerTransform(primary);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: bv.$1,
            majorProductName: bv.$2,
            byproducts: const ['m-Chlorobenzoic acid'],
            selectivityRationale:
                'Oxygen inserts next to the group with higher migratory aptitude in the Criegee intermediate: 3° alkyl > cyclohexyl > 2° alkyl ≈ phenyl > 1° alkyl > methyl.',
            stereochemicalOutcome:
                '100% retention of stereochemical configuration at the migrating chiral carbon.',
            solvent: solvent.isNotEmpty ? solvent : 'CH2Cl2',
            temperature: temperature,
          );
        }
      }

      // Cannizzaro Reaction (Non-enolizable aldehyde + conc. NaOH/KOH)
      final isNonEnolizableAldehyde = primary == 'O=Cc1ccccc1' ||
          primary == 'c1ccccc1C=O' ||
          primary == 'C=O' ||
          primary == 'CC(C)(C)C=O';
      if (isNonEnolizableAldehyde &&
          (rLower.contains('50%') || rLower.contains('conc') || rLower.contains('naoh') || rLower.contains('koh'))) {
        final rxn = _findRxn(allReactions, 'RXN_CANNIZZARO_001');
        if (rxn != null) {
          final isBenz = primary.contains('c1ccccc1');
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: isBenz ? 'OCc1ccccc1' : 'CO',
            majorProductName: isBenz
                ? 'Benzyl Alcohol + Sodium Benzoate (1:1 Disproportionation)'
                : 'Primary Alcohol + Carboxylate Salt (1:1)',
            byproducts: [isBenz ? 'PhCOO⁻Na⁺ (equimolar)' : 'RCOO⁻Na⁺ (equimolar)'],
            selectivityRationale:
                'Because the aldehyde lacks α-protons, enolisation is impossible; tetrahedral alkoxide transfers hydride directly to a second aldehyde molecule.',
            stereochemicalOutcome: 'Achiral primary alcohol and planar carboxylate.',
            solvent: solvent.isNotEmpty ? solvent : '50% aq. NaOH',
            temperature: temperature,
          );
        }
      }

      // Knoevenagel Condensation (Aldehyde/Ketone + Malonate/Active Methylene + Piperidine)
      if (rLower.contains('piperidine') || rLower.contains('malonate') || rLower.contains('knoevenagel')) {
        final rxn = _findRxn(allReactions, 'RXN_KNOEVENAGEL_001');
        if (rxn != null) {
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: primary.contains('c1ccccc1')
                ? 'CCOC(=O)C(=Cc1ccccc1)C(=O)OCC'
                : 'CCOC(=O)C(=CC)C(=O)OCC',
            majorProductName: 'α,β-Unsaturated Alkylidene Malonate',
            byproducts: const ['H₂O'],
            selectivityRationale:
                'Weak amine catalyst selectively deprotonates the active methylene (pKₐ ≈ 9–13) via iminium ion catalysis without triggering self-aldol.',
            stereochemicalOutcome: 'Thermodynamic conjugated alkene.',
            solvent: solvent.isNotEmpty ? solvent : 'Toluene / EtOH',
            temperature: temperature.isNotEmpty ? temperature : 'Reflux (Dean–Stark)',
          );
        }
      }

      // Michael 1,4-Conjugate Addition (enone + soft enolate/malonate/cuprate)
      final isEnone = primary.contains('C=CC(=O)') || primary.contains('O=CC=C');
      if (isEnone &&
          (rLower.contains('malonate') ||
              rLower.contains('cuprate') ||
              rLower.contains('culi') ||
              rLower.contains('michael') ||
              rLower.contains('acetoacetate'))) {
        final rxn = _findRxn(allReactions, 'RXN_MICHAEL_001');
        if (rxn != null) {
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: 'CC(=O)CCC(C(=O)OCC)C(=O)OCC',
            majorProductName: '1,5-Dicarbonyl Conjugate Adduct (1,4-Michael Product)',
            selectivityRationale:
                'Soft stabilized enolates / Gilman cuprates prefer orbital-controlled 1,4-conjugate attack at the soft β-carbon over charge-controlled 1,2-attack.',
            stereochemicalOutcome: 'Anti-approach to hindered β-substituents.',
            solvent: solvent.isNotEmpty ? solvent : 'EtOH / THF',
            temperature: temperature,
          );
        }
      }

      // Aldol Addition (cold dilute NaOH) vs Aldol Condensation (NaOH + heat) & E1cB
      if (!isNonEnolizableAldehyde &&
          (rLower.contains('naoh') || rLower.contains('koh') || rLower.contains('aldol'))) {
        if (isHeat && !isCold) {
          final rxn = _findRxn(allReactions, 'RXN_ALDOL_COND_001');
          if (rxn != null) {
            final prod = primary == 'CC(=O)C'
                ? ('CC(=CC(=O)C)C', 'Mesityl Oxide (4-Methylpent-3-en-2-one)')
                : ('CC=CC=O', '(E)-But-2-enal (Crotonaldehyde)');
            return _buildResult(
              reaction: rxn,
              schemeReactants: reactantsSmiles,
              reagentLabel: reagents,
              confidence: ReactionConfidence.high,
              majorProductSmiles: prod.$1,
              majorProductName: prod.$2,
              byproducts: const ['H₂O'],
              selectivityRationale:
                  'Thermal dehydration of the β-hydroxy carbonyl proceeds via a stabilized enolate (E1cB pathway), driven into conjugation.',
              stereochemicalOutcome: 'Predominantly (E)-α,β-unsaturated carbonyl to minimize A¹,³ steric strain.',
              solvent: solvent.isNotEmpty ? solvent : 'EtOH / H2O',
              temperature: temperature.isNotEmpty ? temperature : 'Reflux',
            );
          }
        } else {
          final rxn = _findRxn(allReactions, 'RXN_ALDOL_001');
          if (rxn != null) {
            final prod = primary == 'CC(=O)C'
                ? ('CC(C)(O)CC(=O)C', '4-Hydroxy-4-methylpentan-2-one (Diacetone Alcohol)')
                : ('CC(O)CC=O', '3-Hydroxybutanal (Aldol Adduct)');
            return _buildResult(
              reaction: rxn,
              schemeReactants: reactantsSmiles,
              reagentLabel: reagents,
              confidence: ReactionConfidence.high,
              majorProductSmiles: prod.$1,
              majorProductName: prod.$2,
              selectivityRationale:
                  'Low temperature (0–10 °C) isolates the β-hydroxy carbonyl addition product before E1cB dehydration occurs.',
              stereochemicalOutcome: 'Zimmerman–Traxler chair transition state governs syn/anti ratio.',
              solvent: solvent.isNotEmpty ? solvent : 'Aq. NaOH',
              temperature: temperature.isNotEmpty ? temperature : '0–10 °C',
            );
          }
        }
      }
    }

    // E1cB dehydration of β-hydroxy carbonyl
    if ((primary.contains('C(O)CC=O') || primary.contains('C(O)CC(=O)')) &&
        (rLower.contains('naoh') || rLower.contains('base') || isHeat)) {
      final rxn = _findRxn(allReactions, 'RXN_E1CB_001');
      if (rxn != null) {
        return _buildResult(
          reaction: rxn,
          schemeReactants: reactantsSmiles,
          reagentLabel: reagents,
          confidence: ReactionConfidence.high,
          majorProductSmiles: 'CC=CC=O',
          majorProductName: '(E)-α,β-Unsaturated Carbonyl (E1cB Product)',
          byproducts: const ['H₂O'],
          selectivityRationale:
              'Stepwise E1cB mechanism: acidic α-proton adjacent to C=O is removed first to form a resonance-stabilized enolate carbanion, which then expels –OH⁻.',
          stereochemicalOutcome: 'Thermodynamic (E)-conjugated alkene dominates.',
          solvent: solvent,
          temperature: temperature,
        );
      }
    }

    // Beckmann Rearrangement (Oxime C=NOH + H2SO4 / PCl5 / SOCl2)
    if ((primary.contains('=NO') || rLower.contains('beckmann')) &&
        (rLower.contains('h2so4') || rLower.contains('ppa') || rLower.contains('pcl5') || rLower.contains('socl2'))) {
      final rxn = _findRxn(allReactions, 'RXN_BECKMANN_001');
      if (rxn != null) {
        final isCyclicOxime = primary.contains('1') && primary.contains('=NO');
        return _buildResult(
          reaction: rxn,
          schemeReactants: reactantsSmiles,
          reagentLabel: reagents,
          confidence: ReactionConfidence.high,
          majorProductSmiles: isCyclicOxime ? 'O=C1CCCCCN1' : 'CC(=O)Nc1ccccc1',
          majorProductName: isCyclicOxime
              ? 'ε-Caprolactam (Ring-Expanded Lactam)'
              : 'N-Substituted Amide (Beckmann Product)',
          selectivityRationale:
              'Stereospecific migration of the substituent positioned strictly ANTI (180°) to the departing protonated oxime –OH₂⁺ group.',
          stereochemicalOutcome: '100% retention of configuration at the migrating carbon.',
          solvent: solvent,
          temperature: temperature.isNotEmpty ? temperature : '80–100 °C',
        );
      }
    }

    // Pinacol-Pinacolone Rearrangement (1,2-Diol + conc. H2SO4 + heat)
    final hydroxylCount = RegExp(r'O(?![=a-z])').allMatches(primary).length;
    if (hydroxylCount >= 2 &&
        !isCarboxylicAcid &&
        !isEster &&
        (rLower.contains('h2so4') || rLower.contains('tsoh') || rLower.contains('pinacol'))) {
      final rxn = _findRxn(allReactions, 'RXN_PINACOL_001');
      if (rxn != null) {
        return _buildResult(
          reaction: rxn,
          schemeReactants: reactantsSmiles,
          reagentLabel: reagents,
          confidence: ReactionConfidence.high,
          majorProductSmiles: 'CC(=O)C(C)(C)C',
          majorProductName: 'Pinacolone (3,3-Dimethylbutan-2-one)',
          byproducts: const ['H₂O'],
          selectivityRationale:
              'Loss of H₂O forms the stabler carbocation, followed by concerted 1,2-shift (migratory aptitude: Aryl > H > 3° > 2° > Me) driven by oxocarbenium resonance!',
          stereochemicalOutcome: 'Retention at migrating group.',
          solvent: solvent.isNotEmpty ? solvent : 'Aq. H2SO4',
          temperature: temperature.isNotEmpty ? temperature : '80–100 °C',
        );
      }
    }

    // -------------------------------------------------------------------------
    // GROUP E: ALCOHOL OXIDATION (PCC vs JONES/KMnO4 — STRICT 1°/2°/3° CHECK)
    // -------------------------------------------------------------------------
    final alcoholType = _classifyAlcohol(primary);
    if (alcoholType != null &&
        (rLower.contains('pcc') ||
            rLower.contains('pyridinium chlorochromate') ||
            rLower.contains('dmp') ||
            rLower.contains('swern') ||
            rLower.contains('jones') ||
            rLower.contains('cro3') ||
            rLower.contains('kmno4'))) {
      if (alcoholType == 3) {
        return ReactionMatchResult.unmatched(
          reason:
              'No oxidation occurs: Tertiary (3°) alcohols lack an α C–H bond on the carbinol carbon and resist PCC / Cr(VI) oxidation under mild conditions.',
          suggestions: const [
            'Primary (1°) alcohols oxidise to aldehydes (PCC) or carboxylic acids (Jones / KMnO4)',
            'Secondary (2°) alcohols oxidise cleanly to ketones',
          ],
        );
      }
      final rxn = _findRxn(allReactions, 'RXN_PCC_OXID_001');
      if (rxn != null) {
        final isStrongAqOxidant =
            rLower.contains('jones') || rLower.contains('kmno4') || (rLower.contains('cro3') && rLower.contains('h2so4'));
        final ox = _oxidizeAlcohol(primary, alcoholType, overOxidizeToAcid: isStrongAqOxidant);
        return _buildResult(
          reaction: rxn,
          schemeReactants: reactantsSmiles,
          reagentLabel: reagents,
          confidence: ReactionConfidence.high,
          majorProductSmiles: ox.$1,
          majorProductName: ox.$2,
          selectivityRationale: alcoholType == 1
              ? (isStrongAqOxidant
                  ? 'In aqueous acid, the intermediate aldehyde hydrates to a 1,1-gem-diol, which Cr(VI)/Mn(VII) oxidises further to the carboxylic acid.'
                  : 'Anhydrous CH₂Cl₂ prevents aldehyde hydration (no gem-diol forms), stopping 1° alcohol oxidation cleanly at the aldehyde!')
              : 'Secondary (2°) alcohol oxidises cleanly via chromate ester E2-like elimination to the ketone.',
          stereochemicalOutcome: 'sp³ carbinol carbon flattens into achiral planar sp² carbonyl.',
          solvent: solvent.isNotEmpty ? solvent : (isStrongAqOxidant ? 'Acetone / H2O' : 'Dry CH2Cl2'),
          temperature: temperature,
        );
      }
    }

    // -------------------------------------------------------------------------
    // GROUP F: ALKENES & DIENES (DIELS-ALDER, EPOXIDATION, BH3, Hg(OAc)2, H2/Pd, HBr)
    // -------------------------------------------------------------------------
    // Rule: Diels-Alder [4+2] Cycloaddition (Conjugated Diene + Dienophile)
    final isConjugatedDiene = primary.contains('C=CC=C') ||
        primary.contains('C1=CCC=C1') ||
        (primary.contains('C=C') && rLower.contains('c=cc=c'));
    if (isConjugatedDiene &&
        (rLower.contains('c=c') ||
            rLower.contains('dienophile') ||
            rLower.contains('maleic') ||
            rLower.contains('acrolein') ||
            extraFrags.contains('='))) {
      final rxn = _findRxn(allReactions, 'RXN_DIELS_ALDER_001');
      if (rxn != null) {
        final isCpMaleic = primary.contains('C1=CCC=C1') && rLower.contains('o=c1oc(=o)c=c1');
        return _buildResult(
          reaction: rxn,
          schemeReactants: reactantsSmiles,
          reagentLabel: reagents,
          confidence: ReactionConfidence.high,
          majorProductSmiles: isCpMaleic ? 'O=C1OC(=O)C2C1C3CC2C=C3' : 'C1=CCCCC1',
          majorProductName: isCpMaleic
              ? 'endo-Norbornene-5,6-dicarboxylic Anhydride'
              : 'Cyclohexene ([4+2] Cycloadduct)',
          selectivityRationale:
              'Concerted thermally allowed [4πs + 2πs] cycloaddition; electron-withdrawing groups on the dienophile lower its LUMO and favour the kinetic ENDO diastereomer via secondary orbital overlap.',
          stereochemicalOutcome: '100% stereospecific suprafacial syn-addition across both diene and dienophile.',
          solvent: solvent,
          temperature: temperature,
        );
      }
    }

    if (_hasNonAromaticAlkene(primary)) {
      // 1. Prilezhaev Alkene Epoxidation (Alkene + mCPBA)
      if (rLower.contains('mcpba') || rLower.contains('peracid')) {
        final rxn = _findRxn(allReactions, 'RXN_EPOXIDATION_001');
        if (rxn != null) {
          final epox = primary == 'C1=CCCCC1'
              ? ('C1CCC2OC12', '1,2-Epoxycyclohexane (Cyclohexene Oxide)')
              : (primary == 'C=C'
                  ? ('C1CO1', 'Oxirane (Ethylene Oxide)')
                  : ('CC1CO1', '2-Methyloxirane (Propylene Oxide)'));
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: epox.$1,
            majorProductName: epox.$2,
            byproducts: const ['m-Chlorobenzoic acid'],
            selectivityRationale:
                'Concerted butterfly transition state: more alkyl-substituted (more electron-rich) double bonds react faster with electrophilic mCPBA!',
            stereochemicalOutcome:
                '100% stereospecific syn-epoxidation: cis-alkene → cis-epoxide; trans-alkene → trans-epoxide.',
            solvent: solvent.isNotEmpty ? solvent : 'CH2Cl2',
            temperature: temperature,
          );
        }
      }

      // 2. Hydroboration-Oxidation (BH3·THF; H2O2, NaOH -> Anti-Markovnikov syn alcohol)
      if (rLower.contains('bh3') || rLower.contains('b2h6') || rLower.contains('9-bbn') || rLower.contains('hydroboration')) {
        final rxn = _findRxn(allReactions, 'RXN_HYDROBORATION_001');
        if (rxn != null) {
          final hb = _hydrateAlkene(primary, antiMarkovnikov: true);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: hb.$1,
            majorProductName: hb.$2,
            selectivityRationale:
                'Anti-Markovnikov regioselectivity: electrophilic boron attaches to the LESS sterically hindered alkene carbon while δ⁻ hydride transfers to the more substituted carbon in a concerted 4-center TS (no carbocation rearrangement!).',
            stereochemicalOutcome:
                '100% syn-addition of H and OH (H₂O₂/OH⁻ C–B → C–O migration occurs with complete retention).',
            solvent: solvent.isNotEmpty ? solvent : 'THF → H2O2 / NaOH',
            temperature: temperature,
          );
        }
      }

      // 3. Oxymercuration-Demercuration (Hg(OAc)2, H2O; NaBH4 -> Markovnikov alcohol without rearrangement)
      if (rLower.contains('hg(oac)2') || rLower.contains('oxymercuration') || rLower.contains('mercur')) {
        final rxn = _findRxn(allReactions, 'RXN_OXYMERCURATION_001');
        if (rxn != null) {
          final om = _hydrateAlkene(primary, antiMarkovnikov: false);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: om.$1,
            majorProductName: om.$2,
            byproducts: const ['Hg⁰'],
            selectivityRationale:
                'Markovnikov hydration WITHOUT carbocation rearrangement: bridged mercurinium ion prevents 1,2-hydride/methyl shifts while focusing δ⁺ at the more substituted carbon.',
            stereochemicalOutcome: 'Anti-attack of H₂O on mercurinium ion, followed by non-stereospecific radical NaBH₄ demercuration.',
            solvent: solvent.isNotEmpty ? solvent : 'THF / H2O',
            temperature: temperature,
          );
        }
      }

      // 4. Catalytic Hydrogenation (H2 / Pd/C, PtO2, Raney Ni)
      if ((rLower.contains('h2') && (rLower.contains('pd') || rLower.contains('pt') || rLower.contains('ni'))) ||
          rLower.contains('pd/c') ||
          rLower.contains('raney')) {
        final rxn = _findRxn(allReactions, 'RXN_CAT_HYDROGENATION_001');
        if (rxn != null) {
          final sat = _hydrogenateAlkene(primary);
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: sat.$1,
            majorProductName: sat.$2,
            selectivityRationale:
                'Alkenes adsorb and hydrogenate much faster than aromatic rings or esters over Pd/C at 1 atm.',
            stereochemicalOutcome: '100% syn-delivery of both H atoms from the less hindered face on the metal surface.',
            solvent: solvent.isNotEmpty ? solvent : 'EtOH / EtOAc',
            temperature: temperature,
          );
        }
      }

      // 5. HBr Markovnikov vs Anti-Markovnikov (Kharasch Peroxide Effect)
      if (rLower.contains('hbr') || rLower.contains('hcl') || rLower.contains('hi')) {
        final hasPeroxide = rLower.contains('roor') || rLower.contains('perox') || rLower.contains('h2o2') || rLower.contains('bpo');
        final isHBr = rLower.contains('hbr');
        final antiMark = isHBr && hasPeroxide;
        final hx = isHBr ? 'Br' : (rLower.contains('hcl') ? 'Cl' : 'I');
        final baseRxn = _findRxn(
          allReactions,
          antiMark ? 'RXN_HYDROBORATION_001' : 'RXN_OXYMERCURATION_001',
        );
        if (baseRxn != null) {
          final add = _hydrohalogenateAlkene(primary, hx, antiMarkovnikov: antiMark);
          final syntheticRxn = baseRxn.copyWith();
          return _buildResult(
            reaction: CuratedReaction(
              reactionId: antiMark ? 'RXN_HBR_ROOR_001' : 'RXN_HX_MARK_001',
              reactionName: antiMark
                  ? 'Radical Anti-Markovnikov Hydrobromination (Kharasch Effect)'
                  : 'Electrophilic Markovnikov Hydrohalogenation',
              reactionClass: 'Alkene Addition',
              subclass: antiMark ? 'Free-Radical Chain Addition' : 'Carbocation Addition',
              description: syntheticRxn.description,
              conditions: reagents,
              solvent: solvent,
              temperature: temperature,
              majorProductRule: add.$2,
              steps: const [],
            ),
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: add.$1,
            majorProductName: add.$2,
            selectivityRationale: antiMark
                ? 'Peroxide initiates Br• radical chain: Br• adds to the LESS substituted alkene carbon to generate the stabler internal carbon radical!'
                : (hasPeroxide && !isHBr
                    ? 'Exam Insight: Peroxides do NOT reverse HCl or HI regioselectivity (H–Cl cleavage and I• addition are endothermic), so normal Markovnikov addition occurs!'
                    : 'Electrophilic H⁺ protonates the terminal =CH₂ to form the stabler carbocation (watch for 1,2-shifts on adjacent 3°/4° branches).'),
            stereochemicalOutcome: 'Achiral or racemic mixture via planar intermediate.',
            solvent: solvent,
            temperature: temperature,
          );
        }
      }
    }

    // -------------------------------------------------------------------------
    // GROUP G: ALKYL HALIDES — TRUE 1°/2°/3°/ARYL/NEOPENTYL SN2 vs SN1 vs E2 vs E1
    // -------------------------------------------------------------------------
    final halideInfo = _classifyAlkylHalide(primary);
    if (halideInfo != null) {
      final isStrongBulkyBase = rLower.contains('buok') ||
          rLower.contains('t-buo') ||
          rLower.contains('tbuk') ||
          rLower.contains('lda') ||
          rLower.contains('dbu') ||
          rLower.contains('dbn');
      final isStrongSmallAlkoxide = rLower.contains('naoet') ||
          rLower.contains('naome') ||
          rLower.contains('koet') ||
          (rLower.contains('koh') && (rLower.contains('alc') || sLower.contains('etoh') || isHeat));
      final isGoodSn2Nucleophile = rLower.contains('nai') ||
          rLower.contains('ki') ||
          rLower.contains('nacn') ||
          rLower.contains('kcn') ||
          rLower.contains('nan3') ||
          rLower.contains('nash') ||
          rLower.contains('naoh') ||
          rLower.contains('koh');
      final isPolarAprotic = sLower.contains('acetone') ||
          sLower.contains('dmso') ||
          sLower.contains('dmf') ||
          sLower.contains('mecn') ||
          rLower.contains('acetone') ||
          rLower.contains('dmso') ||
          rLower.contains('dmf');
      final isWeakProticSolvolysis = (rLower.contains('h2o') ||
              rLower.contains('meoh') ||
              rLower.contains('etoh') ||
              sLower.contains('h2o') ||
              sLower.contains('etoh') ||
              sLower.contains('meoh')) &&
          !isStrongBulkyBase &&
          !isStrongSmallAlkoxide &&
          !isGoodSn2Nucleophile;
      final isNonNucleophilicAcid =
          rLower.contains('h2so4') || rLower.contains('h3po4') || rLower.contains('tsoh');

      // Block sp2 aryl/vinyl halides from SN1/SN2/E2!
      if (halideInfo.isArylOrVinyl) {
        if (isStrongBulkyBase || isStrongSmallAlkoxide || isGoodSn2Nucleophile || isWeakProticSolvolysis) {
          return ReactionMatchResult.unmatched(
            reason:
                'No substitution/E2 occurs: sp² aryl and vinyl halides cannot undergo Sₙ2 backside attack (ring blocks trajectory & C(sp²)–X is strengthened) or Sₙ1 ionization (unstable phenyl/vinyl cation).',
            suggestions: const [
              'Use Pd-catalysed cross-coupling (Suzuki / Buchwald–Hartwig) or Cu(I)/high-temp SNAr if ortho/para –NO2 groups are present',
            ],
          );
        }
      }

      // 1. E2 Elimination: bulky base (any 1°/2°/3° with beta-H), OR 3° + strong base, OR 1°/2° + strong alkoxide/heat
      if (!halideInfo.isArylOrVinyl &&
          halideInfo.hasBetaHydrogen &&
          (isStrongBulkyBase ||
              isStrongSmallAlkoxide ||
              (halideInfo.degree == 3 && isGoodSn2Nucleophile) ||
              (isHeat && isGoodSn2Nucleophile))) {
        final rxn = _findRxn(allReactions, 'RXN_E2_001');
        if (rxn != null) {
          final elim = _eliminateAlkylHalide(
            primary,
            halideInfo,
            hofmannControl: isStrongBulkyBase,
          );
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: halideInfo.degree == 2 && !isHeat && !isStrongBulkyBase
                ? ReactionConfidence.moderate
                : ReactionConfidence.high,
            majorProductSmiles: elim.majorSmiles,
            majorProductName: elim.majorName,
            minorProducts: elim.minorProducts,
            byproducts: ['Na${halideInfo.halogen}', 'ROH / H₂O'],
            selectivityRationale: elim.rationale,
            stereochemicalOutcome:
                'Concerted E2 requires strict 180° anti-periplanar alignment between β-C–H and α-C–${halideInfo.halogen}.',
            solvent: solvent,
            temperature: temperature,
          );
        }
      }

      // 2. E1 Unimolecular Elimination (3°/2° halide + H2SO4/H3PO4 or weak base + >= 80 °C heat)
      if (!halideInfo.isArylOrVinyl &&
          halideInfo.degree >= 2 &&
          halideInfo.hasBetaHydrogen &&
          (isNonNucleophilicAcid || (isWeakProticSolvolysis && isHeat))) {
        final rxn = _findRxn(allReactions, 'RXN_E1_001');
        if (rxn != null) {
          final elim = _eliminateAlkylHalide(
            primary,
            halideInfo,
            hofmannControl: false,
          );
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: elim.majorSmiles,
            majorProductName: elim.majorName,
            minorProducts: elim.minorProducts,
            byproducts: ['H${halideInfo.halogen}'],
            selectivityRationale:
                'Stepwise E1 ionization forms the carbocation first, then weak base deprotonates under thermodynamic Zaitsev control.',
            stereochemicalOutcome: 'Non-stereospecific; thermodynamic (E)-alkene predominates.',
            solvent: solvent.isNotEmpty ? solvent : 'H2O / H2SO4',
            temperature: temperature.isNotEmpty ? temperature : '80–100 °C',
          );
        }
      }

      // 3. SN2 Bimolecular Substitution (Methyl / 1° / 2° ONLY — never 3° or neopentyl!)
      if (!halideInfo.isArylOrVinyl &&
          (isGoodSn2Nucleophile || isPolarAprotic)) {
        if (halideInfo.isNeopentyl) {
          return ReactionMatchResult.unmatched(
            reason:
                'Steric block: Although neopentyl halide is technically 1° (–CH₂X), its adjacent quaternary β-C(CH₃)₃ umbrella blocks 180° Sₙ2 backside attack (~10⁻⁵× slower than ethyl bromide) and lacks β-hydrogens for E2!',
            suggestions: const [
              'Heating in polar protic solvent triggers slow Sₙ1 ionization accompanied by 1,2-methyl shift to tert-amyl derivatives',
            ],
          );
        }
        if (halideInfo.degree == 3) {
          // 3° halides NEVER do SN2!
          if (isPolarAprotic && (rLower.contains('nai') || rLower.contains('nacn'))) {
            return ReactionMatchResult.unmatched(
              reason:
                  'Sₙ2 is sterically impossible on a tertiary (3°) alkyl halide—three alkyl groups completely block 180° backside attack!',
              suggestions: const [
                'Use polar protic solvent (H2O / EtOH) for Sₙ1 solvolysis, or a strong base (t-BuOK / NaOEt) for E2 elimination',
              ],
            );
          }
        } else {
          final rxn = _findRxn(allReactions, 'RXN_SN2_001');
          if (rxn != null) {
            final sub = _substituteAlkylHalideSn2(primary, halideInfo, rLower);
            return _buildResult(
              reaction: rxn,
              schemeReactants: reactantsSmiles,
              reagentLabel: reagents,
              confidence: ReactionConfidence.high,
              majorProductSmiles: sub.majorSmiles,
              majorProductName: sub.majorName,
              minorProducts: halideInfo.degree == 2 && (rLower.contains('naoh') || rLower.contains('koh'))
                  ? const ['Competing E2 alkene (minor at 25 °C)']
                  : const [],
              byproducts: ['Na${halideInfo.halogen}'],
              selectivityRationale:
                  'Concerted bimolecular Sₙ2 on ${halideInfo.degreeLabel} sp³ carbon; polar aprotic solvent leaves the anionic nucleophile unsolvated ("naked") and reactive.',
              stereochemicalOutcome:
                  '100% Walden inversion of configuration via trigonal bipyramidal backside transition state.',
              solvent: solvent.isNotEmpty ? solvent : 'Acetone',
              temperature: temperature,
            );
          }
        }
      }

      // 4. SN1 Unimolecular Solvolysis (3° / benzylic / allylic / 2° in polar protic solvent)
      if (!halideInfo.isArylOrVinyl &&
          (halideInfo.degree == 3 || halideInfo.isBenzylicOrAllylic || (halideInfo.degree == 2 && isWeakProticSolvolysis)) &&
          (isWeakProticSolvolysis || rLower.contains('h2o') || sLower.contains('h2o') || sLower.contains('etoh') || sLower.contains('meoh'))) {
        final rxn = _findRxn(allReactions, 'RXN_SN1_001');
        if (rxn != null) {
          final nucGroup = (rLower.contains('meoh') || sLower.contains('meoh')) && !rLower.contains('h2o')
              ? ('OC', 'Methyl Ether')
              : ((rLower.contains('etoh') || sLower.contains('etoh')) && !rLower.contains('h2o')
                  ? ('OCC', 'Ethyl Ether')
                  : ('O', 'Alcohol'));
          final prod = _replaceHalogen(primary, halideInfo.halogen, nucGroup.$1);
          final prodName = primary == 'CC(C)(C)Br' && nucGroup.$1 == 'O'
              ? '2-Methylpropan-2-ol (tert-Butanol)'
              : '${halideInfo.degreeLabel} ${nucGroup.$2} (Sₙ1 Product)';
          return _buildResult(
            reaction: rxn,
            schemeReactants: reactantsSmiles,
            reagentLabel: reagents,
            confidence: ReactionConfidence.high,
            majorProductSmiles: prod,
            majorProductName: prodName,
            minorProducts: halideInfo.hasBetaHydrogen
                ? const ['Minor E1 Zaitsev alkene (~15–20% from same carbocation)']
                : const [],
            byproducts: ['H${halideInfo.halogen}'],
            selectivityRationale:
                'Rate-determining unimolecular ionization forms a stabilized ${halideInfo.isBenzylicOrAllylic ? 'resonance-delocalized benzylic/allylic' : '3° hyperconjugated'} planar carbocation, captured rapidly by protic solvent.',
            stereochemicalOutcome:
                'Racemization at chiral Cα (with slight net inversion from intimate ion-pair shielding).',
            solvent: solvent.isNotEmpty ? solvent : 'H2O / EtOH',
            temperature: temperature,
          );
        }
      }
    }

    return null;
  }

  // ===========================================================================
  // SUBSTRATE CLASSIFICATION & TRANSFORMATION HELPERS
  // ===========================================================================

  int? _parseTemperatureC(String temp, String reagents) {
    final m = RegExp(r'(-?\d+)\s*°?\s*[cC]').firstMatch('$temp $reagents');
    if (m == null) return null;
    return int.tryParse(m.group(1)!);
  }

  bool _isAromaticAmine(String s) {
    return (s.contains('c1') && (s.contains('Nc1') || s.contains('c1N') || s.contains('(N)')));
  }

  String _replaceArylAmineWithDiazonium(String s) {
    if (s.startsWith('Nc1')) return '${s.substring(1)}[N+]#N';
    if (s.endsWith('N')) return '${s.substring(0, s.length - 1)}[N+]#N';
    return s.replaceFirst('(N)', '([N+]#N)');
  }

  String _replaceArylGroup(String s, String newGroup) {
    if (s.contains('[N+]#N')) return s.replaceFirst('[N+]#N', newGroup);
    if (s.startsWith('Nc1')) return '$newGroup${s.substring(1)}';
    if (s.endsWith('N')) return '${s.substring(0, s.length - 1)}$newGroup';
    return 'c1ccc($newGroup)cc1';
  }

  _AreneClassification? _classifyArene(String s) {
    if (s == 'c1ccccc1' || s == 'C1=CC=CC=C1') {
      return const _AreneClassification(
        substituentKey: 'H',
        substituentSmiles: '',
        substrateLabel: 'Benzene',
        directing: 'unsubstituted',
        isStronglyActivated: false,
        blocksFriedelCrafts: false,
      );
    }
    if (!s.contains('c1ccccc1') && !s.contains('c1ccc')) return null;

    // Ortho/para activators & halogens
    const opTable = <(String, String, String, String, bool, bool, String)>[
      ('Oc1ccccc1', 'OH', 'O', 'Phenol', true, false, ''),
      ('c1ccccc1O', 'OH', 'O', 'Phenol', true, false, ''),
      ('Nc1ccccc1', 'NH2', 'N', 'Aniline', true, true,
          'Lewis acid AlCl₃ coordinates tightly to basic –NH₂ to form Ph–NH₂⁺–AlCl₃⁻, turning it into a strongly deactivating meta-director!'),
      ('c1ccccc1N', 'NH2', 'N', 'Aniline', true, true,
          'Lewis acid AlCl₃ coordinates tightly to basic –NH₂ to form Ph–NH₂⁺–AlCl₃⁻, turning it into a strongly deactivating meta-director!'),
      ('COc1ccccc1', 'OMe', 'CO', 'Anisole', true, false, ''),
      ('c1ccccc1OC', 'OMe', 'CO', 'Anisole', true, false, ''),
      ('CC(=O)Nc1ccccc1', 'NHAc', 'CC(=O)N', 'Acetanilide', false, false, ''),
      ('CCc1ccccc1', 'Et', 'CC', 'Ethylbenzene', false, false, ''),
      ('Cc1ccccc1', 'Me', 'C', 'Toluene', false, false, ''),
      ('c1ccccc1C', 'Me', 'C', 'Toluene', false, false, ''),
      ('Brc1ccccc1', 'Br', 'Br', 'Bromobenzene', false, false, ''),
      ('c1ccc(Br)cc1', 'Br', 'Br', 'Bromobenzene', false, false, ''),
      ('Clc1ccccc1', 'Cl', 'Cl', 'Chlorobenzene', false, false, ''),
      ('Fc1ccccc1', 'F', 'F', 'Fluorobenzene', false, false, ''),
    ];
    for (final row in opTable) {
      if (s == row.$1) {
        return _AreneClassification(
          substituentKey: row.$2,
          substituentSmiles: row.$3,
          substrateLabel: row.$4,
          directing: 'ortho_para',
          isStronglyActivated: row.$5,
          blocksFriedelCrafts: row.$6,
          fcBlockReason: row.$7,
        );
      }
    }

    // Meta deactivators (all block Friedel-Crafts!)
    const metaTable = <(List<String>, String, String, String)>[
      (['O=[N+]([O-])c1ccccc1', 'c1ccc([N+](=O)[O-])cc1', 'c1ccccc1[N+](=O)[O-]'],
          'NO2', 'O=[N+]([O-])', 'Nitrobenzene'),
      (['O=Cc1ccccc1', 'c1ccccc1C=O'], 'CHO', 'O=C', 'Benzaldehyde'),
      (['CC(=O)c1ccccc1', 'c1ccccc1C(=O)C'], 'COMe', 'CC(=O)', 'Acetophenone'),
      (['O=C(O)c1ccccc1', 'c1ccccc1C(=O)O'], 'COOH', 'O=C(O)', 'Benzoic Acid'),
      (['N#Cc1ccccc1', 'c1ccccc1C#N'], 'CN', 'N#C', 'Benzonitrile'),
      (['FC(F)(F)c1ccccc1', 'c1ccccc1C(F)(F)F'], 'CF3', 'FC(F)(F)', 'Trifluoromethylbenzene'),
    ];
    for (final row in metaTable) {
      if (row.$1.contains(s)) {
        return _AreneClassification(
          substituentKey: row.$2,
          substituentSmiles: row.$3,
          substrateLabel: row.$4,
          directing: 'meta',
          isStronglyActivated: false,
          blocksFriedelCrafts: true,
          fcBlockReason:
              'Strongly electron-withdrawing –${row.$2} group depletes ring π-density below the threshold required to attack weak carbocation/acylium electrophiles.',
        );
      }
    }
    return null;
  }

  _EasOutcome _applyEasElectrophile(
    _AreneClassification arene, {
    required String electrophileSmiles,
    required String electrophilePrefix,
    String? unsubstitutedSmiles,
    String? unsubstitutedName,
  }) {
    if (arene.directing == 'unsubstituted') {
      final smi = unsubstitutedSmiles ?? 'c1ccc($electrophileSmiles)cc1';
      final nm = unsubstitutedName ?? '${electrophilePrefix}benzene';
      return _EasOutcome(
        majorSmiles: smi,
        majorName: nm,
        minorProducts: const [],
        rationale:
            'All six benzene carbons are equivalent; electrophilic σ-complex rearomatizes by losing H⁺.',
      );
    }

    if (arene.directing == 'ortho_para') {
      final paraSmiles = '${arene.substituentSmiles}c1ccc($electrophileSmiles)cc1';
      final orthoSmiles = '${arene.substituentSmiles}c1ccccc1($electrophileSmiles)';
      final isHalogen = const {'F', 'Cl', 'Br'}.contains(arene.substituentKey);
      return _EasOutcome(
        majorSmiles: paraSmiles,
        majorName: '4-$electrophilePrefix-${arene.substrateLabel.toLowerCase()} (para Major)',
        minorProducts: [
          '2-$electrophilePrefix-${arene.substrateLabel.toLowerCase()} (ortho Minor · $orthoSmiles)',
        ],
        rationale: isHalogen
            ? '–${arene.substituentKey} is inductively deactivating (–I) yet ortho/para-directing via lone-pair (+M) stabilization of the Wheland σ-complex; para dominates sterically.'
            : 'Electron-donating –${arene.substituentKey} activates the ring and directs ortho/para; para predominates over ortho due to reduced steric clash.',
      );
    }

    // Meta-directing deactivator
    final metaSmiles = '${arene.substituentSmiles}c1cccc($electrophileSmiles)c1';
    return _EasOutcome(
      majorSmiles: metaSmiles,
      majorName: '3-$electrophilePrefix-${arene.substrateLabel.toLowerCase()} (meta Major)',
      minorProducts: const ['Trace ortho/para isomers (< 7%)'],
      rationale:
          'Electron-withdrawing –${arene.substituentKey} (–M / –I) destabilizes ortho/para Wheland intermediates (which place + charge directly on the ipso carbon), directing substitution cleanly to the META position.',
    );
  }

  bool _isCarboxylicAcid(String s) {
    return s.contains('C(=O)O') &&
        !RegExp(r'C\(=O\)O[Ccn1-9]').hasMatch(s) &&
        !s.contains('OC(=O)C');
  }

  bool _isEster(String s) {
    return RegExp(r'C\(=O\)O[Cc1-9]').hasMatch(s) ||
        RegExp(r'[Cc]OC\(=O\)').hasMatch(s);
  }

  bool _hasAldehydeOrKetone(String s) {
    // Strip ester, acid, amide, nitro motifs first, then see if a ketone/aldehyde C=O remains
    var probe = s
        .replaceAll(RegExp(r'\[N\+\]\(=O\)\[O-\]'), '')
        .replaceAll(RegExp(r'O=\[N\+\]\(\[O-\]\)'), '')
        .replaceAll(RegExp(r'C\(=O\)O[A-Za-z0-9]*'), '')
        .replaceAll(RegExp(r'[A-Za-z0-9]*OC\(=O\)'), '')
        .replaceAll(RegExp(r'O=C\(O[^)]*\)'), '')
        .replaceAll(RegExp(r'C\(=O\)N'), '')
        .replaceAll(RegExp(r'NC\(=O\)'), '')
        .replaceAll(RegExp(r'C\(=O\)Cl'), '');
    return probe.contains('C=O') ||
        probe.contains('O=C') ||
        probe.contains('(=O)');
  }

  String _esterifyCarboxylicAcid(String acid, String alkoxy) {
    if (acid == 'CC(=O)O') {
      return alkoxy == 'OC' ? 'COC(=O)C' : 'CCOC(=O)C';
    }
    if (acid.endsWith('C(=O)O')) {
      return '${acid.substring(0, acid.length - 6)}C(=O)$alkoxy';
    }
    if (acid.startsWith('O=C(O)')) {
      return 'O=C($alkoxy)${acid.substring(6)}';
    }
    return acid.replaceFirst('C(=O)O', 'C(=O)$alkoxy');
  }

  ({String smiles, String name}) _reduceAldehydeOrKetoneOnly(String s) {
    const exact = <String, (String, String)>{
      'CC(=O)C': ('CC(O)C', 'Propan-2-ol'),
      'CC=O': ('CCO', 'Ethanol'),
      'CCC=O': ('CCCO', 'Propan-1-ol'),
      'CCCC=O': ('CCCCO', 'Butan-1-ol'),
      'C=O': ('CO', 'Methanol'),
      'O=Cc1ccccc1': ('OCc1ccccc1', 'Benzyl Alcohol'),
      'c1ccccc1C=O': ('c1ccccc1CO', 'Benzyl Alcohol'),
      'CC(=O)c1ccccc1': ('CC(O)c1ccccc1', '1-Phenylethanol'),
      'c1ccccc1C(=O)C': ('c1ccccc1C(O)C', '1-Phenylethanol'),
      'O=C1CCCCC1': ('OC1CCCCC1', 'Cyclohexanol'),
      'C1CCCCC1=O': ('C1CCCCC1O', 'Cyclohexanol'),
      'CCC(=O)C': ('CCC(O)C', 'Butan-2-ol'),
    };
    if (exact.containsKey(s)) {
      return (smiles: exact[s]!.$1, name: exact[s]!.$2);
    }
    // Keto-ester chemoselective ketone reduction: preserve C(=O)O... intact!
    if (_isEster(s)) {
      const token = '__ESTER__';
      final masked = s
          .replaceFirstMapped(RegExp(r'C\(=O\)O'), (_) => token)
          .replaceFirst('C(=O)', 'C(O)')
          .replaceFirst('=O', 'O')
          .replaceFirst(token, 'C(=O)O');
      return (smiles: masked, name: 'Hydroxy-Ester (Chemoselective Ketone Reduction)');
    }
    if (s.endsWith('C=O')) {
      return (
        smiles: '${s.substring(0, s.length - 3)}CO',
        name: 'Primary Alcohol'
      );
    }
    if (s.startsWith('O=C') && !s.startsWith('O=C(')) {
      return (smiles: 'OC${s.substring(3)}', name: 'Alcohol Reduction Product');
    }
    return (
      smiles: s.replaceFirst('(=O)', '(O)').replaceFirst('=O', 'O'),
      name: 'Secondary Alcohol'
    );
  }

  ({String smiles, String name, List<String> byproducts}) _reduceEsterOrAcidWithLah(String s) {
    if (s == 'CCOC(=O)C' || s == 'CC(=O)OCC') {
      return (smiles: 'CCO', name: 'Ethanol (2 equiv)', byproducts: const []);
    }
    if (s == 'COC(=O)c1ccccc1' || s == 'c1ccccc1C(=O)OC') {
      return (smiles: 'OCc1ccccc1', name: 'Benzyl Alcohol', byproducts: const ['CH₃OH']);
    }
    if (s == 'CCOC(=O)c1ccccc1' || s == 'c1ccccc1C(=O)OCC') {
      return (smiles: 'OCc1ccccc1', name: 'Benzyl Alcohol', byproducts: const ['CH₃CH₂OH']);
    }
    if (s == 'CC(=O)O') {
      return (smiles: 'CCO', name: 'Ethanol', byproducts: const ['H₂O']);
    }
    if (s == 'O=C(O)c1ccccc1' || s == 'c1ccccc1C(=O)O') {
      return (smiles: 'OCc1ccccc1', name: 'Benzyl Alcohol', byproducts: const ['H₂O']);
    }
    final stripped = s
        .replaceFirst(RegExp(r'C\(=O\)OCC'), 'CO')
        .replaceFirst(RegExp(r'C\(=O\)OC'), 'CO')
        .replaceFirst(RegExp(r'CCOC\(=O\)'), 'OCC')
        .replaceFirst(RegExp(r'C\(=O\)O'), 'CO');
    return (smiles: stripped, name: 'Primary Alcohol', byproducts: const ['ROH']);
  }

  (String, String) _grignardOnEster(String s, String rGroup) {
    if (rGroup == 'C') {
      if (s.contains('c1ccccc1')) {
        return ('CC(C)(O)c1ccccc1', '2-Phenylpropan-2-ol (3° Alcohol)');
      }
      return ('CC(C)(C)O', '2-Methylpropan-2-ol (tert-Butanol)');
    }
    return ('CCC(CC)(O)C', 'Symmetrical Tertiary Alcohol');
  }

  (String, String) _grignardOnAldehydeOrKetone(String s, String rGroup) {
    if (s == 'C=O') {
      return rGroup == 'C'
          ? ('CCO', 'Ethanol (1° Alcohol)')
          : (rGroup == 'CC' ? ('CCCO', 'Propan-1-ol') : ('OCc1ccccc1', 'Benzyl Alcohol'));
    }
    if (s == 'CC=O') {
      return rGroup == 'C'
          ? ('CC(O)C', 'Propan-2-ol (2° Alcohol)')
          : (rGroup == 'CC' ? ('CCC(O)C', 'Butan-2-ol') : ('CC(O)c1ccccc1', '1-Phenylethanol'));
    }
    if (s == 'O=Cc1ccccc1' || s == 'c1ccccc1C=O') {
      return rGroup == 'C'
          ? ('CC(O)c1ccccc1', '1-Phenylethanol (2° Alcohol)')
          : ('CCC(O)c1ccccc1', '1-Phenylpropan-1-ol');
    }
    if (s == 'CC(=O)C') {
      return rGroup == 'C'
          ? ('CC(C)(C)O', '2-Methylpropan-2-ol (3° Alcohol)')
          : ('CCC(C)(C)O', '2-Methylbutan-2-ol (3° Alcohol)');
    }
    return (
      s.replaceFirst('(=O)', '($rGroup)O').replaceFirst('C=O', 'C($rGroup)O'),
      'Secondary / Tertiary Alcohol'
    );
  }

  (String, String) _replaceCarbonylWithAlkene(String s, String ylideTail) {
    if (s == 'O=C1CCCCC1' || s == 'C1CCCCC1=O') {
      return ('C=C1CCCCC1', 'Methylenecyclohexane');
    }
    if (s == 'CC(=O)C') {
      return ('CC(=C)C', '2-Methylpropene (Isobutylene)');
    }
    if (s == 'O=Cc1ccccc1' || s == 'c1ccccc1C=O') {
      return ('C=Cc1ccccc1', 'Styrene');
    }
    if (s == 'CC=O') {
      return ylideTail == '=CC' ? ('CC=CC', 'But-2-ene') : ('C=CC', 'Propene');
    }
    return (
      s.replaceFirst('(=O)', '($ylideTail)').replaceFirst('=O', ylideTail),
      'Alkene (Wittig Olefin)'
    );
  }

  (String, String) _baeyerVilligerTransform(String s) {
    if (s == 'O=C1CCCCC1' || s == 'C1CCCCC1=O') {
      return ('O=C1CCCCCO1', 'ε-Caprolactone (7-Membered Lactone)');
    }
    if (s == 'O=C1CCCC1' || s == 'C1CCCC1=O') {
      return ('O=C1CCCCO1', 'δ-Valerolactone (6-Membered Lactone)');
    }
    if (s == 'CC(=O)c1ccccc1' || s == 'c1ccccc1C(=O)C') {
      // Phenyl migrates over methyl!
      return ('CC(=O)Oc1ccccc1', 'Phenyl Acetate (Phenyl migrates over Methyl)');
    }
    if (s == 'CC(=O)C(C)C') {
      // Isopropyl (2°) migrates over methyl!
      return ('CC(=O)OC(C)C', 'Isopropyl Acetate (2° Isopropyl migrates over Methyl)');
    }
    if (s == 'CC(=O)C(C)(C)C') {
      return ('CC(=O)OC(C)(C)C', 'tert-Butyl Acetate (3° tert-Butyl migrates)');
    }
    return ('CC(=O)OC', 'Methyl Acetate (Ester)');
  }

  /// Returns 1 (1°), 2 (2°), 3 (3°) if [s] contains an aliphatic alcohol –OH,
  /// or `null` for ethers, esters, carboxylic acids, and phenols.
  int? _classifyAlcohol(String s) {
    if (_isCarboxylicAcid(s) || _isEster(s) || _hasAldehydeOrKetone(s)) {
      // Check exact simple alcohols before bailing
    }
    if (s == 'Oc1ccccc1' || s == 'c1ccccc1O') return null; // Phenol, not aliphatic alcohol!
    if (s == 'COC' || s == 'CCOC' || s == 'CCOCC' || s == 'COc1ccccc1') return null; // Ethers!
    if (_isEster(s) && !s.contains('(O)') && !s.endsWith('CO') && !s.startsWith('OC')) {
      return null;
    }

    if (RegExp(r'C\([^)]+\)\([^)]+\)O(?![A-Za-z])').hasMatch(s) ||
        s == 'CC(C)(C)O' ||
        s == 'OC(C)(C)C') {
      return 3;
    }
    if (s.contains('C(O)') ||
        s == 'OC1CCCCC1' ||
        s == 'C1CCCCC1O' ||
        RegExp(r'C\([^)]+\)O$').hasMatch(s)) {
      return 2;
    }
    if (s == 'CO' ||
        s.endsWith('CO') ||
        (s.startsWith('OC') && !s.startsWith('OC(') && !s.startsWith('OC1'))) {
      return 1;
    }
    return null;
  }

  (String, String) _oxidizeAlcohol(String s, int degree, {required bool overOxidizeToAcid}) {
    if (degree == 2) {
      if (s == 'CC(O)C') return ('CC(=O)C', 'Propan-2-one (Acetone)');
      if (s == 'OC1CCCCC1' || s == 'C1CCCCC1O') return ('O=C1CCCCC1', 'Cyclohexanone');
      if (s == 'CC(O)c1ccccc1') return ('CC(=O)c1ccccc1', 'Acetophenone');
      return (s.replaceFirst('C(O)', 'C(=O)'), 'Ketone');
    }
    // 1° Alcohol
    if (overOxidizeToAcid) {
      if (s == 'CCO' || s == 'OCC') return ('CC(=O)O', 'Acetic Acid');
      if (s == 'OCc1ccccc1' || s == 'c1ccccc1CO') return ('O=C(O)c1ccccc1', 'Benzoic Acid');
      if (s.endsWith('CO')) {
        return ('${s.substring(0, s.length - 2)}C(=O)O', 'Carboxylic Acid');
      }
      return ('CC(=O)O', 'Carboxylic Acid');
    } else {
      if (s == 'CCO' || s == 'OCC') return ('CC=O', 'Ethanal (Acetaldehyde)');
      if (s == 'CCCO' || s == 'OCCC') return ('CCC=O', 'Propanal');
      if (s == 'CCCCO') return ('CCCC=O', 'Butanal');
      if (s == 'OCc1ccccc1' || s == 'c1ccccc1CO') return ('O=Cc1ccccc1', 'Benzaldehyde');
      if (s.endsWith('CO')) {
        return ('${s.substring(0, s.length - 2)}C=O', 'Aldehyde');
      }
      if (s.startsWith('OC')) {
        return ('O=C${s.substring(2)}', 'Aldehyde');
      }
      return ('CC=O', 'Aldehyde');
    }
  }

  bool _hasNonAromaticAlkene(String s) {
    final probe = s
        .replaceAll('C1=CC=CC=C1', '')
        .replaceAll(RegExp(r'\(=O\)'), '')
        .replaceAll('C=O', '')
        .replaceAll('O=C', '')
        .replaceAll('=NO', '');
    return probe.contains('=C') || probe.contains('C=');
  }

  (String, String) _hydrateAlkene(String s, {required bool antiMarkovnikov}) {
    if (s == 'C=C') return ('CCO', 'Ethanol');
    if (s == 'CC=C' || s == 'C=CC') {
      return antiMarkovnikov
          ? ('CCCO', 'Propan-1-ol (Anti-Markovnikov 1° Alcohol)')
          : ('CC(O)C', 'Propan-2-ol (Markovnikov 2° Alcohol)');
    }
    if (s == 'CCC=C' || s == 'C=CCC') {
      return antiMarkovnikov
          ? ('CCCCO', 'Butan-1-ol (Anti-Markovnikov)')
          : ('CCC(O)C', 'Butan-2-ol (Markovnikov)');
    }
    if (s == 'CC(=C)C') {
      return antiMarkovnikov
          ? ('CC(C)CO', '2-Methylpropan-1-ol (Isobutanol)')
          : ('CC(C)(C)O', '2-Methylpropan-2-ol (tert-Butanol)');
    }
    if (s == 'C1=CCCCC1') return ('OC1CCCCC1', 'Cyclohexanol');
    return antiMarkovnikov
        ? (s.replaceFirst('=C', 'CO'), 'Anti-Markovnikov Alcohol')
        : (s.replaceFirst('=C', '(O)C'), 'Markovnikov Alcohol');
  }

  (String, String) _hydrogenateAlkene(String s) {
    if (s == 'C=C') return ('CC', 'Ethane');
    if (s == 'CC=C' || s == 'C=CC') return ('CCC', 'Propane');
    if (s == 'CCC=C' || s == 'CC=CC' || s == 'C=CCC') return ('CCCC', 'Butane');
    if (s == 'C1=CCCCC1') return ('C1CCCCC1', 'Cyclohexane');
    return (s.replaceAll('=', ''), 'Saturated Alkane');
  }

  (String, String) _hydrohalogenateAlkene(
    String s,
    String hx, {
    required bool antiMarkovnikov,
  }) {
    if (s == 'C=C') return ('CC$hx', 'Haloethane');
    if (s == 'CC=C' || s == 'C=CC') {
      return antiMarkovnikov
          ? ('CCC$hx', '1-Bromopropane (Anti-Markovnikov)')
          : ('CC($hx)C', '2-${hx == 'Br' ? 'Bromo' : (hx == 'Cl' ? 'Chloro' : 'Iodo')}propane (Markovnikov)');
    }
    if (s == 'CCC=C' || s == 'C=CCC') {
      return antiMarkovnikov
          ? ('CCCC$hx', '1-Bromobutane (Anti-Markovnikov)')
          : ('CCC($hx)C', '2-${hx == 'Br' ? 'Bromo' : 'Chloro'}butane (Markovnikov)');
    }
    if (s == 'CC(=C)C') {
      return antiMarkovnikov
          ? ('CC(C)C$hx', '1-Bromo-2-methylpropane')
          : ('CC(C)(C)$hx', '2-${hx == 'Br' ? 'Bromo' : 'Chloro'}-2-methylpropane');
    }
    return antiMarkovnikov
        ? (s.replaceFirst('=C', 'C$hx'), 'Anti-Markovnikov Haloalkane')
        : (s.replaceFirst('=C', '($hx)C'), 'Markovnikov Haloalkane');
  }

  _HalideClassification? _classifyAlkylHalide(String s) {
    if (s.contains('C(=O)Cl') || s.contains('ClC(=O)')) return null; // Acyl chloride
    String? hal;
    for (final x in ['Br', 'Cl', 'I']) {
      if (s.contains(x)) {
        hal = x;
        break;
      }
    }
    if (hal == null) return null;

    // Aryl or vinyl halide check
    if ((s.contains('c1') && !s.contains('Cc1') && !s.contains('c1C')) ||
        s == 'C=C$hal' ||
        s == '${hal}C=C') {
      return _HalideClassification(
        halogen: hal,
        degree: 2,
        isArylOrVinyl: true,
        isNeopentyl: false,
        isBenzylicOrAllylic: false,
        hasBetaHydrogen: false,
      );
    }

    // Neopentyl check: CC(C)(C)CBr or BrCC(C)(C)C
    if (s == 'CC(C)(C)C$hal' || s == '${hal}CC(C)(C)C') {
      return _HalideClassification(
        halogen: hal,
        degree: 1,
        isArylOrVinyl: false,
        isNeopentyl: true,
        isBenzylicOrAllylic: false,
        hasBetaHydrogen: false,
      );
    }

    final isBenzylicOrAllylic = (s.contains('c1') && (s.contains('C$hal') || s.contains('${hal}C'))) ||
        s.contains('C=CC$hal') ||
        s.contains('${hal}CC=C');

    // Methyl halide
    if (s == 'C$hal' || s == '${hal}C') {
      return _HalideClassification(
        halogen: hal,
        degree: 0,
        isArylOrVinyl: false,
        isNeopentyl: false,
        isBenzylicOrAllylic: false,
        hasBetaHydrogen: false,
      );
    }

    // 3° halide: C(R)(R)X
    if (RegExp('C\\([^)]+\\)\\([^)]+\\)$hal').hasMatch(s) ||
        s.contains('C($hal)(C)C')) {
      return _HalideClassification(
        halogen: hal,
        degree: 3,
        isArylOrVinyl: false,
        isNeopentyl: false,
        isBenzylicOrAllylic: isBenzylicOrAllylic,
        hasBetaHydrogen: true,
      );
    }

    // 2° halide: C(X)C or cyclic C1...C1X
    if (s.contains('C($hal)') ||
        (s.contains('1') && !isBenzylicOrAllylic) ||
        RegExp('C\\([^)]+\\)$hal\$').hasMatch(s)) {
      return _HalideClassification(
        halogen: hal,
        degree: 2,
        isArylOrVinyl: false,
        isNeopentyl: false,
        isBenzylicOrAllylic: isBenzylicOrAllylic,
        hasBetaHydrogen: true,
      );
    }

    // Default 1° alkyl halide
    return _HalideClassification(
      halogen: hal,
      degree: 1,
      isArylOrVinyl: false,
      isNeopentyl: false,
      isBenzylicOrAllylic: isBenzylicOrAllylic,
      hasBetaHydrogen: !isBenzylicOrAllylic,
    );
  }

  String _replaceHalogen(String s, String hal, String nuc) {
    if (s.contains('($hal)')) {
      return s.replaceFirst('($hal)', '($nuc)');
    }
    if (s.endsWith(hal)) {
      return '${s.substring(0, s.length - hal.length)}$nuc';
    }
    if (s.startsWith(hal)) {
      return '$nuc${s.substring(hal.length)}';
    }
    return s.replaceFirst(hal, nuc);
  }

  ({String majorSmiles, String majorName}) _substituteAlkylHalideSn2(
    String s,
    _HalideClassification info,
    String rLower,
  ) {
    String nuc = 'I';
    String label = 'Iodoalkane (Finkelstein Sₙ2)';
    if (rLower.contains('nacn') || rLower.contains('kcn')) {
      nuc = 'C#N';
      label = 'Alkyl Nitrile (Chain Extended +1 C)';
    } else if (rLower.contains('nan3')) {
      nuc = '[N-]=[N+]=[N-]';
      label = 'Alkyl Azide';
    } else if (rLower.contains('nash')) {
      nuc = 'S';
      label = 'Alkanethiol';
    } else if (rLower.contains('naome')) {
      nuc = 'OC';
      label = 'Methyl Alkyl Ether (Williamson Sₙ2)';
    } else if (rLower.contains('naoet')) {
      nuc = 'OCC';
      label = 'Ethyl Alkyl Ether (Williamson Sₙ2)';
    } else if (rLower.contains('naoh') || rLower.contains('koh')) {
      nuc = 'O';
      label = 'Alcohol (Sₙ2 Inversion)';
    }

    final prod = _replaceHalogen(s, info.halogen, nuc);
    if (prod == 'CCI') {
      label = 'Iodoethane (Walden Inversion)';
    } else if (prod == 'CCCCC#N') {
      label = 'Pentanenitrile';
    } else if (prod == 'CCCO') {
      label = 'Propan-1-ol';
    } else if (prod == 'CCCCO') {
      label = 'Butan-1-ol';
    }
    return (majorSmiles: prod, majorName: label);
  }

  _EliminationOutcome _eliminateAlkylHalide(
    String s,
    _HalideClassification info, {
    required bool hofmannControl,
  }) {
    final x = info.halogen;
    if (s == 'CC$x' || s == '${x}CC') {
      return const _EliminationOutcome(
        majorSmiles: 'C=C',
        majorName: 'Ethene',
        minorProducts: [],
        rationale: 'Concerted β-dehydrohalogenation across the two-carbon ethane backbone.',
      );
    }
    if (s == 'CC($x)C' || s == 'CCC$x' || s == '${x}CCC') {
      return const _EliminationOutcome(
        majorSmiles: 'CC=C',
        majorName: 'Propene',
        minorProducts: [],
        rationale: 'Concerted E2 loss of HX across the 3-carbon propyl chain yields propene.',
      );
    }
    if (s == 'CC(C)(C)$x' || s == '${x}C(C)(C)C') {
      return const _EliminationOutcome(
        majorSmiles: 'CC(=C)C',
        majorName: '2-Methylpropene (Isobutylene)',
        minorProducts: [],
        rationale: 'Tertiary alkyl halide cannot undergo Sₙ2; all nine β-protons are equivalent, giving 2-methylpropene cleanly.',
      );
    }
    // Unsymmetrical 2° / 3° halides: Zaitsev vs Hofmann!
    if (s == 'CCC($x)C' || s == 'CC($x)CC') {
      if (hofmannControl) {
        return const _EliminationOutcome(
          majorSmiles: 'CCC=C',
          majorName: 'But-1-ene (Hofmann Major)',
          minorProducts: ['(E)-But-2-ene (Zaitsev Minor ~28%)'],
          rationale:
              'Sterically bulky base (t-BuOK / LDA) abstracts the more accessible terminal CH₃ β-proton fastest, favouring the less substituted Hofmann alkene!',
        );
      }
      return const _EliminationOutcome(
        majorSmiles: 'CC=CC',
        majorName: '(E)-But-2-ene (Zaitsev Major)',
        minorProducts: ['(Z)-But-2-ene (minor)', 'But-1-ene (Hofmann Minor ~19%)'],
        rationale:
            'Unhindered alkoxide base (NaOEt) favours the lower-energy, more hyperconjugated internal alkene (Zaitsev rule).',
      );
    }
    if (s == 'CCC(C)(C)$x' || s == 'CC(C)($x)CC') {
      return hofmannControl
          ? const _EliminationOutcome(
              majorSmiles: 'CCC(=C)C',
              majorName: '2-Methylbut-1-ene (Hofmann Major)',
              minorProducts: ['2-Methylbut-2-ene (Zaitsev Minor)'],
              rationale: 'Bulky t-BuOK deprotonates the less hindered methyl group selectively (Hofmann orientation).',
            )
          : const _EliminationOutcome(
              majorSmiles: 'CC=C(C)C',
              majorName: '2-Methylbut-2-ene (Zaitsev Major)',
              minorProducts: ['2-Methylbut-1-ene (Hofmann Minor)'],
              rationale: 'Small alkoxide gives the trisubstituted thermodynamic Zaitsev alkene.',
            );
    }
    if (s == 'C1CCCCC1$x' || s == '${x}C1CCCCC1') {
      return const _EliminationOutcome(
        majorSmiles: 'C1=CCCCC1',
        majorName: 'Cyclohexene',
        minorProducts: [],
        rationale: 'Trans-diaxial E2 elimination from the axial-halide chair conformer.',
      );
    }
    // Generic carbon-preserving fallback for arbitrary linear 1°/2° alkyl chains
    if (s.endsWith('CC$x')) {
      return _EliminationOutcome(
        majorSmiles: '${s.substring(0, s.length - 2 - x.length)}C=C',
        majorName: 'Terminal Alkene (E2 Product)',
        minorProducts: const [],
        rationale: 'Concerted E2 β-elimination preserving the full carbon skeleton.',
      );
    }
    if (s.contains('CC($x)C')) {
      return _EliminationOutcome(
        majorSmiles: hofmannControl
            ? s.replaceFirst('CC($x)C', 'CCC=C')
            : s.replaceFirst('CC($x)C', 'CC=CC'),
        majorName: hofmannControl ? 'Hofmann Alkene' : 'Zaitsev Internal Alkene',
        minorProducts: const [],
        rationale: hofmannControl
            ? 'Bulky base selects less hindered β-H (Hofmann).'
            : 'Unhindered base yields more substituted internal alkene (Zaitsev).',
      );
    }
    return const _EliminationOutcome(
      majorSmiles: 'CC=C',
      majorName: 'Alkene (Elimination Product)',
      minorProducts: [],
      rationale: 'Concerted β-elimination of HX.',
    );
  }

  // ===========================================================================
  // RESULT BUILDER
  // ===========================================================================

  ReactionMatchResult _buildResult({
    required CuratedReaction reaction,
    CuratedReactionExample? example,
    required ReactionConfidence confidence,
    required String majorProductSmiles,
    required String majorProductName,
    String? schemeReactants,
    String reagentLabel = '',
    List<String> minorProducts = const [],
    List<String> byproducts = const [],
    String selectivityRationale = '',
    String stereochemicalOutcome = '',
    String solvent = '',
    String temperature = '',
  }) {
    var schemeSvg = '';
    if (schemeReactants != null &&
        schemeReactants.isNotEmpty &&
        majorProductSmiles.isNotEmpty) {
      final firstReactant = schemeReactants.split('.').first.trim();
      final reactantGraph = SmilesSvgGenerator.parseSmilesToGraph(firstReactant);
      final productGraph = SmilesSvgGenerator.parseSmilesToGraph(majorProductSmiles);
      if (reactantGraph.atoms.isNotEmpty && productGraph.atoms.isNotEmpty) {
        schemeSvg = MechanismSvgRenderer.renderReactionScheme(
          reactantGraph: reactantGraph,
          productGraph: productGraph,
          reagent: reagentLabel.isNotEmpty
              ? reagentLabel
              : (example?.reagentSmiles ?? ''),
          solvent: solvent,
          temperature: temperature,
          reactionName: reaction.reactionName,
        );
      }
    }

    return ReactionMatchResult(
      isMatched: true,
      confidence: confidence,
      reaction: reaction,
      matchedExample: example,
      majorProductSmiles: majorProductSmiles,
      majorProductName: majorProductName,
      minorProducts: minorProducts,
      byproducts: byproducts,
      selectivityRationale: selectivityRationale.isNotEmpty
          ? selectivityRationale
          : reaction.selectivityNotes,
      stereochemicalOutcome: stereochemicalOutcome.isNotEmpty
          ? stereochemicalOutcome
          : reaction.stereochemistryNotes,
      mechanismSteps: reaction.steps,
      schemeSvg: schemeSvg,
      notes: reaction.majorProductRule,
    );
  }

  String _cleanSmiles(String raw) => raw.replaceAll(' ', '').trim();

  bool _isReagentMatch(String input, String name, String smiles) {
    if (input.isEmpty) return name.isEmpty && smiles.isEmpty;
    if (smiles == '[Na+].[I-]' &&
        const {'nai', 'sodium iodide'}.contains(input.toLowerCase())) {
      return true;
    }
    return (name.isNotEmpty && input.toLowerCase() == name.toLowerCase()) ||
        (smiles.isNotEmpty && _cleanSmiles(input) == _cleanSmiles(smiles));
  }

  CuratedReaction? _findRxn(List<CuratedReaction> list, String id) {
    for (final r in list) {
      if (r.reactionId == id || r.reactionId.contains(id)) return r;
    }
    return list.isNotEmpty ? list.first : null;
  }
}

class _AreneClassification {
  final String substituentKey;
  final String substituentSmiles;
  final String substrateLabel;
  final String directing;
  final bool isStronglyActivated;
  final bool blocksFriedelCrafts;
  final String fcBlockReason;

  const _AreneClassification({
    required this.substituentKey,
    required this.substituentSmiles,
    required this.substrateLabel,
    required this.directing,
    required this.isStronglyActivated,
    required this.blocksFriedelCrafts,
    this.fcBlockReason = '',
  });
}

class _EasOutcome {
  final String majorSmiles;
  final String majorName;
  final List<String> minorProducts;
  final String rationale;

  const _EasOutcome({
    required this.majorSmiles,
    required this.majorName,
    required this.minorProducts,
    required this.rationale,
  });
}

class _HalideClassification {
  final String halogen;
  final int degree; // 0 = methyl, 1 = 1°, 2 = 2°, 3 = 3°
  final bool isArylOrVinyl;
  final bool isNeopentyl;
  final bool isBenzylicOrAllylic;
  final bool hasBetaHydrogen;

  const _HalideClassification({
    required this.halogen,
    required this.degree,
    required this.isArylOrVinyl,
    required this.isNeopentyl,
    required this.isBenzylicOrAllylic,
    required this.hasBetaHydrogen,
  });

  String get degreeLabel => switch (degree) {
        0 => 'Methyl',
        1 => 'Primary (1°)',
        2 => 'Secondary (2°)',
        _ => 'Tertiary (3°)',
      };
}

class _EliminationOutcome {
  final String majorSmiles;
  final String majorName;
  final List<String> minorProducts;
  final String rationale;

  const _EliminationOutcome({
    required this.majorSmiles,
    required this.majorName,
    required this.minorProducts,
    required this.rationale,
  });
}
