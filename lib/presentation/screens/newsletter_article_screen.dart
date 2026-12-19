import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/chemistry/smiles_svg_generator.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../core/widgets/glow_card.dart';
import '../../data/services/newsletter_curious_catalog.dart';
import '../../data/services/newsletter_service.dart';
import '../widgets/newsletter_hero_art.dart';
import '../widgets/organic_study_background.dart';
import 'intuition_lab_screen.dart';
import 'study_mode_screen.dart';

Future<void> _shareText(BuildContext context, String text, String subject) async {
  try {
    await Share.share(text, subject: subject);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copied article details to clipboard.')),
      );
    }
  }
}

Future<void> openExternalPublisherUrl(BuildContext context, String rawUrl) async {
  final uri = Uri.tryParse(rawUrl);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid publisher link.')),
      );
    }
    return;
  }
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched) {
    await Clipboard.setData(ClipboardData(text: rawUrl));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open browser. Link copied.')),
      );
    }
  }
}

/// Reading page for a live chemistry news excerpt (always attributes & links
/// back to the original publisher rather than republishing copyrighted text).
class NewsletterNewsArticleScreen extends StatelessWidget {
  const NewsletterNewsArticleScreen({
    super.key,
    required this.item,
    required this.allNews,
  });

  final NewsItem item;
  final List<NewsItem> allNews;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bookmarks = NewsletterBookmarks.instance;
    final related = NewsletterService.relatedTo(item, allNews);
    final dateStr = DateFormat.yMMMd().format(item.published);

    return OrganicStudyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('World News'),
          actions: [
            ListenableBuilder(
              listenable: bookmarks,
              builder: (context, _) {
                final saved = bookmarks.isSaved(item.id);
                return IconButton(
                  tooltip: saved ? 'Remove bookmark' : 'Save article',
                  icon: Icon(
                    saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  ),
                  onPressed: () {
                    AppHaptics.selection();
                    bookmarks.toggle(item.id);
                  },
                );
              },
            ),
            IconButton(
              tooltip: 'Share article',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => _shareText(
                context,
                '${item.title}\nSource: ${item.source}\n${item.link}',
                item.title,
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                // Hero visual: publisher thumbnail with bundled category photo fallback
                if (item.imageUrl != null && item.imageUrl!.startsWith('http'))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(
                        item.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => NewsletterHeroArt(
                          seed: item.category,
                          label: item.category,
                          imageAsset: NewsletterHeroArt.assetForNewsCategory(item.category),
                          height: 220,
                        ),
                      ),
                    ),
                  )
                else
                  NewsletterHeroArt(
                    seed: item.category,
                    label: item.category,
                    imageAsset: NewsletterHeroArt.assetForNewsCategory(item.category),
                    height: 220,
                  ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _MetaChip(label: item.category, emphasized: true),
                    _MetaChip(label: item.source),
                    Text(
                      '$dateStr · ${item.readMinutes} min summary',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    height: 1.24,
                  ),
                ),
                const SizedBox(height: 16),
                GlowCard(
                  borderRadius: 22,
                  backgroundColor: colors.surfaceContainerLow,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SUMMARY EXCERPT',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.9,
                          fontWeight: FontWeight.w800,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item.summary.isNotEmpty
                            ? item.summary
                            : 'Open the original publication below to read the full report.',
                        style: TextStyle(
                          fontSize: 15.5,
                          height: 1.62,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.verified_outlined,
                              size: 17,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Original reporting by ${item.source}. ChemBuddy displays only the publisher’s excerpt and links directly to the source.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          SpringPress(
                            child: FilledButton.icon(
                              onPressed: () => openExternalPublisherUrl(context, item.link),
                              icon: const Icon(Icons.open_in_new_rounded, size: 18),
                              label: Text('Read full article at ${item.source}'),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: item.link));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Source URL copied.')),
                              );
                            },
                            icon: const Icon(Icons.link_rounded, size: 18),
                            label: const Text('Copy link'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (related.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  Text(
                    'Related Stories',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final rel in related)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlowCard(
                        borderRadius: 18,
                        onTap: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => NewsletterNewsArticleScreen(
                              item: rel,
                              allNews: allNews,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${rel.category} · ${rel.source}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              rel.title,
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back to Newsletter'),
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

/// Magazine reading page for a CURIOUS explainer containing all 8 required sections.
class NewsletterCuriousArticleScreen extends StatelessWidget {
  const NewsletterCuriousArticleScreen({super.key, required this.read});

  final CuriousRead read;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bookmarks = NewsletterBookmarks.instance;
    final related = relatedCuriousReads(read);
    final dateStr = DateFormat.yMMMd().format(read.published);
    final structureSvg = read.smiles != null && read.smiles!.isNotEmpty
        ? SmilesSvgGenerator.generateSvg(
            read.smiles!,
            title: read.structureCaption ?? read.title,
          )
        : '';

    return OrganicStudyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('CURIOUS · Deep Read'),
          actions: [
            ListenableBuilder(
              listenable: bookmarks,
              builder: (context, _) {
                final saved = bookmarks.isSaved(read.id);
                return IconButton(
                  tooltip: saved ? 'Remove bookmark' : 'Save article',
                  icon: Icon(
                    saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  ),
                  onPressed: () {
                    AppHaptics.selection();
                    bookmarks.toggle(read.id);
                  },
                );
              },
            ),
            IconButton(
              tooltip: 'Share article',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => _shareText(
                context,
                '${read.title}\n\n${read.intro}\n\n— Read on ChemBuddy CURIOUS',
                read.title,
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 44),
              children: [
                NewsletterHeroArt(
                  seed: read.id,
                  label: 'CURIOUS · ${read.tag}',
                  emoji: read.emoji,
                  imageAsset: read.heroAsset,
                  height: 230,
                  playful: true,
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _MetaChip(label: read.tag, emphasized: true),
                    _MetaChip(label: read.author),
                    Text(
                      '$dateStr · ${read.readMinutes} min read',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // 1. Title
                Text(
                  read.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    height: 1.22,
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Introduction
                _SectionBlock(
                  icon: Icons.auto_stories_outlined,
                  title: 'Introduction',
                  accent: colors.primary,
                  child: Text(
                    read.intro,
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.62,
                      color: colors.onSurface,
                    ),
                  ),
                ),

                // 3. The Science Behind It
                _SectionBlock(
                  icon: Icons.psychology_outlined,
                  title: 'The Science Behind It',
                  accent: colors.secondary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final p in read.science)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            p,
                            style: TextStyle(
                              fontSize: 14.8,
                              height: 1.58,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // 4. Chemical Perspective
                _SectionBlock(
                  icon: Icons.science_outlined,
                  title: 'Chemical Perspective',
                  accent: colors.tertiary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final p in read.chemical)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            p,
                            style: TextStyle(
                              fontSize: 14.6,
                              height: 1.56,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      if (read.formulas.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: colors.outlineVariant.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final f in read.formulas)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  child: SelectableText(
                                    f,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12.8,
                                      fontWeight: FontWeight.w600,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (structureSvg.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: double.infinity,
                            height: 180,
                            color: const Color(0xFF0F172A),
                            padding: const EdgeInsets.all(8),
                            child: SvgPicture.string(
                              structureSvg,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        if (read.structureCaption != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            read.structureCaption!,
                            style: TextStyle(
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),

                // 5. Real-World Applications
                _SectionBlock(
                  icon: Icons.public_rounded,
                  title: 'Real-World Applications',
                  accent: colors.primary,
                  child: _BulletList(items: read.applications),
                ),

                // 6. Did You Know?
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: colors.tertiary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lightbulb_rounded, color: colors.tertiary, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Did You Know?',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _BulletList(items: read.didYouKnow),
                    ],
                  ),
                ),

                // 7. Key Takeaways
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer.withValues(alpha: 0.38),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.check_circle_outline_rounded, color: colors.primary, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Key Takeaways',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _BulletList(items: read.takeaways),
                    ],
                  ),
                ),

                // 8. References
                _SectionBlock(
                  icon: Icons.menu_book_outlined,
                  title: 'References',
                  accent: colors.onSurfaceVariant,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < read.references.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SelectableText(
                            '[${i + 1}] ${read.references[i]}',
                            style: TextStyle(
                              fontSize: 12.6,
                              height: 1.48,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Bridge to ChemBuddy interactive labs
                GlowCard(
                  borderRadius: 20,
                  backgroundColor: colors.secondaryContainer.withValues(alpha: 0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Keep Exploring Interactively',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const CuriousScreen(),
                              ),
                            ),
                            icon: const Icon(Icons.motion_photos_on_rounded, size: 17),
                            label: const Text('Motion Lab'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const IntuitionLabScreen(),
                              ),
                            ),
                            icon: const Icon(Icons.bolt_rounded, size: 17),
                            label: const Text('Intuition Lab'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                if (related.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Related CURIOUS Reads',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final r in related)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlowCard(
                        borderRadius: 18,
                        onTap: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => NewsletterCuriousArticleScreen(read: r),
                          ),
                        ),
                        child: Row(
                          children: [
                            if (r.heroAsset != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 72,
                                  height: 48,
                                  child: Image.asset(
                                    r.heroAsset!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Center(
                                      child: Text(r.emoji, style: const TextStyle(fontSize: 22)),
                                    ),
                                  ),
                                ),
                              )
                            else
                              Text(r.emoji, style: const TextStyle(fontSize: 24)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${r.tag} · ${r.readMinutes} min read',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    r.title,
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back to Newsletter'),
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

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({
    required this.icon,
    required this.title,
    required this.accent,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlowCard(
        borderRadius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _BulletList extends StatelessWidget {
  const _BulletList({required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 14.3,
                      height: 1.5,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, this.emphasized = false});
  final String label;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: emphasized ? colors.secondaryContainer : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: emphasized ? colors.onSecondaryContainer : colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
