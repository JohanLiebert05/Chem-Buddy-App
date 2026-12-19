import 'package:flutter/material.dart';

import '../../data/services/curious_catalog.dart';
import '../widgets/curious_motion_playground.dart';
import 'curious_topic_screen.dart';
import 'exam_intelligence_screen.dart';
import 'intuition_lab_screen.dart';
import 'newsletter_screen.dart';
import 'inorganic_study_screen.dart';
import '../../data/models/inorganic_study.dart';
import '../../data/services/inorganic_progress_repository.dart';

import '../../core/widgets/glow_card.dart';
import '../widgets/organic_study_background.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/organic_study.dart';
import '../../data/services/organic_curriculum.dart';
import '../../data/services/organic_progress_repository.dart';
import 'organic_lesson_screen.dart';

/// Home and Library share these entry points; each opens its own destination.
class OrganicStudyEntrypoints extends StatefulWidget {
  const OrganicStudyEntrypoints({
    super.key,
    this.onlyCurious,
    this.repository,
    this.inorganicRepository,
  });
  final bool? onlyCurious;
  final OrganicProgressRepository? repository;
  final InorganicProgressRepository? inorganicRepository;
  @override
  State<OrganicStudyEntrypoints> createState() =>
      _OrganicStudyEntrypointsState();
}

class _OrganicStudyEntrypointsState extends State<OrganicStudyEntrypoints> {
  late final OrganicProgressRepository _repo =
      widget.repository ?? OrganicProgressRepository.hive();
  late final InorganicProgressRepository _inorgRepo = _resolveInorgRepo();
  late OrganicProgress _progress = _repo.load();
  late InorganicProgress _inorgProgress = _inorgRepo.load();

  InorganicProgressRepository _resolveInorgRepo() {
    if (widget.inorganicRepository != null) return widget.inorganicRepository!;
    try {
      return InorganicProgressRepository.hive();
    } catch (_) {
      return InorganicProgressRepository(
        read: () => null,
        write: (_) async {},
      );
    }
  }

  @override
  void initState() {
    super.initState();
    OrganicProgressRepository.completions.addListener(_reload);
    InorganicProgressRepository.completions.addListener(_reload);
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _progress = _repo.load();
        _inorgProgress = _inorgRepo.load();
      });
    }
  }

  @override
  void dispose() {
    OrganicProgressRepository.completions.removeListener(_reload);
    InorganicProgressRepository.completions.removeListener(_reload);
    super.dispose();
  }

  Future<void> _openInorganic() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => InorganicStudyScreen(repository: _inorgRepo),
      ),
    );
    if (mounted) setState(() => _inorgProgress = _inorgRepo.load());
  }

  Future<void> _open(bool curious) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => curious
            ? CuriousScreen(repository: _repo)
            : StudyModeScreen(repository: _repo),
      ),
    );
    if (mounted) setState(() => _progress = _repo.load());
  }

  Future<void> _openIntuitionLab() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const IntuitionLabScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final streak = _progress.streak(DateTime.now());
    final fraction = (_progress.completed / 60).clamp(0.0, 1.0);
    return Column(
      children: [
        if (widget.onlyCurious != true)
          GlowCard(
            borderRadius: 24,
            backgroundColor: colors.surfaceContainerLow,
            onTap: () => _open(false),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 14,
                              color: colors.onSecondaryContainer,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Study Mode',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Text(
                              '5–20 min · offline',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Basics of Organic Chemistry',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Short lessons, worked examples and a calm place to practise.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: fraction == 0 ? 0.03 : fraction,
                    minHeight: 5,
                    backgroundColor: colors.surfaceContainerHighest,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_progress.completed} of 60 levels · $streak day streak',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        if (widget.onlyCurious != true) ...[
          const SizedBox(height: 10),
          GlowCard(
            key: const ValueKey('home-inorganic-study-card'),
            borderRadius: 24,
            backgroundColor: colors.surfaceContainerLow,
            onTap: _openInorganic,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.hexagon_outlined,
                              size: 14,
                              color: colors.onPrimaryContainer,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'MSc Track · ${_inorgProgress.masteryTier}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Text(
                              'Smart tools · offline',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Basics of Inorganic Chemistry',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'From quantum numbers & VSEPR to CFT, Wade’s rules, EPR & Mössbauer.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _inorgProgress.completed == 0
                        ? 0.03
                        : (_inorgProgress.completed / 60).clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: colors.surfaceContainerHighest,
                    color: colors.tertiary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_inorgProgress.completed} of 60 levels · ${_inorgProgress.streak(DateTime.now())} day streak',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (widget.onlyCurious == null) const SizedBox(height: 10),
        if (widget.onlyCurious != false)
          GlowCard(
            borderRadius: 22,
            onTap: () => _open(true),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 20,
                    color: colors.onTertiaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Curious',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '60 visual questions · scrub smooth orbital & conformational motion.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        if (widget.onlyCurious == null) ...[
          const SizedBox(height: 10),
          GlowCard(
            key: const ValueKey('home-intuition-lab-card'),
            borderRadius: 22,
            onTap: _openIntuitionLab,
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.bolt_rounded,
                    size: 20,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Intuition Lab',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.secondaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'What Happens Next?',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: colors.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Predict the reaction or bench outcome, then run the interactive micro-simulation.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GlowCard(
            key: const ValueKey('home-newsletter-card'),
            borderRadius: 22,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const NewsletterScreen()),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.newspaper_rounded,
                    size: 20,
                    color: colors.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Newsletter',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.tertiaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'World · CURIOUS · India',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: colors.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Chemistry discoveries from trusted sources & deep-read science stories.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GlowCard(
            key: const ValueKey('home-exam-intelligence-card'),
            borderRadius: 22,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const ExamIntelligenceScreen()),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.auto_graph_rounded,
                    size: 20,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Exam Intelligence',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.secondaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'PYQ Predictor · PDF Papers',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: colors.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Upload past papers, uncover recurring topics & generate downloadable exam PDFs.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class StudyModeScreen extends StatefulWidget {
  const StudyModeScreen({super.key, this.repository});
  final OrganicProgressRepository? repository;
  @override
  State<StudyModeScreen> createState() => _StudyModeScreenState();
}

class _StudyModeScreenState extends State<StudyModeScreen> {
  late final OrganicProgressRepository _repo =
      widget.repository ?? OrganicProgressRepository.hive();
  late OrganicProgress _progress = _repo.load();
  String? _error;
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

  Future<void> _open(int number, {bool curious = false}) async {
    await openOrganicLesson(
      context,
      _repo,
      _progress,
      organicLessons[number - 1],
      curious: curious,
    );
    if (mounted) setState(() => _progress = _repo.load());
  }

  void _about() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'A small daily practice',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            const Text(
              '60 levels, grouped into 12 chapters. Aim for one level a day over two months, or move at your own pace.',
            ),
            const SizedBox(height: 12),
            const Text(
              'Five minutes gives you three minutes to learn and two to practise. Longer sessions add worked examples, advanced connections and time to explain your reasoning.',
            ),
            const SizedBox(height: 12),
            const Text(
              'This is a foundation-to-MSc bridge. Continue with your university syllabus and longer problems; finishing a short course does not guarantee exam mastery.',
            ),
            const SizedBox(height: 12),
            const Text(
              'Lessons and diagrams work offline. Progress is saved on this device, separately for each account. Two of three correct checks unlock the next level. Replays improve your best score without repeatedly awarding XP.',
            ),
            const SizedBox(height: 20),
            Text(
              '${_progress.xp} XP · ${_progress.activeSeconds ~/ 60} active minutes',
            ),
          ],
        ),
      ),
    ),
  );
  Widget _chapter(int chapter) {
    final lessons = organicLessons.skip(chapter * 5).take(5);
    final done = lessons
        .where((l) => _progress.scores.containsKey(l.number))
        .length;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlowCard(
        padding: EdgeInsets.zero,
        borderRadius: 24,
        child: ExpansionTile(
          key: PageStorageKey('organic-chapter-$chapter'),
          initiallyExpanded: (_progress.nextLevel - 1) ~/ 5 == chapter,
          leading: CircleAvatar(
            child: done == 5 ? const Icon(Icons.check) : Text('${chapter + 1}'),
          ),
          title: Text(
            organicChapters[chapter],
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            'Levels ${chapter * 5 + 1}–${chapter * 5 + 5} · $done/5',
          ),
          children: [
            for (final lesson in lessons)
              ListTile(
                key: ValueKey('level-${lesson.number}'),
                leading: Icon(
                  _progress.scores.containsKey(lesson.number)
                      ? Icons.check_circle_rounded
                      : _progress.unlocked(lesson.number)
                      ? Icons.play_circle_fill_rounded
                      : Icons.lock_outline_rounded,
                  color: _progress.scores.containsKey(lesson.number)
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
                title: Text('${lesson.number}. ${lesson.title}'),
                subtitle: Text(
                  _progress.scores.containsKey(lesson.number)
                      ? 'Best: ${_progress.scores[lesson.number]}/3'
                      : _progress.unlocked(lesson.number)
                      ? 'Ready'
                      : 'Complete level ${lesson.number - 1}',
                ),
                onTap: _progress.unlocked(lesson.number)
                    ? () => _open(lesson.number)
                    : null,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_repo.currentAccount()) {
      return const Scaffold(
        body: Center(child: Text('Account changed. Reopen Study Mode.')),
      );
    }
    final resume = _progress.session != null && !_progress.session!.curious;
    return OrganicStudyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Study Mode'),
          actions: [
            IconButton(
              tooltip: 'About this course',
              onPressed: _about,
              icon: const Icon(Icons.info_outline),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            LiquidGlassContainer(
              enableBlur: false,
              borderRadius: 28,
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Basics of Organic Chemistry',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  const Text('From the first bond to advanced reasoning.'),
                  const SizedBox(height: 20),
                  LinearProgressIndicator(
                    value: _progress.completed / 60,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 18,
                    runSpacing: 8,
                    children: [
                      Text('${_progress.completed}/60 levels'),
                      _Stat(
                        Icons.local_fire_department_outlined,
                        '${_progress.streak(DateTime.now())} day streak',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Today’s session',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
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
                      setState(
                        () => _progress.preferredMinutes = length.minutes,
                      );
                      try {
                        await _repo.save(_progress);
                      } catch (_) {
                        if (mounted) {
                          setState(() {
                            _progress.preferredMinutes = old;
                            _error = 'Could not save your session preference. Try again.';
                          });
                        }
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${(_progress.preferredMinutes * .6).round()} min explanation + ${(_progress.preferredMinutes * .4).round()} min practice',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_progress.nextClue.isNotEmpty) ...[
              const SizedBox(height: 20),
              GlowCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'A note from last time',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(_progress.nextClue),
                  ],
                ),
              ),
            ],
            if (_progress.session?.curious == true)
              TextButton.icon(
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Continue saved discovery'),
                onPressed: () =>
                    _open(_progress.session!.lesson, curious: true),
              ),
            const SizedBox(height: 26),
            Text('Your journey', style: Theme.of(context).textTheme.titleLarge),
            for (var chapter = 0; chapter < 12; chapter++) _chapter(chapter),
            if (_progress.mistakes.values.any((v) => v.isNotEmpty)) ...[
              const SizedBox(height: 26),
              Text(
                'Worth another look',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final e in _progress.mistakes.entries.where(
                (e) => e.value.isNotEmpty,
              ))
                ListTile(
                  leading: const Icon(Icons.refresh_rounded),
                  title: Text(organicLessons[int.parse(e.key) - 1].title),
                  subtitle: Text(
                    '${e.value.length} check${e.value.length == 1 ? '' : 's'} to revisit',
                  ),
                  onTap: () => _open(int.parse(e.key)),
                ),
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton.icon(
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                resume
                    ? 'Continue level ${_progress.session!.lesson}'
                    : _progress.completed == 60
                    ? 'Revisit the final level'
                    : 'Start level ${_progress.nextLevel}',
              ),
              onPressed: () => _open(
                resume ? _progress.session!.lesson : _progress.nextLevel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label);
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 5),
      Flexible(child: Text(label)),
    ],
  );
}

// Course IDs remain stable; Curious now has its own 60-question catalogue.
const curiousLevels = [31, 8, 32, 30, 33, 20, 17, 43, 48, 52, 53, 58];

class CuriousScreen extends StatefulWidget {
  const CuriousScreen({super.key, this.repository});
  final OrganicProgressRepository? repository;
  @override
  State<CuriousScreen> createState() => _CuriousScreenState();
}

class _CuriousScreenState extends State<CuriousScreen> {
  late final OrganicProgressRepository _repo =
      widget.repository ?? OrganicProgressRepository.hive();
  late OrganicProgress _progress = _repo.load();
  final _surprises = CuriousSurprises();
  String _theme = 'All';
  @override
  void initState() {
    super.initState();
    _repo.accountChanges?.addListener(_accountChanged);
  }

  void _accountChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _repo.accountChanges?.removeListener(_accountChanged);
    super.dispose();
  }

  Future<void> _open(CuriousTopic topic, {bool online = false}) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CuriousTopicScreen(
          topic: topic,
          repository: _repo,
          exploreOnOpen: online,
        ),
      ),
    );
    if (mounted) {
      setState(() => _progress = _repo.load());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_repo.currentAccount()) {
      return const Scaffold(
        body: Center(child: Text('Account changed. Reopen Curious.')),
      );
    }
    final topics = curiousTopics
        .where((t) => _theme == 'All' || t.theme == _theme)
        .toList();
    final themes = ['All', ...curiousTopics.map((t) => t.theme).toSet()];
    return OrganicStudyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Curious'),
          actions: [
            IconButton(
              tooltip: 'Open Intuition Lab',
              icon: const Icon(Icons.bolt_rounded),
              onPressed: () {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const IntuitionLabScreen(),
                  ),
                );
              },
            ),
          ],
        ),
        body: ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: topics.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pick a question.',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '60 interactive motion questions. Scrub orbitals, chair flips and electron flow.',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Choose a theme',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final theme in themes)
                        ChoiceChip(
                          label: Text(theme),
                          selected: _theme == theme,
                          onSelected: (_) => setState(() => _theme = theme),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        key: const ValueKey('curious-surprise'),
                        icon: const Icon(Icons.shuffle_rounded),
                        label: const Text('Surprise me'),
                        onPressed: () => _open(_surprises.next(topics)),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('curious-new-online'),
                        icon: const Icon(Icons.auto_awesome_outlined),
                        label: const Text('New discovery · online'),
                        onPressed: () =>
                            _open(_surprises.next(topics), online: true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('${topics.length} questions · offline motion collection'),
                  const SizedBox(height: 4),
                  const Text(
                    'Surprise me works offline. New discovery adds an online explanation and uses your AI allowance.',
                  ),
                  if (_progress.session?.curious == true)
                    TextButton.icon(
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Resume discovery'),
                      onPressed: () async {
                        await openOrganicLesson(
                          context,
                          _repo,
                          _progress,
                          organicLessons[_progress.session!.lesson - 1],
                          curious: true,
                        );
                        if (mounted) {
                          setState(() => _progress = _repo.load());
                        }
                      },
                    ),
                ],
              );
            }
            final topic = topics[index - 1];
            final colors = Theme.of(context).colorScheme;
            final motionBadge = CuriousMotionPlayground.badgeFor(topic.diagram);
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: GlowCard(
                borderRadius: 28,
                onTap: () => _open(topic),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.motion_photos_on_rounded,
                              size: 18,
                              color: colors.tertiary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                topic.theme,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer.withValues(
                              alpha: 0.72,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            motionBadge,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      topic.question,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'With ${topic.molecule.commonName.toLowerCase()} · interactive motion & structure',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.play_circle_outline_rounded,
                          size: 20,
                          color: colors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

Future<void> openOrganicLesson(
  BuildContext context,
  OrganicProgressRepository repository,
  OrganicProgress progress,
  OrganicLesson lesson, {
  bool curious = false,
}) async {
  if (!repository.currentAccount()) return;
  var session = progress.session;
  if (session != null &&
      (session.lesson != lesson.number || session.curious != curious)) {
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('A session is already saved'),
        content: const Text(
          'Starting this lesson replaces the unfinished session. Completed levels, streaks and best scores are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep saved session'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Start this lesson'),
          ),
        ],
      ),
    );
    if (replace != true || !context.mounted) return;
    session = null;
  }
  if (!curious && !progress.unlocked(lesson.number)) return;
  final previous = progress.session;
  session ??= OrganicSession(
    lesson: lesson.number,
    minutes: curious ? 10 : progress.preferredMinutes,
    curious: curious,
  );
  progress.session = session;
  try {
    await repository.save(progress);
  } catch (_) {
    progress.session = previous;
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Please try again.')),
      );
    }
    return;
  }
  if (!context.mounted) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => OrganicLessonScreen(
        repository: repository,
        progress: progress,
        session: session!,
        lesson: lesson,
      ),
    ),
  );
}
