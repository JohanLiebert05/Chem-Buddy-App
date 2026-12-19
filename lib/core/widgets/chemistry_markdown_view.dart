import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;

import '../utils/chemistry_text_formatter.dart';
import 'chemistry_equation.dart';
import 'chemistry_reaction_view.dart';

/// Reusable widget for rendering MSc Chemistry notes, AI answers,
/// flashcard questions, and quiz options with native LaTeX math & chemical notation.
///
/// Fully supports simultaneous Markdown (headings, bold, lists, tables) AND
/// LaTeX formulas (inline $...$ and display $$...$$) without raw syntax bleed-through.
class ChemistryMarkdownView extends StatelessWidget {
  const ChemistryMarkdownView({
    super.key,
    required this.text,
    this.textStyle,
    this.selectable = true,
    this.isDisplayMath = false,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? textStyle;
  final bool selectable;
  final bool isDisplayMath;
  final int? maxLines;
  final TextOverflow? overflow;

  static final Map<String, ({String sanitized, List<_Block>? blocks})>
  _parseCache = <String, ({String sanitized, List<_Block>? blocks})>{};
  static const int _maxCacheEntries = 128;

  static ({String sanitized, List<_Block>? blocks}) _resolveParsed(String raw) {
    final hit = _parseCache.remove(raw);
    if (hit != null) {
      _parseCache[raw] = hit;
      return hit;
    }
    final sanitized = _preprocessText(raw);
    final hasDisplayMath =
        sanitized.contains(r'$$') || sanitized.contains(r'\[');
    final hasTable = RegExp(r'^\|.+\|', multiLine: true).hasMatch(sanitized);
    final blocks = (hasDisplayMath || hasTable)
        ? _splitIntoBlocks(sanitized)
        : null;
    final entry = (sanitized: sanitized, blocks: blocks);
    if (_parseCache.length >= _maxCacheEntries) {
      _parseCache.remove(_parseCache.keys.first);
    }
    _parseCache[raw] = entry;
    return entry;
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const SizedBox.shrink();
    }

    final parsed = _resolveParsed(trimmed);
    final sanitized = parsed.sanitized;
    final blocks = parsed.blocks;

    if (blocks == null) {
      return RepaintBoundary(
        child: _buildMarkdownBlock(context, sanitized, textStyle, selectable),
      );
    }

    final defaultStyle =
        textStyle ??
        TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 14.5,
          height: 1.48,
        );

    final widgetList = <Widget>[];

    for (final b in blocks) {
      if (b.isDisplayMath) {
        final isReaction =
            b.text.contains('→') ||
            b.text.contains(r'\rightarrow') ||
            b.text.contains(r'\to') ||
            b.text.contains('->') ||
            b.text.contains('⇌') ||
            b.text.contains(r'\rightleftharpoons') ||
            b.text.contains(r'\xrightarrow') ||
            b.text.contains(r'\text{Ph}') ||
            b.text.contains('(=O)');

        if (isReaction) {
          widgetList.add(
            ChemistryReactionView(reaction: b.text, selectable: false),
          );
        } else {
          widgetList.add(
            ChemistryEquation(
              equation: b.text,
              textStyle: defaultStyle.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: (defaultStyle.fontSize ?? 14.5) * 1.1,
              ),
              selectable: false,
            ),
          );
        }
      } else if (b.isTable) {
        widgetList.add(
          _buildTableCard(context, b.text, defaultStyle, selectable),
        );
      } else {
        widgetList.add(
          _buildMarkdownBlock(context, b.text, defaultStyle, selectable),
        );
      }
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: widgetList,
    );

    return RepaintBoundary(
      child: SizedBox(width: double.infinity, child: column),
    );
  }

  static Widget _buildTableCard(
    BuildContext context,
    String tableContent,
    TextStyle? textStyle,
    bool selectable,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
          width: 0.8,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final minW = constraints.hasBoundedWidth && constraints.maxWidth > 0
                ? constraints.maxWidth - 24
                : 300.0;
            return ExcludeSemantics(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: minW),
                    child: MarkdownBody(
                      data: tableContent,
                      selectable: false,
                      fitContent: false,
                      styleSheet: _buildMarkdownStyleSheet(context, textStyle),
                      extensionSet: md.ExtensionSet.gitHubFlavored,
                      inlineSyntaxes: [LatexInlineSyntax()],
                      builders: {
                        'latex-inline': _LatexInlineBuilder(
                          textStyle: textStyle,
                        ),
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static Widget _buildMarkdownBlock(
    BuildContext context,
    String content,
    TextStyle? textStyle,
    bool selectable,
  ) {
    final markdownBody = MarkdownBody(
      data: content,
      selectable: selectable,
      fitContent: false,
      styleSheet: _buildMarkdownStyleSheet(context, textStyle),
      extensionSet: md.ExtensionSet.gitHubFlavored,
      inlineSyntaxes: [LatexInlineSyntax()],
      builders: {'latex-inline': _LatexInlineBuilder(textStyle: textStyle)},
    );

    return SizedBox(width: double.infinity, child: markdownBody);
  }

  static String _normalizeHtmlTags(String input) {
    if (!input.contains('<') && !input.contains('&')) {
      return input;
    }
    const subMap = {
      '0': '₀',
      '1': '₁',
      '2': '₂',
      '3': '₃',
      '4': '₄',
      '5': '₅',
      '6': '₆',
      '7': '₇',
      '8': '₈',
      '9': '₉',
      '+': '₊',
      '-': '₋',
      '−': '₋',
      '=': '₌',
      '(': '₍',
      ')': '₎',
      'a': 'ₐ',
      'e': 'ₑ',
      'h': 'ₕ',
      'i': 'ᵢ',
      'j': 'ⱼ',
      'k': 'ₖ',
      'l': 'ₗ',
      'm': 'ₘ',
      'n': 'ₙ',
      'N': 'ₙ',
      'o': 'ₒ',
      'p': 'ₚ',
      'r': 'ᵣ',
      's': 'ₛ',
      't': 'ₜ',
      'u': 'ᵤ',
      'v': 'ᵥ',
      'x': 'ₓ',
    };
    const supMap = {
      '0': '⁰',
      '1': '¹',
      '2': '²',
      '3': '³',
      '4': '⁴',
      '5': '⁵',
      '6': '⁶',
      '7': '⁷',
      '8': '⁸',
      '9': '⁹',
      '+': '⁺',
      '-': '⁻',
      '−': '⁻',
      '=': '⁼',
      '(': '⁽',
      ')': '⁾',
      'n': 'ⁿ',
      'i': 'ⁱ',
      'x': 'ˣ',
      'y': 'ʸ',
      't': 'ᵗ',
      'a': 'ᵃ',
      'b': 'ᵇ',
      'c': 'ᶜ',
      'd': 'ᵈ',
      'e': 'ᵉ',
      'o': '°',
      '°': '°',
      '*': '⁎',
    };

    var s = input;
    // Decode common HTML chemistry entities
    s = s
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&rarr;', '→')
        .replaceAll('&larr;', '←')
        .replaceAll('&harr;', '⇌')
        .replaceAll('&rlhar;', '⇌')
        .replaceAll('&Delta;', 'Δ')
        .replaceAll('&delta;', 'δ')
        .replaceAll('&alpha;', 'α')
        .replaceAll('&beta;', 'β')
        .replaceAll('&gamma;', 'γ')
        .replaceAll('&pi;', 'π')
        .replaceAll('&sigma;', 'σ')
        .replaceAll('&deg;', '°')
        .replaceAll('&times;', '×')
        .replaceAll('&middot;', '·')
        .replaceAll('&plusmn;', '±')
        .replaceAll('&le;', '≤')
        .replaceAll('&ge;', '≥')
        .replaceAll('&ne;', '≠')
        .replaceAll('&approx;', '≈')
        .replaceAll('&minus;', '−');

    // Convert <sub>...</sub> -> Unicode subscripts (handles S<sub>N</sub>1 -> Sₙ1, H<sub>2</sub>O -> H₂O)
    s = s.replaceAllMapped(
      RegExp(r'<\s*sub\s*>(.*?)<\s*/\s*sub\s*>', caseSensitive: false, dotAll: true),
      (m) {
        final inner = (m[1] ?? '').trim();
        return inner.split('').map((c) => subMap[c] ?? subMap[c.toLowerCase()] ?? c).join();
      },
    );

    // Convert <sup>...</sup> -> Unicode superscripts (handles Fe<sup>3+</sup> -> Fe³⁺, sp<sup>2</sup> -> sp²)
    s = s.replaceAllMapped(
      RegExp(r'<\s*sup\s*>(.*?)<\s*/\s*sup\s*>', caseSensitive: false, dotAll: true),
      (m) {
        final inner = (m[1] ?? '').trim();
        return inner.split('').map((c) => supMap[c] ?? supMap[c.toLowerCase()] ?? c).join();
      },
    );

    // Convert <br> / <b> / <i> to native Markdown
    s = s.replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), '\n');
    s = s.replaceAllMapped(
      RegExp(r'<\s*(?:b|strong)\s*>(.*?)<\s*/\s*(?:b|strong)\s*>', caseSensitive: false, dotAll: true),
      (m) => '**${m[1] ?? ''}**',
    );
    s = s.replaceAllMapped(
      RegExp(r'<\s*(?:i|em)\s*>(.*?)<\s*/\s*(?:i|em)\s*>', caseSensitive: false, dotAll: true),
      (m) => '*${m[1] ?? ''}*',
    );

    // Strip any stray unclosed <sub>/<sup> tags
    s = s.replaceAll(RegExp(r'<\s*/?\s*(?:sub|sup)\s*>', caseSensitive: false), '');
    return s;
  }

  static final RegExp _complexLatexPattern = RegExp(
    r'\\(?:frac|dfrac|tfrac|sqrt|sum|int|iint|oint|prod|lim|begin|overline|underline|widehat|widetilde|vec|overset|underset|stackrel|binom|matrix|pmatrix|bmatrix|cases)\b',
  );

  static String _preprocessText(String input) {
    var s = _normalizeHtmlTags(input);

    // Failsafe -1: Unescape any escaped LaTeX dollar delimiters ($$ and $) from raw strings or JSON
    s = s.replaceAll(r'\$$', r'$$').replaceAll(r'\$', r'$');

    // Failsafe 0: Purge any raw placeholder strings that may exist in AI response or cache
    s = s.replaceAll(RegExp(r'___?DISPLAY_MATH[0-9₀-₉_]*___?'), '');
    s = s.replaceAll(RegExp(r'DISPLAY_MATH[0-9₀-₉_]+'), '');

    // 0. Clean corrupted \text${} or \text$ or stray $$ remnants
    s = s.replaceAll(r'\text${}', '');
    s = s.replaceAllMapped(RegExp(r'\\text\$\{([^}]*)\}'), (m) => m[1] ?? '');
    s = s.replaceAll(r'\text$', '');

    // 1. Normalize markdown headings: ensure any heading (#, ##, ###) has a leading blank line so it never bleeds into paragraphs
    s = s.replaceAllMapped(RegExp(r'([^\n])\n(#{1,6}\s+.+)'), (m) {
      return '${m[1]}\n\n${m[2]}';
    });

    // 2. Normalize \[...\] display math → $$...$$
    s = s.replaceAllMapped(RegExp(r'\\\[(.*?)\\\]', dotAll: true), (m) {
      final inner = (m[1] ?? '').trim();
      return '\n\$\$$inner\$\$\n';
    });

    // 3. Normalize \(...\) inline math → $...$
    s = s.replaceAllMapped(RegExp(r'\\\(([^\)]+?)\\\)'), (m) {
      final inner = (m[1] ?? '').trim();
      return '\$$inner\$';
    });

    // 4. Convert pseudo-LaTeX arrows with conditions like \to {slow (RDS)} or \to{fast} into clean Unicode text
    s = s.replaceAllMapped(
      RegExp(r'\\to\s*\{([^}]*)\}'),
      (m) => '→ (${m[1]}) ',
    );
    s = s.replaceAllMapped(
      RegExp(r'\\xrightarrow\s*\{([^}]*)\}'),
      (m) => '→ (${m[1]}) ',
    );
    s = s.replaceAllMapped(
      RegExp(r'\\rightleftharpoons\s*\{([^}]*)\}'),
      (m) => '⇌ (${m[1]}) ',
    );

    // 5. Preserve genuine display math blocks ($$...$$) while sanitizing narrative text
    // Use collision-proof Unicode Private Use Area tokens without underscores or ASCII letters
    final displayMathPlaceholders = <String>[];
    s = s.replaceAllMapped(RegExp(r'\$\$([\s\S]*?)\$\$'), (m) {
      displayMathPlaceholders.add(m[0]!);
      return '\uE000${displayMathPlaceholders.length - 1}\uE001';
    });

    // 6. Inline math ($...$): render simple inline chemistry/rate formulas as seamless
    // textbook Unicode so flutter_markdown keeps them on the exact same paragraph line
    // (preventing awkward line breaks around "(Rate = k[Substrate])"), while preserving
    // complex 2D LaTeX (\frac, \sqrt, \int, etc.) for native flutter_math_fork rendering.
    final inlineMathPlaceholders = <String>[];
    s = s.replaceAllMapped(
      RegExp(r'(?<!\$)\$(?!\$)([^\$\n]+?)(?<!\$)\$(?!\$)'),
      (m) {
        final inner = (m[1] ?? '').trim();
        if (inner.isNotEmpty && !_complexLatexPattern.hasMatch(inner)) {
          final unicode = ChemistryTextFormatter.toUnicodeMath(inner);
          if (unicode.isNotEmpty && !unicode.contains(r'\')) {
            return unicode;
          }
        }
        inlineMathPlaceholders.add(m[0]!);
        return '\uE002${inlineMathPlaceholders.length - 1}\uE003';
      },
    );

    // 7. In narrative text outside of math, auto-wrap naked mathematical expressions (e.g. \Delta G^\circ, \Psi_3, \text{p}K_a, \mu_B)
    s = s.replaceAllMapped(
      RegExp(
        r'(\\Delta\s*[A-Za-z](?:\^[0-9\circ\*\+\-]+|_\{?[0-9a-zA-Z]+\}?)?|\\Psi_?[0-9]+|\\psi_?[0-9]+|\\text\{p\}K[ab]?|\\text\{pH\}|\\mu_[A-Za-z0-9]+|\\pi\^\*|\\sigma\^\*)',
      ),
      (m) => '\$${m[1]}\$',
    );
    // Mask newly wrapped inline math expressions as well
    s = s.replaceAllMapped(
      RegExp(r'(?<!\$)\$(?!\$)([^\$\n]+?)(?<!\$)\$(?!\$)'),
      (m) {
        inlineMathPlaceholders.add(m[0]!);
        return '\uE002${inlineMathPlaceholders.length - 1}\uE003';
      },
    );

    // 8. In narrative text, unwrap leftover \text{...}, \mathrm{...}, \mathbf{...} so it never renders as literal "\text{...}"
    for (var pass = 0; pass < 5; pass++) {
      s = s.replaceAllMapped(RegExp(r'\\text\{([^{}]*)\}'), (m) => m[1] ?? '');
      s = s.replaceAllMapped(
        RegExp(r'\\mathrm\{([^{}]*)\}'),
        (m) => m[1] ?? '',
      );
      s = s.replaceAllMapped(
        RegExp(r'\\mathbf\{([^{}]*)\}'),
        (m) => m[1] ?? '',
      );
    }
    // Clean any stray \text remnants in narrative
    s = s.replaceAll(RegExp(r'\\text\b'), '');

    // 9. Auto-sanitizer for plain chemical formulas in narrative text (C6H5CHO, H2SO4, Fe(CN)6^4-)
    s = ChemistryTextFormatter.formatPlainFormulas(s);

    // Convert naked LaTeX commands in narrative text to clean Unicode
    s = s
        .replaceAll(r'\rightleftharpoons', '⇌')
        .replaceAll(r'\rightarrow', '→')
        .replaceAll(r'\leftarrow', '←')
        .replaceAll(RegExp(r'\\to\b'), '→')
        .replaceAll(r'\times', '×')
        .replaceAll(r'\cdot', '·')
        .replaceAll(r'\pm', '±')
        .replaceAll(r'\mp', '∓')
        .replaceAll(r'\degree', '°')
        .replaceAll(r'^\circ', '°')
        .replaceAll(r'\circ', '°')
        .replaceAll(r'\Delta', 'Δ')
        .replaceAll(r'\alpha', 'α')
        .replaceAll(r'\beta', 'β')
        .replaceAll(r'\gamma', 'γ')
        .replaceAll(r'\lambda', 'λ')
        .replaceAll(r'\mu', 'μ')
        .replaceAll(r'\pi', 'π')
        .replaceAll(r'\sigma', 'σ')
        .replaceAll(r'\omega', 'ω')
        .replaceAll(r'\infty', '∞')
        .replaceAll(r'\approx', '≈')
        .replaceAll(r'\neq', '≠')
        .replaceAll(r'\leq', '≤')
        .replaceAll(r'\geq', '≥')
        .replaceAll(r'\uparrow', '↑')
        .replaceAll(r'\downarrow', '↓');

    // Clean chemistry superscripts/subscripts in narrative text:
    // e.g. ^- -> ⁻, ^+ -> ⁺, ^2+ -> ²⁺, _2 -> ₂
    s = s.replaceAllMapped(RegExp(r'\^-\b'), (m) => '⁻');
    s = s.replaceAllMapped(RegExp(r'\^([0-9]*[-+])'), (m) {
      const map = {
        '0': '⁰',
        '1': '¹',
        '2': '²',
        '3': '³',
        '4': '⁴',
        '5': '⁵',
        '6': '⁶',
        '7': '⁷',
        '8': '⁸',
        '9': '⁹',
        '+': '⁺',
        '-': '⁻',
      };
      return m[1]!.split('').map((c) => map[c] ?? c).join();
    });
    s = s.replaceAllMapped(RegExp(r'(?<=[a-zA-Z\)])_([0-9]+)'), (m) {
      const map = {
        '0': '₀',
        '1': '₁',
        '2': '₂',
        '3': '₃',
        '4': '₄',
        '5': '₅',
        '6': '₆',
        '7': '₇',
        '8': '₈',
        '9': '₉',
      };
      return m[1]!.split('').map((c) => map[c] ?? c).join();
    });

    // Remove unmatched or trailing $$ at line ends in narrative text
    s = s.replaceAll(RegExp(r'(?<!\$)\$\$(?!\$)\s*$', multiLine: true), '');
    // Clean leftover empty braces
    s = s.replaceAll('{}', '');

    // Restore preserved inline math blocks
    for (var i = 0; i < inlineMathPlaceholders.length; i++) {
      s = s.replaceFirst('\uE002$i\uE003', inlineMathPlaceholders[i]);
    }

    // Restore preserved display math blocks
    for (var i = 0; i < displayMathPlaceholders.length; i++) {
      s = s.replaceFirst('\uE000$i\uE001', displayMathPlaceholders[i]);
    }

    // Failsafe purge: ensure no leftover placeholders, PUA tokens or DISPLAY_MATH ever escape
    s = s.replaceAll(RegExp(r'___?DISPLAY_MATH[0-9₀-₉_]*___?'), '');
    s = s.replaceAll(RegExp(r'DISPLAY_MATH[0-9₀-₉_]+'), '');
    s = s.replaceAll(RegExp(r'[\uE000-\uE003]'), '');

    return s;
  }

  static String _sanitizeLatex(String input) {
    var s = input.trim();
    s = s.replaceAll(r'\rightleftharpoons', r'\rightleftharpoons');
    s = s.replaceAll(r'\xrightarrow', r'\to');
    s = s.replaceAll(r'->', r'\to');
    s = s.replaceAll(r'⇌', r'\rightleftharpoons');
    s = s.replaceAll(r'→', r'\to');
    s = s.replaceAll(r'\degree', r'^\circ');
    s = s.replaceAll(r'^\circ C', r'^\circ\text{C}');
    s = s.replaceAll(r'^\circC', r'^\circ\text{C}');
    s = s.replaceAll(r'°C', r'^\circ\text{C}');
    s = s.replaceAll(r'° C', r'^\circ\text{C}');
    s = s.replaceAll(r'°', r'^\circ');
    s = s.replaceAll(r'\quad', r'\space\space');
    s = s.replaceAll(r'\qquad', r'\space\space\space\space');
    // Wrap naked superscripts/subscripts for KaTeX
    s = s.replaceAllMapped(
      RegExp(r'\^([-+])(?![{a-zA-Z0-9])'),
      (m) => '^{${m[1]}}',
    );
    s = s.replaceAllMapped(
      RegExp(r'\^([0-9]+[-+])(?![{a-zA-Z0-9])'),
      (m) => '^{${m[1]}}',
    );
    // Prefix leading or naked term symbol / orbital superscripts (e.g. ^3A_{2g}, ^3T, ^3P, ^3F, ^4A) with empty atom {} for KaTeX
    s = s.replaceAllMapped(
      RegExp(r'(?<=^|[\s=+\-:(,\(])\^([0-9a-zA-Z\+\-]+)'),
      (m) => '{}^${m[1]}',
    );
    return s;
  }

  static List<_Block> _splitIntoBlocks(String text) {
    final blocks = <_Block>[];
    final displayPattern = RegExp(r'\$\$(.*?)\$\$|\\\[(.*?)\\\]', dotAll: true);
    var lastIndex = 0;

    for (final match in displayPattern.allMatches(text)) {
      if (match.start > lastIndex) {
        final nonMath = text.substring(lastIndex, match.start).trim();
        if (nonMath.isNotEmpty) {
          blocks.addAll(_splitMarkdownAndTables(nonMath));
        }
      }

      final mathContent = match.group(1) ?? match.group(2) ?? '';
      if (mathContent.trim().isNotEmpty) {
        blocks.add(_Block(text: mathContent.trim(), isDisplayMath: true));
      }

      lastIndex = match.end;
    }

    if (lastIndex < text.length) {
      final remaining = text.substring(lastIndex).trim();
      if (remaining.isNotEmpty) {
        blocks.addAll(_splitMarkdownAndTables(remaining));
      }
    }

    return blocks;
  }

  /// Splits markdown text into standard narrative blocks and horizontally scrollable table blocks.
  static List<_Block> _splitMarkdownAndTables(String markdownText) {
    final blocks = <_Block>[];
    final tablePattern = RegExp(
      r'(?:^|\n)([ \t]*\|[^\n]+\|[ \t]*(?:\r?\n[ \t]*\|[^\n]+\|[ \t]*)+)',
    );
    var lastEnd = 0;

    for (final match in tablePattern.allMatches(markdownText)) {
      final matchStart = match.start;
      if (matchStart > lastEnd) {
        final narrative = markdownText.substring(lastEnd, matchStart).trim();
        if (narrative.isNotEmpty) {
          blocks.add(_Block(text: narrative, isDisplayMath: false));
        }
      }

      final tableText = (match.group(1) ?? match.group(0) ?? '').trim();
      if (tableText.isNotEmpty) {
        blocks.add(
          _Block(text: tableText, isDisplayMath: false, isTable: true),
        );
      }

      lastEnd = match.end;
    }

    if (lastEnd < markdownText.length) {
      final remaining = markdownText.substring(lastEnd).trim();
      if (remaining.isNotEmpty) {
        blocks.add(_Block(text: remaining, isDisplayMath: false));
      }
    }

    return blocks.isEmpty
        ? [_Block(text: markdownText, isDisplayMath: false)]
        : blocks;
  }

  static MarkdownStyleSheet _buildMarkdownStyleSheet(
    BuildContext context,
    TextStyle? overrideStyle,
  ) {
    final colors = Theme.of(context).colorScheme;
    final base = (overrideStyle ?? TextStyle(fontSize: 14.5, height: 1.55))
        .copyWith(color: colors.onSurface);
    return MarkdownStyleSheet(
      p: base,
      strong: base.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
      em: base.copyWith(fontStyle: FontStyle.italic, color: colors.primary),
      h1: TextStyle(
        color: colors.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        height: 1.25,
      ),
      h2: TextStyle(
        color: colors.onSurface,
        fontSize: 17.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.3,
      ),
      h3: TextStyle(
        color: colors.primary,
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        height: 1.35,
      ),
      h4: TextStyle(
        color: colors.primary,
        fontSize: 14.0,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        height: 1.35,
      ),
      h5: TextStyle(
        color: colors.onSurface,
        fontSize: 13.0,
        fontWeight: FontWeight.w700,
        height: 1.35,
      ),
      h6: TextStyle(
        color: colors.onSurfaceVariant,
        fontSize: 12.0,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      h1Padding: const EdgeInsets.only(top: 14, bottom: 6),
      h2Padding: const EdgeInsets.only(top: 12, bottom: 6),
      h3Padding: const EdgeInsets.only(top: 10, bottom: 4),
      h4Padding: const EdgeInsets.only(top: 8, bottom: 4),
      pPadding: const EdgeInsets.only(bottom: 6),
      listBullet: TextStyle(
        color: colors.primary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      listBulletPadding: const EdgeInsets.only(right: 6),
      tableHead: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w800,
        fontSize: 12.5,
        letterSpacing: 0.1,
      ),
      tableBody: base.copyWith(fontSize: 12.5, height: 1.4),
      tableBorder: TableBorder.all(
        color: colors.outlineVariant,
        width: 0.8,
        borderRadius: BorderRadius.circular(6),
      ),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      tableColumnWidth: const FlexColumnWidth(),
      code: TextStyle(
        color: colors.primary,
        backgroundColor: colors.surfaceContainerHigh,
        fontFamily: 'monospace',
        fontSize: (base.fontSize ?? 14) * 0.9,
        fontWeight: FontWeight.w600,
      ),
      codeblockDecoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant, width: 0.8),
      ),
      blockquote: TextStyle(
        color: colors.onSurfaceVariant,
        fontSize: 13.5,
        fontStyle: FontStyle.italic,
        height: 1.45,
      ),
      blockquoteDecoration: BoxDecoration(
        color: colors.surfaceContainerHigh.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: colors.primary, width: 3.5)),
      ),
      blockquotePadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 10,
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.outlineVariant, width: 0.8),
        ),
      ),
    );
  }
}

/// Custom InlineSyntax that catches `$math$` expressions and converts them to
/// an element with tag 'latex-inline' for `_LatexInlineBuilder`.
class LatexInlineSyntax extends md.InlineSyntax {
  LatexInlineSyntax() : super(r'(?<!\$)\$(?!\$)([^\$\n]+?)(?<!\$)\$(?!\$)');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final math = match.group(1);
    if (math == null || math.trim().isEmpty) {
      return false;
    }
    final el = md.Element.text('latex-inline', math.trim());
    parser.addNode(el);
    return true;
  }
}

/// Custom MarkdownElementBuilder that renders LaTeX inline formulas using
/// `flutter_math_fork` with fallback to clean Unicode mathematical notation.
class _LatexInlineBuilder extends MarkdownElementBuilder {
  _LatexInlineBuilder({this.textStyle});

  final TextStyle? textStyle;

  @override
  bool isBlockElement() => false;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final mathCode = element.textContent;
    final style =
        preferredStyle ??
        parentStyle ??
        textStyle ??
        TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 14.5,
        );
    final sanitized = ChemistryMarkdownView._sanitizeLatex(mathCode);

    return Semantics(
      label: _cleanLatexFallback(mathCode),
      child: ExcludeSemantics(
        child: Math.tex(
          sanitized,
          mathStyle: MathStyle.text,
          textStyle: style.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onErrorFallback: (err) {
            // Strip raw LaTeX commands so they never appear as ugly raw text
            final cleaned = _cleanLatexFallback(mathCode);
            return Text(
              cleaned,
              style: style.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            );
          },
        ),
      ),
    );
  }

  /// Converts a raw LaTeX string into readable plain text, stripping all command syntax.
  static String _cleanLatexFallback(String raw) {
    var s = raw.trim();
    try {
      final unicode = ChemistryTextFormatter.toUnicodeMath(s);
      if (unicode.isNotEmpty && !unicode.contains(r'\')) {
        return unicode;
      }
    } catch (_) {}
    s = s.replaceAllMapped(RegExp(r'\\text\{([^}]*)\}'), (m) => m[1] ?? '');
    s = s.replaceAllMapped(RegExp(r'\\mathrm\{([^}]*)\}'), (m) => m[1] ?? '');
    s = s.replaceAllMapped(RegExp(r'\\mathbf\{([^}]*)\}'), (m) => m[1] ?? '');
    s = s.replaceAllMapped(
      RegExp(r'\\frac\{([^}]*)\}\{([^}]*)\}'),
      (m) => '(${m[1]})/(${m[2]})',
    );
    s = s.replaceAllMapped(RegExp(r'\\sqrt\{([^}]*)\}'), (m) => '√(${m[1]})');
    s = s
        .replaceAll(r'\rightleftharpoons', '⇌')
        .replaceAll(r'\rightarrow', '→')
        .replaceAll(r'\leftarrow', '←')
        .replaceAll(RegExp(r'\\to\b'), '→')
        .replaceAll(r'\times', '×')
        .replaceAll(r'\cdot', '·')
        .replaceAll(r'\pm', '±')
        .replaceAll(r'\uparrow', '↑')
        .replaceAll(r'\downarrow', '↓')
        .replaceAll(r'\Delta', 'Δ')
        .replaceAll(r'\alpha', 'α')
        .replaceAll(r'\beta', 'β')
        .replaceAll(r'\gamma', 'γ')
        .replaceAll(r'\lambda', 'λ')
        .replaceAll(r'\mu', 'μ')
        .replaceAll(r'\pi', 'π')
        .replaceAll(r'\sigma', 'σ')
        .replaceAll(r'\omega', 'ω')
        .replaceAll(r'\infty', '∞')
        .replaceAll(r'\log', 'log')
        .replaceAll(r'\ln', 'ln')
        .replaceAll(r'\leq', '≤')
        .replaceAll(r'\geq', '≥')
        .replaceAll(r'\neq', '≠')
        .replaceAll(r'\approx', '≈')
        .replaceAll(r'\degree', '°')
        .replaceAll(r'^\circ', '°')
        .replaceAll(r'\circ', '°');
    s = s.replaceAllMapped(RegExp(r'\^-\b'), (m) => '⁻');
    s = s.replaceAllMapped(RegExp(r'\^([0-9]*[-+])'), (m) {
      const map = {
        '0': '⁰',
        '1': '¹',
        '2': '²',
        '3': '³',
        '4': '⁴',
        '5': '⁵',
        '6': '⁶',
        '7': '⁷',
        '8': '⁸',
        '9': '⁹',
        '+': '⁺',
        '-': '⁻',
      };
      return m[1]!.split('').map((c) => map[c] ?? c).join();
    });
    s = s.replaceAll(RegExp(r'\\[a-zA-Z]+'), '');
    s = s.replaceAll('{', '').replaceAll('}', '');
    s = s.replaceAll(r'$', '');
    s = s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    return s.isEmpty ? raw : s;
  }
}

class _Block {
  const _Block({
    required this.text,
    required this.isDisplayMath,
    this.isTable = false,
  });
  final String text;
  final bool isDisplayMath;
  final bool isTable;
}
