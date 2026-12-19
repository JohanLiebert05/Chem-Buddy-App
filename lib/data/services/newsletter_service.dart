import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xml/xml.dart';

/// Topic tags for news filtering.
const newsCategories = <String>[
  'All',
  'Discoveries',
  'Nanotech',
  'Pharma',
  'Green Chemistry',
  'Materials',
  'Environment',
  'AI & Chemistry',
  'Industry',
  'Nobel & Awards',
];

/// A single live news item. Only the publisher's own headline, excerpt and
/// link are kept; the full text always lives at [link] (no republishing).
class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.link,
    required this.source,
    required this.published,
    required this.category,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String summary;
  final String link;
  final String source;
  final DateTime published;
  final String category;
  final String? imageUrl;

  int get readMinutes =>
      ((summary.split(RegExp(r'\s+')).length) / 200).ceil().clamp(1, 15);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'summary': summary,
    'link': link,
    'source': source,
    'published': published.toIso8601String(),
    'category': category,
    'imageUrl': imageUrl,
  };

  static NewsItem? fromJson(Map<String, dynamic> j) {
    final date = DateTime.tryParse('${j['published']}');
    if (date == null || j['title'] == null || j['link'] == null) return null;
    return NewsItem(
      id: '${j['id']}',
      title: '${j['title']}',
      summary: '${j['summary'] ?? ''}',
      link: '${j['link']}',
      source: '${j['source'] ?? ''}',
      published: date,
      category: '${j['category'] ?? 'Discoveries'}',
      imageUrl: j['imageUrl'] as String?,
    );
  }
}

class NewsFeedSource {
  const NewsFeedSource(this.name, this.url, {this.siteUrl = '', this.focus = ''});
  final String name;
  final String url;
  final String siteUrl;
  final String focus;
}

class CrediblePublisher {
  const CrediblePublisher({
    required this.name,
    required this.badge,
    required this.url,
    required this.focus,
  });
  final String name;
  final String badge;
  final String url;
  final String focus;
}

/// Per-publisher health snapshot captured on every refresh cycle.
class NewsSourceStatus {
  const NewsSourceStatus({
    required this.name,
    required this.siteUrl,
    required this.ok,
    this.itemCount = 0,
    this.error,
  });

  final String name;
  final String siteUrl;
  final bool ok;
  final int itemCount;
  final String? error;
}

/// Result of a refresh: items plus honest status for the UI.
class NewsLoadResult {
  const NewsLoadResult({
    required this.items,
    this.fromCache = false,
    this.fetchedAt,
    this.failedSources = const [],
    this.sourceStatuses = const [],
  });
  final List<NewsItem> items;
  final bool fromCache;
  final DateTime? fetchedAt;
  final List<String> failedSources;
  final List<NewsSourceStatus> sourceStatuses;

  int get liveSourceCount => sourceStatuses.where((s) => s.ok).length;
}

/// Fetches chemistry news from public publisher RSS feeds, classifies it and
/// caches the last good result for offline reading.
class NewsletterService {
  NewsletterService({
    http.Client? client,
    List<NewsFeedSource>? sources,
    this.cacheKey = _defaultCacheKey,
    this.cacheTimeKey = _defaultCacheTimeKey,
    this.classifier,
  }) : _ownsClient = client == null,
       _client = client ?? http.Client(),
       sources = sources ?? defaultSources;

  final bool _ownsClient;
  final String cacheKey;
  final String cacheTimeKey;
  final String Function(String title, String summary, String source)? classifier;

  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Public RSS feeds. Individual feeds may change or block; failures are
  /// isolated and reported rather than hidden.
  static const defaultSources = <NewsFeedSource>[
    NewsFeedSource(
      'ScienceDaily · Chemistry',
      'https://www.sciencedaily.com/rss/matter_energy/chemistry.xml',
      siteUrl: 'https://www.sciencedaily.com/news/matter_energy/chemistry/',
      focus: 'University discoveries, materials, catalysis',
    ),
    NewsFeedSource(
      'Chemistry World (RSC)',
      'https://www.chemistryworld.com/rss',
      siteUrl: 'https://www.chemistryworld.com/',
      focus: 'Royal Society of Chemistry news & features',
    ),
    NewsFeedSource(
      'Phys.org · Chemistry',
      'https://phys.org/rss-feed/chemistry-news/',
      siteUrl: 'https://phys.org/chemistry-news/',
      focus: 'Nanotech, polymers, physical & green chemistry',
    ),
    NewsFeedSource(
      'Nature · Chemistry',
      'https://www.nature.com/nchem.rss',
      siteUrl: 'https://www.nature.com/nchem/',
      focus: 'Peer-reviewed breakthroughs from Nature Chemistry',
    ),
    NewsFeedSource(
      'C&EN (ACS)',
      'https://cen.acs.org/feeds/rss/latestnews.xml',
      siteUrl: 'https://cen.acs.org/',
      focus: 'American Chemical Society latest news & industry',
    ),
  ];

  /// Verified publisher links shown as a reliable reading directory whenever
  /// a device is offline or a web browser blocks cross-origin RSS fetches.
  static const crediblePublishers = <CrediblePublisher>[
    CrediblePublisher(
      name: 'Nature Chemistry',
      badge: 'Nature',
      url: 'https://www.nature.com/nchem/',
      focus: 'Landmark peer-reviewed discoveries across all branches of chemistry',
    ),
    CrediblePublisher(
      name: 'Chemical & Engineering News',
      badge: 'ACS',
      url: 'https://cen.acs.org/',
      focus: 'Weekly chemistry news, pharma, green tech & global policy',
    ),
    CrediblePublisher(
      name: 'Chemistry World',
      badge: 'RSC',
      url: 'https://www.chemistryworld.com/',
      focus: 'Research updates, Nobel coverage & career features',
    ),
    CrediblePublisher(
      name: 'Science · Chemistry',
      badge: 'AAAS',
      url: 'https://www.science.org/topic/chemistry',
      focus: 'High-impact breakthroughs in synthesis, catalysis & materials',
    ),
    CrediblePublisher(
      name: 'ScienceDaily Chemistry',
      badge: 'News',
      url: 'https://www.sciencedaily.com/news/matter_energy/chemistry/',
      focus: 'Press releases from leading universities & national labs',
    ),
    CrediblePublisher(
      name: 'Phys.org Chemistry',
      badge: 'News',
      url: 'https://phys.org/chemistry-news/',
      focus: 'Daily nanotech, energy storage, AI & environmental reports',
    ),
  ];

  /// Ranks related news items by shared category and title keywords.
  static List<NewsItem> relatedTo(NewsItem item, List<NewsItem> pool, {int limit = 3}) {
    final words = item.title
        .toLowerCase()
        .split(RegExp(r'\W+'))
        .where((w) => w.length >= 4)
        .toSet();
    final scored = <(NewsItem, int)>[];
    for (final other in pool) {
      if (other.id == item.id) continue;
      var score = other.category == item.category ? 3 : 0;
      final ow = other.title.toLowerCase().split(RegExp(r'\W+')).toSet();
      score += words.intersection(ow).length;
      if (score > 0) scored.add((other, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }

  static const _defaultCacheKey = 'newsletter_cache_v1';
  static const _defaultCacheTimeKey = 'newsletter_cache_time_v1';
  static const _autoUpdateKey = 'newsletter_auto_update_v1';
  static const maxAge = Duration(days: 45);

  /// Shorter freshness TTL so returning readers routinely get fresher news.
  static const cacheTtl = Duration(minutes: 15);

  /// Interval for automatic silent background checks while Newsletter is open.
  static const autoRefreshInterval = Duration(minutes: 5);

  /// Returns a crisp editorial freshness label (e.g. "12m ago", "3h ago", "2d ago").
  static String freshnessLabel(DateTime published, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final diff = ref.difference(published);
    if (diff.isNegative || diff.inMinutes < 2) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[published.month - 1]} ${published.day}';
  }

  /// True for stories published within the last 24 hours.
  static bool isFreshToday(DateTime published, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    return ref.difference(published) < const Duration(hours: 24) &&
        !published.isAfter(ref.add(const Duration(hours: 2)));
  }

  /// Counts how many items in [incoming] were not previously present in [existing].
  static int countNewStories(List<NewsItem> existing, List<NewsItem> incoming) {
    final prevIds = existing.map((e) => e.id).toSet();
    return incoming.where((item) => !prevIds.contains(item.id)).length;
  }

  Future<bool> isAutoRefreshEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoUpdateKey) ?? true;
  }

  Future<void> setAutoRefreshEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoUpdateKey, enabled);
  }

  final http.Client _client;
  final List<NewsFeedSource> sources;

  Future<NewsLoadResult> load({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final cachedAt = DateTime.tryParse(prefs.getString(cacheTimeKey) ?? '');
    final fresh =
        cachedAt != null && DateTime.now().difference(cachedAt) < cacheTtl;
    if (!forceRefresh && fresh) {
      final cached = _readCache(prefs);
      if (cached.isNotEmpty) {
        return NewsLoadResult(
          items: cached,
          fromCache: true,
          fetchedAt: cachedAt,
        );
      }
    }

    final failed = <String>[];
    final statuses = <NewsSourceStatus>[];
    final all = <NewsItem>[];
    await Future.wait(
      sources.map((s) async {
        try {
          final res = await _client
              .get(
                Uri.parse(s.url),
                headers: const {
                  'User-Agent': 'ChemBuddy/1.0 (educational news reader)',
                  'Accept': 'application/rss+xml, application/xml, text/xml',
                },
              )
              .timeout(const Duration(seconds: 12));
          if (res.statusCode != 200) {
            failed.add(s.name);
            statuses.add(
              NewsSourceStatus(
                name: s.name,
                siteUrl: s.siteUrl,
                ok: false,
                error: 'HTTP ${res.statusCode}',
              ),
            );
            return;
          }
          final parsed = parseFeed(
            utf8.decode(res.bodyBytes),
            s.name,
            classifier: classifier,
          );
          all.addAll(parsed);
          statuses.add(
            NewsSourceStatus(
              name: s.name,
              siteUrl: s.siteUrl,
              ok: true,
              itemCount: parsed.length,
            ),
          );
        } catch (e) {
          debugPrint('[Newsletter] ${s.name} failed: $e');
          failed.add(s.name);
          statuses.add(
            NewsSourceStatus(
              name: s.name,
              siteUrl: s.siteUrl,
              ok: false,
              error: kIsWeb ? 'Blocked by browser CORS policy' : 'Unreachable',
            ),
          );
        }
      }),
    );

    final items = _dedupeAndFilter(all);
    if (items.isNotEmpty) {
      final now = DateTime.now();
      await prefs.setString(
        cacheKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(cacheTimeKey, now.toIso8601String());
      return NewsLoadResult(
        items: items,
        fetchedAt: now,
        failedSources: failed,
        sourceStatuses: statuses,
      );
    }
    // Nothing fetched: fall back to last good cache (clearly flagged) if any.
    final cached = _readCache(prefs);
    if (cached.isNotEmpty) {
      return NewsLoadResult(
        items: cached,
        fromCache: true,
        fetchedAt: cachedAt,
        failedSources: failed,
        sourceStatuses: statuses,
      );
    }
    throw NewsLoadException(
      kIsWeb
          ? 'Live RSS feeds are blocked by browser CORS policy in web preview. Open ChemBuddy on Android for automatic live headlines, or browse the verified publishers below and read CURIOUS offline.'
          : (failed.isEmpty
                ? 'No recent chemistry stories were found within the last 45 days.'
                : 'Could not reach live feeds: ${failed.join(', ')}. Check your connection and tap Retry.'),
    );
  }

  List<NewsItem> _readCache(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(cacheKey);
      if (raw == null) return const [];
      final list = (jsonDecode(raw) as List)
          .map((e) => NewsItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .whereType<NewsItem>()
          .toList();
      return _dedupeAndFilter(list);
    } catch (_) {
      return const [];
    }
  }

  /// Drops stale items so old stories are never shown as current news.
  List<NewsItem> _dedupeAndFilter(List<NewsItem> input) {
    final cutoff = DateTime.now().subtract(maxAge);
    final seen = <String>{};
    final out = <NewsItem>[];
    for (final i in input) {
      if (i.published.isBefore(cutoff)) continue;
      if (i.published.isAfter(DateTime.now().add(const Duration(days: 2)))) {
        continue;
      }
      final key = i.title.toLowerCase().replaceAll(RegExp(r'\W+'), '');
      if (!seen.add(key)) continue;
      out.add(i);
    }
    out.sort((a, b) => b.published.compareTo(a.published));
    return out;
  }

  @visibleForTesting
  static List<NewsItem> parseFeed(
    String xml,
    String sourceName, {
    String Function(String title, String summary, String source)? classifier,
  }) {
    final doc = XmlDocument.parse(xml);
    final out = <NewsItem>[];
    final entries = [
      ...doc.findAllElements('item'),
      ...doc.findAllElements('entry'),
    ];
    for (final e in entries) {
      String? text(String n) {
        final el = e.findElements(n).firstOrNull;
        final t = el?.innerText.trim();
        return (t == null || t.isEmpty) ? null : t;
      }

      final title = _clean(text('title') ?? '');
      var link = text('link');
      link ??= e.findElements('link').firstOrNull?.getAttribute('href');
      final dateRaw =
          text('pubDate') ??
          text('dc:date') ??
          text('published') ??
          text('updated');
      final date = parseDate(dateRaw);
      if (title.isEmpty || link == null || date == null) continue;
      final summary = _clean(
        text('description') ?? text('summary') ?? text('content:encoded') ?? '',
      );
      out.add(
        NewsItem(
          id: link,
          title: title,
          summary: summary.length > 700
              ? '${summary.substring(0, 697)}…'
              : summary,
          link: link,
          source: sourceName,
          published: date,
          category: classifier != null
              ? classifier(title, summary, sourceName)
              : classify('$title $summary'),
          imageUrl: _imageOf(e),
        ),
      );
    }
    return out;
  }

  static String? _imageOf(XmlElement e) {
    for (final el in e.descendantElements) {
      final local = el.name.local.toLowerCase();
      if (local == 'thumbnail' || local == 'content') {
        final u = el.getAttribute('url')?.replaceAll('&amp;', '&');
        final type = (el.getAttribute('type') ?? '').toLowerCase();
        if (u != null &&
            u.startsWith('http') &&
            (type.isEmpty || type.startsWith('image'))) {
          return u;
        }
      }
      if (local == 'enclosure' &&
          (el.getAttribute('type') ?? '').toLowerCase().startsWith('image')) {
        final u = el.getAttribute('url')?.replaceAll('&amp;', '&');
        if (u != null && u.startsWith('http')) return u;
      }
    }
    final htmlParts = [
      e.findElements('description').firstOrNull?.innerText ?? '',
      e.findElements('content:encoded').firstOrNull?.innerText ?? '',
      e.findElements('content').firstOrNull?.innerText ?? '',
      e.findElements('summary').firstOrNull?.innerText ?? '',
    ];
    final imgRegex = RegExp(
      r'''<img[^>]+(?:src|data-src)=["'](https?://[^"']+)["']''',
      caseSensitive: false,
    );
    for (final html in htmlParts) {
      final m = imgRegex.firstMatch(html);
      final u = m?.group(1)?.replaceAll('&amp;', '&');
      if (u != null && u.startsWith('http')) return u;
    }
    return null;
  }

  static String _clean(String s) {
    return s
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @visibleForTesting
  static String classify(String text) {
    final t = text.toLowerCase();
    bool any(List<String> k) => k.any(t.contains);
    if (any(['nobel', 'prize', 'laureate', 'award'])) return 'Nobel & Awards';
    if (any(['nanoparticle', 'nanomaterial', 'nanotech', 'nanomedicine', 'quantum dot', 'nanostructure'])) return 'Nanotech';
    if (any(['machine learning', 'artificial intelligence', ' ai ', 'neural network', 'deep learning', 'ai-'])) return 'AI & Chemistry';
    if (any(['drug', 'pharma', 'therapeutic', 'antibiotic', 'cancer', 'medicin', 'inhibitor', 'vaccine'])) return 'Pharma';
    if (any(['green chemistry', 'sustainab', 'recycl', 'biodegrad', 'renewable', 'biofuel', 'hydrogen'])) return 'Green Chemistry';
    if (any(['climate', 'pollut', 'carbon dioxide', 'co2', 'emission', 'atmospher', 'environment', 'water treatment', 'pfas'])) return 'Environment';
    if (any(['polymer', 'battery', 'catalyst', 'material', 'crystal', 'perovskite', 'semiconductor', 'graphene', 'framework', 'mof'])) return 'Materials';
    if (any(['industry', 'manufactur', 'plant', 'process', 'chemical engineering', 'company', 'market'])) return 'Industry';
    return 'Discoveries';
  }

  @visibleForTesting
  static DateTime? parseDate(String? raw) {
    if (raw == null) return null;
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso;
    // RFC-822: "Wed, 02 Oct 2024 08:00:00 GMT" / "+0000"
    final m = RegExp(
      r'(\d{1,2})\s+([A-Za-z]{3})[a-z]*\s+(\d{4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?',
    ).firstMatch(raw);
    if (m == null) return null;
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    final mo = months[m.group(2)!.toLowerCase()];
    if (mo == null) return null;
    return DateTime.utc(
      int.parse(m.group(3)!),
      mo,
      int.parse(m.group(1)!),
      int.parse(m.group(4)!),
      int.parse(m.group(5)!),
      int.tryParse(m.group(6) ?? '0') ?? 0,
    ).toLocal();
  }
}

class NewsLoadException implements Exception {
  NewsLoadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Saved-article storage (news links and Curious read ids).
class NewsletterBookmarks extends ChangeNotifier {
  NewsletterBookmarks._();
  static final NewsletterBookmarks instance = NewsletterBookmarks._();
  static const _key = 'newsletter_bookmarks_v1';
  final Set<String> _ids = {};
  bool _loaded = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _ids.addAll(prefs.getStringList(_key) ?? const []);
    _loaded = true;
    notifyListeners();
  }

  bool isSaved(String id) => _ids.contains(id);
  int get count => _ids.length;

  /// Test helper: resets loaded bookmark cache.
  @visibleForTesting
  void clearMemoryForTest() {
    _ids.clear();
    _loaded = false;
  }

  Future<void> toggle(String id) async {
    await ensureLoaded();
    if (!_ids.remove(id)) _ids.add(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _ids.toList());
  }
}
