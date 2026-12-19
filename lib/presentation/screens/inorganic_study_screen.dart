import 'package:flutter/material.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/inorganic_study.dart';
import '../../data/services/inorganic_curriculum.dart';
import '../../data/services/inorganic_intelligence.dart';
import '../../data/services/inorganic_progress_repository.dart';
import '../widgets/organic_study_background.dart';
import 'inorganic_lesson_screen.dart';
import 'periodic_table_panel.dart';
import 'spectroscopy_hub_screen.dart';

/// Flagship hub for Basics of Inorganic Chemistry (60 levels, basics → MSc).
/// Includes adaptive Weak-Spot Review and a live Smart Inorganic Workbench
/// (CFSE calculator, 18-electron counter, Wade's rules, and Point Groups).
class InorganicStudyScreen extends StatefulWidget {
  const InorganicStudyScreen({super.key, this.repository});

  final InorganicProgressRepository? repository;

  @override
  State<InorganicStudyScreen> createState() => _InorganicStudyScreenState();
}

class _InorganicStudyScreenState extends State<InorganicStudyScreen> {
  late final InorganicProgressRepository _repo =
      widget.repository ?? InorganicProgressRepository.hive();
  late InorganicProgress _progress = _repo.load();
  String? _error;

  // Smart Inorganic Workbench state
  int _toolTab = 0; // 0: CFSE, 1: 18e-, 2: Wade's, 3: Point Groups
  int _cfseD = 6;
  bool _cfseOct = true;
  bool _cfseStrong = false;
  int _selected18Preset = 0;
  int _selectedWadePreset = 0;

  @override
  void initState() {
    super.initState();
    _repo.accountChanges?.addListener(_accountChanged);
  }

  void _accountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _repo.accountChanges?.removeListener(_accountChanged);
    super.dispose();
  }

  Future<void> _openLevel(int number) async {
    await openInorganicLesson(
      context,
      _repo,
      _progress,
      inorganicLessons[number - 1],
    );
    if (mounted) setState(() => _progress = _repo.load());
  }

  void _about() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Basics of Inorganic Chemistry',
              style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '60 structured offline levels across 12 chapters take you step by step from quantum numbers, VSEPR, and periodicity all the way to Tanabe–Sugano diagrams, Marcus theory, Wade’s cluster rules, EPR, and ⁵⁷Fe Mössbauer reasoning.',
            ),
            const SizedBox(height: 10),
            const Text(
              'Confidence ratings feed your adaptive Weak-Spot Review banner automatically, while the built-in Smart Inorganic Workbench lets you calculate CFSE, 18-electron counts, Wade skeletal electron pairs, and point groups on the spot.',
            ),
            const SizedBox(height: 14),
            Text(
              '${_progress.xp} XP · ${_progress.activeSeconds ~/ 60} active minutes · Tier: ${_progress.masteryTier}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!_repo.currentAccount()) {
      return const Scaffold(
        body: Center(child: Text('Account changed. Reopen Inorganic Study Mode.')),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final weak = _progress.weakLessons;
    final resume = _progress.session;

    return ChemistrySectionBackground(
      theme: ChemistrySectionTheme.inorganic,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Inorganic Study Mode'),
          actions: [
            IconButton(
              tooltip: 'About this course',
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: _about,
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              children: [
                // Hero Progress Card
                LiquidGlassContainer(
                  enableBlur: false,
                  borderRadius: 28,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'MSc Track · ${_progress.masteryTier}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                          Text(
                            '${_progress.xp} XP',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Basics of Inorganic Chemistry',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Short adaptive lessons from quantum numbers to MSc coordination, organometallics & spectroscopy.',
                        style: TextStyle(fontSize: 13.5, color: colors.onSurfaceVariant, height: 1.4),
                      ),
                      const SizedBox(height: 18),
                      LinearProgressIndicator(
                        value: _progress.completed == 0 ? 0.025 : _progress.completed / 60,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text(
                            '${_progress.completed}/60 levels',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.local_fire_department_outlined, size: 17, color: colors.primary),
                              const SizedBox(width: 4),
                              Text('${_progress.streak(DateTime.now())} day streak'),
                            ],
                          ),
                          FilledButton.tonalIcon(
                            key: const ValueKey('inorganic-continue-btn'),
                            onPressed: () => _openLevel(resume?.lesson ?? _progress.nextLevel),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: Text(
                              resume != null
                                  ? 'Resume Level ${resume.lesson}'
                                  : 'Start Level ${_progress.nextLevel}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                // Quick Cross-Links to existing Inorganic tools in ChemBuddy
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('Periodic Table')),
                            body: const PeriodicTablePanel(),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.grid_view_rounded, size: 17),
                      label: const Text('Periodic Table'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(builder: (_) => const SpectroscopyHubScreen()),
                      ),
                      icon: const Icon(Icons.graphic_eq_rounded, size: 17),
                      label: const Text('Inorganic Spectroscopy'),
                    ),
                  ],
                ),

                // Adaptive Weak-Spot Review Banner
                if (weak.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  GlowCard(
                    borderRadius: 20,
                    backgroundColor: colors.tertiaryContainer.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.auto_awesome_rounded, color: colors.tertiary, size: 19),
                            const SizedBox(width: 8),
                            Text(
                              'Adaptive Weak-Spot Review',
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Flagged from missed checks or low confidence ratings — revisit for sharper retention.',
                          style: TextStyle(fontSize: 12.4, color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final n in weak.take(5))
                              ActionChip(
                                label: Text('L$n: ${inorganicLessons[n - 1].title}'),
                                onPressed: () => _openLevel(n),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 18),
                // Smart Inorganic Workbench (Live Calculators)
                _buildWorkbench(colors),

                const SizedBox(height: 20),
                Text(
                  'Today’s session length',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final length in StudyLength.values)
                      ChoiceChip(
                        label: Text('${length.minutes} min'),
                        selected: _progress.preferredMinutes == length.minutes,
                        onSelected: (_) async {
                          final old = _progress.preferredMinutes;
                          setState(() => _progress.preferredMinutes = length.minutes);
                          try {
                            await _repo.save(_progress);
                          } catch (_) {
                            if (mounted) {
                              setState(() {
                                _progress.preferredMinutes = old;
                                _error = 'Could not save preference.';
                              });
                            }
                          }
                        },
                      ),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: TextStyle(color: colors.error)),
                  ),

                const SizedBox(height: 16),
                Text(
                  '12 Chapters · Basics to MSc',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                for (var ch = 0; ch < 12; ch++) _chapterTile(ch, colors),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWorkbench(ColorScheme colors) {
    return GlowCard(
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology_rounded, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Smart Inorganic Workbench',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (idx, key, label) in [
                  (0, 'inorg-tab-cfse', 'CFSE & Spin'),
                  (1, 'inorg-tab-18e', '18e⁻ Rule'),
                  (2, 'inorg-tab-wade', 'Wade’s Rules'),
                  (3, 'inorg-tab-pg', 'Point Groups'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: ValueKey(key),
                      label: Text(label),
                      selected: _toolTab == idx,
                      onSelected: (_) {
                        AppHaptics.selection();
                        setState(() => _toolTab = idx);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_toolTab == 0) _buildCfseTool(colors),
          if (_toolTab == 1) _build18eTool(colors),
          if (_toolTab == 2) _buildWadeTool(colors),
          if (_toolTab == 3) _buildPointGroupTool(colors),
        ],
      ),
    );
  }

  Widget _buildCfseTool(ColorScheme colors) {
    final res = CfseCalculatorResult.compute(
      dElectrons: _cfseD,
      isOctahedral: _cfseOct,
      strongField: _cfseStrong,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Octahedral (Oh)'),
              selected: _cfseOct,
              onSelected: (_) => setState(() => _cfseOct = true),
            ),
            ChoiceChip(
              label: const Text('Tetrahedral (Td)'),
              selected: !_cfseOct,
              onSelected: (_) => setState(() => _cfseOct = false),
            ),
            if (_cfseOct) ...[
              ChoiceChip(
                label: const Text('Weak field (HS)'),
                selected: !_cfseStrong,
                onSelected: (_) => setState(() => _cfseStrong = false),
              ),
              ChoiceChip(
                label: const Text('Strong field (LS)'),
                selected: _cfseStrong,
                onSelected: (_) => setState(() => _cfseStrong = true),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text('d-electron count: d$_cfseD', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        Slider(
          value: _cfseD.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          label: 'd$_cfseD',
          onChanged: (v) => setState(() => _cfseD = v.round()),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Config: ${res.configuration}  ·  CFSE: ${res.cfseDelta.toStringAsFixed(1)} ${res.isOctahedral ? "Δ_o" : "Δ_t"} (${res.cfseDq.toStringAsFixed(0)} Dq)${res.pairingTerms > 0 ? " + ${res.pairingTerms}P" : ""}',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: colors.primary),
              ),
              const SizedBox(height: 4),
              Text(
                'Unpaired e⁻: ${res.unpairedElectrons}  ·  μ_so: ${res.spinOnlyBm.toStringAsFixed(2)} BM  ·  Jahn–Teller: ${res.jahnTeller}',
                style: const TextStyle(fontSize: 12.6, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                res.note,
                style: TextStyle(fontSize: 12.2, height: 1.38, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _build18eTool(ColorScheme colors) {
    final p = eighteenElectronPresets[_selected18Preset];
    final res = EighteenElectronResult.compute(
      metalGroup: p.metalGroup,
      charge: p.charge,
      twoElectronLigands: p.twoElectronLigands,
      oneElectronLigands: p.oneElectronLigands,
      cpLigands: p.cpLigands,
      mmBonds: p.mmBonds,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < eighteenElectronPresets.length; i++)
              ChoiceChip(
                label: Text(eighteenElectronPresets[i].formula, style: const TextStyle(fontSize: 11.5)),
                selected: _selected18Preset == i,
                onSelected: (_) => setState(() => _selected18Preset = i),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(res.verdict, style: TextStyle(fontWeight: FontWeight.w800, color: colors.primary)),
              const SizedBox(height: 4),
              Text(res.breakdown, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
              const SizedBox(height: 4),
              Text(p.contextNote, style: TextStyle(fontSize: 12.2, color: colors.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWadeTool(ColorScheme colors) {
    final p = wadePresets[_selectedWadePreset];
    final res = WadeClusterResult.classify(
      vertices: p.vertices,
      skeletalElectronPairs: p.skeletalElectronPairs,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < wadePresets.length; i++)
              ChoiceChip(
                label: Text(wadePresets[i].formula),
                selected: _selectedWadePreset == i,
                onSelected: (_) => setState(() => _selectedWadePreset = i),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${res.className}  ·  ${res.ruleFormula}',
                style: TextStyle(fontWeight: FontWeight.w800, color: colors.primary),
              ),
              const SizedBox(height: 4),
              Text('Geometry: ${res.parentPolyhedron}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.6)),
              const SizedBox(height: 4),
              Text(p.note, style: TextStyle(fontSize: 12.2, color: colors.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPointGroupTool(ColorScheme colors) {
    return Column(
      children: [
        for (final e in pointGroupReference)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      e.pointGroup,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.example, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.6)),
                        Text(
                          '${e.keyElements} · ${e.polar ? "Polar" : "Nonpolar"}${e.chiral ? " · Chiral" : ""}${e.mutualExclusion ? " · IR/Raman excl." : ""}',
                          style: TextStyle(fontSize: 11.4, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _chapterTile(int chapter, ColorScheme colors) {
    final lessons = inorganicLessons.skip(chapter * 5).take(5);
    final done = lessons.where((l) => _progress.scores.containsKey(l.number)).length;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GlowCard(
        padding: EdgeInsets.zero,
        borderRadius: 22,
        child: ExpansionTile(
          key: PageStorageKey('inorganic-chapter-$chapter'),
          initiallyExpanded: (_progress.nextLevel - 1) ~/ 5 == chapter,
          leading: CircleAvatar(
            child: done == 5 ? const Icon(Icons.check_rounded) : Text('${chapter + 1}'),
          ),
          title: Text(
            inorganicChapters[chapter],
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text('Levels ${chapter * 5 + 1}–${chapter * 5 + 5} · $done/5'),
          children: [
            for (final l in lessons)
              ListTile(
                key: ValueKey('inorg-level-${l.number}'),
                leading: Icon(
                  _progress.scores.containsKey(l.number)
                      ? Icons.check_circle_rounded
                      : _progress.unlocked(l.number)
                          ? Icons.play_circle_fill_rounded
                          : Icons.lock_outline_rounded,
                  color: _progress.scores.containsKey(l.number)
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
                title: Text('${l.number}. ${l.title}'),
                subtitle: Text(
                  _progress.scores.containsKey(l.number)
                      ? 'Best: ${_progress.scores[l.number]}/3'
                      : _progress.unlocked(l.number)
                          ? 'Ready'
                          : 'Complete level ${l.number - 1}',
                ),
                onTap: _progress.unlocked(l.number) ? () => _openLevel(l.number) : null,
              ),
          ],
        ),
      ),
    );
  }
}
