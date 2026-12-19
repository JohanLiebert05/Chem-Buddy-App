import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/services/newsletter_curious_catalog.dart';
import '../../data/services/newsletter_service.dart';
import '../../data/services/regional_india_newsletter.dart';
import '../widgets/newsletter_hero_art.dart';
import '../widgets/organic_study_background.dart';
import 'newsletter_article_screen.dart';

enum _NewsletterTab { all, news, curious, india, saved }

/// ChemBuddy Newsletter — digital chemistry magazine & discovery hub.
///
/// Combines three sections:
/// A. Chemistry Around the World (live RSS headlines with honest status & attribution)
/// B. CURIOUS — Explore the Science Behind Everything (18 structured offline reads)
/// C. Regional · India (Indian chemistry journals & current Indian science news)
class NewsletterScreen extends StatefulWidget {
  const NewsletterScreen({
    super.key,
    this.service,
    this.indiaService,
    this.autoRefreshInterval = NewsletterService.autoRefreshInterval,
  });

  final NewsletterService? service;
  final NewsletterService? indiaService;
  final Duration autoRefreshInterval;

  @override
  State<NewsletterScreen> createState() => _NewsletterScreenState();
}

class _NewsletterScreenState extends State<NewsletterScreen>
    with WidgetsBindingObserver {
  late final NewsletterService _service = widget.service ?? NewsletterService();
  late final NewsletterService _indiaService = widget.indiaService ??
      NewsletterService(
        sources: IndiaNewsletterSources.feeds,
        cacheKey: 'newsletter_cache_india_v1',
        cacheTimeKey: 'newsletter_cache_time_india_v1',
        classifier: IndiaNewsletterSources.classifyRegional,
      );
  final _bookmarks = NewsletterBookmarks.instance;
  final _searchController = TextEditingController();

  _NewsletterTab _tab = _NewsletterTab.all;
  String _newsCategory = 'All';
  String _curiousTag = 'All';
  String _indiaCategory = 'All';
  String _query = '';
  int _newsVisibleCount = 8;
  int _curiousVisibleCount = 8;
  int _indiaVisibleCount = 6;

  bool _loadingNews = true;
  bool _loadingIndia = true;
  bool _syncingInBackground = false;
  bool _autoRefreshEnabled = true;
  int _freshStoriesBanner = 0;
  DateTime? _lastCheckAt;
  Timer? _autoRefreshTimer;
  NewsLoadResult? _newsResult;
  NewsLoadResult? _indiaResult;
  String? _newsError;
  String? _indiaError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(() {
      final q = _searchController.text.trim();
      if (q != _query) setState(() => _query = q);
    });
    _bookmarks.ensureLoaded();
    _initAutoRefresh();
    _fetchNews();
  }

  Future<void> _initAutoRefresh() async {
    final enabled = await _service.isAutoRefreshEnabled();
    if (!mounted) return;
    setState(() => _autoRefreshEnabled = enabled);
    _configureAutoTimer();
  }

  void _configureAutoTimer() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    if (!_autoRefreshEnabled || widget.autoRefreshInterval <= Duration.zero) {
      return;
    }
    _autoRefreshTimer = Timer.periodic(widget.autoRefreshInterval, (_) {
      if (mounted && !_loadingNews && !_syncingInBackground) {
        unawaited(_fetchNews(force: true, silent: true));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _autoRefreshEnabled &&
        !_loadingNews &&
        !_syncingInBackground) {
      final last = _lastCheckAt;
      if (last == null ||
          DateTime.now().difference(last) >= widget.autoRefreshInterval) {
        unawaited(_fetchNews(force: true, silent: true));
      }
    }
  }

  Future<void> _toggleAutoRefresh(bool enabled) async {
    setState(() => _autoRefreshEnabled = enabled);
    _configureAutoTimer();
    await _service.setAutoRefreshEnabled(enabled);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoRefreshTimer?.cancel();
    _searchController.dispose();
    if (widget.service == null) _service.close();
    if (widget.indiaService == null) _indiaService.close();
    super.dispose();
  }

  Future<void> _fetchNews({bool force = false, bool silent = false}) async {
    final hasExisting = _allNews.isNotEmpty;
    final hasExistingIndia = _allIndiaNews.isNotEmpty;
    setState(() {
      if (silent && (hasExisting || hasExistingIndia)) {
        _syncingInBackground = true;
      } else {
        _loadingNews = true;
        _loadingIndia = true;
        _newsError = null;
        _indiaError = null;
      }
    });
    _lastCheckAt = DateTime.now();
    var newlyArrived = 0;

    final worldFuture = () async {
      try {
        final previous = _allNews;
        final res = await _service.load(forceRefresh: force);
        if (silent && previous.isNotEmpty) {
          newlyArrived += NewsletterService.countNewStories(previous, res.items);
        }
        if (!mounted) return;
        setState(() {
          _newsResult = res;
          _newsError = null;
          _loadingNews = false;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          if (!hasExisting || !silent) _newsError = e.toString();
          _loadingNews = false;
        });
      }
    }();

    final indiaFuture = () async {
      try {
        final previous = _allIndiaNews;
        final res = await _indiaService.load(forceRefresh: force);
        if (silent && previous.isNotEmpty) {
          newlyArrived += NewsletterService.countNewStories(previous, res.items);
        }
        if (!mounted) return;
        setState(() {
          _indiaResult = res;
          _indiaError = null;
          _loadingIndia = false;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          if (!hasExistingIndia || !silent) _indiaError = e.toString();
          _loadingIndia = false;
        });
      }
    }();

    await Future.wait([worldFuture, indiaFuture]);
    if (!mounted) return;
    setState(() {
      _syncingInBackground = false;
      if (newlyArrived > 0) _freshStoriesBanner = newlyArrived;
    });
  }

  List<NewsItem> get _allIndiaNews => _indiaResult?.items ?? const [];

  List<NewsItem> get _filteredIndiaNews {
    final q = _query.toLowerCase();
    return _allIndiaNews.where((item) {
      if (_tab == _NewsletterTab.saved && !_bookmarks.isSaved(item.id)) {
        return false;
      }
      if (_tab != _NewsletterTab.saved &&
          _indiaCategory != 'All' &&
          item.category != _indiaCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.summary.toLowerCase().contains(q) ||
          item.source.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q);
    }).toList();
  }

  void _openSourceHealthSheet() {
    final colors = Theme.of(context).colorScheme;
    final statuses = _newsResult?.sourceStatuses ?? const <NewsSourceStatus>[];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sources & Auto-Updates',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'ChemBuddy polls credible publisher RSS feeds every ${widget.autoRefreshInterval.inMinutes} minutes while open and keeps cache fresh for ${NewsletterService.cacheTtl.inMinutes} minutes.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto-update headlines',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Silently refresh in the background & on resume'),
                  value: _autoRefreshEnabled,
                  onChanged: (v) async {
                    await _toggleAutoRefresh(v);
                    setSheet(() {});
                  },
                ),
                const Divider(),
                const SizedBox(height: 6),
                Text(
                  'FEED HEALTH',
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final s in [...NewsletterService.defaultSources, ...IndiaNewsletterSources.feeds])
                  Builder(
                    builder: (_) {
                      final allStatuses = [
                        ...statuses,
                        ...?_indiaResult?.sourceStatuses,
                      ];
                      final st = allStatuses.where((e) => e.name == s.name).firstOrNull;
                      final ok = st?.ok == true;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          st == null
                              ? Icons.schedule_rounded
                              : ok
                                  ? Icons.check_circle_rounded
                                  : Icons.cloud_off_rounded,
                          color: st == null
                              ? colors.onSurfaceVariant
                              : ok
                                  ? colors.primary
                                  : colors.tertiary,
                          size: 20,
                        ),
                        title: Text(
                          s.name,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                        subtitle: Text(
                          st == null
                              ? s.focus
                              : ok
                                  ? '${st.itemCount} items loaded'
                                  : (st.error ?? 'Unavailable'),
                          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                        ),
                        trailing: s.siteUrl.isNotEmpty
                            ? IconButton(
                                tooltip: 'Open publisher website',
                                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                                onPressed: () => openExternalPublisherUrl(context, s.siteUrl),
                              )
                            : null,
                      );
                    },
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _fetchNews(force: true);
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Check all feeds now'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<NewsItem> get _allNews => _newsResult?.items ?? const [];

  List<NewsItem> get _filteredNews {
    final q = _query.toLowerCase();
    return _allNews.where((item) {
      if (_tab == _NewsletterTab.saved && !_bookmarks.isSaved(item.id)) {
        return false;
      }
      if (_tab != _NewsletterTab.saved &&
          _newsCategory != 'All' &&
          item.category != _newsCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.summary.toLowerCase().contains(q) ||
          item.source.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q);
    }).toList();
  }

  List<CuriousRead> get _filteredCurious {
    final q = _query.toLowerCase();
    return curiousReads.where((r) {
      if (_tab == _NewsletterTab.saved && !_bookmarks.isSaved(r.id)) {
        return false;
      }
      if (_tab != _NewsletterTab.saved &&
          _curiousTag != 'All' &&
          r.tag != _curiousTag) {
        return false;
      }
      if (q.isEmpty) return true;
      return r.searchText.contains(q);
    }).toList();
  }

  void _openNews(NewsItem item) {
    AppHaptics.selection();
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => NewsletterNewsArticleScreen(
          item: item,
          allNews: _allNews,
        ),
      ),
    );
  }

  void _openCurious(CuriousRead read) {
    AppHaptics.selection();
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => NewsletterCuriousArticleScreen(read: read),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final todayLabel = DateFormat.yMMMMd().format(DateTime.now());

    return ChemistrySectionBackground(
      theme: _tab == _NewsletterTab.curious
          ? ChemistrySectionTheme.curious
          : ChemistrySectionTheme.journal,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Newsletter'),
          actions: [
            IconButton(
              tooltip: 'Sources & auto-update settings',
              icon: const Icon(Icons.tune_rounded),
              onPressed: _openSourceHealthSheet,
            ),
            IconButton(
              tooltip: 'Refresh chemistry news',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadingNews ? null : () => _fetchNews(force: true),
            ),
          ],
        ),
        body: ListenableBuilder(
          listenable: _bookmarks,
          builder: (context, _) {
            final newsList = _filteredNews;
            final indiaList = _filteredIndiaNews;
            final curiousList = _filteredCurious;
            final showFeatured = _query.isEmpty && _tab == _NewsletterTab.all;
            final featuredNews = showFeatured && _allNews.isNotEmpty ? _allNews.first : null;
            final featuredCurious = showFeatured && featuredNews == null
                ? curiousReads.last
                : null;

            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 720;
                final sideBySide = constraints.maxWidth >= 960;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1220),
                    child: RefreshIndicator(
                      onRefresh: () => _fetchNews(force: true),
                      child: ListView(
                        cacheExtent: 650,
                        addRepaintBoundaries: true,
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 44),
                        children: [
                          // Editorial Masthead
                          Text(
                            'EDITION · ${todayLabel.toUpperCase()}',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w800,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ChemBuddy Journal',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'World chemistry discoveries from credible publishers & curiosity-driven science reads.',
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.42,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Live Editorial Sync Status Bar
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: _openSourceHealthSheet,
                                child: Container(
                                  key: const ValueKey('newsletter-sync-status'),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: colors.primaryContainer.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _syncingInBackground
                                            ? Icons.sync_rounded
                                            : _autoRefreshEnabled
                                                ? Icons.verified_outlined
                                                : Icons.pause_circle_outline_rounded,
                                        size: 13.5,
                                        color: colors.onPrimaryContainer,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          _syncingInBackground
                                              ? 'Checking feeds…'
                                              : _newsResult?.fetchedAt != null
                                                  ? '${_autoRefreshEnabled ? "Auto-sync" : "Manual"} · Updated ${NewsletterService.freshnessLabel(_newsResult!.fetchedAt!)}'
                                                  : _autoRefreshEnabled
                                                      ? 'Auto-sync every ${widget.autoRefreshInterval.inMinutes}m'
                                                      : 'Auto-sync paused',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: colors.onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_newsResult != null && _newsResult!.sourceStatuses.isNotEmpty)
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _openSourceHealthSheet,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerHigh,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${_newsResult!.liveSourceCount}/${_newsResult!.sourceStatuses.length} feeds live',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (_freshStoriesBanner > 0) ...[
                            const SizedBox(height: 10),
                            Material(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => setState(() => _freshStoriesBanner = 0),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  child: Row(
                                    children: [
                                      Icon(Icons.fiber_new_rounded, color: colors.onPrimary, size: 19),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '$_freshStoriesBanner fresh chemistry ${_freshStoriesBanner == 1 ? "story" : "stories"} just arrived',
                                          style: TextStyle(
                                            color: colors.onPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.8,
                                          ),
                                        ),
                                      ),
                                      Icon(Icons.close_rounded, color: colors.onPrimary, size: 17),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),

                          // Search Bar
                          TextField(
                            key: const ValueKey('newsletter-search-field'),
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Search discoveries, topics, elements, articles…',
                              prefixIcon: const Icon(Icons.search_rounded, size: 20),
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: colors.surfaceContainer,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 13,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Section Switcher Pills
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              children: [
                                _TabPill(
                                  label: 'All',
                                  icon: Icons.dashboard_outlined,
                                  selected: _tab == _NewsletterTab.all,
                                  onTap: () => setState(() => _tab = _NewsletterTab.all),
                                ),
                                const SizedBox(width: 8),
                                _TabPill(
                                  label: 'World News',
                                  icon: Icons.public_rounded,
                                  selected: _tab == _NewsletterTab.news,
                                  onTap: () => setState(() => _tab = _NewsletterTab.news),
                                ),
                                const SizedBox(width: 8),
                                _TabPill(
                                  key: const ValueKey('newsletter-curious-tab'),
                                  label: 'CURIOUS',
                                  icon: Icons.lightbulb_outline_rounded,
                                  selected: _tab == _NewsletterTab.curious,
                                  onTap: () => setState(() => _tab = _NewsletterTab.curious),
                                ),
                                const SizedBox(width: 8),
                                _TabPill(
                                  key: const ValueKey('newsletter-india-tab'),
                                  label: 'India · Regional',
                                  icon: Icons.location_on_outlined,
                                  selected: _tab == _NewsletterTab.india,
                                  onTap: () => setState(() => _tab = _NewsletterTab.india),
                                ),
                                const SizedBox(width: 8),
                                _TabPill(
                                  key: const ValueKey('newsletter-saved-tab'),
                                  label: 'Saved (${_bookmarks.count})',
                                  icon: Icons.bookmark_outline_rounded,
                                  selected: _tab == _NewsletterTab.saved,
                                  onTap: () => setState(() => _tab = _NewsletterTab.saved),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Featured Hero Story
                          if (featuredNews != null) ...[
                            _FeaturedNewsCard(
                              item: featuredNews,
                              saved: _bookmarks.isSaved(featuredNews.id),
                              onSave: () => _bookmarks.toggle(featuredNews.id),
                              onTap: () => _openNews(featuredNews),
                            ),
                            const SizedBox(height: 24),
                          ] else if (featuredCurious != null) ...[
                            _FeaturedCuriousCard(
                              read: featuredCurious,
                              saved: _bookmarks.isSaved(featuredCurious.id),
                              onSave: () => _bookmarks.toggle(featuredCurious.id),
                              onTap: () => _openCurious(featuredCurious),
                            ),
                            const SizedBox(height: 24),
                          ],

                          // Section A: Chemistry Around the World
                          if (_tab == _NewsletterTab.all ||
                              _tab == _NewsletterTab.news ||
                              (_tab == _NewsletterTab.saved && newsList.isNotEmpty)) ...[
                            _SectionHeader(
                              eyebrow: 'SECTION A · LIVE RESEARCH FEED',
                              title: 'Chemistry Around the World',
                              subtitle:
                                  'Recent headlines attributed directly to credible scientific publishers.',
                            ),
                            const SizedBox(height: 10),
                            if (_tab != _NewsletterTab.saved) ...[
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: [
                                    for (final cat in newsCategories)
                                      Padding(
                                        padding: const EdgeInsets.only(right: 6),
                                        child: ChoiceChip(
                                          label: Text(cat),
                                          selected: _newsCategory == cat,
                                          onSelected: (_) {
                                            AppHaptics.selection();
                                            setState(() {
                                              _newsCategory = cat;
                                              _newsVisibleCount = 8;
                                            });
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            _buildNewsBody(newsList, wide),
                            const SizedBox(height: 28),
                          ],

                          // Section B (CURIOUS) + Section C (India Regional beside CURIOUS on wide screens)
                          if (_tab == _NewsletterTab.all) ...[
                            if (sideBySide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 6,
                                    child: _buildCuriousPanel(colors, curiousList, true),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    flex: 5,
                                    child: _buildIndiaPanel(colors, indiaList, false),
                                  ),
                                ],
                              )
                            else ...[
                              _buildCuriousPanel(colors, curiousList, wide),
                              const SizedBox(height: 22),
                              _buildIndiaPanel(colors, indiaList, wide),
                            ],
                          ] else if (_tab == _NewsletterTab.curious ||
                              (_tab == _NewsletterTab.saved && curiousList.isNotEmpty)) ...[
                            _buildCuriousPanel(colors, curiousList, wide),
                            if (_tab == _NewsletterTab.saved && indiaList.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              _buildIndiaPanel(colors, indiaList, wide),
                            ],
                          ] else if (_tab == _NewsletterTab.india ||
                              (_tab == _NewsletterTab.saved && indiaList.isNotEmpty)) ...[
                            _buildIndiaPanel(colors, indiaList, wide),
                          ],

                          // Empty state for Saved tab when nothing bookmarked yet
                          if (_tab == _NewsletterTab.saved &&
                              newsList.isEmpty &&
                              indiaList.isEmpty &&
                              curiousList.isEmpty) ...[
                            _EmptyNotice(
                              icon: Icons.bookmark_border_rounded,
                              title: 'No saved articles yet',
                              message:
                                  'Tap the bookmark icon on any World News story or CURIOUS deep read to save it here for quick reading later.',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildCuriousPanel(
    ColorScheme colors,
    List<CuriousRead> curiousList,
    bool wide,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: colors.tertiary.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            eyebrow: 'SECTION B · EXPLORATION MAGAZINE',
            title: 'CURIOUS — Explore the Science Behind Everything',
            subtitle:
                '${curiousReads.length} illustrated deep reads answering everyday & frontier chemistry questions.',
            accent: colors.tertiary,
          ),
          if (_tab != _NewsletterTab.saved) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in curiousTags)
                  ChoiceChip(
                    label: Text(tag),
                    selected: _curiousTag == tag,
                    onSelected: (_) {
                      AppHaptics.selection();
                      setState(() {
                        _curiousTag = tag;
                        _curiousVisibleCount = 8;
                      });
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          if (curiousList.isEmpty)
            const _EmptyNotice(
              icon: Icons.search_off_rounded,
              title: 'No CURIOUS reads match your filter',
              message: 'Try clearing your search keyword or switching to the All tag.',
            )
          else ...[
            _ResponsiveGrid(
              wide: wide,
              children: [
                for (final read in curiousList.take(_curiousVisibleCount))
                  RepaintBoundary(
                    child: _CuriousArticleCard(
                      read: read,
                      saved: _bookmarks.isSaved(read.id),
                      onSave: () => _bookmarks.toggle(read.id),
                      onTap: () => _openCurious(read),
                    ),
                  ),
              ],
            ),
            if (curiousList.length > _curiousVisibleCount) ...[
              const SizedBox(height: 14),
              Center(
                child: OutlinedButton.icon(
                  onPressed: () {
                    AppHaptics.selection();
                    setState(() => _curiousVisibleCount += 8);
                  },
                  icon: const Icon(Icons.expand_more_rounded, size: 18),
                  label: Text(
                    'Load more CURIOUS reads (${curiousList.length - _curiousVisibleCount} remaining)',
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildIndiaPanel(
    ColorScheme colors,
    List<NewsItem> indiaList,
    bool wide,
  ) {
    return Container(
      key: const ValueKey('newsletter-india-section'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            eyebrow: 'SECTION C · REGIONAL NEWSLETTER',
            title: 'India Chemistry & Science',
            subtitle:
                'Indian peer-reviewed journals (IASc, CSIR–NIScPR) & current national science reports.',
            accent: colors.primary,
          ),
          if (_tab != _NewsletterTab.saved) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final cat in indiaNewsCategories)
                  ChoiceChip(
                    label: Text(cat),
                    selected: _indiaCategory == cat,
                    onSelected: (_) {
                      AppHaptics.selection();
                      setState(() {
                        _indiaCategory = cat;
                        _indiaVisibleCount = 6;
                      });
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (_loadingIndia && _allIndiaNews.isEmpty)
            Container(
              height: 92,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surfaceContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'Checking IASc & The Hindu science feeds…',
                style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
              ),
            )
          else if (_indiaError != null && _allIndiaNews.isEmpty)
            LiquidGlassContainer(
              enableBlur: false,
              borderRadius: 18,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.rss_feed_rounded, size: 18, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Live Indian RSS feeds unavailable in this browser',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Open any verified Indian chemistry journal or science portal below directly.',
                    style: TextStyle(fontSize: 12.2, color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else if (indiaList.isEmpty)
            const _EmptyNotice(
              icon: Icons.filter_alt_off_outlined,
              title: 'No regional Indian stories match this filter',
              message: 'Switch categories or browse the verified Indian journals below.',
            )
          else ...[
            _ResponsiveGrid(
              wide: wide,
              children: [
                for (final item in indiaList.take(_indiaVisibleCount))
                  RepaintBoundary(
                    child: _NewsArticleCard(
                      item: item,
                      saved: _bookmarks.isSaved(item.id),
                      onSave: () => _bookmarks.toggle(item.id),
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NewsletterNewsArticleScreen(
                            item: item,
                            allNews: _allIndiaNews,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (indiaList.length > _indiaVisibleCount) ...[
              const SizedBox(height: 12),
              Center(
                child: OutlinedButton.icon(
                  onPressed: () {
                    AppHaptics.selection();
                    setState(() => _indiaVisibleCount += 6);
                  },
                  icon: const Icon(Icons.expand_more_rounded, size: 18),
                  label: Text(
                    'Load more India stories (${indiaList.length - _indiaVisibleCount} remaining)',
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 18),
          Text(
            'INDIAN JOURNALS & RESEARCH PORTALS',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w800,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 10),
          _ResponsiveGrid(
            wide: wide,
            children: [
              for (final j in IndiaNewsletterSources.journalsAndPortals)
                GlowCard(
                  borderRadius: 18,
                  onTap: () => openExternalPublisherUrl(context, j.url),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: 82,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                j.assetPath,
                                fit: BoxFit.cover,
                                cacheWidth: NewsletterHeroArt.computeCacheWidth(context),
                                gaplessPlayback: true,
                                filterQuality: FilterQuality.medium,
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.45),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.52),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    j.badge.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              j.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.2),
                            ),
                          ),
                          Icon(Icons.open_in_new_rounded, size: 15, color: colors.primary),
                        ],
                      ),
                      Text(
                        j.publisher,
                        style: TextStyle(fontSize: 11.2, fontWeight: FontWeight.w700, color: colors.primary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        j.focus,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.8, height: 1.35, color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNewsBody(List<NewsItem> newsList, bool wide) {
    final colors = Theme.of(context).colorScheme;
    if (_loadingNews && _allNews.isEmpty) {
      return Column(
        children: [
          for (var i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                height: 108,
                decoration: BoxDecoration(
                  color: colors.surfaceContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.center,
                child: Text(
                  i == 0 ? 'Checking credible chemistry RSS feeds…' : 'ScienceDaily · RSC · Phys.org · Nature · ACS',
                  style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
                ),
              ),
            ),
        ],
      );
    }

    if (_newsError != null && _allNews.isEmpty) {
      return LiquidGlassContainer(
        enableBlur: false,
        borderRadius: 22,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.rss_feed_rounded, color: colors.tertiary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Live RSS headlines unavailable right now',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _fetchNews(force: true),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Retry'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _newsError!,
              style: TextStyle(
                fontSize: 12.8,
                height: 1.45,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'VERIFIED PUBLISHER DIRECTORY',
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 0.9,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
            _ResponsiveGrid(
              wide: wide,
              children: [
                for (final pub in NewsletterService.crediblePublishers)
                  GlowCard(
                    borderRadius: 16,
                    onTap: () => openExternalPublisherUrl(context, pub.url),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            pub.badge,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pub.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                pub.focus,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 16,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    final statusParts = <String>[
      if (_newsResult?.fromCache == true) 'Offline cache',
      if (_newsResult?.fetchedAt != null)
        'Updated ${DateFormat.Hm().format(_newsResult!.fetchedAt!)}',
      if ((_newsResult?.failedSources.length ?? 0) > 0)
        '${_newsResult!.failedSources.length} feed(s) unreachable',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (statusParts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              statusParts.join(' · '),
              style: TextStyle(fontSize: 11.5, color: colors.onSurfaceVariant),
            ),
          ),
        if (newsList.isEmpty)
          const _EmptyNotice(
            icon: Icons.filter_alt_off_outlined,
            title: 'No news stories match this filter',
            message: 'Try switching categories or clearing your search.',
          )
        else ...[
          _ResponsiveGrid(
            wide: wide,
            children: [
              for (final item in newsList.take(_newsVisibleCount))
                RepaintBoundary(
                  child: _NewsArticleCard(
                    item: item,
                    saved: _bookmarks.isSaved(item.id),
                    onSave: () => _bookmarks.toggle(item.id),
                    onTap: () => _openNews(item),
                  ),
                ),
            ],
          ),
          if (newsList.length > _newsVisibleCount) ...[
            const SizedBox(height: 14),
            Center(
              child: OutlinedButton.icon(
                onPressed: () {
                  AppHaptics.selection();
                  setState(() => _newsVisibleCount += 8);
                },
                icon: const Icon(Icons.expand_more_rounded, size: 18),
                label: Text(
                  'Load more stories (${newsList.length - _newsVisibleCount} remaining)',
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.accent,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w800,
            color: accent ?? colors.primary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.35,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SpringPress(
      child: Material(
        color: selected ? colors.secondaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            AppHaptics.selection();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? colors.onSecondaryContainer
                      : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? colors.onSecondaryContainer
                        : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResponsiveGrid extends StatelessWidget {
  const _ResponsiveGrid({required this.wide, required this.children});
  final bool wide;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (!wide) {
      return Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            children[i],
          ],
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _FeaturedNewsCard extends StatelessWidget {
  const _FeaturedNewsCard({
    required this.item,
    required this.saved,
    required this.onSave,
    required this.onTap,
  });

  final NewsItem item;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlowCard(
      borderRadius: 26,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NewsletterArticleImage(
            imageUrl: item.imageUrl,
            category: item.category,
            label: 'Featured · ${item.category}',
            height: 192,
            featured: true,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (NewsletterService.isFreshToday(item.published))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'FRESH',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    Text(
                      '${item.source} · ${NewsletterService.freshnessLabel(item.published)} · ${item.readMinutes} min',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  size: 20,
                ),
                onPressed: onSave,
              ),
            ],
          ),
          Text(
            item.title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.35,
            ),
          ),
          if (item.summary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              item.summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeaturedCuriousCard extends StatelessWidget {
  const _FeaturedCuriousCard({
    required this.read,
    required this.saved,
    required this.onSave,
    required this.onTap,
  });

  final CuriousRead read;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlowCard(
      borderRadius: 26,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NewsletterHeroArt(
            seed: read.id,
            label: 'Featured Read · CURIOUS',
            emoji: read.emoji,
            imageAsset: read.heroAsset,
            height: 190,
            playful: true,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${read.tag} · ${DateFormat.MMMd().format(read.published)} · ${read.readMinutes} min read',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.tertiary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  size: 20,
                ),
                onPressed: onSave,
              ),
            ],
          ),
          Text(
            read.title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            read.intro,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsArticleCard extends StatelessWidget {
  const _NewsArticleCard({
    required this.item,
    required this.saved,
    required this.onSave,
    required this.onTap,
  });

  final NewsItem item;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlowCard(
      borderRadius: 22,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NewsletterArticleImage(
            imageUrl: item.imageUrl,
            category: item.category,
            label: item.category,
            height: 152,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (NewsletterService.isFreshToday(item.published)) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    'FRESH',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  '${item.source} · ${NewsletterService.freshnessLabel(item.published)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: saved ? 'Remove bookmark' : 'Save',
                icon: Icon(
                  saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  size: 19,
                ),
                onPressed: onSave,
              ),
            ],
          ),
          Text(
            item.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.28,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.8,
              height: 1.42,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${item.readMinutes} min summary · Tap to read',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CuriousArticleCard extends StatelessWidget {
  const _CuriousArticleCard({
    required this.read,
    required this.saved,
    required this.onSave,
    required this.onTap,
  });

  final CuriousRead read;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlowCard(
      borderRadius: 22,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NewsletterHeroArt(
            seed: read.id,
            label: read.tag,
            emoji: read.emoji,
            imageAsset: read.heroAsset,
            height: 148,
            playful: true,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${DateFormat.MMMd().format(read.published)} · ${read.readMinutes} min read',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.tertiary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: saved ? 'Remove bookmark' : 'Save',
                icon: Icon(
                  saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  size: 19,
                ),
                onPressed: onSave,
              ),
            ],
          ),
          Text(
            read.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.28,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            read.intro,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.8,
              height: 1.42,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyNotice extends StatelessWidget {
  const _EmptyNotice({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: colors.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.8, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
