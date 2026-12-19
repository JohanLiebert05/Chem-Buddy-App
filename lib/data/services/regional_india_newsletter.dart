import 'newsletter_service.dart';

/// Categories tailored to Indian chemistry journals, research institutions,
/// and national science developments.
const indiaNewsCategories = <String>[
  'All',
  'Journals',
  'CSIR & IISc',
  'Pharma & API',
  'Green Tech',
  'Materials',
  'Space & Nuclear',
  'Policy & Grants',
  'Science News',
];

class IndianJournalEntry {
  const IndianJournalEntry({
    required this.name,
    required this.publisher,
    required this.badge,
    required this.url,
    required this.focus,
    required this.assetPath,
  });

  final String name;
  final String publisher;
  final String badge;
  final String url;
  final String focus;
  final String assetPath;
}

/// Verified public RSS feeds covering Indian peer-reviewed chemistry journals
/// and current Indian science & technology reporting.
class IndiaNewsletterSources {
  const IndiaNewsletterSources._();

  static const feeds = <NewsFeedSource>[
    NewsFeedSource(
      'Journal of Chemical Sciences (IASc)',
      'https://link.springer.com/search.rss?facet-content-type=Article&facet-journal-id=12039',
      siteUrl: 'https://www.ias.ac.in/chemsci',
      focus: 'Indian Academy of Sciences peer-reviewed chemistry research',
    ),
    NewsFeedSource(
      'Bulletin of Materials Science (IASc)',
      'https://link.springer.com/search.rss?facet-content-type=Article&facet-journal-id=12034',
      siteUrl: 'https://www.ias.ac.in/matersci',
      focus: 'Solid-state, polymer, nano & energy materials from India',
    ),
    NewsFeedSource(
      'Resonance (IASc)',
      'https://link.springer.com/search.rss?facet-content-type=Article&facet-journal-id=12045',
      siteUrl: 'https://www.ias.ac.in/resonance',
      focus: 'Journal of Science Education — clear undergraduate & MSc explainers',
    ),
    NewsFeedSource(
      'The Hindu · Science',
      'https://www.thehindu.com/sci-tech/science/feeder/default.rss',
      siteUrl: 'https://www.thehindu.com/sci-tech/science/',
      focus: 'Current Indian science, CSIR/IISc discoveries & global breakthroughs',
    ),
    NewsFeedSource(
      'The Hindu · Sci-Tech',
      'https://www.thehindu.com/sci-tech/feeder/default.rss',
      siteUrl: 'https://www.thehindu.com/sci-tech/',
      focus: 'Indian tech, pharma manufacturing, policy & national labs',
    ),
  ];

  /// Verified directory of Indian chemistry journals, societies & official portals.
  static const journalsAndPortals = <IndianJournalEntry>[
    IndianJournalEntry(
      name: 'Journal of Chemical Sciences',
      publisher: 'IASc · Springer',
      badge: 'IASc',
      url: 'https://www.ias.ac.in/chemsci',
      focus: 'Flagship monthly Indian journal across organic, inorganic & physical chemistry',
      assetPath: 'assets/newsletter/news_discoveries.jpg',
    ),
    IndianJournalEntry(
      name: 'Current Science',
      publisher: 'Current Science Assoc. · IASc',
      badge: 'Open',
      url: 'https://www.currentscience.ac.in/',
      focus: 'Multidisciplinary peer-reviewed Indian research, chemistry reviews & commentary',
      assetPath: 'assets/newsletter/news_ai_chemistry.jpg',
    ),
    IndianJournalEntry(
      name: 'Indian Journal of Chemistry (IJC)',
      publisher: 'CSIR–NIScPR, New Delhi',
      badge: 'CSIR',
      url: 'https://or.niscpr.res.in/index.php/IJC',
      focus: 'Unified monthly journal covering organic, medicinal, inorganic & physical chemistry',
      assetPath: 'assets/newsletter/news_pharma.jpg',
    ),
    IndianJournalEntry(
      name: 'Bulletin of Materials Science',
      publisher: 'IASc · Springer',
      badge: 'Materials',
      url: 'https://www.ias.ac.in/matersci',
      focus: 'Nanomaterials, batteries, catalysts, polymers & advanced ceramics',
      assetPath: 'assets/newsletter/news_materials.jpg',
    ),
    IndianJournalEntry(
      name: 'Resonance – Science Education',
      publisher: 'IASc · Springer',
      badge: 'Edu',
      url: 'https://www.ias.ac.in/resonance',
      focus: 'Classic pedagogy essays written by leading Indian chemists & physicists',
      assetPath: 'assets/newsletter/cur_indigo_colour.jpg',
    ),
    IndianJournalEntry(
      name: 'CRSI — Chemical Research Society',
      publisher: 'CRSI India',
      badge: 'Society',
      url: 'https://crsi-india.org/',
      focus: 'National symposia, CRSI medals & Indian chemistry research community updates',
      assetPath: 'assets/newsletter/cur_rust_patina.jpg',
    ),
    IndianJournalEntry(
      name: 'PIB · Science & Technology',
      publisher: 'Govt. of India',
      badge: 'PIB',
      url: 'https://pib.gov.in/AllRelease.aspx?TheID=3',
      focus: 'Official DST, CSIR-NCL, DSIR, RDI fund & national mission announcements',
      assetPath: 'assets/newsletter/cur_superconductors.jpg',
    ),
    IndianJournalEntry(
      name: 'Dept. of Science & Technology',
      publisher: 'DST India',
      badge: 'DST',
      url: 'https://dst.gov.in/',
      focus: 'Research grants, fellowships, green hydrogen & deep-tech science programs',
      assetPath: 'assets/newsletter/news_green_chemistry.jpg',
    ),
    IndianJournalEntry(
      name: 'The Hindu · Science',
      publisher: 'The Hindu',
      badge: 'News',
      url: 'https://www.thehindu.com/sci-tech/science/',
      focus: 'Daily Indian science journalism covering labs, climate, pharma & chemistry',
      assetPath: 'assets/newsletter/news_environment.jpg',
    ),
  ];

  /// Maps an Indian regional story into a focused regional category chip.
  static String classifyRegional(String title, String summary, String source) {
    final t = '$title $summary $source'.toLowerCase();
    bool any(List<String> keys) => keys.any(t.contains);
    if (any(['csir', 'iisc', 'iit', 'ncl', 'iiser', 'barc', 'iict', 'tifr'])) {
      return 'CSIR & IISc';
    }
    if (any(['pharma', 'drug', 'vaccine', 'api', 'medic', 'biotech', 'cancer', 'clinical'])) {
      return 'Pharma & API';
    }
    if (any(['hydrogen', 'solar', 'green', 'sustain', 'carbon', 'battery', 'recycl', 'biofuel', 'climate'])) {
      return 'Green Tech';
    }
    if (any(['isro', 'space', 'missile', 'propellant', 'nuclear', 'rocket', 'chandrayaan', 'gaganyaan'])) {
      return 'Space & Nuclear';
    }
    if (any(['dst', 'anrf', 'policy', 'grant', 'fund', 'fellowship', 'ministry', 'budget'])) {
      return 'Policy & Grants';
    }
    if (any(['material', 'polymer', 'crystal', 'catalyst', 'alloy', 'ceramic', 'nano', 'graphene'])) {
      return 'Materials';
    }
    if (any(['journal of chemical sciences', 'bulletin of materials', 'resonance', 'synthesis', 'complex', 'spectro'])) {
      return 'Journals';
    }
    return 'Science News';
  }

  /// Resolves the matching bundled photograph for an Indian regional category.
  static String assetForCategory(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('journal')) return 'assets/newsletter/news_discoveries.jpg';
    if (lower.contains('csir') || lower.contains('iisc')) return 'assets/newsletter/cur_indigo_colour.jpg';
    if (lower.contains('pharma')) return 'assets/newsletter/news_pharma.jpg';
    if (lower.contains('green')) return 'assets/newsletter/news_green_chemistry.jpg';
    if (lower.contains('space') || lower.contains('nuclear')) {
      return 'assets/newsletter/cur_superconductors.jpg';
    }
    if (lower.contains('policy')) return 'assets/newsletter/news_ai_chemistry.jpg';
    if (lower.contains('material')) return 'assets/newsletter/news_materials.jpg';
    return 'assets/newsletter/news_environment.jpg';
  }
}
