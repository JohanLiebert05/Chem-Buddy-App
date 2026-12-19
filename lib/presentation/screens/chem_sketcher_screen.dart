import '../../core/widgets/expressive_motion.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/hex_background.dart';
import '../../data/services/rdkit_service.dart';
import '../../services/reaction_predictor_service.dart';
import '../widgets/chemdraw_guide_dialog.dart';
import 'ask_chembuddy_screen.dart';
import 'organic_reaction_predictor_screen.dart';
import 'spectroscopy_prediction_screen.dart';

/// Mobile-First Chemical Sketcher (ChemDraw Alternative)
/// Optimized for mobile touchscreens with generous hitboxes, haptic snaps,
/// local educational descriptor estimates, forward reaction product predictor, and direct ChemBuddy AI integration.
class ChemSketcherScreen extends StatefulWidget {
  const ChemSketcherScreen({super.key, this.initialSmiles});

  final String? initialSmiles;

  @override
  State<ChemSketcherScreen> createState() => _ChemSketcherScreenState();
}

class _ChemSketcherScreenState extends State<ChemSketcherScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  String _currentSmiles = '';
  int _atomCount = 0;
  int _bondCount = 0;
  bool _isAnalyzing = false;
  bool _isPredicting = false;
  bool _multiReactantMode = true;

  static const Map<String, String> _offlineNameToSmiles = {
    'benzene': 'c1ccccc1',
    'toluene': 'Cc1ccccc1',
    'phenol': 'Oc1ccccc1',
    'aniline': 'Nc1ccccc1',
    'anisole': 'COc1ccccc1',
    'nitrobenzene': 'O=[N+]([O-])c1ccccc1',
    'benzaldehyde': 'O=Cc1ccccc1',
    'acetophenone': 'CC(=O)c1ccccc1',
    'benzoic acid': 'O=C(O)c1ccccc1',
    'aspirin': 'CC(=O)Oc1ccccc1C(=O)O',
    'ethanol': 'CCO',
    'methanol': 'CO',
    'acetone': 'CC(=O)C',
    'acetic acid': 'CC(=O)O',
    'ethyl acetate': 'CCOC(=O)C',
    '2-bromopropane': 'CC(Br)C',
    'tert-butyl bromide': 'CC(C)(C)Br',
    '1,3-butadiene': 'C=CC=C',
    'cyclohexene': 'C1=CCCCC1',
  };

  String _resolveNameOrSmiles(String raw) {
    final trimmed = raw.trim();
    return _offlineNameToSmiles[trimmed.toLowerCase()] ?? trimmed;
  }

  Future<void> _sendToReactionLab() async {
    final smiles = await _getSmiles();
    if (!mounted) return;
    if (smiles.isEmpty) {
      await _drawingNotice(
        'Draw a substrate first',
        'Sketch a reactant or choose a template before sending it to the Reaction Predictor.',
      );
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            OrganicReactionPredictorScreen(initialReactantsSmiles: smiles),
      ),
    );
  }

  Future<void> _sendToSpectraPredictor() async {
    final smiles = await _getSmiles();
    if (!mounted) return;
    if (smiles.isEmpty) {
      await _drawingNotice(
        'Draw a molecule first',
        'Sketch a single structure before predicting its ¹H and ¹³C NMR spectra.',
      );
      return;
    }
    if (smiles.contains('.')) {
      await _drawingNotice(
        'Single molecule required',
        'NMR simulation expects one connected structure. Clear extra fragments or use Undo first.',
      );
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SpectroscopyPredictionScreen(initialSmiles: smiles),
      ),
    );
  }

  void _showLoadSmilesDialog() {
    final controller = TextEditingController();
    const quickChips = [
      ('Benzene', 'c1ccccc1'),
      ('Toluene', 'Cc1ccccc1'),
      ('Anisole', 'COc1ccccc1'),
      ('Acetone', 'CC(=O)C'),
      ('Ethyl acetate', 'CCOC(=O)C'),
      ('2-Bromopropane', 'CC(Br)C'),
    ];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        title: Text(
          'Load SMILES or Common Name',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontFamily: 'monospace',
                ),
                decoration: InputDecoration(
                  hintText: 'e.g. CCO, Cc1ccccc1, or "toluene"',
                  hintStyle: TextStyle(
                    color: AppColors.readableText(context, Colors.grey),
                  ),
                  enabledBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey),
                  ),
                  focusedBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Colors.cyan),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (label, smi) in quickChips)
                    ActionChip(
                      label: Text(label, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _loadSmiles(smi);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          SpringPress(
            child: TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppColors.readableText(context, Colors.grey),
                ),
              ),
            ),
          ),
          SpringPress(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyan,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                if (controller.text.trim().isNotEmpty) {
                  _loadSmiles(_resolveNameOrSmiles(controller.text));
                }
              },
              child: const Text('Load'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _initWebView();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstTimeGuide();
    });
  }

  Future<void> _checkFirstTimeGuide() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool('chemdraw_guide_walkthrough_seen') ?? false;
      if (!seen && mounted) {
        await prefs.setBool('chemdraw_guide_walkthrough_seen', true);
        if (!mounted) {
          return;
        }
        ChemDrawGuideDialog.show(context, onLoadExample: _loadSmiles);
      }
    } catch (_) {}
  }

  void _initWebView() {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel(
        'ChemBridge',
        onMessageReceived: (JavaScriptMessage msg) {
          try {
            final data = jsonDecode(msg.message);
            if (mounted && data is Map && data['type'] == 'structureChanged') {
              final payload = data['data'];
              setState(() {
                _atomCount = (payload['atomCount'] as num?)?.toInt() ?? 0;
                _bondCount = (payload['bondCount'] as num?)?.toInt() ?? 0;
                _currentSmiles = payload['smiles'] as String? ?? '';
              });
              AppHaptics.selection();
            }
          } catch (e) {
            debugPrint('[ChemBridge] Error parsing bridge message: $e');
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) async {
            if (!mounted) return;
            setState(() => _isLoading = false);
            if (widget.initialSmiles != null &&
                widget.initialSmiles!.isNotEmpty) {
              await _loadSmiles(widget.initialSmiles!);
            }
          },
        ),
      )
      ..loadFlutterAsset('assets/web/sketcher.html');
  }

  String _decodeBridgeString(Object value) {
    if (value is String && value.startsWith('"')) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is String) return decoded;
      } catch (_) {}
    }
    return value.toString();
  }

  Future<String> _getSmiles() async {
    try {
      final res = await _controller.runJavaScriptReturningResult('getSmiles()');
      final s = _decodeBridgeString(res).trim();
      return s.isNotEmpty ? s : _currentSmiles;
    } catch (_) {
      return _currentSmiles;
    }
  }

  Future<String> _getMolfile() async {
    try {
      final res = await _controller.runJavaScriptReturningResult(
        'getMolfile()',
      );
      return _decodeBridgeString(res);
    } catch (_) {
      return '';
    }
  }

  Future<void> _loadSmiles(String smiles) async {
    try {
      await _controller.runJavaScript('loadSmiles(${jsonEncode(smiles)})');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not import this structure. Check the SMILES; isotope and stereochemical annotations need a full molecular editor.',
          ),
        ),
      );
    }
  }

  Future<void> _drawingNotice(String title, String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to drawing'),
          ),
        ],
      ),
    );
  }

  Future<void> _analyzeWithRdkit() async {
    AppHaptics.confirm();
    setState(() => _isAnalyzing = true);
    try {
      final smiles = await _getSmiles();
      if (!mounted) return;
      if (smiles.isEmpty) {
        await _drawingNotice(
          'Draw a molecule first',
          'Add a structure or choose a template, then run the drawing check.',
        );
        return;
      }
      final rawCheck = await _controller.runJavaScriptReturningResult(
        'JSON.stringify(checkStructure())',
      );
      final check = jsonDecode(_decodeBridgeString(rawCheck));
      if (!mounted) return;
      if (check is Map && (check['fragments'] as num? ?? 0) > 1) {
        await _drawingNotice(
          'More than one molecule',
          'The canvas contains separate structures. Descriptor estimates work on one molecule at a time. Use Undo to remove the last addition, or start a new drawing. Fit shows the entire canvas.',
        );
        return;
      }
      final valency = await RdkitService.instance.validateValency(smiles);
      if (!mounted) return;
      if (!valency.isValid) {
        await _drawingNotice(
          'Review the drawing',
          valency.errorMessage ?? 'Check the atom charges and bond orders.',
        );
        return;
      }
      final desc = await RdkitService.instance.calculateDescriptors(smiles);
      if (mounted) _showDescriptorsSheet(desc);
    } on FormatException {
      await _drawingNotice(
        'Advanced structure',
        'Your drawing is still available. Local descriptor estimates do not cover this structure. You can continue editing or export its SMILES and molfile.',
      );
    } catch (_) {
      await _drawingNotice(
        'Could not analyze the drawing',
        'Check the structure and try again. Your drawing has been kept.',
      );
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _predictMajorProduct() async {
    AppHaptics.confirm();
    final rawSmiles = await _getSmiles();
    final smiles = rawSmiles.trim();

    if (smiles.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Please draw or select reactant molecule(s) on the canvas first.',
            ),
            backgroundColor: AppColors.adaptive(
              context,
              AppColors.statusDanger,
            ),
          ),
        );
      }
      return;
    }

    setState(() => _isPredicting = true);

    try {
      final result = await ReactionPredictorService.instance
          .predictMajorProduct(smiles);
      setState(() => _isPredicting = false);

      if (!mounted) {
        return;
      }

      if (!result.success || result.productSmiles.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.error ??
                  'Reaction product prediction unavailable across all 4 keys.',
            ),
            backgroundColor: AppColors.adaptive(
              context,
              AppColors.statusDanger,
            ),
            duration: const Duration(seconds: 4),
          ),
        );
        return;
      }

      _showPredictionBottomSheet(smiles, result);
    } catch (e) {
      setState(() => _isPredicting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Prediction failed: $e'),
            backgroundColor: AppColors.adaptive(
              context,
              AppColors.statusDanger,
            ),
          ),
        );
      }
    }
  }

  void _showPredictionBottomSheet(
    String reactantsSmiles,
    ReactionPredictionResult result,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        expand: false,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade700,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Predicted Major Product',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Forward Chemical Reaction Outcome',
                      style: TextStyle(
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFA78BFA),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFFA78BFA),
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        result.isCached ? 'Saved prediction' : 'AI Predicted',
                        style: TextStyle(
                          color: AppColors.readableText(
                            context,
                            Color(0xFFA78BFA),
                          ),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Reactants Input Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.input_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Reactants (Canvas Input)',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    reactantsSmiles,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // 2D Vector Structure Rendering
            Text(
              'Molecular structure',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 200,
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child:
                    result.svgData.isNotEmpty && result.svgData.contains('<svg')
                    ? SvgPicture.string(
                        result.svgData,
                        fit: BoxFit.contain,
                        placeholderBuilder: (_) => Center(
                          child: CircularProgressIndicator(
                            color: AppColors.adaptive(
                              context,
                              AppColors.accentCyan,
                            ),
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.science_rounded,
                              color: AppColors.adaptive(
                                context,
                                AppColors.accentCyan,
                              ),
                              size: 36,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              result.productSmiles,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontFamily: 'monospace',
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            // Product SMILES Text & Copy
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Product SMILES',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          result.productSmiles,
                          style: TextStyle(
                            color: AppColors.adaptive(
                              context,
                              AppColors.accentCyan,
                            ),
                            fontSize: 13,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SpringPress(
                    child: IconButton(
                      icon: Icon(
                        Icons.copy_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 18,
                      ),
                      tooltip: 'Copy Product SMILES',
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: result.productSmiles),
                        );
                        AppHaptics.selection();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Product SMILES copied to clipboard!',
                            ),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (result.reactionName.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            result.reactionName,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (result.reactionClass.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              result.reactionClass,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (result.productName.isNotEmpty &&
                        result.productName != result.reactionName) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Major Product: ${result.productName}',
                        style: TextStyle(
                          color: AppColors.adaptive(
                            context,
                            AppColors.accentCyan,
                          ),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (result.mechanismSteps.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(
                    Icons.timeline_rounded,
                    color: AppColors.adaptive(context, AppColors.accentCyan),
                    size: 16,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Step-by-Step Reaction Mechanism',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...result.mechanismSteps.map(
                (step) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF1E293B)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.adaptive(
                                context,
                                AppColors.accentCyan,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Step ${step.stepNumber}',
                              style: TextStyle(
                                color: AppColors.adaptive(
                                  context,
                                  AppColors.accentCyan,
                                ),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              step.stepTitle,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (step.electronPushing.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.subdirectory_arrow_right_rounded,
                              color: Color(0xFFA78BFA),
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                step.electronPushing,
                                style: TextStyle(
                                  color: AppColors.readableText(
                                    context,
                                    Color(0xFFA78BFA),
                                  ),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (step.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          step.description,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            if (result.drivingForce.isNotEmpty ||
                result.regioselectivityRule.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1B4B).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF4338CA).withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (result.drivingForce.isNotEmpty) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            color: Color(0xFFFBBF24),
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Driving Force',
                            style: TextStyle(
                              color: AppColors.readableText(
                                context,
                                Color(0xFFFBBF24),
                              ),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        result.drivingForce,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                    if (result.drivingForce.isNotEmpty &&
                        result.regioselectivityRule.isNotEmpty)
                      const SizedBox(height: 8),
                    if (result.regioselectivityRule.isNotEmpty) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.explore_rounded,
                            color: AppColors.adaptive(
                              context,
                              AppColors.accentCyan,
                            ),
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Regio- & Stereoselectivity',
                            style: TextStyle(
                              color: AppColors.adaptive(
                                context,
                                AppColors.accentCyan,
                              ),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        result.regioselectivityRule,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            // Action Buttons: Import to Canvas & Ask ChemBuddy Mechanism
            Row(
              children: [
                Expanded(
                  child: SpringPress(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        foregroundColor: AppColors.onAdaptive(context),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        Navigator.pop(context);
                        await _loadSmiles(result.productSmiles);
                        AppHaptics.confirm();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Imported "${result.productSmiles}" onto canvas!',
                              ),
                              backgroundColor: AppColors.adaptive(
                                context,
                                AppColors.statusSuccess,
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.input_rounded, size: 18),
                      label: const Text(
                        'Import to Canvas',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SpringPress(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurface,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (ctx) => OrganicReactionPredictorScreen(
                              initialReactantsSmiles: reactantsSmiles,
                            ),
                          ),
                        );
                      },
                      icon: Icon(
                        Icons.auto_awesome,
                        color: Theme.of(context).colorScheme.primary,
                        size: 16,
                      ),
                      label: const Text(
                        'Full Mechanism',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDescriptorsSheet(MolecularDescriptors d) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade700,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.formula.isEmpty ? 'Structure' : d.formula,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'SMILES: ${d.smiles}',
                      style: TextStyle(
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: d.lipinskiPass
                        ? AppColors.adaptive(
                            context,
                            AppColors.statusSuccess,
                          ).withValues(alpha: 0.15)
                        : AppColors.adaptive(
                            context,
                            AppColors.statusDanger,
                          ).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: d.lipinskiPass
                          ? AppColors.adaptive(context, AppColors.statusSuccess)
                          : AppColors.adaptive(context, AppColors.statusDanger),
                      width: 1.2,
                    ),
                  ),
                  child: Text(
                    d.lipinskiPass
                        ? 'Preliminary screen'
                        : 'Estimated threshold alert',
                    style: TextStyle(
                      color: d.lipinskiPass
                          ? AppColors.adaptive(context, AppColors.statusSuccess)
                          : AppColors.adaptive(context, AppColors.statusDanger),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: Theme.of(context).colorScheme.outlineVariant),
            const SizedBox(height: 12),
            Text(
              'Approximate properties — educational estimates, not validated RDKit results',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _buildMetricTile(
                  'Molecular Weight',
                  '${d.molecularWeight} g/mol',
                  'Exact: ${d.exactMass}',
                ),
                _buildMetricTile(
                  'DBE / IHD',
                  d.dbe.toStringAsFixed(1),
                  'Unsaturation index',
                ),
                _buildMetricTile(
                  'LogP',
                  d.logP.toStringAsFixed(2),
                  'Lipophilicity',
                ),
                _buildMetricTile('TPSA', '${d.tpsa} Å²', 'Polar surface area'),
                _buildMetricTile(
                  'H-Bond Donors',
                  '${d.hbd}',
                  'Max 5 (Rule of 5)',
                ),
                _buildMetricTile(
                  'H-Bond Acceptors',
                  '${d.hba}',
                  'Max 10 (Rule of 5)',
                ),
                _buildMetricTile(
                  'Rotatable Bonds',
                  '${d.rotatableBonds}',
                  'Conformational flex',
                ),
                _buildMetricTile(
                  'Aromatic Rings',
                  '${d.aromaticRings}',
                  'Aromatic systems',
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (d.elementalComposition.isNotEmpty) ...[
              Text(
                'Elemental Composition (% by mass)',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: d.elementalComposition.entries.map((e) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text(
                      '${e.key}: ${e.value.toStringAsFixed(2)}%',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: SpringPress(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Theme.of(context)
                        .colorScheme
                        .onPrimaryContainer,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _openAiWithSmiles(d.smiles);
                  },
                  icon: Icon(
                    Icons.auto_awesome,
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 18,
                  ),
                  label: Text(
                    'Consult ChemBuddy AI on this Structure',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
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

  Widget _buildMetricTile(String label, String value, String sub) {
    return Container(
      width: (MediaQuery.of(context).size.width - 50) / 2,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(
              color: AppColors.adaptive(context, AppColors.accentCyan),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  void _openAiWithSmiles(String smiles) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select AI Analysis Template',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Target SMILES: $smiles',
              style: TextStyle(
                color: AppColors.adaptive(context, AppColors.accentCyan),
                fontSize: 11.5,
                fontFamily: 'monospace',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            _buildAiOption(
              title: 'Reaction Predictor & Mechanism Viewer',
              subtitle: 'Predict a reaction and follow the electron movement step by step.',
              icon: Icons.bolt_rounded,
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrganicReactionPredictorScreen(
                      initialReactantsSmiles: smiles,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            _buildAiOption(
              title: 'Predict Major Forward Reaction Product',
              subtitle: 'Explore the expected main product and its molecular structure.',
              icon: Icons.auto_mode_rounded,
              onTap: _predictMajorProduct,
            ),
            const SizedBox(height: 10),
            _buildAiOption(
              title: 'Predict ¹H & ¹³C NMR Spectral Peaks',
              subtitle: 'Chemical shifts (δ ppm), splitting multiplicities, and integration.',
              icon: Icons.graphic_eq_rounded,
              onTap: () => _launchChatWithPrompt(
                'Analyze the chemical structure with SMILES "$smiles". Predict its 1H NMR chemical shifts, splitting patterns (coupling constants J in Hz), and 13C NMR (including DEPT-45, DEPT-90, DEPT-135) with postgraduate MSc rigor.',
              ),
            ),
            const SizedBox(height: 10),
            _buildAiOption(
              title: 'Explain Reactivity & Orbital Control',
              subtitle: 'HOMO-LUMO, electrophilic/nucleophilic sites, and pKa.',
              icon: Icons.flare_rounded,
              onTap: () => _launchChatWithPrompt(
                'For the molecule with SMILES "$smiles", explain its chemical reactivity, identify nucleophilic and electrophilic centers, thermodynamic vs kinetic sites, and orbital considerations (HOMO/LUMO).',
              ),
            ),
            const SizedBox(height: 10),
            _buildAiOption(
              title: 'Suggest Retrosynthetic Disconnection Route',
              subtitle:
                  'FGI, synthons, and forward multi-step organic synthesis.',
              icon: Icons.account_tree_outlined,
              onTap: () => _launchChatWithPrompt(
                'Perform a complete retrosynthetic analysis for the molecule with SMILES "$smiles". Provide target disconnections, synthetic equivalents (synthons), and forward reaction conditions.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SpringPress(
      child: InkWell(
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _launchChatWithPrompt(String prompt) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AskChemBuddyScreen(initialQuestion: prompt),
      ),
    );
  }

  void _showExportDialog() async {
    final smiles = await _getSmiles();
    final molfile = await _getMolfile();

    if (!mounted) {
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Export Structure',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SMILES Notation:',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              smiles.isEmpty ? 'Empty canvas' : smiles,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SpringPress(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        side: BorderSide(
                          color: AppColors.adaptive(
                            context,
                            AppColors.accentCyan,
                          ),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: smiles));
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('SMILES copied to clipboard!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 14),
                      label: const Text(
                        'Copy SMILES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SpringPress(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.adaptive(
                          context,
                          AppColors.accentGold,
                        ),
                        side: BorderSide(
                          color: AppColors.adaptive(
                            context,
                            AppColors.accentGold,
                          ),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: molfile));
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('MDL Molfile copied to clipboard!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.data_object, size: 14),
                      label: const Text(
                        'Copy Molfile',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return HexBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          elevation: 0,
          leading: SpringPress(
            child: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Theme.of(context).colorScheme.onSurface,
                size: 18,
              ),
              onPressed: () => Navigator.pop(context, _currentSmiles),
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ChemDraw Pro',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              Text(
                _currentSmiles.isNotEmpty
                    ? '$_atomCount Atoms • $_bondCount Bonds • $_currentSmiles'
                    : '$_atomCount Atoms • $_bondCount Bonds • Smart Canvas',
                style: TextStyle(
                  fontSize: 10.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          actions: [
            SpringPress(
              child: IconButton(
                icon: Icon(
                  Icons.help_outline_rounded,
                  color: AppColors.adaptive(context, AppColors.accentCyan),
                  size: 21,
                ),
                tooltip: 'ChemDraw Guide & Masterclass',
                onPressed: () => ChemDrawGuideDialog.show(
                  context,
                  onLoadExample: _loadSmiles,
                ),
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 22,
              ),
              color: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (val) {
                AppHaptics.selection();
                switch (val) {
                  case 'load_smiles':
                    _showLoadSmilesDialog();
                    break;
                  case 'export':
                    _showExportDialog();
                    break;
                  case 'rdkit':
                    _analyzeWithRdkit();
                    break;
                  case 'rxn_lab':
                    _sendToReactionLab();
                    break;
                  case 'spectra_lab':
                    _sendToSpectraPredictor();
                    break;
                  case 'multi_reactant':
                    setState(() => _multiReactantMode = !_multiReactantMode);
                    break;
                  case 'use':
                    Navigator.pop(context, _currentSmiles);
                    break;
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'load_smiles',
                  child: Row(
                    children: [
                      Icon(
                        Icons.paste_rounded,
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentCyan,
                        ),
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Load from SMILES...',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'export',
                  child: Row(
                    children: [
                      Icon(
                        Icons.file_upload_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Export SMILES / Molfile',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'rdkit',
                  child: Row(
                    children: [
                      Icon(
                        Icons.analytics_outlined,
                        color: AppColors.adaptive(
                          context,
                          AppColors.accentGold,
                        ),
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Estimated molecular properties',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'rxn_lab',
                  child: Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        color: Theme.of(context).colorScheme.tertiary,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Send to Reaction Predictor (Reagents)',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'spectra_lab',
                  child: Row(
                    children: [
                      Icon(
                        Icons.graphic_eq_rounded,
                        color: Theme.of(context).colorScheme.secondary,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Simulate ¹H / ¹³C NMR Spectrum',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                CheckedPopupMenuItem(
                  value: 'multi_reactant',
                  checked: _multiReactantMode,
                  child: Text(
                    'Multi-Reactant Mode',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (_currentSmiles.isNotEmpty)
                  PopupMenuItem(
                    value: 'use',
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          color: AppColors.adaptive(context, AppColors.present),
                          size: 18,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Use / Return Structure',
                          style: TextStyle(
                            color: AppColors.adaptive(
                              context,
                              AppColors.present,
                            ),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // Sketcher WebView Canvas
            Expanded(
              child: Stack(
                children: [
                  WebViewWidget(controller: _controller),
                  if (_isLoading)
                    Center(
                      child: CircularProgressIndicator(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                ],
              ),
            ),
            // Bottom Action Dock (Streamlined single row for maximum canvas height)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    // Predict Major Product
                    Expanded(
                      flex: 5,
                      child: SpringPress(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7C3AED),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 2,
                          ),
                          onPressed: _isPredicting
                              ? null
                              : _predictMajorProduct,
                          icon: _isPredicting
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                                  ),
                                )
                              : Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: AppColors.adaptive(
                                    context,
                                    AppColors.accentCyan,
                                  ),
                                ),
                          label: Text(
                            _isPredicting ? 'Predicting...' : 'Predict Product',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // RDKit
                    Expanded(
                      flex: 4,
                      child: SpringPress(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.adaptive(
                              context,
                              AppColors.accentCyan,
                            ),
                            foregroundColor: AppColors.onAdaptive(context),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: _isAnalyzing ? null : _analyzeWithRdkit,
                          icon: _isAnalyzing
                              ? const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : const Icon(Icons.biotech_outlined, size: 15),
                          label: const Text(
                            'Estimates',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // NMR Spectra handoff
                    SpringPress(
                      child: IconButton.filledTonal(
                        tooltip: 'Simulate ¹H / ¹³C NMR',
                        style: IconButton.styleFrom(
                          minimumSize: const Size(38, 38),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _sendToSpectraPredictor,
                        icon: const Icon(Icons.graphic_eq_rounded, size: 17),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Ask AI
                    Expanded(
                      flex: 4,
                      child: SpringPress(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .onSurface,
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () async {
                            final smiles = await _getSmiles();
                            _openAiWithSmiles(
                              smiles.isNotEmpty ? smiles : 'C1=CC=CC=C1',
                            );
                          },
                          icon: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 15,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          label: const Text(
                            'Ask AI',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
