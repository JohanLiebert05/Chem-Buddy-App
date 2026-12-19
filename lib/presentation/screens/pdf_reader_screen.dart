import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdfx/pdfx.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/expressive_motion.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/library_models.dart';
import '../../data/models/pdf_reader_models.dart';
import '../../data/services/beta_analytics_service.dart';
import '../../data/services/pdf_document_inspector.dart';
import '../../data/services/pdf_library_service.dart';
import '../providers/app_providers.dart';
import '../widgets/pdf_quiz_setup_dialog.dart';
import 'pdf_study_hub_screen.dart';

enum _FitMode { custom, fitWidth, fitPage }

enum _SidebarTab { thumbnails, outline, search }

/// Professional Google Drive / Microsoft Edge-inspired Liquid Glass PDF Reader.
class PdfReaderScreen extends ConsumerStatefulWidget {
  const PdfReaderScreen({
    super.key,
    required this.doc,
    this.initialPage,
    this.initialBytes,
  });

  final PdfDoc doc;

  /// Optional 1-based page number to jump to on open.
  final int? initialPage;

  /// Optional in-memory bytes (useful for previews, web, and automated tests).
  final Uint8List? initialBytes;

  @override
  ConsumerState<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends ConsumerState<PdfReaderScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _pageInputController = TextEditingController();
  final FocusNode _keyboardFocusNode = FocusNode();

  late PdfDoc _doc;
  late PdfAnnotationRepository _annotationRepo;

  Uint8List? _pdfBytes;
  PdfDocument? _pdfDoc;
  PdfInspectionResult? _inspection;
  bool _loading = true;
  bool _requiresPassword = false;
  String? _error;

  int _totalPages = 0;
  int _currentPage = 1; // 1-based
  double _zoom = 1.0; // 0.50 .. 3.00
  _FitMode _fitMode = _FitMode.fitWidth;
  int _quarterTurns = 0;
  bool _fullScreen = false;
  bool _nightInvert = false;
  bool _showCitationBanner = false;

  // Sidebars
  bool _leftSidebarOpen = true;
  bool _rightToolsOpen = false;
  _SidebarTab _sidebarTab = _SidebarTab.thumbnails;
  bool _searchBarVisible = false;

  // Search state
  List<PdfSearchMatch> _searchMatches = const [];
  int _activeMatchIndex = -1;

  // Persistent annotations
  List<PdfAnnotation> _annotations = const [];
  bool _filterAnnotationsCurrentPage = false;

  // Virtualized LRU page & thumbnail render caches
  final LinkedHashMap<String, PdfPageImage> _pageImageCache =
      LinkedHashMap<String, PdfPageImage>();
  final Set<String> _inFlightPages = {};
  final LinkedHashMap<int, PdfPageImage> _thumbCache =
      LinkedHashMap<int, PdfPageImage>();
  final Set<int> _inFlightThumbs = {};
  final Map<int, Size> _pageNaturalSizes = {};

  static const int _maxPageCache = 10;
  static const int _maxThumbCache = 36;

  @override
  void initState() {
    super.initState();
    _doc = widget.doc;
    _showCitationBanner = widget.initialPage != null;
    _currentPage = widget.initialPage != null
        ? widget.initialPage!.clamp(1, 9999)
        : (widget.doc.lastPage + 1).clamp(1, 9999);
    _pageInputController.text = '$_currentPage';
    _annotationRepo = PdfAnnotationRepository(
      store: ref.read(localStoreProvider),
    );
    _loadAnnotations();
    BetaAnalyticsService.instance.track('pdf_viewed', feature: 'pdf_viewer');
    _scrollController.addListener(_onScrollTrackPage);
    _openDocument();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollTrackPage);
    _scrollController.dispose();
    _searchController.dispose();
    _pageInputController.dispose();
    _keyboardFocusNode.dispose();
    _pdfDoc?.close();
    super.dispose();
  }

  void _loadAnnotations() {
    setState(() {
      _annotations = _annotationRepo.forDocument(_doc.id);
    });
  }

  Future<void> _openDocument({String? password}) async {
    setState(() {
      _loading = true;
      _error = null;
      _requiresPassword = false;
    });

    try {
      final bytes =
          widget.initialBytes ??
          await PdfLibraryService.instance.readBytes(_doc.localPath);
      if (bytes == null || bytes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error =
              'This PDF file is missing or empty. It may have been moved or deleted from storage.';
        });
        return;
      }
      _pdfBytes = bytes;

      // Inspect metadata, outline/TOC, and text index with Syncfusion PDF
      final inspection = PdfDocumentInspector.inspect(
        bytes,
        password: password,
      );
      if (inspection.requiresPassword) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _requiresPassword = true;
          _error = inspection.errorMessage;
        });
        return;
      }
      if (inspection.errorMessage != null &&
          inspection.metadata.pageCount == 0) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = inspection.errorMessage;
        });
        return;
      }

      // Open cross-platform pdfx document for crisp page & thumbnail rendering
      final opened = await PdfDocument.openData(bytes, password: password);
      if (!mounted) {
        await opened.close();
        return;
      }

      await _pdfDoc?.close();
      _pageImageCache.clear();
      _thumbCache.clear();
      _pageNaturalSizes.clear();

      final total = opened.pagesCount;
      final clampedPage = _currentPage.clamp(1, math.max(1, total)).toInt();

      setState(() {
        _pdfDoc = opened;
        _inspection = inspection;
        _totalPages = total;
        _currentPage = clampedPage;
        _pageInputController.text = '$clampedPage';
        _loading = false;
      });

      if (clampedPage > 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _jumpToPage(clampedPage, animate: false);
        });
      }
    } catch (e) {
      if (!mounted) return;
      final lower = e.toString().toLowerCase();
      setState(() {
        _loading = false;
        _requiresPassword =
            lower.contains('password') || lower.contains('encrypt');
        _error = _requiresPassword
            ? 'This PDF is password-protected. Enter the password to unlock it.'
            : 'Unable to open this PDF. The file may be corrupted or unsupported.';
      });
    }
  }

  Future<void> _persistPage(int pageOneBased) async {
    final zeroBased =
        (pageOneBased - 1).clamp(0, math.max(0, _totalPages - 1)).toInt();
    _doc = _doc.copyWith(lastPage: zeroBased, lastOpened: DateTime.now());
    await ref.read(appControllerProvider.notifier).savePdf(_doc);
  }

  double _estimatedPageExtent(double viewportWidth, double viewportHeight) {
    final availableW = (viewportWidth - 48).clamp(240.0, 1200.0);
    final baseW = _fitMode == _FitMode.fitPage
        ? math.min(availableW, (viewportHeight - 40) / 1.414)
        : availableW;
    final pageW = baseW * _zoom;
    final isLandscape = _quarterTurns.isOdd;
    final aspect = isLandscape ? (1.0 / 1.414) : 1.414;
    return (pageW * aspect) + 28;
  }

  void _onScrollTrackPage() {
    if (_totalPages <= 1 || !_scrollController.hasClients) return;
    final viewport = MediaQuery.sizeOf(context);
    final extent = _estimatedPageExtent(viewport.width, viewport.height);
    if (extent <= 0) return;
    final approx =
        ((_scrollController.offset + extent * 0.35) / extent).floor() + 1;
    final clamped = approx.clamp(1, _totalPages);
    if (clamped != _currentPage) {
      setState(() {
        _currentPage = clamped;
        _pageInputController.text = '$clamped';
      });
      _persistPage(clamped);
    }
  }

  void _jumpToPage(int pageOneBased, {bool animate = true}) {
    if (_totalPages <= 0) return;
    final target = pageOneBased.clamp(1, _totalPages);
    setState(() {
      _currentPage = target;
      _pageInputController.text = '$target';
    });
    _persistPage(target);

    if (!_scrollController.hasClients) return;
    final viewport = MediaQuery.sizeOf(context);
    final extent = _estimatedPageExtent(viewport.width, viewport.height);
    final offset = ((target - 1) * extent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (animate && !MediaQuery.disableAnimationsOf(context)) {
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(offset);
    }
  }

  void _setZoom(double nextZoom, {_FitMode mode = _FitMode.custom}) {
    final clamped = nextZoom.clamp(0.5, 3.0);
    if ((clamped - _zoom).abs() < 0.005 && mode == _fitMode) return;
    setState(() {
      _zoom = clamped;
      _fitMode = mode;
      // Clear high-zoom cache entries if resolution tier shifted significantly
      if (_pageImageCache.length > _maxPageCache) {
        _pageImageCache.clear();
      }
    });
  }

  void _runSearch(String query) {
    final inspection = _inspection;
    if (inspection == null) return;
    final results = inspection.search(query);
    if (query.trim().length >= 3) {
      BetaAnalyticsService.instance.track(
        'pdf_search_used',
        feature: 'pdf_viewer',
      );
    }
    setState(() {
      _searchMatches = results;
      _activeMatchIndex = results.isNotEmpty ? 0 : -1;
    });
    if (results.isNotEmpty) {
      _jumpToPage(results.first.pageNumber);
    }
  }

  void _stepSearchMatch(int delta) {
    if (_searchMatches.isEmpty) return;
    final next = (_activeMatchIndex + delta) % _searchMatches.length;
    final wrapped = next < 0 ? _searchMatches.length - 1 : next;
    setState(() => _activeMatchIndex = wrapped);
    _jumpToPage(_searchMatches[wrapped].pageNumber);
  }

  Future<void> _renderPageImage(int pageNumber, double targetWidthPx) async {
    final doc = _pdfDoc;
    if (doc == null) return;
    // Bucket resolution cleanly so zooming stays razor-sharp without thrashing
    final bucket = (targetWidthPx / 180).ceil().clamp(3, 12) * 180;
    final cacheKey = '$pageNumber@$bucket';
    if (_pageImageCache.containsKey(cacheKey) ||
        _inFlightPages.contains(cacheKey)) {
      return;
    }
    _inFlightPages.add(cacheKey);
    try {
      final page = await doc.getPage(pageNumber);
      try {
        final natural = Size(
          page.width > 0 ? page.width : 595,
          page.height > 0 ? page.height : 842,
        );
        _pageNaturalSizes[pageNumber] = natural;
        final renderW = bucket.toDouble().clamp(480.0, 2200.0);
        final renderH = renderW * (natural.height / natural.width);
        final image = await page.render(
          width: renderW,
          height: renderH,
          format: PdfPageImageFormat.png,
          backgroundColor: '#FFFFFF',
        );
        if (image != null && mounted) {
          if (_pageImageCache.length >= _maxPageCache) {
            _pageImageCache.remove(_pageImageCache.keys.first);
          }
          _pageImageCache[cacheKey] = image;
          setState(() {});
        }
      } finally {
        await page.close();
      }
    } catch (_) {
      // Page render errors handled gracefully by placeholder fallback
    } finally {
      _inFlightPages.remove(cacheKey);
    }
  }

  Future<void> _renderThumbnail(int pageNumber) async {
    final doc = _pdfDoc;
    if (doc == null ||
        _thumbCache.containsKey(pageNumber) ||
        _inFlightThumbs.contains(pageNumber)) {
      return;
    }
    _inFlightThumbs.add(pageNumber);
    try {
      final page = await doc.getPage(pageNumber);
      try {
        final aspect = (page.height > 0 && page.width > 0)
            ? page.height / page.width
            : 1.414;
        const thumbW = 160.0;
        final image = await page.render(
          width: thumbW,
          height: thumbW * aspect,
          format: PdfPageImageFormat.jpeg,
          backgroundColor: '#FFFFFF',
          quality: 72,
        );
        if (image != null && mounted) {
          if (_thumbCache.length >= _maxThumbCache) {
            _thumbCache.remove(_thumbCache.keys.first);
          }
          _thumbCache[pageNumber] = image;
          setState(() {});
        }
      } finally {
        await page.close();
      }
    } catch (_) {
      // Ignore individual thumbnail failures
    } finally {
      _inFlightThumbs.remove(pageNumber);
    }
  }

  PdfPageImage? _bestCachedPageImage(int pageNumber, double targetWidthPx) {
    final bucket = (targetWidthPx / 180).ceil().clamp(3, 12) * 180;
    final exact = _pageImageCache['$pageNumber@$bucket'];
    if (exact != null) return exact;
    // Fallback to any already-rendered resolution of the same page while sharper render loads
    for (final entry in _pageImageCache.entries) {
      if (entry.key.startsWith('$pageNumber@')) {
        return entry.value;
      }
    }
    return null;
  }

  Future<void> _downloadOrSharePdf() async {
    AppHaptics.selection();
    try {
      if (kIsWeb && _pdfBytes != null) {
        await Share.shareXFiles([
          XFile.fromData(
            _pdfBytes!,
            mimeType: 'application/pdf',
            name: _doc.filename.isNotEmpty
                ? _doc.filename
                : '${_doc.displayName}.pdf',
          ),
        ]);
      } else if (_doc.localPath.isNotEmpty && !kIsWeb) {
        await Share.shareXFiles([XFile(_doc.localPath)]);
      } else {
        _showToast('PDF file is not available to export on this device.');
      }
    } catch (_) {
      _showToast('Could not open system share / download dialog.');
    }
  }

  Future<void> _printDocument() async {
    AppHaptics.selection();
    if (kIsWeb) {
      _showToast(
        'Tip: Use Download / Share to open in your browser or press Ctrl+P to print.',
      );
      return;
    }
    await _downloadOrSharePdf();
  }

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _promptPasswordDialog() async {
    final ctrl = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlock Password-Protected PDF'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'PDF Password',
            hintText: 'Enter document password',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
    if (submitted != null && submitted.isNotEmpty) {
      await _openDocument(password: submitted);
    }
  }

  Future<void> _showAddAnnotationDialog({
    required PdfAnnotationType initialType,
    PdfAnnotation? existing,
  }) async {
    final textCtrl = TextEditingController(
      text:
          existing?.text ??
          (_inspection?.pageTexts[_currentPage]?.trim().isNotEmpty == true &&
                  initialType == PdfAnnotationType.highlight
              ? _inspection!.pageTexts[_currentPage]!
                    .replaceAll(RegExp(r'\s+'), ' ')
                    .trim()
                    .substring(
                      0,
                      math.min(
                        120,
                        _inspection!.pageTexts[_currentPage]!
                            .replaceAll(RegExp(r'\s+'), ' ')
                            .trim()
                            .length,
                      ),
                    )
              : ''),
    );
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    var selectedColor = existing?.colorHex ?? 0xFFFDE047;
    var selectedType = existing?.type ?? initialType;

    const palette = [
      (0xFFFDE047, 'Amber'),
      (0xFF67E8F9, 'Cyan'),
      (0xFF86EFAC, 'Emerald'),
      (0xFFFDA4AF, 'Rose'),
    ];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            existing != null
                ? 'Edit Annotation (Page ${existing.pageNumber})'
                : 'Add to Page $_currentPage',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<PdfAnnotationType>(
                  segments: const [
                    ButtonSegment(
                      value: PdfAnnotationType.highlight,
                      label: Text('Highlight'),
                      icon: Icon(Icons.highlight_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: PdfAnnotationType.note,
                      label: Text('Note'),
                      icon: Icon(Icons.sticky_note_2_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: PdfAnnotationType.bookmark,
                      label: Text('Bookmark'),
                      icon: Icon(Icons.bookmark_outline_rounded, size: 16),
                    ),
                  ],
                  selected: {selectedType},
                  onSelectionChanged: (v) =>
                      setLocal(() => selectedType = v.first),
                ),
                const SizedBox(height: 14),
                if (selectedType == PdfAnnotationType.highlight) ...[
                  TextField(
                    controller: textCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Highlighted excerpt',
                      hintText: 'Paste or edit key sentence from this page',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: palette.map((item) {
                      final active = selectedColor == item.$1;
                      return ChoiceChip(
                        label: Text(item.$2),
                        selected: active,
                        avatar: CircleAvatar(
                          backgroundColor: Color(item.$1),
                          radius: 7,
                        ),
                        onSelected: (_) =>
                            setLocal(() => selectedColor = item.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: noteCtrl,
                  maxLines: 3,
                  autofocus: selectedType != PdfAnnotationType.highlight,
                  decoration: InputDecoration(
                    labelText: selectedType == PdfAnnotationType.bookmark
                        ? 'Bookmark label'
                        : 'Study note / comment',
                    hintText: selectedType == PdfAnnotationType.bookmark
                        ? 'e.g. Important SN2 energy diagram'
                        : 'Write your explanation or exam tip…',
                  ),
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
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      if (existing != null) {
        await _annotationRepo.update(
          existing.copyWith(
            type: selectedType,
            text: textCtrl.text.trim(),
            note: noteCtrl.text.trim(),
            colorHex: selectedColor,
          ),
        );
      } else {
        await _annotationRepo.add(
          docId: _doc.id,
          pageNumber: _currentPage,
          type: selectedType,
          text: textCtrl.text.trim(),
          note: noteCtrl.text.trim(),
          colorHex: selectedColor,
        );
      }
      _loadAnnotations();
      _showToast('Saved to Page $_currentPage');
    }
  }

  void _openStudyHub([int initialTab = 0]) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfStudyHubScreen(doc: _doc, initialTab: initialTab),
      ),
    );
  }

  void _showKeyboardShortcutsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keyboard Shortcuts'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ShortcutRow('→ / Page Down', 'Next page'),
            _ShortcutRow('← / Page Up', 'Previous page'),
            _ShortcutRow('Ctrl + F', 'Search in document'),
            _ShortcutRow('+ / -', 'Zoom in / Zoom out'),
            _ShortcutRow('R', 'Rotate 90° clockwise'),
            _ShortcutRow('F', 'Toggle full-screen'),
            _ShortcutRow('Esc', 'Exit full-screen or search'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _openRightToolsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => _buildRightToolsPanel(
          scrollController: scrollCtrl,
          isModal: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 860;
    final canDockRightPanel = width >= 1160;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _jumpToPage(_currentPage + 1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () =>
            _jumpToPage(_currentPage + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _jumpToPage(_currentPage - 1),
        const SingleActivator(LogicalKeyboardKey.pageUp): () =>
            _jumpToPage(_currentPage - 1),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          setState(() {
            _searchBarVisible = true;
            _sidebarTab = _SidebarTab.search;
            if (isDesktop) _leftSidebarOpen = true;
          });
        },
        const SingleActivator(LogicalKeyboardKey.equal): () =>
            _setZoom(_zoom + 0.2),
        const SingleActivator(LogicalKeyboardKey.minus): () =>
            _setZoom(_zoom - 0.2),
        const SingleActivator(LogicalKeyboardKey.keyR): () =>
            setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
        const SingleActivator(LogicalKeyboardKey.keyF): () =>
            setState(() => _fullScreen = !_fullScreen),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_fullScreen) {
            setState(() => _fullScreen = false);
          } else if (_searchBarVisible) {
            setState(() => _searchBarVisible = false);
          }
        },
      },
      child: Focus(
        focusNode: _keyboardFocusNode,
        autofocus: true,
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: isDark
              ? const Color(0xFF0D1017)
              : const Color(0xFFEFF2F7),
          drawer: isDesktop
              ? null
              : Drawer(
                  width: math.min(310, width * 0.86),
                  backgroundColor: colors.surfaceContainerLow,
                  child: SafeArea(child: _buildLeftSidebar(isDrawer: true)),
                ),
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    if (!_fullScreen)
                      _buildTopToolbar(
                        context,
                        isDesktop: isDesktop,
                        canDockRightPanel: canDockRightPanel,
                      ),
                    if (!_fullScreen && _searchBarVisible)
                      _buildInlineSearchBar(context),
                    if (!_fullScreen &&
                        _showCitationBanner &&
                        widget.initialPage != null)
                      _buildCitationBanner(context),
                    Expanded(
                      child: _loading
                          ? _buildLoadingState(context)
                          : _error != null
                          ? _buildErrorState(context)
                          : Row(
                              children: [
                                if (!_fullScreen &&
                                    isDesktop &&
                                    _leftSidebarOpen)
                                  SizedBox(
                                    width: 276,
                                    child: _buildLeftSidebar(isDrawer: false),
                                  ),
                                Expanded(child: _buildDocumentCanvas(context)),
                                if (!_fullScreen &&
                                    canDockRightPanel &&
                                    _rightToolsOpen)
                                  SizedBox(
                                    width: 304,
                                    child: _buildRightToolsPanel(
                                      isModal: false,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),

                // Mobile compact floating reader bar (or full-screen exit HUD)
                if (!_loading && _error == null && (_fullScreen || !isDesktop))
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Center(
                      child: LiquidGlassContainer(
                        borderRadius: 999,
                        blurSigma: 18,
                        enableBlur: true,
                        backgroundColor: colors.surfaceContainer,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Previous page',
                              onPressed: _currentPage > 1
                                  ? () => _jumpToPage(_currentPage - 1)
                                  : null,
                              icon: const Icon(
                                Icons.chevron_left_rounded,
                                size: 20,
                              ),
                            ),
                            Text(
                              '$_currentPage / $_totalPages',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: colors.onSurface,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Next page',
                              onPressed: _currentPage < _totalPages
                                  ? () => _jumpToPage(_currentPage + 1)
                                  : null,
                              icon: const Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 18,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              color: colors.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Zoom out',
                              onPressed: () => _setZoom(_zoom - 0.2),
                              icon: const Icon(Icons.remove_rounded, size: 18),
                            ),
                            Text(
                              '${(_zoom * 100).round()}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Zoom in',
                              onPressed: () => _setZoom(_zoom + 0.2),
                              icon: const Icon(Icons.add_rounded, size: 18),
                            ),
                            if (_fullScreen) ...[
                              Container(
                                width: 1,
                                height: 18,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                color: colors.outlineVariant.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Exit full-screen',
                                onPressed: () =>
                                    setState(() => _fullScreen = false),
                                icon: const Icon(
                                  Icons.fullscreen_exit_rounded,
                                  size: 20,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopToolbar(
    BuildContext context, {
    required bool isDesktop,
    required bool canDockRightPanel,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: LiquidGlassContainer(
        borderRadius: 18,
        blurSigma: 18,
        enableBlur: true,
        backgroundColor: colors.surfaceContainer,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: isDesktop ? 'Toggle sidebar' : 'Pages & Outline',
              onPressed: () {
                if (isDesktop) {
                  setState(() => _leftSidebarOpen = !_leftSidebarOpen);
                } else {
                  _scaffoldKey.currentState?.openDrawer();
                }
              },
              icon: Icon(
                Icons.view_sidebar_outlined,
                size: 20,
                color: (isDesktop && _leftSidebarOpen)
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _doc.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: colors.onSurface,
                    ),
                  ),
                  if (_totalPages > 0)
                    Text(
                      '$_totalPages pages · ${_annotations.length} notes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),

            // Desktop centered page & zoom controls
            if (isDesktop && _totalPages > 0) ...[
              _ToolbarDivider(colors: colors),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Previous page',
                onPressed: _currentPage > 1
                    ? () => _jumpToPage(_currentPage - 1)
                    : null,
                icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
              ),
              SizedBox(
                width: 46,
                height: 30,
                child: TextField(
                  controller: _pageInputController,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    filled: true,
                    fillColor: colors.surfaceContainerHighest.withValues(
                      alpha: 0.65,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onSubmitted: (val) {
                    final parsed = int.tryParse(val.trim());
                    if (parsed != null) {
                      _jumpToPage(parsed);
                    } else {
                      _pageInputController.text = '$_currentPage';
                    }
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '/ $_totalPages',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Next page',
                onPressed: _currentPage < _totalPages
                    ? () => _jumpToPage(_currentPage + 1)
                    : null,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ),
              _ToolbarDivider(colors: colors),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom out',
                onPressed: () => _setZoom(_zoom - 0.2),
                icon: const Icon(Icons.zoom_out_rounded, size: 19),
              ),
              Text(
                '${(_zoom * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom in',
                onPressed: () => _setZoom(_zoom + 0.2),
                icon: const Icon(Icons.zoom_in_rounded, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _fitMode == _FitMode.fitWidth
                    ? 'Fit to page'
                    : 'Fit to width',
                onPressed: () {
                  if (_fitMode == _FitMode.fitWidth) {
                    _setZoom(1.0, mode: _FitMode.fitPage);
                  } else {
                    _setZoom(1.0, mode: _FitMode.fitWidth);
                  }
                },
                icon: Icon(
                  _fitMode == _FitMode.fitWidth
                      ? Icons.fit_screen_outlined
                      : Icons.width_wide_outlined,
                  size: 19,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Rotate 90°',
                onPressed: () =>
                    setState(() => _quarterTurns = (_quarterTurns + 1) % 4),
                icon: const Icon(Icons.rotate_right_rounded, size: 19),
              ),
              _ToolbarDivider(colors: colors),
            ],

            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Search in document',
              onPressed: () {
                setState(() {
                  _searchBarVisible = !_searchBarVisible;
                  if (_searchBarVisible && isDesktop) {
                    _leftSidebarOpen = true;
                    _sidebarTab = _SidebarTab.search;
                  }
                });
              },
              icon: Icon(
                Icons.search_rounded,
                size: 20,
                color: _searchBarVisible
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Notes, Highlights & Info',
              onPressed: () {
                if (canDockRightPanel) {
                  setState(() => _rightToolsOpen = !_rightToolsOpen);
                } else {
                  _openRightToolsSheet();
                }
              },
              icon: Icon(
                Icons.edit_note_rounded,
                size: 21,
                color: (canDockRightPanel && _rightToolsOpen)
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
            ),
            if (isDesktop) ...[
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Download / Share PDF',
                onPressed: _downloadOrSharePdf,
                icon: const Icon(Icons.download_rounded, size: 20),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Print PDF',
                onPressed: _printDocument,
                icon: const Icon(Icons.print_outlined, size: 19),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Full-screen mode',
                onPressed: () => setState(() => _fullScreen = true),
                icon: const Icon(Icons.fullscreen_rounded, size: 20),
              ),
            ],
            PopupMenuButton<String>(
              tooltip: 'More options',
              icon: const Icon(Icons.more_vert_rounded, size: 20),
              onSelected: (value) async {
                switch (value) {
                  case 'favorite':
                    _doc = _doc.copyWith(favorite: !_doc.favorite);
                    await ref.read(appControllerProvider.notifier).savePdf(_doc);
                    setState(() {});
                    break;
                  case 'night':
                    setState(() => _nightInvert = !_nightInvert);
                    break;
                  case 'rotate':
                    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
                    break;
                  case 'fitWidth':
                    _setZoom(1.0, mode: _FitMode.fitWidth);
                    break;
                  case 'fitPage':
                    _setZoom(1.0, mode: _FitMode.fitPage);
                    break;
                  case 'download':
                    await _downloadOrSharePdf();
                    break;
                  case 'print':
                    await _printDocument();
                    break;
                  case 'fullscreen':
                    setState(() => _fullScreen = !_fullScreen);
                    break;
                  case 'studyHub':
                    _openStudyHub(0);
                    break;
                  case 'shortcuts':
                    _showKeyboardShortcutsDialog();
                    break;
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'studyHub',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.auto_awesome_rounded,
                      color: colors.primary,
                      size: 19,
                    ),
                    title: const Text('ChemBuddy AI Study Hub'),
                  ),
                ),
                PopupMenuItem(
                  value: 'favorite',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _doc.favorite
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 19,
                    ),
                    title: Text(
                      _doc.favorite ? 'Remove favorite' : 'Favorite PDF',
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: 'night',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _nightInvert
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      size: 19,
                    ),
                    title: Text(
                      _nightInvert
                          ? 'Original page colors'
                          : 'Night reading invert',
                    ),
                  ),
                ),
                if (!isDesktop) ...[
                  const PopupMenuItem(
                    value: 'rotate',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.rotate_right_rounded, size: 19),
                      title: Text('Rotate 90°'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'fitWidth',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.width_wide_outlined, size: 19),
                      title: Text('Fit to width'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'fitPage',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.fit_screen_outlined, size: 19),
                      title: Text('Fit to page'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'download',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.download_rounded, size: 19),
                      title: Text('Download / Share'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'fullscreen',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.fullscreen_rounded, size: 19),
                      title: Text('Full-screen mode'),
                    ),
                  ),
                ],
                const PopupMenuItem(
                  value: 'shortcuts',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.keyboard_outlined, size: 19),
                    title: Text('Keyboard shortcuts'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineSearchBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasQuery = _searchController.text.trim().isNotEmpty;
    final countText = !hasQuery
        ? ''
        : _searchMatches.isEmpty
        ? '0 matches'
        : '${_activeMatchIndex + 1} / ${_searchMatches.length}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: LiquidGlassContainer(
        borderRadius: 14,
        enableBlur: false,
        backgroundColor: colors.surfaceContainerLow,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 18, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(fontSize: 13.5, color: colors.onSurface),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Find text across all pages…',
                  hintStyle: TextStyle(color: colors.onSurfaceVariant),
                ),
                onChanged: _runSearch,
                onSubmitted: (_) => _stepSearchMatch(1),
              ),
            ),
            if (countText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  countText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _searchMatches.isEmpty
                        ? AppColors.adaptive(context, AppColors.danger)
                        : colors.primary,
                  ),
                ),
              ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Previous match',
              onPressed: _searchMatches.isEmpty
                  ? null
                  : () => _stepSearchMatch(-1),
              icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Next match',
              onPressed: _searchMatches.isEmpty
                  ? null
                  : () => _stepSearchMatch(1),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Close search',
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _searchMatches = const [];
                  _activeMatchIndex = -1;
                  _searchBarVisible = false;
                });
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCitationBanner(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.bookmark_added_outlined,
            size: 16,
            color: colors.onPrimaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Jumped to referenced Page ${widget.initialPage}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _showCitationBanner = false),
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: colors.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftSidebar({required bool isDrawer}) {
    final colors = Theme.of(context).colorScheme;
    final outline = _inspection?.outline ?? const <PdfOutlineItem>[];
    final bookmarks = _annotations
        .where((a) => a.type == PdfAnnotationType.bookmark)
        .toList();

    return Container(
      margin: isDrawer
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(10, 0, 0, 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: isDrawer ? BorderRadius.zero : BorderRadius.circular(18),
        border: isDrawer
            ? null
            : Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
                width: 0.8,
              ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: SegmentedButton<_SidebarTab>(
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStateProperty.all(
                  const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
              segments: const [
                ButtonSegment(
                  value: _SidebarTab.thumbnails,
                  label: Text('Pages'),
                ),
                ButtonSegment(
                  value: _SidebarTab.outline,
                  label: Text('Outline'),
                ),
                ButtonSegment(
                  value: _SidebarTab.search,
                  label: Text('Search'),
                ),
              ],
              selected: {_sidebarTab},
              onSelectionChanged: (v) => setState(() => _sidebarTab = v.first),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: switch (_sidebarTab) {
              _SidebarTab.thumbnails => _buildThumbnailsList(isDrawer),
              _SidebarTab.outline => _buildOutlineList(
                outline,
                bookmarks,
                isDrawer,
              ),
              _SidebarTab.search => _buildSearchResultsList(isDrawer),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnailsList(bool isDrawer) {
    final colors = Theme.of(context).colorScheme;
    if (_totalPages == 0) {
      return Center(
        child: Text(
          'No pages loaded',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12.5),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _totalPages,
      itemBuilder: (context, index) {
        final pageNum = index + 1;
        final isSelected = pageNum == _currentPage;
        final thumb = _thumbCache[pageNum];
        if (thumb == null) {
          _renderThumbnail(pageNum);
        }
        final pageNoteCount = _annotations
            .where((a) => a.pageNumber == pageNum)
            .length;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              _jumpToPage(pageNum);
              if (isDrawer) Navigator.of(context).pop();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? colors.primaryContainer.withValues(alpha: 0.45)
                    : colors.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? colors.primary
                      : colors.outlineVariant.withValues(alpha: 0.4),
                  width: isSelected ? 1.8 : 0.8,
                ),
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: AspectRatio(
                      aspectRatio: 0.72,
                      child: thumb != null
                          ? Image.memory(
                              thumb.bytes,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            )
                          : Container(
                              color: colors.surface,
                              alignment: Alignment.center,
                              child: Text(
                                '$pageNum',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Page $pageNum',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      if (pageNoteCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.tertiaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$pageNoteCount',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.onTertiaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOutlineList(
    List<PdfOutlineItem> outline,
    List<PdfAnnotation> bookmarks,
    bool isDrawer,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (outline.isEmpty && bookmarks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.toc_rounded,
              size: 36,
              color: colors.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 10),
            Text(
              'No embedded outline',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'This PDF has no table of contents. You can bookmark important pages from the Notes panel.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        if (bookmarks.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Text(
              'YOUR BOOKMARKS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: colors.primary,
              ),
            ),
          ),
          for (final bm in bookmarks)
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              leading: Icon(
                Icons.bookmark_rounded,
                size: 16,
                color: colors.primary,
              ),
              title: Text(
                bm.note.isNotEmpty ? bm.note : 'Bookmark · Page ${bm.pageNumber}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              trailing: Text(
                'p.${bm.pageNumber}',
                style: TextStyle(
                  fontSize: 11,
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () {
                _jumpToPage(bm.pageNumber);
                if (isDrawer) Navigator.of(context).pop();
              },
            ),
          const Divider(height: 18),
        ],
        if (outline.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Text(
              'TABLE OF CONTENTS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          for (final item in outline)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.only(
                left: 8.0 + (item.depth * 14.0),
                right: 8,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              title: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: item.depth == 0
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: colors.onSurface,
                ),
              ),
              trailing: item.pageNumber != null
                  ? Text(
                      'p.${item.pageNumber}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  : null,
              onTap: item.pageNumber == null
                  ? null
                  : () {
                      _jumpToPage(item.pageNumber!);
                      if (isDrawer) Navigator.of(context).pop();
                    },
            ),
        ],
      ],
    );
  }

  Widget _buildSearchResultsList(bool isDrawer) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: TextField(
            controller: _searchController,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              hintText: 'Search document…',
              filled: true,
              fillColor: colors.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: _runSearch,
          ),
        ),
        if (_searchController.text.trim().isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'Type a keyword to search\nacross $_totalPages pages.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
              ),
            ),
          )
        else if (_searchMatches.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'No matches found for\n"${_searchController.text.trim()}"',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
              itemCount: _searchMatches.length,
              itemBuilder: (context, idx) {
                final m = _searchMatches[idx];
                final active = idx == _activeMatchIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() => _activeMatchIndex = idx);
                      _jumpToPage(m.pageNumber);
                      if (isDrawer) Navigator.of(context).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: active
                            ? colors.primaryContainer.withValues(alpha: 0.5)
                            : colors.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active
                              ? colors.primary
                              : colors.outlineVariant.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Page ${m.pageNumber}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            m.snippet,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: colors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildDocumentCanvas(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.5);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final maxH = constraints.maxHeight;
        final baseWidth = _fitMode == _FitMode.fitPage
            ? math.min(maxW - 36, (maxH - 44) / 1.414)
            : math.min(maxW - 32, 920.0);
        final pageDisplayWidth = (baseWidth * _zoom).clamp(240.0, 2200.0);

        return Scrollbar(
          controller: _scrollController,
          thumbVisibility: maxW >= 860,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: pageDisplayWidth > maxW
                ? const BouncingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            child: SizedBox(
              width: math.max(maxW, pageDisplayWidth + 32),
              height: maxH,
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                itemCount: _totalPages,
                itemBuilder: (context, index) {
                  final pageNum = index + 1;
                  final targetRenderPx = pageDisplayWidth * dpr;
                  final cached = _bestCachedPageImage(pageNum, targetRenderPx);
                  if (cached == null ||
                      (cached.width ?? 0) < targetRenderPx * 0.78) {
                    _renderPageImage(pageNum, targetRenderPx);
                  }

                  final natural =
                      _pageNaturalSizes[pageNum] ?? const Size(595, 842);
                  final aspect = natural.width / natural.height;
                  final pageHeight = pageDisplayWidth / aspect;

                  final pageMatches = _searchMatches
                      .where((m) => m.pageNumber == pageNum)
                      .length;
                  final pageNotes = _annotations
                      .where((a) => a.pageNumber == pageNum)
                      .toList();

                  Widget pageVisual = cached != null
                      ? Image.memory(
                          cached.bytes,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                        )
                      : Container(
                          color: Colors.white,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Rendering page $pageNum…',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        );

                  if (_nightInvert) {
                    pageVisual = ColorFiltered(
                      colorFilter: const ColorFilter.matrix([
                        -1, 0, 0, 0, 255, //
                        0, -1, 0, 0, 255, //
                        0, 0, -1, 0, 255, //
                        0, 0, 0, 1, 0, //
                      ]),
                      child: pageVisual,
                    );
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (pageMatches > 0 || pageNotes.isNotEmpty)
                            Container(
                              width: pageDisplayWidth,
                              margin: const EdgeInsets.only(bottom: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (pageMatches > 0)
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: Icon(
                                        Icons.search_rounded,
                                        size: 14,
                                        color: colors.onPrimaryContainer,
                                      ),
                                      backgroundColor: colors.primaryContainer,
                                      label: Text(
                                        '$pageMatches search match${pageMatches == 1 ? '' : 'es'} on page $pageNum',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: colors.onPrimaryContainer,
                                        ),
                                      ),
                                    ),
                                  for (final n in pageNotes.take(2))
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: CircleAvatar(
                                        radius: 6,
                                        backgroundColor: Color(n.colorHex),
                                      ),
                                      label: Text(
                                        n.note.isNotEmpty
                                            ? n.note
                                            : (n.text.isNotEmpty
                                                  ? n.text
                                                  : n.type.name),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      onPressed: () => _showAddAnnotationDialog(
                                        initialType: n.type,
                                        existing: n,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.14),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: RotatedBox(
                              quarterTurns: _quarterTurns,
                              child: SizedBox(
                                width: pageDisplayWidth,
                                height: pageHeight,
                                child: pageVisual,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRightToolsPanel({
    ScrollController? scrollController,
    required bool isModal,
  }) {
    final colors = Theme.of(context).colorScheme;
    final meta = _inspection?.metadata;
    final visibleAnnotations = _filterAnnotationsCurrentPage
        ? _annotations.where((a) => a.pageNumber == _currentPage).toList()
        : _annotations;

    return Container(
      margin: isModal
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(0, 0, 10, 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: isModal
            ? const BorderRadius.vertical(top: Radius.circular(24))
            : BorderRadius.circular(18),
        border: isModal
            ? null
            : Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
                width: 0.8,
              ),
      ),
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Icon(Icons.edit_note_rounded, size: 20, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Reader Tools',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
              ),
              if (!isModal)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _rightToolsOpen = false),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Quick annotation actions for current page
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed: () => _showAddAnnotationDialog(
                  initialType: PdfAnnotationType.highlight,
                ),
                icon: const Icon(Icons.highlight_rounded, size: 15),
                label: const Text('Highlight', style: TextStyle(fontSize: 12)),
              ),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed: () => _showAddAnnotationDialog(
                  initialType: PdfAnnotationType.note,
                ),
                icon: const Icon(Icons.note_add_outlined, size: 15),
                label: const Text('Add Note', style: TextStyle(fontSize: 12)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed: () => _showAddAnnotationDialog(
                  initialType: PdfAnnotationType.bookmark,
                ),
                icon: const Icon(Icons.bookmark_add_outlined, size: 15),
                label: const Text('Bookmark', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'SAVED ANNOTATIONS (${visibleAnnotations.length})',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  'Page $_currentPage',
                  style: const TextStyle(fontSize: 11),
                ),
                selected: _filterAnnotationsCurrentPage,
                onSelected: (v) =>
                    setState(() => _filterAnnotationsCurrentPage = v),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (visibleAnnotations.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'No saved highlights or notes yet. Annotations persist automatically across sessions.',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            )
          else
            for (final ann in visibleAnnotations)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border(
                    left: BorderSide(color: Color(ann.colorHex), width: 3.5),
                  ),
                ),
                child: InkWell(
                  onTap: () {
                    _jumpToPage(ann.pageNumber);
                    if (isModal) Navigator.of(context).pop();
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Page ${ann.pageNumber} · ${ann.type.name.toUpperCase()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            tooltip: 'Edit',
                            onPressed: () => _showAddAnnotationDialog(
                              initialType: ann.type,
                              existing: ann,
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                            tooltip: 'Delete',
                            onPressed: () async {
                              await _annotationRepo.delete(ann.id);
                              _loadAnnotations();
                              _showToast('Annotation deleted');
                            },
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 15,
                              color: AppColors.adaptive(
                                context,
                                AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (ann.text.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '"${ann.text}"',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                            color: colors.onSurface,
                          ),
                        ),
                      ],
                      if (ann.note.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ann.note,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colors.onSurface,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

          const Divider(height: 24),
          Text(
            'CHEMBUDDY AI STUDY',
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
                avatar: const Icon(Icons.summarize_outlined, size: 15),
                label: const Text('Summarize', style: TextStyle(fontSize: 12)),
                onPressed: () => _openStudyHub(1),
              ),
              ActionChip(
                avatar: const Icon(Icons.style_outlined, size: 15),
                label: const Text('Flashcards', style: TextStyle(fontSize: 12)),
                onPressed: () => _openStudyHub(3),
              ),
              ActionChip(
                avatar: const Icon(Icons.quiz_outlined, size: 15),
                label: const Text('Quiz', style: TextStyle(fontSize: 12)),
                onPressed: () => PdfQuizSetupDialog.show(
                  context,
                  documentTitle: _doc.displayName,
                  docId: _doc.id,
                  doc: _doc,
                ),
              ),
              ActionChip(
                avatar: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                label: const Text('Ask AI', style: TextStyle(fontSize: 12)),
                onPressed: () => _openStudyHub(4),
              ),
            ],
          ),

          if (meta != null) ...[
            const Divider(height: 24),
            Text(
              'DOCUMENT METADATA',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            _MetaRow('Pages', '${meta.pageCount}'),
            _MetaRow(
              'File size',
              '${(meta.fileSizeBytes / 1024).toStringAsFixed(1)} KB',
            ),
            if (meta.title.isNotEmpty) _MetaRow('Title', meta.title),
            if (meta.author.isNotEmpty) _MetaRow('Author', meta.author),
            if (meta.subject.isNotEmpty) _MetaRow('Subject', meta.subject),
            if (meta.producer.isNotEmpty) _MetaRow('Producer', meta.producer),
            if (meta.creationDate != null)
              _MetaRow(
                'Created',
                DateFormat.yMMMd().format(meta.creationDate!),
              ),
            _MetaRow(
              'Searchable text',
              '${_inspection?.pageTexts.length ?? 0} / ${meta.pageCount} pages indexed',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: LiquidGlassContainer(
        borderRadius: 22,
        enableBlur: false,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Opening ${_doc.displayName}…',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Indexing pages, outline & search metadata',
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LiquidGlassContainer(
            borderRadius: 24,
            enableBlur: false,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _requiresPassword
                      ? Icons.lock_outline_rounded
                      : Icons.error_outline_rounded,
                  size: 42,
                  color: _requiresPassword
                      ? colors.primary
                      : AppColors.adaptive(context, AppColors.danger),
                ),
                const SizedBox(height: 14),
                Text(
                  _requiresPassword
                      ? 'Password Required'
                      : 'Unable to Open Document',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _error ?? 'An unexpected error occurred.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (_requiresPassword)
                      SpringPress(
                        child: FilledButton.icon(
                          onPressed: _promptPasswordDialog,
                          icon: const Icon(Icons.key_rounded, size: 17),
                          label: const Text('Enter Password'),
                        ),
                      )
                    else
                      SpringPress(
                        child: FilledButton.icon(
                          onPressed: () => _openDocument(),
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Retry'),
                        ),
                      ),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Back to Library'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider({required this.colors});
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: colors.outlineVariant.withValues(alpha: 0.55),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow(this.keys, this.action);
  final String keys;
  final String action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              keys,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(action, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
