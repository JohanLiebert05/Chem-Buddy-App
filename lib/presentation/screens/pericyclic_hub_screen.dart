import '../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/chemistry_markdown_view.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/study_hub_shell.dart';
import '../../core/widgets/curiosity_cabinet.dart';
import '../../data/services/pericyclic_intelligence.dart';
import '../../data/services/pericyclic_service.dart';
import '../widgets/pericyclic_3d_orbital_view.dart';
import '../widgets/pericyclic_fmo_diagrams.dart';
import 'reaction_mechanism_screen.dart';

class PericyclicHubScreen extends StatefulWidget {
  const PericyclicHubScreen({super.key});

  @override
  State<PericyclicHubScreen> createState() => _PericyclicHubScreenState();
}

class _PericyclicHubScreenState extends State<PericyclicHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Predictor state
  int _fmoMode = 0; // 0: Woodward–Hoffmann, 1: Diels–Alder FMO, 2: Hückel MO Lab
  PericyclicType _selectedType = PericyclicType.electrocyclic;
  int _selectedElectrons = 4; // 2, 4, 6, or 8
  int _antarafacialCount = 0;
  ReactionCondition _selectedCondition = ReactionCondition.thermal;
  AlkeneGeometry _alkeneGeometry = AlkeneGeometry.ee;
  double _rotationProgress = 0.72;

  // Diels–Alder FMO Workbench state
  DieneSubstituent _dieneSub = DieneSubstituent.c1Edg;
  DienophileSubstituent _dienophileSub = DienophileSubstituent.ewg;

  // Hückel Polyene MO state
  int _huckelCarbons = 4;
  int _huckelCharge = 0;
  int _huckelSelectedMo = 2;

  // Selection rules filter state
  String _rulesFilter = 'All';

  // 3D Studio state
  int _selected3DIndex = 0;
  int _selectedOrbitalIndex = 0;
  bool _showSecondaryOverlap = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StudyHubShell(
    title: 'Pericyclic Chemistry & FMO',
    headline: 'Follow the orbitals.',
    description: 'See the overlap, predict the outcome and connect symmetry to the reactions you study.',
    icon: Icons.all_inclusive_rounded,
    controller: _tabController,
    onEmblemLongPress: () => revealCuriosity(context, 'aromatic'),
    destinations: const [
      HubDestination(
        '3D Orbital Studio',
        'Explore orbital phases and transition-state overlap.',
        Icons.view_in_ar_outlined,
        shortLabel: 'Orbital studio',
      ),
      HubDestination(
        'FMO Predictor',
        'Compare electron count, conditions and allowed pathways.',
        Icons.route_outlined,
        shortLabel: 'Predictor',
      ),
      HubDestination(
        'Woodward-Hoffmann Rules',
        'A focused guide to orbital-symmetry selection rules.',
        Icons.rule_rounded,
        shortLabel: 'Selection rules',
      ),
      HubDestination(
        'MSc Reaction Classes',
        'Browse electrocyclic, cycloaddition and sigmatropic examples.',
        Icons.auto_stories_outlined,
        shortLabel: 'Reaction atlas',
      ),
    ],
    panes: [
      _build3DStudioTab(),
      _buildPredictorTab(),
      _buildRulesTab(),
      _buildClassesTab(),
    ],
  );

  // ----------------------------------------------------
  // 1. 3D Orbital & Transition State Studio Tab
  // ----------------------------------------------------
  Widget _build3DStudioTab() {
    final examples = PericyclicService.threeDExamples;
    final currentEx = examples[_selected3DIndex.clamp(0, examples.length - 1)];
    final orbitals = currentEx.system.orbitals;
    final activeOrb =
        orbitals[_selectedOrbitalIndex.clamp(0, orbitals.length - 1)];
    final isTS =
        currentEx.category.contains('Cycloaddition') ||
        currentEx.category.contains('Sigmatropic') ||
        currentEx.category.contains('Frontier');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // System Selector Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(examples.length, (index) {
              final isSelected = _selected3DIndex == index;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SpringPress(
                  child: ChoiceChip(
                    label: Text(
                      examples[index].title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: isSelected
                            ? Theme.of(context).colorScheme.onSurface
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: Theme.of(context).colorScheme.primary,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHigh,
                    side: BorderSide(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.white12,
                      width: 1.2,
                    ),
                    onSelected: (val) {
                      if (val) {
                        AppHaptics.selection();
                        setState(() {
                          _selected3DIndex = index;
                          _selectedOrbitalIndex = 0;
                        });
                      }
                    },
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 12),

        // Interactive 3D Canvas
        Pericyclic3DOrbitalView(
          system: currentEx.system,
          activeOrbital: activeOrb,
          transitionStateLabel: currentEx.title,
          isTransitionState: isTS,
          showSecondaryOverlap: _showSecondaryOverlap,
        ),
        const SizedBox(height: 12),

        // Orbital Switcher (if multiple orbitals available)
        if (orbitals.length > 1) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.layers_outlined,
                      color: Theme.of(context).colorScheme.primary,
                      size: 16,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Select Molecular Orbital (FMO Level):',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(orbitals.length, (i) {
                    final orb = orbitals[i];
                    final isSel = _selectedOrbitalIndex == i;
                    return SpringPress(
                      child: InkWell(
                        onTap: () {
                          AppHaptics.selection();
                          setState(() => _selectedOrbitalIndex = i);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSel
                                ? Theme.of(context).colorScheme.primary
                                      .withValues(alpha: 0.3)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSel
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.white12,
                            ),
                          ),
                          child: Text(
                            orb.name,
                            style: TextStyle(
                              color: isSel
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: isSel
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Endo Rule Secondary Overlap Toggle (for Diels-Alder)
        if (currentEx.id == 'diels_alder_endo') ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.tertiaryContainer.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_fix_high_rounded,
                  color: Theme.of(context).colorScheme.tertiary,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Highlight Endo Secondary Orbital Overlap',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Switch(
                  value: _showSecondaryOverlap,
                  onChanged: (val) {
                    AppHaptics.selection();
                    setState(() => _showSecondaryOverlap = val);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Academic Explanation Card
        GlowCard(
          padding: const EdgeInsets.all(16),
          borderColor: Theme.of(context).colorScheme.primary
              .withValues(alpha: 0.5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.adaptive(
                        context,
                        AppColors.accentCyan,
                      ).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      currentEx.category,
                      style: TextStyle(
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.adaptive(
                        context,
                        AppColors.accentGold,
                      ).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      currentEx.condition,
                      style: TextStyle(
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentGold,
                        ),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                currentEx.title,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                currentEx.subtitle,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Divider(
                color: Theme.of(context).colorScheme.outlineVariant,
                height: 20,
              ),
              _buildDetailRow(
                'Selection Rule:',
                currentEx.stereochemicalRule,
                Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                'Active FMO Symmetry:',
                activeOrb.symmetry,
                AppColors.adaptive(context, AppColors.accentCyan),
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                'Nodal Topology:',
                '${activeOrb.nodes} Nodal Plane(s) • ${activeOrb.description}',
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'Comprehensive MSc Mechanistic Rationale:',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              ChemistryMarkdownView(
                text: currentEx.academicExplanation,
                textStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              if (currentEx.secondaryOrbitalNotes != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.adaptive(
                        context,
                        AppColors.accentCyan,
                      ).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.stars_rounded,
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          currentEx.secondaryOrbitalNotes!,
                          style: TextStyle(
                            color: AppColors.adaptive(
                              context,
                              AppColors.accentCyan,
                            ),
                            fontSize: 11.5,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------
  // 2. Intelligent FMO Workbench Tab
  // ----------------------------------------------------
  Widget _buildPredictorTab() {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              key: const ValueKey('fmo-mode-wh'),
              label: const Text('W–H & Electrocyclic'),
              selected: _fmoMode == 0,
              onSelected: (_) => setState(() => _fmoMode = 0),
            ),
            ChoiceChip(
              key: const ValueKey('fmo-mode-da'),
              label: const Text('Diels–Alder FMO'),
              selected: _fmoMode == 1,
              onSelected: (_) => setState(() => _fmoMode = 1),
            ),
            ChoiceChip(
              key: const ValueKey('fmo-mode-huckel'),
              label: const Text('Hückel MO Lab'),
              selected: _fmoMode == 2,
              onSelected: (_) => setState(() => _fmoMode = 2),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_fmoMode == 0)
          ..._buildWoodwardHoffmannWorkbench(colors)
        else if (_fmoMode == 1)
          ..._buildDielsAlderWorkbench(colors)
        else
          ..._buildHuckelLab(colors),
      ],
    );
  }

  List<Widget> _buildWoodwardHoffmannWorkbench(ColorScheme colors) {
    final isThermal = _selectedCondition == ReactionCondition.thermal;
    final prediction = PericyclicService.predict(
      type: _selectedType,
      electrons: _selectedElectrons,
      condition: _selectedCondition,
    );
    final wh = GeneralizedWhResult.evaluate(
      totalElectrons: _selectedElectrons,
      antarafacialCount: _antarafacialCount,
      isThermal: isThermal,
      reactionClass: _selectedType.name,
    );
    final stereo = ElectrocyclicStereoResult.solve(
      electrons: _selectedElectrons,
      geometry: _alkeneGeometry,
      isThermal: isThermal,
    );

    return [
      GlowCard(
        borderColor: colors.primary.withValues(alpha: 0.4),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reaction Parameters',
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<PericyclicType>(
              segments: const [
                ButtonSegment(
                  value: PericyclicType.electrocyclic,
                  label: Text('Electrocyclic', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: PericyclicType.cycloaddition,
                  label: Text('Cycloadd.', style: TextStyle(fontSize: 11)),
                ),
                ButtonSegment(
                  value: PericyclicType.sigmatropic,
                  label: Text('Sigmatropic', style: TextStyle(fontSize: 11)),
                ),
              ],
              selected: {_selectedType},
              onSelectionChanged: (set) {
                AppHaptics.selection();
                setState(() => _selectedType = set.first);
              },
            ),
            const SizedBox(height: 12),
            Text(
              'Total Participating Electrons (π + σ):',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in [2, 4, 6, 8])
                  ChoiceChip(
                    label: Text('$e e⁻ (${e % 4 == 0 ? '4n' : '4n+2'})'),
                    selected: _selectedElectrons == e,
                    onSelected: (_) {
                      AppHaptics.selection();
                      setState(() => _selectedElectrons = e);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Thermal (Δ)'),
                  selected: isThermal,
                  onSelected: (_) {
                    AppHaptics.selection();
                    setState(() => _selectedCondition = ReactionCondition.thermal);
                  },
                ),
                ChoiceChip(
                  label: const Text('Photochemical (hν)'),
                  selected: !isThermal,
                  onSelected: (_) {
                    AppHaptics.selection();
                    setState(
                      () => _selectedCondition = ReactionCondition.photochemical,
                    );
                  },
                ),
                ChoiceChip(
                  label: const Text('All suprafacial (a=0)'),
                  selected: _antarafacialCount == 0,
                  onSelected: (_) => setState(() => _antarafacialCount = 0),
                ),
                ChoiceChip(
                  label: const Text('1 antarafacial (a=1)'),
                  selected: _antarafacialCount == 1,
                  onSelected: (_) => setState(() => _antarafacialCount = 1),
                ),
              ],
            ),
            if (_selectedType == PericyclicType.electrocyclic) ...[
              const SizedBox(height: 12),
              Text(
                'Polyene Terminal Alkene Geometry:',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final g in AlkeneGeometry.values)
                    ChoiceChip(
                      label: Text(g.label),
                      selected: _alkeneGeometry == g,
                      onSelected: (_) => setState(() => _alkeneGeometry = g),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      GlowCard(
        borderColor: (wh.isSymmetryAllowed
                ? AppColors.adaptive(context, AppColors.statusSuccess)
                : colors.error)
            .withValues(alpha: 0.55),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  wh.isSymmetryAllowed
                      ? (wh.isGeometricallyFeasible
                          ? Icons.check_circle_rounded
                          : Icons.warning_amber_rounded)
                      : Icons.cancel_rounded,
                  color: wh.isSymmetryAllowed
                      ? (wh.isGeometricallyFeasible
                          ? AppColors.adaptive(context, AppColors.statusSuccess)
                          : colors.tertiary)
                      : colors.error,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Predicted Mode: ${prediction.allowedMode}',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildDetailRow(
              'Generalized W–H:',
              wh.summary,
              wh.isSymmetryAllowed
                  ? AppColors.adaptive(context, AppColors.statusSuccess)
                  : colors.error,
            ),
            const SizedBox(height: 6),
            _buildDetailRow(
              'TS Topology:',
              wh.topology,
              colors.onSurface,
            ),
            const SizedBox(height: 6),
            _buildDetailRow(
              'Feasibility Note:',
              wh.caveat,
              wh.isGeometricallyFeasible ? colors.primary : colors.tertiary,
            ),
            const SizedBox(height: 6),
            _buildDetailRow(
              'Active FMO:',
              prediction.homoState,
              colors.primary,
            ),
            if (_selectedType == PericyclicType.electrocyclic) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    ElectrocyclicRotationCanvas(
                      result: stereo,
                      progress: _rotationProgress,
                    ),
                    Slider(
                      value: _rotationProgress,
                      onChanged: (v) => setState(() => _rotationProgress = v),
                    ),
                    Text(
                      '${stereo.mnemonic}  ·  ${stereo.exampleOutcome}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Divider(color: colors.outlineVariant),
            const SizedBox(height: 6),
            ChemistryMarkdownView(
              text: prediction.stereochemistryExample,
              textStyle: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12.8,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildDielsAlderWorkbench(ColorScheme colors) {
    final da = DielsAlderFmoResult.analyze(
      diene: _dieneSub,
      dienophile: _dienophileSub,
    );
    return [
      GlowCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Diels–Alder FMO & Regioselectivity',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Diene Substituent (4π):',
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in DieneSubstituent.values)
                  ChoiceChip(
                    label: Text(d.label),
                    selected: _dieneSub == d,
                    onSelected: (_) => setState(() => _dieneSub = d),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Dienophile Substituent (2π):',
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in DienophileSubstituent.values)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: _dienophileSub == p,
                    onSelected: (_) => setState(() => _dienophileSub = p),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      GlowCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DielsAlderFmoCanvas(result: da),
            const SizedBox(height: 10),
            _buildDetailRow('Electron Demand:', da.demandType, colors.primary),
            const SizedBox(height: 6),
            _buildDetailRow('Controlling Pair:', da.dominantInteraction, colors.secondary),
            const SizedBox(height: 6),
            _buildDetailRow('Predicted Regioisomer:', da.regioisomer, colors.tertiary),
            const SizedBox(height: 6),
            _buildDetailRow('Relative Rate:', da.rateAssessment, colors.onSurface),
            const SizedBox(height: 6),
            _buildDetailRow(
              'Endo Rule:',
              da.endoPreferred
                  ? 'Kinetic ENDO favoured (secondary π* orbital overlap with dienophile EWG)'
                  : 'Minimal secondary orbital preference; sterics guide ratio',
              colors.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              da.coefficientSummary,
              style: TextStyle(
                fontSize: 12.6,
                height: 1.45,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildHuckelLab(ColorScheme colors) {
    final result = HuckelPolyeneResult.solve(
      carbons: _huckelCarbons,
      charge: _huckelCharge,
    );
    final selectedMo = _huckelSelectedMo.clamp(1, result.carbons);
    final level = result.levels[selectedMo - 1];
    return [
      GlowCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exact Hückel Linear Polyene MO Solver',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Conjugated Chain Length (N p-orbitals):',
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final n in [2, 3, 4, 5, 6, 8])
                  ChoiceChip(
                    label: Text('N=$n'),
                    selected: _huckelCarbons == n,
                    onSelected: (_) => setState(() {
                      _huckelCarbons = n;
                      final next = HuckelPolyeneResult.solve(
                        carbons: n,
                        charge: _huckelCharge,
                      );
                      _huckelSelectedMo = next.homoIndex ?? 1;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                for (final (lbl, q) in [('Cation (+1)', 1), ('Neutral (0)', 0), ('Anion (−1)', -1)])
                  ChoiceChip(
                    label: Text(lbl),
                    selected: _huckelCharge == q,
                    onSelected: (_) => setState(() {
                      _huckelCharge = q;
                      final next = HuckelPolyeneResult.solve(
                        carbons: _huckelCarbons,
                        charge: q,
                      );
                      _huckelSelectedMo = next.homoIndex ?? 1;
                    }),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      GlowCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${result.systemName}  ·  HOMO–LUMO gap = ${result.homoLumoGapBeta.toStringAsFixed(3)} |β|',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
            HuckelMoDiagramCanvas(
              result: result,
              selectedLevelIndex: selectedMo,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final lvl in result.levels)
                  ChoiceChip(
                    label: Text(
                      'Ψ${lvl.index}${lvl.isSomo ? ' (SOMO)' : (lvl.isHomo ? ' (HOMO)' : (lvl.isLumo ? ' (LUMO)' : ''))}',
                    ),
                    selected: selectedMo == lvl.index,
                    onSelected: (_) => setState(() => _huckelSelectedMo = lvl.index),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _buildDetailRow('Symmetry:', level.symmetryLabel, colors.onSurface),
            const SizedBox(height: 4),
            _buildDetailRow(
              'Terminal Phases:',
              level.terminalSamePhase
                  ? 'Same face (+/+) → Disrotatory closure allowed'
                  : 'Opposite face (+/−) → Conrotatory closure allowed',
              colors.primary,
            ),
          ],
        ),
      ),
    ];
  }

  // ----------------------------------------------------
  // 3. Woodward-Hoffmann Rules Tab (Expanded 12 Rules + Filter)
  // ----------------------------------------------------
  Widget _buildRulesTab() {
    final colors = Theme.of(context).colorScheme;
    final filtered = extendedSelectionRules
        .where(
          (r) =>
              _rulesFilter == 'All' ||
              r.reactionType.toLowerCase().contains(_rulesFilter.toLowerCase()),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dewar–Evans–Zimmerman Rule',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.primary,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Thermal allowed: (4q+2) electrons in Hückel TS (even antarafacial) OR 4r electrons in Möbius TS (odd antarafacial). Photochemical (hν) reverses the parity.',
                style: TextStyle(
                  fontSize: 12.2,
                  height: 1.4,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final f in ['All', 'Electrocyclic', 'Cycloaddition', 'Sigmatropic'])
              ChoiceChip(
                label: Text(f),
                selected: _rulesFilter == f,
                onSelected: (_) => setState(() => _rulesFilter = f),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final rule in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          rule.reactionType,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            rule.electronCount,
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildDetailRow(
                    'Thermal (Δ):',
                    rule.thermalMode,
                    AppColors.adaptive(context, AppColors.statusSuccess),
                  ),
                  const SizedBox(height: 6),
                  _buildDetailRow(
                    'Photochemical (hν):',
                    rule.photochemicalMode,
                    AppColors.adaptive(context, AppColors.accentCyan),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    rule.homoSymmetry,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 11.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ----------------------------------------------------
  // 4. MSc Reaction Classes Tab
  // ----------------------------------------------------
  Widget _buildClassesTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildClassCard(
          title: '1. Electrocyclic Reactions',
          subtitle: 'Reversible intramolecular cyclization of conjugated polyenes with formation of a single sigma bond.',
          bullets: [
            'Conrotatory: Both terminal lobes rotate in the SAME direction (clockwise/clockwise or counter/counter). Preserves C₂ symmetry.',
            'Disrotatory: Terminal lobes rotate in OPPOSITE directions (one clockwise, one counter). Preserves mirror plane m symmetry.',
            '4n Thermal: Conrotatory (e.g. trans,trans-2,4-hexadiene -> trans-cyclobutene).',
            '4n+2 Thermal: Disrotatory (e.g. trans,cis,trans-2,4,6-octatriene -> cis-cyclohexadiene).',
          ],
        ),
        const SizedBox(height: 12),
        _buildClassCard(
          title: '2. Cycloaddition Reactions',
          subtitle: 'Two or more unsaturated molecules combine to form a ring with conversion of pi bonds to sigma bonds.',
          bullets: [
            '[4s+2s] Diels-Alder: Diene (4 pi electrons) + Dienophile (2 pi electrons). Thermally allowed with suprafacial overlap.',
            'Endo Rule: Electron-withdrawing substituents on the dienophile point toward the developing diene double bond due to secondary orbital interaction.',
            '[2s+2s] Photochemical: Irradiation promotes an electron into pi*, allowing constructive suprafacial overlap to form cyclobutanes.',
          ],
          actionWidget: SpringPress(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: AppColors.adaptive(context, AppColors.accentCyan),
                ),
                foregroundColor: AppColors.adaptive(
                  context,
                  AppColors.accentCyan,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                AppHaptics.selection();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ReactionMechanismsScreen(
                      initialReactionId: 'diels_alder',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.auto_stories_rounded, size: 16),
              label: const Text(
                'View Diels-Alder Arrow Mechanism',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildClassCard(
          title: '3. Sigmatropic Rearrangements',
          subtitle: 'Migration of a sigma bond across a conjugated pi electron framework.',
          bullets: [
            '[3,3]-Cope: Rearrangement of 1,5-dienes via aromatic 6-electron chair-like transition state.',
            '[3,3]-Claisen: Rearrangement of allyl vinyl ethers to gamma,delta-unsaturated carbonyls with complete chirality transfer.',
            '[1,5]-Hydride Shifts: Suprafacial hydrogen migration with retention in (Z)-1,3-pentadienes.',
            '[1,3]-Carbon Shifts: Thermal shifts require antarafacial geometry with inversion of migrating group configuration.',
          ],
        ),
      ],
    );
  }

  Widget _buildClassCard({
    required String title,
    required String subtitle,
    required List<String> bullets,
    Widget? actionWidget,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.3,
            ),
          ),
          Divider(
            color: Theme.of(context).colorScheme.outlineVariant,
            height: 18,
          ),
          ...bullets.map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• ',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      b,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (actionWidget != null) ...[
            const SizedBox(height: 10),
            actionWidget,
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, Color valueColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: AppColors.readableText(context, valueColor),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
