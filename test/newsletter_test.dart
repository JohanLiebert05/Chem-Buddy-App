import 'dart:io';

import 'package:chem_buddy/data/services/intuition_lab_catalog.dart';
import 'package:chem_buddy/data/services/newsletter_curious_catalog.dart';
import 'package:chem_buddy/data/services/newsletter_service.dart';
import 'package:chem_buddy/data/services/regional_india_newsletter.dart';
import 'package:chem_buddy/presentation/screens/newsletter_article_screen.dart';
import 'package:chem_buddy/presentation/screens/newsletter_screen.dart';
import 'package:chem_buddy/presentation/widgets/newsletter_hero_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _sampleRss(DateTime recent) {
  String rfc(DateTime d) {
    final u = d.toUtc();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final dd = u.day.toString().padLeft(2, '0');
    final hh = u.hour.toString().padLeft(2, '0');
    final mm = u.minute.toString().padLeft(2, '0');
    return 'Wed, $dd ${months[u.month - 1]} ${u.year} $hh:$mm:00 GMT';
  }

  return '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0"><channel>
  <title>Chemistry Feed</title>
  <item>
    <title>New green chemistry catalyst turns CO2 into sustainable fuel</title>
    <link>https://example.org/green-catalyst</link>
    <pubDate>${rfc(recent)}</pubDate>
    <description><![CDATA[<p>Researchers report a recyclable catalyst for sustainable fuel production.</p>]]></description>
  </item>
  <item>
    <title>Nanoparticle drug delivery improves cancer therapy selectivity</title>
    <link>https://example.org/nano-drug</link>
    <pubDate>${rfc(recent.subtract(const Duration(days: 2)))}</pubDate>
    <description>Targeted lipid nanoparticle carriers reduce off-target toxicity.</description>
  </item>
  <item>
    <title>Outdated breakthrough from last year</title>
    <link>https://example.org/old</link>
    <pubDate>${rfc(recent.subtract(const Duration(days: 90)))}</pubDate>
    <description>This old story should be dropped so stale news never shows as current.</description>
  </item>
</channel></rss>
''';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NewsletterBookmarks.instance.clearMemoryForTest();
  });

  group('Newsletter service & catalogs', () {
    test('parses RSS, classifies topics, and filters out stale stories', () {
      final now = DateTime.now();
      final items = NewsletterService.parseFeed(_sampleRss(now), 'Test RSC');
      expect(items.length, 3);
      expect(items[0].category, 'Green Chemistry');
      expect(items[1].category, 'Nanotech');
      expect(NewsletterService.classify('Nobel Prize laureate in Chemistry'), 'Nobel & Awards');
      expect(NewsletterService.classify('Deep learning neural network predicts protein folding'), 'AI & Chemistry');
      expect(NewsletterService.classify('New antibiotic drug inhibitor discovered'), 'Pharma');
    });

    test('fetches live RSS and drops stories older than 45 days', () async {
      final now = DateTime.now();
      final client = MockClient((_) async => http.Response(_sampleRss(now), 200));
      final service = NewsletterService(
        client: client,
        sources: const [NewsFeedSource('Mock Feed', 'https://example.org/rss.xml')],
      );
      final res = await service.load(forceRefresh: true);
      expect(res.items.length, 2);
      expect(res.items.any((i) => i.title.contains('Outdated')), isFalse);
      expect(res.fromCache, isFalse);
    });

    test('all 18 CURIOUS deep reads contain all 8 required editorial sections', () {
      expect(curiousReads.length, 18);
      final ids = curiousReads.map((r) => r.id).toSet();
      expect(ids.length, 18);
      for (final r in curiousReads) {
        expect(r.title, isNotEmpty);
        expect(r.intro, isNotEmpty);
        expect(r.science, isNotEmpty);
        expect(r.chemical, isNotEmpty);
        expect(r.applications, isNotEmpty);
        expect(r.didYouKnow.length, inInclusiveRange(2, 4));
        expect(r.takeaways, isNotEmpty);
        expect(r.references, isNotEmpty);
      }
      expect(curiousReads.any((r) => r.smiles != null && r.smiles!.isNotEmpty), isTrue);
    });

    test('all CURIOUS topics, news categories & Indian journals map to existing bundled photos', () {
      for (final r in curiousReads) {
        expect(r.heroAsset, isNotNull, reason: 'Missing heroAsset for ${r.id}');
        expect(File(r.heroAsset!).existsSync(), isTrue, reason: 'Missing file ${r.heroAsset}');
      }
      for (final cat in newsCategories.where((c) => c != 'All')) {
        final asset = NewsletterHeroArt.assetForNewsCategory(cat);
        expect(File(asset).existsSync(), isTrue, reason: 'Missing news asset for $cat: $asset');
      }
      for (final j in IndiaNewsletterSources.journalsAndPortals) {
        expect(File(j.assetPath).existsSync(), isTrue, reason: 'Missing India asset for ${j.name}: ${j.assetPath}');
      }
      for (final cat in indiaNewsCategories.where((c) => c != 'All')) {
        final asset = IndiaNewsletterSources.assetForCategory(cat);
        expect(File(asset).existsSync(), isTrue, reason: 'Missing India cat asset for $cat: $asset');
      }
      expect(
        IndiaNewsletterSources.classifyRegional('CSIR-NCL develops solvent-free catalyst', '', 'The Hindu'),
        'CSIR & IISc',
      );
      expect(
        IndiaNewsletterSources.classifyRegional('Green hydrogen electrolyser breakthrough', '', 'PIB'),
        'Green Tech',
      );
      expect(
        IndiaNewsletterSources.classifyRegional('New drug API synthesis', '', 'IJC'),
        'Pharma & API',
      );
    });

    test('extracts RSS images from media:thumbnail and content:encoded', () {
      final xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/" xmlns:content="http://purl.org/rss/1.0/modules/content/">
<channel>
  <item>
    <title>Media thumbnail test</title>
    <link>https://example.org/a</link>
    <pubDate>Wed, 16 Dec 2026 08:00:00 GMT</pubDate>
    <media:thumbnail url="https://example.org/img.jpg?w=800&amp;q=80" />
  </item>
  <item>
    <title>Encoded img test</title>
    <link>https://example.org/b</link>
    <pubDate>Wed, 16 Dec 2026 09:00:00 GMT</pubDate>
    <content:encoded><![CDATA[<p><img src="https://example.org/b.jpg?a=1&amp;b=2" /></p>]]></content:encoded>
  </item>
</channel></rss>
''';
      final items = NewsletterService.parseFeed(xml, 'Mock');
      expect(items[0].imageUrl, 'https://example.org/img.jpg?w=800&q=80');
      expect(items[1].imageUrl, 'https://example.org/b.jpg?a=1&b=2');
    });

    test('Intuition Lab expanded cleanly to 30 valid unique experiments', () {
      expect(intuitionExperiments.length, 30);
      final ids = intuitionExperiments.map((e) => e.id).toSet();
      expect(ids.length, 30);
      for (final e in intuitionExperiments) {
        expect(e.options.length, 3);
        expect(e.correctIndex, inInclusiveRange(0, 2));
        expect(e.whyItHappens, isNotEmpty);
        expect(e.examTrap, isNotEmpty);
      }
    });

    test('Newsletter freshness helpers and feed health statuses work accurately', () async {
      final now = DateTime.now();
      expect(NewsletterService.cacheTtl, const Duration(minutes: 15));
      expect(NewsletterService.freshnessLabel(now.subtract(const Duration(seconds: 30)), now: now), 'Just now');
      expect(NewsletterService.freshnessLabel(now.subtract(const Duration(minutes: 18)), now: now), '18m ago');
      expect(NewsletterService.freshnessLabel(now.subtract(const Duration(hours: 4)), now: now), '4h ago');
      expect(NewsletterService.isFreshToday(now.subtract(const Duration(hours: 6)), now: now), isTrue);
      expect(NewsletterService.isFreshToday(now.subtract(const Duration(days: 3)), now: now), isFalse);

      final client = MockClient((_) async => http.Response(_sampleRss(now), 200));
      final service = NewsletterService(
        client: client,
        sources: const [NewsFeedSource('RSC Mock', 'https://example.org/rss.xml')],
      );
      final res = await service.load(forceRefresh: true);
      expect(res.sourceStatuses.length, 1);
      expect(res.sourceStatuses.first.ok, isTrue);
      expect(res.liveSourceCount, 1);
      expect(NewsletterService.countNewStories([res.items.first], res.items), 1);
    });
  });

  group('Newsletter UI & reading pages', () {
    testWidgets('renders news + CURIOUS, supports search, bookmarks & reader on mobile', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = MockClient((_) async => http.Response(_sampleRss(DateTime.now()), 200));
      final service = NewsletterService(
        client: client,
        sources: const [NewsFeedSource('Chemistry World (RSC)', 'https://example.org/rss.xml')],
      );

      final indiaClient = MockClient((_) async => http.Response(_sampleRss(DateTime.now()), 200));
      final indiaService = NewsletterService(
        client: indiaClient,
        sources: const [NewsFeedSource('The Hindu · Science', 'https://example.org/th.xml')],
        cacheKey: 'test_india_cache_mobile',
        cacheTimeKey: 'test_india_time_mobile',
        classifier: IndiaNewsletterSources.classifyRegional,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: NewsletterScreen(service: service, indiaService: indiaService),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ChemBuddy Journal'), findsOneWidget);
      expect(find.textContaining('New green chemistry catalyst'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Chemistry Around the World'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chemistry Around the World'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('CURIOUS — Explore the Science Behind Everything'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('CURIOUS — Explore the Science Behind Everything'), findsOneWidget);

      // Search filters down to caffeine article in CURIOUS
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('newsletter-search-field')),
        -400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('newsletter-search-field')), 'caffeine');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('How does caffeine keep you awake?'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('How does caffeine keep you awake?'));
      await tester.pumpAndSettle();

      expect(find.byType(NewsletterCuriousArticleScreen), findsOneWidget);
      expect(find.text('Introduction'), findsOneWidget);
      expect(find.text('The Science Behind It'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Chemical Perspective'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chemical Perspective'), findsOneWidget);
      expect(find.byType(SvgPicture), findsOneWidget);

      // Bookmark it, go back, check Saved tab
      await tester.tap(find.byTooltip('Save article'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('newsletter-search-field')),
        -400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('newsletter-search-field')), '');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('newsletter-saved-tab')));
      await tester.tap(find.byKey(const ValueKey('newsletter-saved-tab')));
      await tester.pumpAndSettle();
      expect(find.text('Saved (1)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('How does caffeine keep you awake?'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('How does caffeine keep you awake?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows honest error state + verified publishers when feeds fail (desktop layout)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = MockClient((_) async => http.Response('Offline', 503));
      final service = NewsletterService(
        client: client,
        sources: const [NewsFeedSource('Nature · Chemistry', 'https://example.org/nchem.rss')],
      );

      final indiaService = NewsletterService(
        client: client,
        sources: const [NewsFeedSource('Journal of Chemical Sciences (IASc)', 'https://example.org/ias.xml')],
        cacheKey: 'test_india_cache',
        cacheTimeKey: 'test_india_time',
        classifier: IndiaNewsletterSources.classifyRegional,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: NewsletterScreen(service: service, indiaService: indiaService),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Live RSS headlines unavailable right now'), findsOneWidget);
      expect(find.text('Nature Chemistry'), findsOneWidget);
      expect(find.text('Chemical & Engineering News'), findsOneWidget);
      expect(find.text('Chemistry World'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('newsletter-india-section')),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('newsletter-india-section')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('newsletter-india-tab')),
        -400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('newsletter-india-tab')));
      await tester.tap(find.byKey(const ValueKey('newsletter-india-tab')));
      await tester.pumpAndSettle();
      expect(find.text('India Chemistry & Science'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Journal of Chemical Sciences'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Journal of Chemical Sciences'), findsOneWidget);
      expect(find.text('Current Science'), findsOneWidget);
      expect(find.text('Indian Journal of Chemistry (IJC)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
