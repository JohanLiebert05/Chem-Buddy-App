import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Editorial hero image widget for Newsletter News & CURIOUS cards.
/// Displays high-clarity bundled topic photography with device-aware decoding,
/// subtle readability scrim, and an offline vector fallback.
class NewsletterHeroArt extends StatelessWidget {
  const NewsletterHeroArt({
    super.key,
    required this.seed,
    required this.label,
    this.emoji,
    this.imageAsset,
    this.height = 150,
    this.playful = false,
    this.highQuality = false,
  });

  final String seed;
  final String label;
  final String? emoji;
  final String? imageAsset;
  final double height;
  final bool playful;
  final bool highQuality;

  /// Upgrades common low-resolution RSS thumbnail URLs to sharper variants.
  static String upgradeImageUrl(String rawUrl) {
    var url = rawUrl.trim();
    // Phys.org RSS feeds serve /tmb/ (~160px) thumbnails; /800/ serves 800px HD.
    url = url.replaceAll('/tmb/', '/800/');
    // WordPress / Nature / ACS thumbnail suffixes like -150x150.jpg or -300x200.jpg
    url = url.replaceAllMapped(
      RegExp(r'-(\d{2,3})x(\d{2,3})(?=\.(jpg|jpeg|png|webp)(\?|$))', caseSensitive: false),
      (m) {
        final w = int.tryParse(m.group(1) ?? '') ?? 0;
        return w > 0 && w < 480 ? '' : m.group(0)!;
      },
    );
    // Query params like ?w=150 or &width=200 -> upgrade to 1080
    url = url.replaceAllMapped(
      RegExp(r'([?&](?:w|width)=)(\d{2,3})(?=&|$)', caseSensitive: false),
      (m) {
        final w = int.tryParse(m.group(2) ?? '') ?? 0;
        return w > 0 && w < 480 ? '${m.group(1)}1080' : m.group(0)!;
      },
    );
    return url;
  }

  /// Detects known tiny icon / avatar / 1x1 tracker URLs that should never be
  /// stretched across a full-width editorial card.
  static bool isLikelyLowResThumbnail(String url) {
    final lower = url.toLowerCase();
    return lower.contains('gravatar') ||
        lower.contains('/avatar') ||
        lower.contains('1x1') ||
        lower.contains('favicon') ||
        lower.contains('spacer.gif') ||
        lower.contains('/icons/');
  }

  /// Computes a crisp device-pixel-ratio-aware decode width so images stay
  /// sharp on high-DPI Android displays without decoding excessive bitmaps.
  static int computeCacheWidth(BuildContext context, {bool featured = false}) {
    final mq = MediaQuery.maybeOf(context);
    final dpr = mq?.devicePixelRatio ?? 2.0;
    final screenW = mq?.size.width ?? 400.0;
    final logicalTarget = featured
        ? math.min(screenW, 720.0)
        : (screenW >= 720 ? math.min(screenW * 0.48, 520.0) : math.min(screenW, 480.0));
    return (logicalTarget * dpr).round().clamp(720, 1440);
  }

  /// Maps each World News category to a cohesive bundled topic photograph
  /// used whenever an RSS item lacks a high-res image or fails to load.
  static String assetForNewsCategory(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('pharma') || lower.contains('medicin')) {
      return 'assets/newsletter/news_pharma.jpg';
    }
    if (lower.contains('material')) {
      return 'assets/newsletter/news_materials.jpg';
    }
    if (lower.contains('nano')) {
      return 'assets/newsletter/news_nanotech.jpg';
    }
    if (lower.contains('green')) {
      return 'assets/newsletter/news_green_chemistry.jpg';
    }
    if (lower.contains('environment') || lower.contains('climate')) {
      return 'assets/newsletter/news_environment.jpg';
    }
    if (lower.contains('ai')) {
      return 'assets/newsletter/news_ai_chemistry.jpg';
    }
    if (lower.contains('nobel') || lower.contains('award')) {
      return 'assets/newsletter/cur_gold_colour.jpg';
    }
    if (lower.contains('csir') || lower.contains('iisc') || lower.contains('journal')) {
      return 'assets/newsletter/cur_indigo_colour.jpg';
    }
    if (lower.contains('space') || lower.contains('nuclear')) {
      return 'assets/newsletter/cur_superconductors.jpg';
    }
    if (lower.contains('policy') || lower.contains('grant')) {
      return 'assets/newsletter/news_ai_chemistry.jpg';
    }
    return 'assets/newsletter/news_discoveries.jpg';
  }

  static (Color, Color) paletteFor(String key, bool playful) {
    final lower = key.toLowerCase();
    if (lower.contains('gold')) return (const Color(0xFF7C4A03), const Color(0xFFD97706));
    if (lower.contains('onion')) return (const Color(0xFF5B2168), const Color(0xFFB4538A));
    if (lower.contains('diamond')) return (const Color(0xFF0F3D5E), const Color(0xFF0EA5E9));
    if (lower.contains('caffeine')) return (const Color(0xFF3E2723), const Color(0xFF9A5B2C));
    if (lower.contains('ice')) return (const Color(0xFF0C4A6E), const Color(0xFF38BDF8));
    if (lower.contains('firework')) return (const Color(0xFF311B5B), const Color(0xFFE11D48));
    if (lower.contains('sunscreen')) return (const Color(0xFF7C2D12), const Color(0xFFF59E0B));
    if (lower.contains('glow')) return (const Color(0xFF064E3B), const Color(0xFF10B981));
    if (lower.contains('perfume')) return (const Color(0xFF701A75), const Color(0xFFEC4899));
    if (lower.contains('medicine') || lower.contains('pharma')) {
      return (const Color(0xFF1E3A8A), const Color(0xFF3B82F6));
    }
    if (lower.contains('household')) return (const Color(0xFF155E75), const Color(0xFF06B6D4));
    if (lower.contains('oscillat')) return (const Color(0xFF312E81), const Color(0xFF8B5CF6));
    if (lower.contains('green') || lower.contains('environment')) {
      return (const Color(0xFF14532D), const Color(0xFF22C55E));
    }
    if (lower.contains('nano')) return (const Color(0xFF4C1D95), const Color(0xFFA855F7));
    if (lower.contains('ai')) return (const Color(0xFF0F172A), const Color(0xFF06B6D4));
    if (lower.contains('nobel')) return (const Color(0xFF713F12), const Color(0xFFEAB308));
    if (lower.contains('material')) return (const Color(0xFF1F2937), const Color(0xFF14B8A6));
    if (lower.contains('industry')) return (const Color(0xFF334155), const Color(0xFF64748B));
    return playful
        ? (const Color(0xFF4A1D6B), const Color(0xFFD946EF))
        : (const Color(0xFF0F2942), const Color(0xFF0284C7));
  }

  Widget _vectorFallback(Color start, Color end) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [start, end],
            ),
          ),
        ),
        CustomPaint(
          painter: _EditorialGeometryPainter(
            seed: seed.hashCode,
            playful: playful,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final (start, end) = paletteFor(seed, playful);
    final hasAsset = imageAsset != null && imageAsset!.isNotEmpty;
    final cacheW = computeCacheWidth(context, featured: highQuality);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasAsset)
              Image.asset(
                imageAsset!,
                fit: BoxFit.cover,
                cacheWidth: cacheW,
                gaplessPlayback: true,
                filterQuality: highQuality ? FilterQuality.high : FilterQuality.medium,
                errorBuilder: (_, _, _) => _vectorFallback(start, end),
              )
            else
              _vectorFallback(start, end),
            if (hasAsset)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.42),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.16),
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: hasAsset ? 0.52 : 0.28),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  if (!hasAsset && emoji != null && emoji!.isNotEmpty)
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        width: height >= 160 ? 54 : 42,
                        height: height >= 160 ? 54 : 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.24),
                          ),
                        ),
                        child: Text(
                          emoji!,
                          style: TextStyle(fontSize: height >= 160 ? 28 : 22),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// High-clarity editorial image loader for Newsletter RSS articles.
///
/// - Upgrades known low-resolution RSS thumbnail URLs automatically.
/// - Inspects decoded image dimensions: if an RSS feed only provides a tiny
///   pixelated thumbnail (< 360x190 px), gracefully substitutes the crisp
///   960x540 bundled category photograph instead of stretching a blurry image.
/// - Displays an attractive gradient loading placeholder while fetching.
/// - Uses device-DPI-aware caching and [FilterQuality.high] for sharp rendering.
class NewsletterArticleImage extends StatefulWidget {
  const NewsletterArticleImage({
    super.key,
    required this.category,
    required this.label,
    this.imageUrl,
    this.height = 152,
    this.featured = false,
  });

  final String? imageUrl;
  final String category;
  final String label;
  final double height;
  final bool featured;

  @override
  State<NewsletterArticleImage> createState() => _NewsletterArticleImageState();
}

class _NewsletterArticleImageState extends State<NewsletterArticleImage> {
  static const int _minCrispWidth = 360;
  static const int _minCrispHeight = 190;

  ImageStream? _stream;
  ImageStreamListener? _listener;
  bool _tooLowRes = false;
  bool _failed = false;
  bool _loaded = false;
  String? _resolvedUrl;

  @override
  void initState() {
    super.initState();
    _prepareUrl();
  }

  @override
  void didUpdateWidget(covariant NewsletterArticleImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _detachStream();
      _tooLowRes = false;
      _failed = false;
      _loaded = false;
      _prepareUrl();
      _attachStream();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream == null && _resolvedUrl != null && !_tooLowRes && !_failed) {
      _attachStream();
    }
  }

  void _prepareUrl() {
    final raw = widget.imageUrl?.trim();
    if (raw == null || !raw.startsWith('http') || NewsletterHeroArt.isLikelyLowResThumbnail(raw)) {
      _resolvedUrl = null;
      return;
    }
    _resolvedUrl = NewsletterHeroArt.upgradeImageUrl(raw);
  }

  void _attachStream() {
    final url = _resolvedUrl;
    if (url == null) return;
    final provider = NetworkImage(url);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final w = info.image.width;
        final h = info.image.height;
        if (!mounted) return;
        if (w < _minCrispWidth || h < _minCrispHeight) {
          setState(() => _tooLowRes = true);
        } else if (!_loaded) {
          setState(() => _loaded = true);
        }
      },
      onError: (_, _) {
        if (mounted) setState(() => _failed = true);
      },
    );
    stream.addListener(listener);
    _stream = stream;
    _listener = listener;
  }

  void _detachStream() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _detachStream();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallbackAsset = NewsletterHeroArt.assetForNewsCategory(widget.category);
    if (_resolvedUrl == null || _tooLowRes || _failed) {
      return NewsletterHeroArt(
        seed: widget.category,
        label: widget.label,
        imageAsset: fallbackAsset,
        height: widget.height,
        highQuality: widget.featured,
      );
    }

    final (start, end) = NewsletterHeroArt.paletteFor(widget.category, false);
    final cacheW = NewsletterHeroArt.computeCacheWidth(
      context,
      featured: widget.featured,
    );

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Smooth branded gradient placeholder while network image resolves
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    start.withValues(alpha: 0.88),
                    end.withValues(alpha: 0.72),
                  ],
                ),
              ),
            ),
            Image.network(
              _resolvedUrl!,
              fit: BoxFit.cover,
              cacheWidth: cacheW,
              gaplessPlayback: true,
              filterQuality: widget.featured ? FilterQuality.high : FilterQuality.medium,
              frameBuilder: (context, child, frame, wasSync) {
                if (wasSync) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
              errorBuilder: (_, _, _) => NewsletterHeroArt(
                seed: widget.category,
                label: widget.label,
                imageAsset: fallbackAsset,
                height: widget.height,
                highQuality: widget.featured,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.44),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.16),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.54),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Text(
                    widget.label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorialGeometryPainter extends CustomPainter {
  const _EditorialGeometryPainter({
    required this.seed,
    required this.playful,
  });

  final int seed;
  final bool playful;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(seed);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.white.withValues(alpha: 0.16);
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.22);

    final cx = size.width * (0.64 + rng.nextDouble() * 0.22);
    final cy = size.height * (0.34 + rng.nextDouble() * 0.32);
    final baseR = math.min(size.width, size.height) * 0.34;

    void drawHex(Offset center, double radius) {
      final path = Path();
      for (var i = 0; i < 6; i++) {
        final a = (i * math.pi / 3) - math.pi / 6;
        final pt = Offset(
          center.dx + radius * math.cos(a),
          center.dy + radius * math.sin(a),
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
        canvas.drawCircle(pt, 2.5, dotPaint);
      }
      path.close();
      canvas.drawPath(path, ringPaint);
      canvas.drawCircle(
        center,
        radius * 0.56,
        ringPaint..color = Colors.white.withValues(alpha: 0.10),
      );
    }

    drawHex(Offset(cx, cy), baseR);
    drawHex(
      Offset(cx - baseR * 1.45, cy + baseR * 0.55),
      baseR * 0.68,
    );
    if (playful) {
      for (var i = 0; i < 6; i++) {
        canvas.drawCircle(
          Offset(
            size.width * (0.12 + rng.nextDouble() * 0.76),
            size.height * (0.18 + rng.nextDouble() * 0.68),
          ),
          2.0 + rng.nextDouble() * 3.5,
          dotPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EditorialGeometryPainter oldDelegate) =>
      oldDelegate.seed != seed || oldDelegate.playful != playful;
}
