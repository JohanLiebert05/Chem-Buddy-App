import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/title_cleaner.dart';
import '../../core/widgets/branding/chembuddy_mascot.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/smart_flashcard.dart';
import '../../data/services/beta_analytics_service.dart';
import '../../data/services/flashcard_service.dart';
import '../providers/app_providers.dart';
import 'smart_flashcards_generate_screen.dart';
import 'smart_flashcards_study_screen.dart';

class SmartFlashcardsPage extends StatelessWidget {
  const SmartFlashcardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Smart Flashcards'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
        children: const [SmartFlashcardsHub()],
      ),
    );
  }
}

enum _HubSection { decks, manage, analytics }

enum _CardStatusFilter {
  active,
  due,
  newCards,
  learning,
  mastered,
  weak,
  archived,
}

enum _CardSortMode { newest, oldest, dueFirst, difficulty }

class SmartFlashcardsHub extends ConsumerStatefulWidget {
  const SmartFlashcardsHub({super.key});

  @override
  ConsumerState<SmartFlashcardsHub> createState() => _SmartFlashcardsHubState();
}

class _SmartFlashcardsHubState extends ConsumerState<SmartFlashcardsHub> {
  final TextEditingController _searchController = TextEditingController();

  _HubSection _section = _HubSection.decks;
  _CardStatusFilter _statusFilter = _CardStatusFilter.active;
  FlashcardDifficulty? _difficultyFilter;
  String? _deckFilterId;
  _CardSortMode _sortMode = _CardSortMode.newest;
  final Set<String> _selectedCardIds = {};

  @override
  void initState() {
    super.initState();
    ref.read(flashcardServiceProvider).syncPending();
    BetaAnalyticsService.instance.track(
      'flashcard_opened',
      feature: 'flashcards',
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _openStudy({
    String setId = '',
    required ReviewMode mode,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SmartFlashcardsStudyScreen(setId: setId, review: mode),
      ),
    );
    if (mounted) setState(() {});
  }

  List<SmartFlashcard> _filteredCards(FlashcardService service) {
    final includeArchived = _statusFilter == _CardStatusFilter.archived;
    var list = _deckFilterId != null && _deckFilterId!.isNotEmpty
        ? service.cardsFor(_deckFilterId!, includeArchived: includeArchived)
        : service.allCards(includeArchived: includeArchived);

    list = list.where((c) {
      return switch (_statusFilter) {
        _CardStatusFilter.active => !c.isArchived,
        _CardStatusFilter.due => !c.isArchived && c.isDue,
        _CardStatusFilter.newCards => !c.isArchived && c.isNew,
        _CardStatusFilter.learning => !c.isArchived && c.isLearning,
        _CardStatusFilter.mastered => !c.isArchived && c.isMature,
        _CardStatusFilter.weak => !c.isArchived && c.isWeak,
        _CardStatusFilter.archived => c.isArchived,
      };
    }).toList();

    if (_difficultyFilter != null) {
      list = list.where((c) => c.difficulty == _difficultyFilter).toList();
    }

    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((c) {
        return c.question.toLowerCase().contains(q) ||
            c.answer.toLowerCase().contains(q) ||
            c.topic.toLowerCase().contains(q) ||
            c.subject.toLowerCase().contains(q);
      }).toList();
    }

    switch (_sortMode) {
      case _CardSortMode.newest:
        list.sort(
          (a, b) => b.effectiveCreatedAt.compareTo(a.effectiveCreatedAt),
        );
        break;
      case _CardSortMode.oldest:
        list.sort(
          (a, b) => a.effectiveCreatedAt.compareTo(b.effectiveCreatedAt),
        );
        break;
      case _CardSortMode.dueFirst:
        list.sort((a, b) {
          final aDue = a.nextReviewAt ?? DateTime(2099);
          final bDue = b.nextReviewAt ?? DateTime(2099);
          return aDue.compareTo(bDue);
        });
        break;
      case _CardSortMode.difficulty:
        list.sort((a, b) => b.difficulty.index.compareTo(a.difficulty.index));
        break;
    }
    return list;
  }

  Future<void> _showCreateOrRenameDeckDialog(
    FlashcardService service, {
    SmartFlashcardSet? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final topicCtrl = TextEditingController(text: existing?.topic ?? '');
    final subjectCtrl = TextEditingController(text: existing?.subject ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Create Deck' : 'Rename Deck'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Deck Name',
                hintText: 'e.g. Organic Reaction Mechanisms',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: topicCtrl,
              decoration: const InputDecoration(
                labelText: 'Topic',
                hintText: 'e.g. Pericyclic, Spectroscopy, CFT',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: subjectCtrl,
              decoration: const InputDecoration(
                labelText: 'Subject (optional)',
                hintText: 'e.g. Organic Chemistry',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      if (existing == null) {
        await service.createDeck(
          title: titleCtrl.text.trim(),
          topic: topicCtrl.text.trim(),
          subject: subjectCtrl.text.trim(),
        );
        _showToast('Deck "${titleCtrl.text.trim()}" created.');
      } else {
        await service.renameDeck(
          existing.id,
          titleCtrl.text.trim(),
          topic: topicCtrl.text.trim(),
          subject: subjectCtrl.text.trim(),
        );
        _showToast('Deck updated.');
      }
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmDeleteDeck(
    FlashcardService service,
    SmartFlashcardSet deck,
  ) async {
    final stats = service.getDeckStats(deck.id);
    final total = stats.total + stats.archived;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Deck Permanently?'),
        content: Text(
          'This will permanently delete "${cleanStudyMaterialTitle(deck.title)}" and its $total flashcard${total == 1 ? '' : 's'}. Other decks will not be affected. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.adaptive(context, AppColors.danger),
              foregroundColor: AppColors.onAdaptive(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final removed = await service.deleteDeck(deck.id);
      if (_deckFilterId == deck.id) _deckFilterId = null;
      _selectedCardIds.clear();
      _showToast('Deleted deck and $removed flashcard${removed == 1 ? '' : 's'}.');
      if (mounted) setState(() {});
    }
  }

  Future<void> _showEditCardDialog(
    FlashcardService service,
    SmartFlashcard card,
  ) async {
    final qCtrl = TextEditingController(text: card.question);
    final aCtrl = TextEditingController(text: card.answer);
    final eCtrl = TextEditingController(text: card.explanation);
    final tCtrl = TextEditingController(text: card.topic);
    var diff = card.difficulty;
    var type = card.cardType;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Edit Flashcard'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: qCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Question'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: aCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Answer'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: eCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Explanation (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tCtrl,
                  decoration: const InputDecoration(labelText: 'Topic'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<FlashcardDifficulty>(
                  initialValue: diff,
                  decoration: const InputDecoration(labelText: 'Difficulty'),
                  items: FlashcardDifficulty.values
                      .map(
                        (d) => DropdownMenuItem(
                          value: d,
                          child: Text(d.name.toUpperCase()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => diff = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<FlashcardType>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Card Type'),
                  items: FlashcardType.values
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: Text(t.displayLabel),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => type = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    if (saved == true &&
        qCtrl.text.trim().isNotEmpty &&
        aCtrl.text.trim().isNotEmpty) {
      await service.updateCard(
        card.copyWith(
          question: qCtrl.text.trim(),
          answer: aCtrl.text.trim(),
          explanation: eCtrl.text.trim(),
          topic: tCtrl.text.trim(),
          difficulty: diff,
          cardType: type,
        ),
      );
      _showToast('Flashcard updated.');
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmDeleteSingleCard(
    FlashcardService service,
    SmartFlashcard card,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Flashcard Permanently?'),
        content: Text(
          'Permanently delete:\n\n"${card.question}"\n\nThis removes the card and its spaced-repetition progress permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.adaptive(context, AppColors.danger),
              foregroundColor: AppColors.onAdaptive(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await service.deleteCard(card.id);
      _selectedCardIds.remove(card.id);
      _showToast('Flashcard deleted permanently.');
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmBulkDelete(FlashcardService service) async {
    if (_selectedCardIds.isEmpty) return;
    final count = _selectedCardIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $count Flashcards Permanently?'),
        content: Text(
          'You are about to permanently delete $count selected flashcard${count == 1 ? '' : 's'}. Unselected cards and unrelated decks will not be modified. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.adaptive(context, AppColors.danger),
              foregroundColor: AppColors.onAdaptive(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete $count Cards'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final deleted = await service.deleteCards(_selectedCardIds);
      _selectedCardIds.clear();
      _showToast('Permanently deleted $deleted flashcard${deleted == 1 ? '' : 's'}.');
      if (mounted) setState(() {});
    }
  }

  /// Dedicated safe cleanup workflow for deleting older flashcards with live preview.
  Future<void> _showDeleteOlderDialog(FlashcardService service) async {
    final decks = service.sets();
    var selectedFilter = FlashcardAgeFilter.olderThan30Days;
    String? selectedDeckId;
    var includeArchived = true;
    DateTime? customStart = DateTime.now().subtract(const Duration(days: 60));
    DateTime? customEnd = DateTime.now().subtract(const Duration(days: 14));

    final deletedCount = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final preview = service.previewOlderCards(
            filter: selectedFilter,
            customStart: customStart,
            customEnd: customEnd,
            setId: selectedDeckId,
            includeArchived: includeArchived,
          );
          final colors = Theme.of(ctx).colorScheme;

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.auto_delete_outlined, size: 22),
                SizedBox(width: 8),
                Expanded(child: Text('Delete Older Flashcards')),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose an age filter and preview matching cards before permanent deletion. Cards are never deleted automatically.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in const [
                          (FlashcardAgeFilter.olderThan7Days, 'Older than 7d'),
                          (FlashcardAgeFilter.olderThan30Days, 'Older than 30d'),
                          (FlashcardAgeFilter.olderThan90Days, 'Older than 90d'),
                          (FlashcardAgeFilter.olderThan6Months, 'Older than 6m'),
                          (FlashcardAgeFilter.customRange, 'Custom range'),
                        ])
                          ChoiceChip(
                            label: Text(
                              entry.$2,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: selectedFilter == entry.$1,
                            onSelected: (_) =>
                                setLocal(() => selectedFilter = entry.$1),
                          ),
                      ],
                    ),
                    if (selectedFilter == FlashcardAgeFilter.customRange) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate:
                                      customStart ??
                                      DateTime.now().subtract(
                                        const Duration(days: 60),
                                      ),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setLocal(() => customStart = picked);
                                }
                              },
                              child: Text(
                                'From: ${customStart != null ? DateFormat.yMMMd().format(customStart!) : 'Any'}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: customEnd ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now(),
                                );
                                if (picked != null) {
                                  setLocal(() => customEnd = picked);
                                }
                              },
                              child: Text(
                                'To: ${customEnd != null ? DateFormat.yMMMd().format(customEnd!) : 'Today'}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: selectedDeckId,
                      decoration: const InputDecoration(
                        labelText: 'Scope (protects other decks)',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All decks'),
                        ),
                        for (final d in decks)
                          DropdownMenuItem<String?>(
                            value: d.id,
                            child: Text(
                              cleanStudyMaterialTitle(d.title),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setLocal(() => selectedDeckId = v),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Include archived cards',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: includeArchived,
                      onChanged: (v) =>
                          setLocal(() => includeArchived = v ?? true),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Preview: ${preview.length} matching card${preview.length == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: preview.isEmpty
                                  ? colors.onSurfaceVariant
                                  : AppColors.adaptive(ctx, AppColors.danger),
                            ),
                          ),
                          if (preview.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'No flashcards match this age filter.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            )
                          else ...[
                            const SizedBox(height: 6),
                            for (final c in preview.take(5))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '• ${c.question} (${DateFormat.yMMMd().format(c.effectiveCreatedAt)})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                            if (preview.length > 5)
                              Text(
                                '…and ${preview.length - 5} more card(s).',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              'Deletion is permanent and synchronized to storage.',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.adaptive(ctx, AppColors.danger),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, 0),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.adaptive(ctx, AppColors.danger),
                  foregroundColor: AppColors.onAdaptive(ctx),
                ),
                onPressed: preview.isEmpty
                    ? null
                    : () async {
                        final count = await service.deleteOlderCards(
                          filter: selectedFilter,
                          customStart: customStart,
                          customEnd: customEnd,
                          setId: selectedDeckId,
                          includeArchived: includeArchived,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, count);
                      },
                child: Text(
                  preview.isEmpty
                      ? 'Nothing to Delete'
                      : 'Delete ${preview.length} Permanently',
                ),
              ),
            ],
          );
        },
      ),
    );

    if (deletedCount != null && deletedCount > 0) {
      _selectedCardIds.clear();
      _showToast(
        'Permanently deleted $deletedCount older flashcard${deletedCount == 1 ? '' : 's'}.',
      );
      if (mounted) setState(() {});
    }
  }

  Future<void> _showMoveCardDialog(
    FlashcardService service,
    List<String> cardIds,
  ) async {
    final decks = service.sets();
    if (decks.isEmpty) {
      _showToast('Create a destination deck first.');
      return;
    }
    final targetId = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          'Move ${cardIds.length} Card${cardIds.length == 1 ? '' : 's'} to Deck',
        ),
        children: [
          for (final d in decks)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, d.id),
              child: Text(cleanStudyMaterialTitle(d.title)),
            ),
        ],
      ),
    );
    if (targetId != null) {
      for (final id in cardIds) {
        await service.moveCardToDeck(id, targetId);
      }
      _selectedCardIds.clear();
      _showToast('Moved ${cardIds.length} flashcard(s).');
      if (mounted) setState(() {});
    }
  }

  Future<void> _exportCards(
    FlashcardService service, {
    String? setId,
    required bool asCsv,
  }) async {
    final content = asCsv
        ? service.exportCardsAsCsv(setId: setId)
        : service.exportCardsAsJson(setId: setId);
    try {
      await Share.share(content, subject: 'ChemBuddy Flashcards Export');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: content));
      _showToast('Copied ${asCsv ? 'CSV' : 'JSON'} export to clipboard.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(flashcardServiceProvider);
    final colors = Theme.of(context).colorScheme;
    final sets = service.sets();
    final overallStats = service.getOverallStats();
    final analytics = service.getAnalyticsSummary();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Liquid Glass section switcher
        LiquidGlassContainer(
          borderRadius: 16,
          enableBlur: false,
          padding: const EdgeInsets.all(6),
          backgroundColor: colors.surfaceContainerLow,
          child: SegmentedButton<_HubSection>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _HubSection.decks,
                label: Text('Decks & Study'),
                icon: Icon(Icons.style_outlined, size: 16),
              ),
              ButtonSegment(
                value: _HubSection.manage,
                label: Text('Manage Cards'),
                icon: Icon(Icons.tune_rounded, size: 16),
              ),
              ButtonSegment(
                value: _HubSection.analytics,
                label: Text('Analytics'),
                icon: Icon(Icons.insights_rounded, size: 16),
              ),
            ],
            selected: {_section},
            onSelectionChanged: (v) {
              AppHaptics.selection();
              setState(() => _section = v.first);
            },
          ),
        ),
        const SizedBox(height: 16),

        if (_section == _HubSection.decks)
          _buildDecksSection(context, service, sets, overallStats, analytics)
        else if (_section == _HubSection.manage)
          _buildManageSection(context, service, sets)
        else
          _buildAnalyticsSection(context, analytics),
      ],
    );
  }

  Widget _buildDecksSection(
    BuildContext context,
    FlashcardService service,
    List<SmartFlashcardSet> sets,
    OverallSrStats overallStats,
    FlashcardAnalyticsSummary analytics,
  ) {
    final colors = Theme.of(context).colorScheme;
    final hasDueOrNew =
        overallStats.dueToday > 0 ||
        overallStats.learningToday > 0 ||
        overallStats.newToday > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Daily Spaced Repetition Hero Card
        GlowCard(
          borderColor: hasDueOrNew
              ? colors.primary.withValues(alpha: 0.45)
              : colors.outlineVariant,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    color: colors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Intelligent Revision Queue',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  if (analytics.studyStreakDays > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.adaptive(
                          context,
                          AppColors.warning,
                        ).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${analytics.studyStreakDays}d streak',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.adaptive(context, AppColors.warning),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _buildQueuePill(
                    'Due',
                    overallStats.dueToday,
                    AppColors.adaptive(context, AppColors.danger),
                  ),
                  const SizedBox(width: 6),
                  _buildQueuePill(
                    'Learning',
                    overallStats.learningToday,
                    AppColors.adaptive(context, AppColors.warning),
                  ),
                  const SizedBox(width: 6),
                  _buildQueuePill(
                    'New',
                    overallStats.newToday,
                    AppColors.adaptive(context, AppColors.blue),
                  ),
                  const SizedBox(width: 6),
                  _buildQueuePill(
                    'Mastered',
                    overallStats.matureCount,
                    AppColors.adaptive(context, AppColors.success),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (hasDueOrNew)
                PrimaryButton(
                  label:
                      'Start Daily Revision (${overallStats.dueToday + overallStats.learningToday + (overallStats.newToday > 10 ? 10 : overallStats.newToday)} cards)',
                  onPressed: () =>
                      _openStudy(mode: ReviewMode.spacedRepetition),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: AppColors.adaptive(
                      context,
                      AppColors.success,
                    ).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        color: AppColors.adaptive(context, AppColors.success),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        overallStats.totalCards == 0
                            ? 'Generate or create your first deck below'
                            : 'All scheduled revisions complete for today!',
                        style: TextStyle(
                          color: AppColors.adaptive(context, AppColors.success),
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),

              // 6 Distinct Study Modes
              if (overallStats.totalCards > 0) ...[
                const SizedBox(height: 14),
                Text(
                  'STUDY MODES',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.school_outlined, size: 15),
                      label: Text('Learn (${overallStats.newToday})'),
                      onPressed: () => _openStudy(mode: ReviewMode.newCards),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text('Due Today (${overallStats.dueToday})'),
                      onPressed: () => _openStudy(mode: ReviewMode.due),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.priority_high_rounded, size: 15),
                      label: Text('Weak (${overallStats.weakCount})'),
                      onPressed: () => _openStudy(mode: ReviewMode.difficult),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.shuffle_rounded, size: 15),
                      label: const Text('Random'),
                      onPressed: () =>
                          _openStudy(mode: ReviewMode.randomPractice),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.quiz_outlined, size: 15),
                      label: const Text('Test Mode'),
                      onPressed: () => _openStudy(mode: ReviewMode.testMode),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Quick Actions Bar (Generate, New Deck, Clean Up Old Cards, Export)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const SmartFlashcardsGenerateScreen(),
                  ),
                );
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.auto_awesome_rounded, size: 17),
              label: const Text('AI Generate'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showCreateOrRenameDeckDialog(service),
              icon: const Icon(Icons.create_new_folder_outlined, size: 17),
              label: const Text('New Deck'),
            ),
            OutlinedButton.icon(
              onPressed: () => _showDeleteOlderDialog(service),
              icon: Icon(
                Icons.auto_delete_outlined,
                size: 17,
                color: AppColors.adaptive(context, AppColors.danger),
              ),
              label: const Text('Delete Older Cards'),
            ),
            if (overallStats.totalCards > 0)
              PopupMenuButton<bool>(
                tooltip: 'Export flashcards',
                onSelected: (asCsv) => _exportCards(service, asCsv: asCsv),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: true,
                    child: Text('Export All as CSV (Anki / Quizlet)'),
                  ),
                  PopupMenuItem(
                    value: false,
                    child: Text('Export All as JSON Backup'),
                  ),
                ],
                child: IgnorePointer(
                  child: OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.download_outlined, size: 17),
                    label: const Text('Export'),
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 20),
        Text(
          'Your Decks (${sets.length})',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 10),

        if (sets.isEmpty)
          GlowCard(
            child: Column(
              children: [
                const ChemBuddyMascot(
                  size: MascotSize.medium,
                  state: MascotState.thinking,
                  animate: false,
                ),
                const SizedBox(height: 12),
                Text(
                  'No flashcard decks yet',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Generate AI chemistry flashcards from any PDF, lecture notes, or topic — with spaced repetition and 8 question formats.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          )
        else
          for (final set in sets) _buildDeckCard(context, service, set),
      ],
    );
  }

  Widget _buildDeckCard(
    BuildContext context,
    FlashcardService service,
    SmartFlashcardSet set,
  ) {
    final colors = Theme.of(context).colorScheme;
    final deckStats = service.getDeckStats(set.id);
    final displayTitle = cleanStudyMaterialTitle(set.title);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlowCard(
        onTap: () => _openStudy(
          setId: set.id,
          mode: (deckStats.due > 0 || deckStats.learning > 0)
              ? ReviewMode.spacedRepetition
              : ReviewMode.all,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${deckStats.total} cards · ${set.topic.isEmpty ? set.sourceFileName : set.topic} · ${DateFormat.yMMMd().format(set.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Deck actions',
                  onSelected: (action) async {
                    switch (action) {
                      case 'manage':
                        setState(() {
                          _deckFilterId = set.id;
                          _section = _HubSection.manage;
                        });
                        break;
                      case 'rename':
                        await _showCreateOrRenameDeckDialog(
                          service,
                          existing: set,
                        );
                        break;
                      case 'exportCsv':
                        await _exportCards(service, setId: set.id, asCsv: true);
                        break;
                      case 'exportJson':
                        await _exportCards(
                          service,
                          setId: set.id,
                          asCsv: false,
                        );
                        break;
                      case 'delete':
                        await _confirmDeleteDeck(service, set);
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'manage',
                      child: Text('Manage / Edit Cards'),
                    ),
                    const PopupMenuItem(
                      value: 'rename',
                      child: Text('Rename Deck'),
                    ),
                    const PopupMenuItem(
                      value: 'exportCsv',
                      child: Text('Export CSV'),
                    ),
                    const PopupMenuItem(
                      value: 'exportJson',
                      child: Text('Export JSON'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Deck',
                        style: TextStyle(
                          color: AppColors.adaptive(context, AppColors.danger),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (deckStats.due > 0)
                  _MiniBadge(
                    '${deckStats.due} due',
                    AppColors.adaptive(context, AppColors.danger),
                  ),
                if (deckStats.learning > 0)
                  _MiniBadge(
                    '${deckStats.learning} learning',
                    AppColors.adaptive(context, AppColors.warning),
                  ),
                if (deckStats.newCount > 0)
                  _MiniBadge(
                    '${deckStats.newCount} new',
                    AppColors.adaptive(context, AppColors.blue),
                  ),
                _MiniBadge(
                  '${deckStats.mature} mastered',
                  AppColors.adaptive(context, AppColors.success),
                ),
                if (deckStats.archived > 0)
                  _MiniBadge(
                    '${deckStats.archived} archived',
                    colors.onSurfaceVariant,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManageSection(
    BuildContext context,
    FlashcardService service,
    List<SmartFlashcardSet> decks,
  ) {
    final colors = Theme.of(context).colorScheme;
    final filtered = _filteredCards(service);
    final deckNames = {for (final d in decks) d.id: cleanStudyMaterialTitle(d.title)};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Search & Cleanup Bar
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  hintText: 'Search questions, answers, topics…',
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: () => _showDeleteOlderDialog(service),
              icon: Icon(
                Icons.auto_delete_outlined,
                size: 17,
                color: AppColors.adaptive(context, AppColors.danger),
              ),
              label: const Text('Clean Old'),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Status filter pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final entry in const [
                (_CardStatusFilter.active, 'Active'),
                (_CardStatusFilter.due, 'Due'),
                (_CardStatusFilter.newCards, 'New'),
                (_CardStatusFilter.learning, 'Learning'),
                (_CardStatusFilter.mastered, 'Mastered'),
                (_CardStatusFilter.weak, 'Weak'),
                (_CardStatusFilter.archived, 'Archived'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(entry.$2, style: const TextStyle(fontSize: 12)),
                    selected: _statusFilter == entry.$1,
                    onSelected: (_) => setState(() {
                      _statusFilter = entry.$1;
                      _selectedCardIds.clear();
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Deck + Difficulty + Sort controls
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 170,
              child: DropdownButtonFormField<String?>(
                initialValue: _deckFilterId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Deck',
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All Decks'),
                  ),
                  for (final d in decks)
                    DropdownMenuItem<String?>(
                      value: d.id,
                      child: Text(
                        cleanStudyMaterialTitle(d.title),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _deckFilterId = v;
                  _selectedCardIds.clear();
                }),
              ),
            ),
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<FlashcardDifficulty?>(
                initialValue: _difficultyFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Difficulty',
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All')),
                  DropdownMenuItem(
                    value: FlashcardDifficulty.easy,
                    child: Text('Easy'),
                  ),
                  DropdownMenuItem(
                    value: FlashcardDifficulty.medium,
                    child: Text('Medium'),
                  ),
                  DropdownMenuItem(
                    value: FlashcardDifficulty.hard,
                    child: Text('Hard'),
                  ),
                ],
                onChanged: (v) => setState(() => _difficultyFilter = v),
              ),
            ),
            SizedBox(
              width: 160,
              child: DropdownButtonFormField<_CardSortMode>(
                initialValue: _sortMode,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Sort',
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: _CardSortMode.newest,
                    child: Text('Newest'),
                  ),
                  DropdownMenuItem(
                    value: _CardSortMode.oldest,
                    child: Text('Oldest'),
                  ),
                  DropdownMenuItem(
                    value: _CardSortMode.dueFirst,
                    child: Text('Due First'),
                  ),
                  DropdownMenuItem(
                    value: _CardSortMode.difficulty,
                    child: Text('Hardest'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _sortMode = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Bulk selection bar
        Row(
          children: [
            Text(
              '${filtered.length} card${filtered.length == 1 ? '' : 's'}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: colors.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            if (filtered.isNotEmpty)
              TextButton(
                onPressed: () {
                  setState(() {
                    if (_selectedCardIds.length == filtered.length) {
                      _selectedCardIds.clear();
                    } else {
                      _selectedCardIds
                        ..clear()
                        ..addAll(filtered.map((c) => c.id));
                    }
                  });
                },
                child: Text(
                  _selectedCardIds.length == filtered.length
                      ? 'Clear Selection'
                      : 'Select All (${filtered.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),

        if (_selectedCardIds.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LiquidGlassContainer(
              borderRadius: 14,
              enableBlur: false,
              backgroundColor: colors.secondaryContainer.withValues(alpha: 0.6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${_selectedCardIds.length} selected',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      final archiveTarget =
                          _statusFilter != _CardStatusFilter.archived;
                      final count = await service.setCardsArchived(
                        _selectedCardIds,
                        archiveTarget,
                      );
                      _selectedCardIds.clear();
                      _showToast(
                        archiveTarget
                            ? 'Archived $count card(s).'
                            : 'Restored $count card(s).',
                      );
                      if (mounted) setState(() {});
                    },
                    child: Text(
                      _statusFilter == _CardStatusFilter.archived
                          ? 'Restore'
                          : 'Archive',
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _showMoveCardDialog(
                      service,
                      _selectedCardIds.toList(),
                    ),
                    child: const Text('Move'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: AppColors.adaptive(
                        context,
                        AppColors.danger,
                      ),
                      foregroundColor: AppColors.onAdaptive(context),
                    ),
                    onPressed: () => _confirmBulkDelete(service),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ),
          ),

        if (filtered.isEmpty)
          GlowCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No flashcards match the current filter.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          )
        else
          for (final card in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlowCard(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _selectedCardIds.contains(card.id),
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedCardIds.add(card.id);
                          } else {
                            _selectedCardIds.remove(card.id);
                          }
                        });
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _MiniBadge(
                                card.cardType.displayLabel,
                                colors.primary,
                              ),
                              _MiniBadge(
                                card.difficulty.name.toUpperCase(),
                                card.difficulty == FlashcardDifficulty.hard
                                    ? AppColors.adaptive(
                                        context,
                                        AppColors.danger,
                                      )
                                    : card.difficulty ==
                                          FlashcardDifficulty.easy
                                    ? AppColors.adaptive(
                                        context,
                                        AppColors.success,
                                      )
                                    : AppColors.adaptive(
                                        context,
                                        AppColors.warning,
                                      ),
                              ),
                              if (deckNames[card.setId] != null)
                                _MiniBadge(
                                  deckNames[card.setId]!,
                                  colors.onSurfaceVariant,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            card.question,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            card.answer,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Created ${DateFormat.yMMMd().format(card.effectiveCreatedAt)} · Reviews: ${card.repetitionCount} · Ease: ${card.easeFactor.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Card actions',
                      onSelected: (action) async {
                        switch (action) {
                          case 'edit':
                            await _showEditCardDialog(service, card);
                            break;
                          case 'duplicate':
                            await service.duplicateCard(card.id);
                            _showToast('Card duplicated.');
                            if (mounted) setState(() {});
                            break;
                          case 'move':
                            await _showMoveCardDialog(service, [card.id]);
                            break;
                          case 'archive':
                            await service.setCardArchived(
                              card.id,
                              !card.isArchived,
                            );
                            _showToast(
                              card.isArchived
                                  ? 'Card restored.'
                                  : 'Card archived.',
                            );
                            if (mounted) setState(() {});
                            break;
                          case 'delete':
                            await _confirmDeleteSingleCard(service, card);
                            break;
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(
                          value: 'duplicate',
                          child: Text('Duplicate'),
                        ),
                        const PopupMenuItem(
                          value: 'move',
                          child: Text('Move to Deck'),
                        ),
                        PopupMenuItem(
                          value: 'archive',
                          child: Text(
                            card.isArchived ? 'Restore Card' : 'Archive Card',
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete Permanently',
                            style: TextStyle(
                              color: AppColors.adaptive(
                                context,
                                AppColors.danger,
                              ),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildAnalyticsSection(
    BuildContext context,
    FlashcardAnalyticsSummary analytics,
  ) {
    final colors = Theme.of(context).colorScheme;
    final maxBar = analytics.weeklyActivity
        .map((d) => d.reviewedCount)
        .fold<int>(4, (a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _AnalyticsStatTile(
              label: 'Studied Today',
              value: '${analytics.studiedToday}',
              color: colors.primary,
            ),
            _AnalyticsStatTile(
              label: 'Correct Rate',
              value: '${analytics.correctRatePercent.toStringAsFixed(0)}%',
              color: AppColors.adaptive(context, AppColors.success),
            ),
            _AnalyticsStatTile(
              label: 'Study Streak',
              value: '${analytics.studyStreakDays}d',
              color: AppColors.adaptive(context, AppColors.warning),
            ),
            _AnalyticsStatTile(
              label: 'Mastered',
              value: '${analytics.masteredCards}',
              color: AppColors.adaptive(context, AppColors.success),
            ),
            _AnalyticsStatTile(
              label: 'Needs Revision',
              value: '${analytics.dueToday + analytics.weakCards}',
              color: AppColors.adaptive(context, AppColors.danger),
            ),
            _AnalyticsStatTile(
              label: 'Upcoming (7d)',
              value: '${analytics.upcomingNext7Days}',
              color: AppColors.adaptive(context, AppColors.blue),
            ),
            _AnalyticsStatTile(
              label: 'Total Sessions',
              value: '${analytics.totalSessions}',
              color: colors.tertiary,
            ),
            _AnalyticsStatTile(
              label: 'Archived',
              value: '${analytics.archivedCards}',
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
        const SizedBox(height: 16),
        GlowCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Weekly Study Activity',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Actual reviews logged over the last 7 days',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 180,
                child: BarChart(
                  BarChartData(
                    maxY: maxBar.toDouble() + 1,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, _) {
                            final idx = value.toInt();
                            if (idx < 0 ||
                                idx >= analytics.weeklyActivity.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                analytics.weeklyActivity[idx].label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(analytics.weeklyActivity.length, (
                      i,
                    ) {
                      final day = analytics.weeklyActivity[i];
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: day.reviewedCount.toDouble(),
                            color: colors.primary,
                            width: 18,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQueuePill(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _AnalyticsStatTile extends StatelessWidget {
  const _AnalyticsStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 152,
      child: LiquidGlassContainer(
        borderRadius: 16,
        enableBlur: false,
        padding: const EdgeInsets.all(14),
        backgroundColor: colors.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
