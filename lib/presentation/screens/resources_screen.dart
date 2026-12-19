import '../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/models.dart';
import '../../data/models/pdf_study_models.dart';
import '../../data/models/reaction_models.dart';
import '../../data/services/reaction_mechanism_service.dart';
import '../providers/app_providers.dart';
import '../widgets/reaction_mechanisms_card.dart';
import 'chemistry_toolkit_screen.dart';
import 'compound_library_screen.dart';
import 'peptide_library_screen.dart';
import 'exam_mode_screen.dart';
import 'organic_reaction_predictor_screen.dart';
import 'pdf_library_screen.dart';
import 'periodic_table_panel.dart';
import 'pubchem_lookup_screen.dart';
import 'pdf_quiz_screen.dart';
import 'pdf_reader_screen.dart';
import 'pericyclic_hub_screen.dart';
import 'predict_important_questions_screen.dart';
import 'reaction_mechanism_screen.dart';
import 'smart_flashcards_generate_screen.dart';
import 'smart_flashcards_hub.dart';
import 'spectroscopy_hub_screen.dart';
import 'syllabus_browser_screen.dart';
import 'study_mode_screen.dart';
import 'intuition_lab_screen.dart';
import 'newsletter_screen.dart';
import 'inorganic_study_screen.dart';
import '../../data/services/intuition_lab_catalog.dart';
import '../../data/services/newsletter_curious_catalog.dart';

enum LibrarySection {
  study('Study Mode', Icons.school_outlined, '60 organic levels · saved progress & streaks'),
  inorganicStudy('Inorganic Track', Icons.hexagon_outlined, '60 inorganic levels · basics to MSc + smart tools'),
  curious('Curious', Icons.lightbulb_outline_rounded, 'Questions worth exploring · interactive motion labs'),
  intuition('Intuition Lab', Icons.bolt_rounded, 'What happens next? · interactive micro-experiments'),
  newsletter('Newsletter', Icons.newspaper_rounded, 'World news, 18 CURIOUS reads & Indian journals'),
  pdfs(
    'PDFs',
    Icons.picture_as_pdf_outlined,
    'Textbooks, research papers & notes',
  ),
  periodicTable(
    'Periodic Table',
    Icons.grid_view_outlined,
    'Explore element families, trends & states',
  ),
  compounds(
    'Compound Names',
    Icons.bubble_chart_outlined,
    'Common names, formulas & 2D structures',
  ),
  reactions(
    'Reactions',
    Icons.science_outlined,
    'Curated mechanisms & vector diagrams',
  ),
  flashcards(
    'Flashcards',
    Icons.style_outlined,
    'Active recall decks & spaced repetition',
  ),
  quizzes(
    'Quizzes',
    Icons.quiz_outlined,
    'Topic mastery & exam practice papers',
  ),
  tools(
    'Tools',
    Icons.calculate_outlined,
    'Calculators, spectroscopy & solvers',
  ),
  notes(
    'Notes & Deadlines',
    Icons.note_alt_outlined,
    'Personal notes, seminars & test dates',
  );

  const LibrarySection(this.title, this.icon, this.description);
  final String title;
  final IconData icon;
  final String description;
}

class ResourcesScreen extends ConsumerStatefulWidget {
  const ResourcesScreen({super.key});

  @override
  ConsumerState<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends ConsumerState<ResourcesScreen> {
  LibrarySection _currentSection = LibrarySection.pdfs;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final q = _searchController.text.trim();
      if (q != _searchQuery) {
        setState(() => _searchQuery = q);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showSectionPicker(BuildContext context) {
    AppHaptics.selection();
    final state = ref.read(appControllerProvider);
    final repo = ref.read(chemRepositoryProvider);

    int totalQuizzes = 0;
    for (final pdf in state.pdfs) {
      totalQuizzes += repo.getPdfQuizzes(pdf.id).length;
    }

    final pdfCount = state.pdfs.length;
    final reactionCount = ReactionMechanismService.instance.mechanisms.length;
    final noteCount = state.notes.length + state.events.length;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          child: LiquidGlassContainer(
            enableBlur: true,
            blurSigma: 20,
            borderRadius: 0,
            customBorderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow
                .withValues(alpha: 0.94),
            borderColor: Theme.of(
              context,
            ).colorScheme.outlineVariant.withValues(alpha: 0.45),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.outlineVariant.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Library Sections',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                        letterSpacing: 0.3,
                      ),
                    ),
                    SpringPress(
                      child: IconButton(
                        icon: Icon(
                          Icons.close,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: LibrarySection.values.map((section) {
                  final isSelected = _currentSection == section;
                  String countStr;
                  switch (section) {
                    case LibrarySection.study:
                      countStr = '60 Levels';
                      break;
                    case LibrarySection.inorganicStudy:
                      countStr = '60 Levels';
                      break;
                    case LibrarySection.curious:
                      countStr = '60 Questions';
                      break;
                    case LibrarySection.intuition:
                      countStr = '${intuitionExperiments.length} Labs';
                      break;
                    case LibrarySection.newsletter:
                      countStr = '${curiousReads.length} Reads';
                      break;
                    case LibrarySection.pdfs:
                      countStr = '$pdfCount';
                      break;
                    case LibrarySection.periodicTable:
                      countStr = '118 Elements';
                      break;
                    case LibrarySection.compounds:
                      countStr = 'Reference';
                      break;
                    case LibrarySection.reactions:
                      countStr = '$reactionCount';
                      break;
                    case LibrarySection.flashcards:
                      countStr = 'Active';
                      break;
                    case LibrarySection.quizzes:
                      countStr = totalQuizzes > 0 ? '$totalQuizzes' : 'Papers';
                      break;
                    case LibrarySection.tools:
                      countStr = '16 Tools';
                      break;
                    case LibrarySection.notes:
                      countStr = '$noteCount';
                      break;
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: SpringPress(
                      child: InkWell(
                        onTap: () {
                          AppHaptics.selection();
                          setState(() => _currentSection = section);
                          Navigator.pop(ctx);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Theme.of(context).colorScheme.primary
                                      .withValues(alpha: 0.25)
                                : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHigh
                                      .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                section.icon,
                                size: 20,
                                color: isSelected
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      section.title,
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        fontSize: 14,
                                        color: isSelected
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                    ),
                                    Text(
                                      section.description,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Theme.of(context).colorScheme.primary
                                            .withValues(alpha: 0.4)
                                      : Theme.of(context)
                                            .colorScheme
                                            .surfaceContainerHigh,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  countStr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                isSelected
                                    ? Icons.check_circle_rounded
                                    : Icons.chevron_right,
                                size: 18,
                                color: isSelected
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final colors = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
      children: [
        // 1. Editorial Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Library',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'MSc Chemistry reference & coursework',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: 'Library sections',
              button: true,
              child: SpringPress(
                child: IconButton.filledTonal(
                  tooltip: 'All sections',
                  style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceContainer,
                    foregroundColor: colors.onSurface,
                    minimumSize: const Size(42, 42),
                  ),
                  onPressed: () => _showSectionPicker(context),
                  icon: const Icon(Icons.tune_rounded, size: 20),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // 2. Pill Search Field (iOS / Pixel Search Bar)
        TextField(
          controller: _searchController,
          style: TextStyle(
            fontSize: 14,
            color: colors.onSurface,
          ),
          decoration: InputDecoration(
            hintText: 'Search PDFs, reactions, flashcards, tools…',
            hintStyle: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13.5,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: colors.onSurfaceVariant,
              size: 20,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? SpringPress(
                    child: IconButton(
                      icon: Icon(
                        Icons.cancel_rounded,
                        color: colors.onSurfaceVariant,
                        size: 18,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
                  )
                : null,
            filled: true,
            fillColor: colors.surfaceContainer,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide(
                color: colors.primary.withValues(alpha: 0.6),
                width: 1.3,
              ),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // 3. Search Results or Section Content
        if (_searchQuery.isNotEmpty)
          _buildGlobalSearchResults(context, state)
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: LibrarySection.values.map((section) {
                final isSel = _currentSection == section;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SpringPress(
                    child: Material(
                      color: isSel
                          ? colors.secondaryContainer
                          : colors.surfaceContainer,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          if (!isSel) {
                            AppHaptics.selection();
                            setState(() => _currentSection = section);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                section.icon,
                                size: 16,
                                color: isSel
                                    ? colors.onSecondaryContainer
                                    : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                section.title,
                                style: TextStyle(
                                  color: isSel
                                      ? colors.onSecondaryContainer
                                      : colors.onSurfaceVariant,
                                  fontWeight: isSel
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Main Section Content
          if (_currentSection == LibrarySection.study)
            const OrganicStudyEntrypoints(onlyCurious:false)
          else if (_currentSection == LibrarySection.inorganicStudy)
            LiquidGlassContainer(
              enableBlur: false,
              borderRadius: 28,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.hexagon_outlined,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Basics of Inorganic Chemistry',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '60 levels · 12 chapters · CFSE, 18e⁻, Wade & Point Groups',
                              style: TextStyle(
                                fontSize: 12.2,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(builder: (_) => const InorganicStudyScreen()),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Open Inorganic Study Mode'),
                  ),
                ],
              ),
            )
          else if (_currentSection == LibrarySection.curious)
            const OrganicStudyEntrypoints(onlyCurious:true)
          else if (_currentSection == LibrarySection.intuition)
            LiquidGlassContainer(
              enableBlur: false,
              borderRadius: 28,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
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
                          color: colors.onPrimaryContainer,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'What Happens Next? · Intuition Lab',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${intuitionExperiments.length} motion-driven micro-experiments across bench tests, NMR D₂O shakes, stereoelectronic locks and chemoselectivity duels.',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.42,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SpringPress(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Launch Intuition Lab'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const IntuitionLabScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (_currentSection == LibrarySection.newsletter)
            LiquidGlassContainer(
              enableBlur: false,
              borderRadius: 28,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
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
                          color: colors.onSecondaryContainer,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'ChemBuddy Newsletter',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Chemistry Around the World from credible publishers plus ${curiousReads.length} original CURIOUS deep reads with chemical perspectives, formulas, and references.',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.42,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SpringPress(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.menu_book_rounded),
                      label: const Text('Open Newsletter'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const NewsletterScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (_currentSection == LibrarySection.pdfs)
            const PdfLibraryScreen(embedded: true)
          else if (_currentSection == LibrarySection.periodicTable) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.science_outlined),
                title: const Text('PubChem Compound Lookup'),
                subtitle: const Text('Search compound structures and properties'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PubChemLookupScreen(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const PeriodicTablePanel(),
          ] else if (_currentSection == LibrarySection.compounds)
            LiquidGlassContainer(
              borderRadius: 28,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Compound reference',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Find common names, synonyms, formulas and 2D diagrams. '
                    'Search PubChem for compounds beyond the offline catalog.',
                  ),
                  const SizedBox(height: 12),
                  SpringPress(
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.bubble_chart_outlined),
                      label: const Text('Open Compound Names'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const CompoundLibraryScreen(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SpringPress(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.hub_outlined),
                      label: const Text('Browse Peptide Structures'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PeptideLibraryScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (_currentSection == LibrarySection.reactions)
            const _ReactionLibrarySection()
          else if (_currentSection == LibrarySection.flashcards)
            const SmartFlashcardsHub()
          else if (_currentSection == LibrarySection.quizzes)
            const _QuizzesAndMasteryTab()
          else if (_currentSection == LibrarySection.tools)
            const _SmartToolsHub()
          else if (_currentSection == LibrarySection.notes)
            _NotesTab(state: state),
        ],
      ],
    );
  }

  // ==========================================
  // GLOBAL SEARCH (Deterministic, no AI cost)
  // ==========================================
  Widget _buildGlobalSearchResults(BuildContext context, AppState state) {
    final query = _searchQuery.toLowerCase();

    // 1. Filter Reactions
    final matchedReactions = ReactionMechanismService.instance.mechanisms.where(
      (m) {
        return m.name.toLowerCase().contains(query) ||
            m.summary.toLowerCase().contains(query) ||
            m.aliases.any((a) => a.toLowerCase().contains(query));
      },
    ).toList();

    // 2. Filter PDFs
    final matchedPdfs = state.pdfs.where((p) {
      return p.displayName.toLowerCase().contains(query) ||
          p.filename.toLowerCase().contains(query);
    }).toList();

    // 3. Filter Tools
    final toolsCatalog = [
      ('Molar Mass & Chemical Names', 'Calculations', Icons.scale, 0),
      ('Molarity & Normality Calculator', 'Calculations', Icons.water_drop, 0),
      ('Dilution Calculator (M1V1 = M2V2)', 'Calculations', Icons.opacity, 0),
      ('pH & Buffer Calculator', 'Acid-Base', Icons.science, 1),
      (
        'Gibbs Free Energy & Thermo',
        'Thermodynamics',
        Icons.local_fire_department,
        2,
      ),
      ('Arrhenius Kinetics (Ea)', 'Kinetics', Icons.speed, 2),
      ('Beer-Lambert & Spectroscopy', 'Spectroscopy', Icons.lightbulb, 3),
      ('Nernst Equation & Cell Potential', 'Electrochem', Icons.bolt, 4),
      (
        'Degree of Unsaturation (DBE / IHD)',
        'Spectroscopy',
        Icons.calculate,
        -1,
      ),
      ('Spectroscopy Structure Solver', 'Spectroscopy', Icons.analytics, -1),
      (
        'Pericyclic Reactions & FMO Analysis',
        'Advanced Organic',
        Icons.autorenew,
        -2,
      ),
      ('University Important PYQ Predictor', 'Exams', Icons.psychology, -3),
      ('MSc University Syllabus Browser', 'Curriculum', Icons.menu_book, -4),
    ];
    final matchedTools = toolsCatalog.where((t) {
      return t.$1.toLowerCase().contains(query) ||
          t.$2.toLowerCase().contains(query);
    }).toList();

    // 4. Filter Notes
    final matchedNotes = state.notes.where((n) {
      return n.title.toLowerCase().contains(query) ||
          n.body.toLowerCase().contains(query);
    }).toList();

    final hasAny =
        matchedReactions.isNotEmpty ||
        matchedPdfs.isNotEmpty ||
        matchedTools.isNotEmpty ||
        matchedNotes.isNotEmpty;

    if (!hasAny) {
      return GlowCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Column(
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 40,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'No matches found for "$_searchQuery"',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Try searching for a reaction name (e.g. "Beckmann"), formula ("C6H6"), tool ("DBE"), or topic.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Search Results (${matchedReactions.length + matchedPdfs.length + matchedTools.length + matchedNotes.length})',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),

        // Reactions
        if (matchedReactions.isNotEmpty) ...[
          const _SearchResultHeader(
            title: 'Reactions',
            icon: Icons.science_outlined,
          ),
          ...matchedReactions.map(
            (r) => _SearchResultTile(
              title: r.name,
              subtitle: r.summary,
              badge: 'REACTION',
              badgeColor: Theme.of(context).colorScheme.primary,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ReactionMechanismsScreen(initialReactionId: r.id),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Tools
        if (matchedTools.isNotEmpty) ...[
          const _SearchResultHeader(
            title: 'Tools & Solvers',
            icon: Icons.calculate_outlined,
          ),
          ...matchedTools.map(
            (t) => _SearchResultTile(
              title: t.$1,
              subtitle: t.$2,
              badge: 'TOOL',
              badgeColor: AppColors.adaptive(context, AppColors.accentCyan),
              onTap: () {
                if (t.$4 == -1) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SpectroscopyHubScreen(),
                    ),
                  );
                } else if (t.$4 == -2) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PericyclicHubScreen(),
                    ),
                  );
                } else if (t.$4 == -3) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PredictImportantQuestionsScreen(),
                    ),
                  );
                } else if (t.$4 == -4) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SyllabusBrowserScreen(),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ChemistryToolkitScreen(initialCategory: t.$4),
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 12),
        ],

        // PDFs
        if (matchedPdfs.isNotEmpty) ...[
          const _SearchResultHeader(
            title: 'PDF Documents',
            icon: Icons.picture_as_pdf_outlined,
          ),
          ...matchedPdfs.map(
            (p) => _SearchResultTile(
              title: p.displayName,
              subtitle:
                  'Added ${DateFormat("d MMM yyyy").format(p.dateAdded)} · ${(p.fileSize / (1024 * 1024)).toStringAsFixed(1)} MB',
              badge: 'PDF',
              badgeColor: AppColors.adaptive(context, AppColors.accentGold),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PdfReaderScreen(doc: p)),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Notes
        if (matchedNotes.isNotEmpty) ...[
          const _SearchResultHeader(
            title: 'Notes',
            icon: Icons.menu_book_outlined,
          ),
          ...matchedNotes.map(
            (n) => _SearchResultTile(
              title: n.title,
              subtitle: n.body,
              badge: 'NOTE',
              badgeColor: AppColors.adaptive(context, AppColors.success),
              onTap: () {
                setState(() => _currentSection = LibrarySection.notes);
                _searchController.clear();
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _SearchResultHeader extends StatelessWidget {
  const _SearchResultHeader({required this.title, required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.badgeColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String badge;
  final Color badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlowCard(
        padding: const EdgeInsets.all(12),
        onTap: () {
          AppHaptics.confirm();
          onTap();
        },
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: badgeColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.readableText(context, badgeColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 13,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 4. REACTION LIBRARY SECTION
// ==========================================
class _ReactionLibrarySection extends StatefulWidget {
  const _ReactionLibrarySection();

  @override
  State<_ReactionLibrarySection> createState() =>
      _ReactionLibrarySectionState();
}

class _ReactionLibrarySectionState extends State<_ReactionLibrarySection> {
  final _searchCtrl = TextEditingController();
  ReactionCategory? _filterCategory;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    var list = ReactionMechanismService.instance.mechanisms;
    if (_filterCategory != null) {
      list = list.where((m) => m.category == _filterCategory).toList();
    }
    if (query.isNotEmpty) {
      list = list
          .where(
            (m) =>
                m.name.toLowerCase().contains(query) ||
                m.summary.toLowerCase().contains(query) ||
                m.aliases.any((a) => a.toLowerCase().contains(query)),
          )
          .toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Card: Organic Reaction Predictor & Mechanism Viewer
        GlowCard(
          borderColor: const Color(0xFF38BDF8).withValues(alpha: 0.5),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.bolt_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reaction Predictor & Mechanism Viewer',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          'Deterministic Forward Prediction • Vector diagram Arrows',
                          style: TextStyle(
                            color: AppColors.readableText(
                              context,
                              Color(0xFF38BDF8),
                            ),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Draw or enter reactants and reagents to identify the reaction pathway, simulate curved electron flows step-by-step, and practice MSc exam viva questions.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SpringPress(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      AppHaptics.confirm();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              const OrganicReactionPredictorScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primaryContainer,
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .onPrimaryContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(
                      Icons.play_circle_outline_rounded,
                      size: 18,
                    ),
                    label: const Text(
                      'Open Predictor & Mechanism Viewer',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const ReactionMechanismsCard(compact: false),
        const SizedBox(height: 16),

        // Subcategory Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              SpringPress(
                child: ChoiceChip(
                  label: const Text('All Mechanisms'),
                  selected: _filterCategory == null,
                  onSelected: (_) => setState(() => _filterCategory = null),
                ),
              ),
              const SizedBox(width: 8),
              ...ReactionCategory.values.map(
                (cat) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SpringPress(
                    child: ChoiceChip(
                      label: Text(cat.displayName),
                      selected: _filterCategory == cat,
                      onSelected: (_) => setState(() => _filterCategory = cat),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        ...list.map(
          (m) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlowCard(
              padding: const EdgeInsets.all(14),
              onTap: () {
                AppHaptics.confirm();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ReactionMechanismsScreen(initialReactionId: m.id),
                  ),
                );
              },
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.science_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.category.displayName,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),
        GlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Why Verified Reaction diagrams?',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'AI text generators often hallucinate chemical structures. ChemBuddy\'s Reaction Engine pairs curated reaction mechanisms rendered as scalable diagrams with step-by-step electron arrow pushing for clear, reviewable explanations.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ==========================================
// 5. SMART TOOLS HUB (Calculations, Spectroscopy, Organic)
// ==========================================
class _SmartToolsHub extends StatefulWidget {
  const _SmartToolsHub();

  @override
  State<_SmartToolsHub> createState() => _SmartToolsHubState();
}

class _SmartToolsHubState extends State<_SmartToolsHub> {
  final _toolSearchCtrl = TextEditingController();
  String _toolQuery = '';

  @override
  void initState() {
    super.initState();
    _toolSearchCtrl.addListener(() {
      setState(() => _toolQuery = _toolSearchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _toolSearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Text(
          'Chemistry Tools',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Tools for calculations, reactions, spectroscopy & exams',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),

        // Tool Search Input
        TextField(
          controller: _toolSearchCtrl,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: 'Search for a chemistry tool (e.g. molar mass, DBE, Nernst, pH)...',
            hintStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
            prefixIcon: Icon(
              Icons.build_circle_outlined,
              color: Theme.of(context).colorScheme.primary,
              size: 18,
            ),
            suffixIcon: _toolQuery.isNotEmpty
                ? SpringPress(
                    child: IconButton(
                      icon: Icon(
                        Icons.clear,
                        size: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      onPressed: () => _toolSearchCtrl.clear(),
                    ),
                  )
                : null,
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainerHigh,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // RECENTLY USED
        Text(
          'RECENTLY USED',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            SpringPress(
              child: ActionChip(
                avatar: Icon(
                  Icons.scale,
                  size: 14,
                  color: Theme.of(context).colorScheme.primary,
                ),
                label: const Text(
                  'Molar Mass',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHigh,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ChemistryToolkitScreen(initialCategory: 0),
                  ),
                ),
              ),
            ),
            SpringPress(
              child: ActionChip(
                avatar: Icon(
                  Icons.calculate,
                  size: 14,
                  color: AppColors.adaptive(context, AppColors.accentCyan),
                ),
                label: const Text(
                  'DBE / IHD Calculator',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHigh,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SpectroscopyHubScreen(),
                  ),
                ),
              ),
            ),
            SpringPress(
              child: ActionChip(
                avatar: Icon(
                  Icons.bolt,
                  size: 14,
                  color: AppColors.adaptive(context, AppColors.accentGold),
                ),
                label: const Text(
                  'Nernst Equation',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHigh,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ChemistryToolkitScreen(initialCategory: 7),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // FREQUENTLY USED
        Text(
          'FREQUENTLY USED',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _QuickToolCard(
                title: 'Molarity & Dilution',
                subtitle: 'Concentrations & solutions',
                icon: Icons.water_drop,
                iconColor: AppColors.adaptive(context, AppColors.blue),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const ChemistryToolkitScreen(initialCategory: 0),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickToolCard(
                title: 'Structure Solver',
                subtitle: '8-step IR/NMR deduction',
                icon: Icons.analytics,
                iconColor: Theme.of(context).colorScheme.primary,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SpectroscopyHubScreen(),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // 1. CALCULATIONS CATEGORY
        if (_shouldShow('calculations', [
          'molar mass',
          'stoichiometry',
          'moles',
          'yield',
          'conversion',
          'molarity',
          'normality',
          'dilution',
          'ph',
          'buffer',
          'titration',
        ])) ...[
          const _ToolCategoryHeader(
            title: 'CALCULATIONS & STOICHIOMETRY',
            icon: Icons.calculate_outlined,
          ),
          _ToolListTile(
            title: 'Stoichiometry & Unit Conversions',
            subtitle: 'Mass ⇄ mole ⇄ particles, gas volume at STP, percent yield & chemical units',
            icon: Icons.sync_alt,
            iconColor: AppColors.adaptive(context, AppColors.accentCyan),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 1),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Molar Mass Calculator',
            subtitle: 'Supports chemical names (e.g. benzoic acid) & formulas (CuSO4·5H2O)',
            icon: Icons.scale,
            iconColor: Theme.of(context).colorScheme.primary,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 0),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Molarity & Normality',
            subtitle: 'Solute mass, volume, molarity and normality with valence factor',
            icon: Icons.water_drop_outlined,
            iconColor: AppColors.adaptive(context, AppColors.blue),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 0),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Dilution Calculator',
            subtitle: 'M1 × V1 = M2 × V2 standard solution dilution',
            icon: Icons.opacity,
            iconColor: AppColors.adaptive(context, AppColors.accentCyan),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 0),
              ),
            ),
          ),
          _ToolListTile(
            title: 'pH & Henderson-Hasselbalch Buffer',
            subtitle: 'Weak acid/base equilibria, buffer capacity and pKa calculations',
            icon: Icons.science_outlined,
            iconColor: AppColors.adaptive(context, AppColors.accentGold),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 3),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // 2. PHYSICAL / INORGANIC
        if (_shouldShow('physical', [
          'gibbs',
          'delta g',
          'nernst',
          'cell potential',
          'arrhenius',
          'kinetics',
          'beer lambert',
          'thermo',
        ])) ...[
          const _ToolCategoryHeader(
            title: 'PHYSICAL / INORGANIC',
            icon: Icons.bolt_outlined,
          ),
          _ToolListTile(
            title: 'Gibbs Free Energy (ΔG = ΔH - TΔS)',
            subtitle: 'Spontaneity analysis, enthalpy, entropy & temperature dependence',
            icon: Icons.local_fire_department,
            iconColor: Colors.deepOrangeAccent,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 4),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Arrhenius Activation Energy (Ea)',
            subtitle:
                'Two-temperature rate constant ratios & reaction kinetics',
            icon: Icons.speed,
            iconColor: Colors.amber,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 4),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Nernst Equation & Cell Potential',
            subtitle: 'Non-standard EMF, reaction quotient Q and transfer electrons n',
            icon: Icons.bolt,
            iconColor: AppColors.adaptive(context, AppColors.accentGold),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 7),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Beer-Lambert & Photon Energy (E = hν)',
            subtitle: 'Spectrophotometric absorbance A = ε·c·l and photon transitions',
            icon: Icons.lightbulb_outline,
            iconColor: Colors.tealAccent,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    const ChemistryToolkitScreen(initialCategory: 6),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // 3. SPECTROSCOPY
        if (_shouldShow('spectroscopy', [
          'dbe',
          'ihd',
          'nmr',
          'ir',
          'mass spec',
          'spectroscopy',
          'structure solver',
        ])) ...[
          const _ToolCategoryHeader(
            title: 'SPECTROSCOPY',
            icon: Icons.waves_outlined,
          ),
          _ToolListTile(
            title: 'DBE / IHD Calculator',
            subtitle:
                'Degree of unsaturation with valence limits & halogen support',
            icon: Icons.calculate,
            iconColor: AppColors.adaptive(context, AppColors.accentCyan),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SpectroscopyHubScreen()),
            ),
          ),
          _ToolListTile(
            title: 'Academic Structure Deduction Engine',
            subtitle:
                '8-step unified deduction from molecular formula, IR, NMR & MS',
            icon: Icons.analytics,
            iconColor: Theme.of(context).colorScheme.primary,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SpectroscopyHubScreen()),
            ),
          ),
          _ToolListTile(
            title: 'FT-IR Diagnostic Bands & 1H/13C NMR Tables',
            subtitle: 'Carbonyl frequencies, fingerprint region, chemical shift ranges',
            icon: Icons.table_chart,
            iconColor: Colors.lightGreenAccent,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SpectroscopyHubScreen()),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // 4. ORGANIC & ADVANCED
        if (_shouldShow('organic', [
          'reactions',
          'pericyclic',
          'fmo',
          'woodward',
          'predict',
          'pyq',
          'syllabus',
        ])) ...[
          const _ToolCategoryHeader(
            title: 'ORGANIC & ADVANCED',
            icon: Icons.biotech_outlined,
          ),
          _ToolListTile(
            title: 'Reaction Mechanisms & Diagrams',
            subtitle: 'Curated reaction database, curved electron arrows & conditions',
            icon: Icons.biotech,
            iconColor: Theme.of(context).colorScheme.primary,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ReactionMechanismsScreen(),
              ),
            ),
          ),
          _ToolListTile(
            title: 'Pericyclic Mechanisms & FMO Analysis',
            subtitle: 'Woodward-Hoffmann rules, electrocyclic, cycloadditions, sigmatropic',
            icon: Icons.autorenew,
            iconColor: Theme.of(context).colorScheme.primary,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PericyclicHubScreen()),
            ),
          ),
          _ToolListTile(
            title: 'University PYQ Question Predictor',
            subtitle: 'Topic probability modeling based on previous examination patterns',
            icon: Icons.psychology,
            iconColor: AppColors.adaptive(context, AppColors.accentGold),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PredictImportantQuestionsScreen(),
              ),
            ),
          ),
          _ToolListTile(
            title: 'MSc University Syllabus Browser',
            subtitle: 'Official semester units, core papers, elective modules & references',
            icon: Icons.menu_book,
            iconColor: Colors.tealAccent,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SyllabusBrowserScreen()),
            ),
          ),
        ],
      ],
    );
  }

  bool _shouldShow(String categoryName, List<String> keywords) {
    if (_toolQuery.isEmpty) {
      return true;
    }
    if (categoryName.contains(_toolQuery)) {
      return true;
    }
    return keywords.any(
      (k) => k.contains(_toolQuery) || _toolQuery.contains(k),
    );
  }
}

class _ToolCategoryHeader extends StatelessWidget {
  const _ToolCategoryHeader({required this.title, required this.icon});
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(
            icon,
            size: 15,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickToolCard extends StatelessWidget {
  const _QuickToolCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.all(12),
      onTap: () {
        AppHaptics.confirm();
        onTap();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ToolListTile extends StatelessWidget {
  const _ToolListTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlowCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () {
          AppHaptics.confirm();
          onTap();
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 13,
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 6. QUIZZES AND MASTERY
// ==========================================
class _QuizzesAndMasteryTab extends ConsumerWidget {
  const _QuizzesAndMasteryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(chemRepositoryProvider);
    final allPdfs = ref.watch(appControllerProvider).pdfs;
    final allQuizzes = <ChemistryQuiz>[];
    for (final pdf in allPdfs) {
      allQuizzes.addAll(repo.getPdfQuizzes(pdf.id));
    }

    final examCard = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlowCard(
        borderColor: AppColors.adaptive(
          context,
          AppColors.accentGold,
        ).withValues(alpha: 0.4),
        padding: const EdgeInsets.all(14),
        onTap: () {
          AppHaptics.confirm();
          Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const ExamModeScreen()),
          );
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.adaptive(
                  context,
                  AppColors.accentGold,
                ).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.school_rounded,
                color: AppColors.adaptive(context, AppColors.accentGold),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'University Exam Pattern Paper',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Practice authentic 2M, 5M, and 10M questions with model marking schemes.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: AppColors.adaptive(context, AppColors.accentGold),
              size: 20,
            ),
          ],
        ),
      ),
    );

    if (allQuizzes.isEmpty) {
      return Column(
        children: [
          examCard,
          GlowCard(
            child: Column(
              children: [
                Icon(
                  Icons.quiz_outlined,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(height: 12),
                Text(
                  'No Quiz History Yet',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                SizedBox(height: 8),
                Text(
                  'Take a quiz from any uploaded PDF notes to track your topic mastery across performance tiers here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        examCard,
        const Text(
          'Chemistry Topic Mastery',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        Text(
          'Adaptive tracking based on your PDF quiz performance:',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        ...allQuizzes
            .take(5)
            .map(
              (q) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlowCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () {
                    AppHaptics.selection();
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PdfQuizScreen(quiz: q, docName: q.sourceFileName),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.school,
                            size: 18,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              q.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${q.questionCount} Questions',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Source: ${q.sourceFileName} · ${DateFormat("d MMM yyyy").format(q.createdAt)}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

// ==========================================
// 7. EVENTS & DEADLINES
// ==========================================
class _EventsTab extends ConsumerWidget {
  const _EventsTab({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = state.events;
    return Column(
      children: [
        PrimaryButton(
          label: 'Add test or assignment',
          onPressed: () => _editEvent(context, ref),
        ),
        const SizedBox(height: 16),
        if (events.isEmpty)
          GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.event_note,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(height: 12),
                Text(
                  'No deadlines yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                SizedBox(height: 8),
                Text(
                  'Add a test, assignment, or seminar to track it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ...events.map((e) {
          String? subjectName;
          for (final s in state.subjects) {
            if (s.id == e.subjectId) {
              subjectName = s.name;
            }
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlowCard(
              onTap: () => _editEvent(context, ref, existing: e),
              child: Row(
                children: [
                  Checkbox(
                    value: e.completed,
                    activeColor: Theme.of(context).colorScheme.primary,
                    onChanged: (v) => ref
                        .read(appControllerProvider.notifier)
                        .saveEvent(e.copyWith(completed: v ?? false)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            decoration: e.completed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        Text(
                          '${e.type.name.toUpperCase()} · ${DateFormat('d MMM yyyy').format(e.dueDate)}${subjectName == null ? '' : ' · $subjectName'}',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        if (!e.completed) ...[
                          const SizedBox(height: 8),
                          SpringPress(
                            child: TextButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => SmartFlashcardsGenerateScreen(
                                    prefilledTopic:
                                        '${e.title}${subjectName != null ? ' ($subjectName)' : ''}',
                                  ),
                                ),
                              ),
                              icon: Icon(
                                Icons.school,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              label: Text(
                                'Study for this',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontSize: 12,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 24),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                alignment: Alignment.centerLeft,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SpringPress(
                    child: IconButton(
                      onPressed: () => ref
                          .read(appControllerProvider.notifier)
                          .deleteEvent(e.id),
                      icon: Icon(
                        Icons.delete_outline,
                        color: AppColors.adaptive(context, AppColors.danger),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _editEvent(
    BuildContext context,
    WidgetRef ref, {
    AcademicEvent? existing,
  }) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final desc = TextEditingController(text: existing?.description ?? '');
    var type = existing?.type ?? EventType.test;
    var due = existing?.dueDate ?? DateTime.now().add(const Duration(days: 7));
    String? subjectId = existing?.subjectId;
    final subjects = ref.read(appControllerProvider).subjects;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (context, setModal) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      existing == null ? 'New deadline' : 'Edit deadline',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: title,
                      decoration: const InputDecoration(hintText: 'Title'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<EventType>(
                      initialValue: type,
                      items: EventType.values
                          .map(
                            (t) =>
                                DropdownMenuItem(value: t, child: Text(t.name)),
                          )
                          .toList(),
                      onChanged: (v) => setModal(() => type = v ?? type),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: subjectId,
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No subject'),
                        ),
                        ...subjects.map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(s.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setModal(() => subjectId = v),
                    ),
                    const SizedBox(height: 8),
                    SpringPress(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Due ${DateFormat('d MMM yyyy').format(due)}',
                        ),
                        trailing: const Icon(Icons.calendar_month),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: due,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModal(() => due = picked);
                          }
                        },
                      ),
                    ),
                    TextField(
                      controller: desc,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: 'Save',
                      onPressed: () async {
                        if (title.text.trim().isEmpty) {
                          return;
                        }
                        final repo = ref.read(chemRepositoryProvider);
                        await ref
                            .read(appControllerProvider.notifier)
                            .saveEvent(
                              AcademicEvent(
                                id: existing?.id ?? repo.newId(),
                                title: title.text.trim(),
                                type: type,
                                dueDate: due,
                                subjectId: subjectId,
                                description: desc.text.trim(),
                                completed: existing?.completed ?? false,
                              ),
                            );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ==========================================
// 8. NOTES
// ==========================================
class _NotesTab extends ConsumerWidget {
  const _NotesTab({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EventsTab(state: state),
        const SizedBox(height: 24),
        const Text(
          'Daily Chemistry Notes',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 10),
        PrimaryButton(
          label: 'New note',
          onPressed: () => _editNote(context, ref),
        ),
        const SizedBox(height: 16),
        if (state.notes.isEmpty)
          GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.notes,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(height: 12),
                Text(
                  'No notes yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                SizedBox(height: 8),
                Text(
                  'Day-to-day notes will show up here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ...state.notes.map((n) {
          String? tag;
          for (final s in state.subjects) {
            if (s.id == n.subjectId) {
              tag = s.code;
            }
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlowCard(
              onTap: () => _editNote(context, ref, existing: n),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          n.title,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      SpringPress(
                        child: IconButton(
                          tooltip: 'Flashcard',
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => SmartFlashcardsGenerateScreen(
                                prefilledTopic: n.title,
                                prefilledText: n.body,
                              ),
                            ),
                          ),
                          icon: Icon(
                            Icons.style_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      SpringPress(
                        child: IconButton(
                          onPressed: () => ref
                              .read(appControllerProvider.notifier)
                              .deleteNote(n.id),
                          icon: Icon(
                            Icons.delete_outline,
                            color: AppColors.adaptive(
                              context,
                              AppColors.danger,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    n.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${DateFormat('d MMM, h:mm a').format(n.updatedAt)}${tag == null ? '' : ' · $tag'}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _editNote(
    BuildContext context,
    WidgetRef ref, {
    NoteItem? existing,
  }) async {
    final title = TextEditingController(text: existing?.title ?? '');
    final body = TextEditingController(text: existing?.body ?? '');
    String? subjectId = existing?.subjectId;
    final subjects = ref.read(appControllerProvider).subjects;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (context, setModal) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    Text(
                      existing == null ? 'New note' : 'Edit note',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: title,
                      decoration: const InputDecoration(hintText: 'Title'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: subjectId,
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No subject tag'),
                        ),
                        ...subjects.map(
                          (s) => DropdownMenuItem(
                            value: s.id,
                            child: Text(s.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setModal(() => subjectId = v),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: body,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        hintText: 'Write your note…',
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: 'Save',
                      onPressed: () async {
                        if (title.text.trim().isEmpty) {
                          return;
                        }
                        final repo = ref.read(chemRepositoryProvider);
                        await ref
                            .read(appControllerProvider.notifier)
                            .saveNote(
                              NoteItem(
                                id: existing?.id ?? repo.newId(),
                                title: title.text.trim(),
                                body: body.text.trim(),
                                subjectId: subjectId,
                                updatedAt: DateTime.now(),
                              ),
                            );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
