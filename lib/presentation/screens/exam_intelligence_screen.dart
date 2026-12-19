import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/glow_card.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../data/models/exam_intelligence_models.dart';
import '../../data/models/library_models.dart';
import '../../data/models/smart_flashcard.dart';
import '../../data/services/beta_analytics_service.dart';
import '../../data/services/exam_intelligence_engine.dart';
import '../../data/services/exam_intelligence_repository.dart';
import '../../data/services/exam_pdf_generator.dart';
import '../providers/app_providers.dart';
import 'exam_intelligence_runner_screen.dart';
import 'pdf_reader_screen.dart';

enum _WorkspaceTab { overview, documents, questions, trends, probable, papers }

/// ChemBuddy Exam Intelligence:
/// Upload Previous-Year Papers, Discover Important Questions, Generate Predicted
/// Practice Examination Papers & Answer Keys in downloadable PDF format.
class ExamIntelligenceScreen extends ConsumerStatefulWidget {
  const ExamIntelligenceScreen({super.key});

  @override
  ConsumerState<ExamIntelligenceScreen> createState() =>
      _ExamIntelligenceScreenState();
}

class _ExamIntelligenceScreenState
    extends ConsumerState<ExamIntelligenceScreen> {
  late final ExamIntelligenceRepository _repo;
  late final ExamIntelligenceEngine _engine;
  final _uuid = const Uuid();

  /// Session-scoped raw PDF/text bytes so uploaded docs can be previewed in PdfReaderScreen
  /// or retried seamlessly on both Web and native platforms.
  final Map<String, Uint8List> _docBytesCache = {};

  List<ExamIntelligenceProject> _projects = const [];
  ExamIntelligenceProject? _activeProject;
  _WorkspaceTab _tab = _WorkspaceTab.overview;
  bool _busy = false;
  String _busyStatus = '';

  @override
  void initState() {
    super.initState();
    _repo = ExamIntelligenceRepository(store: ref.read(localStoreProvider));
    _engine = ExamIntelligenceEngine(repository: _repo);
    _reloadProjects();
    BetaAnalyticsService.instance.track(
      'exam_intelligence_opened',
      feature: 'exam_intelligence',
    );
  }

  void _reloadProjects({String? selectId}) {
    final list = _repo.listProjects();
    setState(() {
      _projects = list;
      if (selectId != null) {
        _activeProject = list.where((p) => p.id == selectId).firstOrNull;
      } else if (_activeProject != null) {
        _activeProject = list
            .where((p) => p.id == _activeProject!.id)
            .firstOrNull;
      }
    });
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _showProjectDialog({ExamIntelligenceProject? existing}) async {
    final nameCtrl = TextEditingController(
      text: existing?.examName ?? 'Organic Chemistry Semester Exam',
    );
    final subjectCtrl = TextEditingController(
      text: existing?.subject ?? 'Organic Chemistry',
    );
    final uniCtrl = TextEditingController(text: existing?.university ?? '');
    final degreeCtrl = TextEditingController(
      text: existing?.degree ?? 'MSc Chemistry',
    );
    final semCtrl = TextEditingController(
      text: existing?.semester ?? 'Semester 1',
    );
    final yearCtrl = TextEditingController(
      text: '${existing?.targetYear ?? DateTime.now().year}',
    );
    final marksCtrl = TextEditingController(
      text: '${existing?.totalMarks ?? 70}',
    );
    final durCtrl = TextEditingController(
      text: '${existing?.durationMinutes ?? 180}',
    );
    final sylCtrl = TextEditingController(text: existing?.syllabusText ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null ? 'Create Exam Project' : 'Edit Exam Project',
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Examination Name',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: subjectCtrl,
                  decoration: const InputDecoration(labelText: 'Subject'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: uniCtrl,
                  decoration: const InputDecoration(
                    labelText: 'University / Institution (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: degreeCtrl,
                        decoration: const InputDecoration(labelText: 'Degree'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: semCtrl,
                        decoration: const InputDecoration(labelText: 'Semester'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: yearCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Target Year',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: marksCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Total Marks',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: durCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Duration (m)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: sylCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Official Syllabus Topics (optional, one per line)',
                    hintText: 'Pericyclic Reactions\nStereochemistry\nSpectroscopy',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(existing == null ? 'Create Project' : 'Save Changes'),
          ),
        ],
      ),
    );

    if (saved == true) {
      if (existing == null) {
        final created = await _repo.createProject(
          examName: nameCtrl.text,
          subject: subjectCtrl.text,
          university: uniCtrl.text,
          degree: degreeCtrl.text,
          semester: semCtrl.text,
          targetYear: int.tryParse(yearCtrl.text.trim()),
          totalMarks: int.tryParse(marksCtrl.text.trim()) ?? 70,
          durationMinutes: int.tryParse(durCtrl.text.trim()) ?? 180,
          syllabusText: sylCtrl.text,
        );
        _reloadProjects(selectId: created.id);
        _showToast('Created "${created.examName}"');
      } else {
        final updated = existing.copyWith(
          examName: nameCtrl.text.trim().isEmpty
              ? existing.examName
              : nameCtrl.text.trim(),
          subject: subjectCtrl.text.trim().isEmpty
              ? existing.subject
              : subjectCtrl.text.trim(),
          university: uniCtrl.text.trim(),
          degree: degreeCtrl.text.trim(),
          semester: semCtrl.text.trim(),
          targetYear:
              int.tryParse(yearCtrl.text.trim()) ?? existing.targetYear,
          totalMarks:
              (int.tryParse(marksCtrl.text.trim()) ?? existing.totalMarks)
                  .clamp(20, 200),
          durationMinutes:
              (int.tryParse(durCtrl.text.trim()) ?? existing.durationMinutes)
                  .clamp(30, 360),
          syllabusText: sylCtrl.text.trim(),
        );
        await _repo.saveProject(updated);
        _reloadProjects(selectId: updated.id);
        _showToast('Project updated.');
      }
    }
  }

  Future<void> _confirmDeleteProject(ExamIntelligenceProject project) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Exam Project?'),
        content: Text(
          'Permanently delete "${project.examName}", its extracted questions, analysis, and generated papers?',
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
    if (ok == true) {
      await _repo.deleteProject(project.id);
      if (_activeProject?.id == project.id) _activeProject = null;
      _reloadProjects();
      _showToast('Project deleted.');
    }
  }

  Future<void> _uploadDocuments(ExamDocCategory category) async {
    final project = _activeProject;
    if (project == null) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'txt', 'md'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      setState(() {
        _busy = true;
        _busyStatus = 'Uploading ${result.files.length} document(s)…';
      });

      final updatedDocs = List<ExamDocument>.from(project.documents);
      final updatedQuestions = List<ExtractedExamQuestion>.from(
        project.extractedQuestions,
      );

      for (final file in result.files) {
        Uint8List? bytes = file.bytes;
        if (bytes == null && !kIsWeb && file.path != null) {
          final ioFile = File(file.path!);
          if (await ioFile.exists()) {
            bytes = await ioFile.readAsBytes();
          }
        }
        if (bytes == null || bytes.isEmpty) continue;
        // Enforce 25 MB safety limit per document
        if (bytes.length > 25 * 1024 * 1024) {
          _showToast('${file.name} exceeds 25 MB upload limit.');
          continue;
        }

        final docId = _uuid.v4();
        _docBytesCache[docId] = bytes;
        final initialDoc = ExamDocument(
          id: docId,
          projectId: project.id,
          filename: file.name,
          localPath: file.path ?? 'memory://$docId/${file.name}',
          category: category,
          fileSizeBytes: bytes.length,
          uploadedAt: DateTime.now(),
          stage: DocProcessingStage.uploaded,
        );

        final processed = await _engine.processDocument(
          document: initialDoc,
          bytes: bytes,
          onStage: (stage) {
            if (mounted) {
              setState(() => _busyStatus = '${file.name}: ${stage.label}…');
            }
          },
        );
        updatedDocs.add(processed.document);
        updatedQuestions.addAll(processed.questions);
      }

      // Automatically run historical analysis & probable predictions after upload
      setState(() => _busyStatus = 'Analyzing historical patterns…');
      final analysis = _engine.analyzeHistory(
        documents: updatedDocs,
        questions: updatedQuestions,
        syllabusText: project.syllabusText,
      );
      final probable = _engine.predictProbableQuestions(
        analysis: analysis,
        questions: updatedQuestions,
      );

      final updatedProject = project.copyWith(
        documents: updatedDocs,
        extractedQuestions: updatedQuestions,
        analysis: analysis,
        probableQuestions: probable,
      );
      await _repo.saveProject(updatedProject);
      _reloadProjects(selectId: updatedProject.id);
      _showToast(
        'Processed ${result.files.length} document(s) · ${updatedQuestions.length} questions indexed.',
      );
    } catch (e) {
      _showToast('Upload failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyStatus = '';
        });
      }
    }
  }

  Future<void> _removeDocument(ExamDocument doc) async {
    final project = _activeProject;
    if (project == null) return;
    final nextDocs = project.documents.where((d) => d.id != doc.id).toList();
    final nextQs = project.extractedQuestions
        .where((q) => q.docId != doc.id)
        .toList();
    final analysis = _engine.analyzeHistory(
      documents: nextDocs,
      questions: nextQs,
      syllabusText: project.syllabusText,
    );
    final probable = _engine.predictProbableQuestions(
      analysis: analysis,
      questions: nextQs,
    );
    final updated = project.copyWith(
      documents: nextDocs,
      extractedQuestions: nextQs,
      analysis: analysis,
      probableQuestions: probable,
    );
    await _repo.saveProject(updated);
    _docBytesCache.remove(doc.id);
    _reloadProjects(selectId: updated.id);
    _showToast('Removed ${doc.filename}');
  }

  Future<void> _openDocumentInPdfViewer(
    ExamDocument doc, {
    int? initialPage,
  }) async {
    final cached = _docBytesCache[doc.id];
    final pdfDoc = PdfDoc(
      id: doc.id,
      filename: doc.filename,
      displayName: doc.filename,
      subjectId: _activeProject?.subject ?? 'exam',
      localPath: doc.localPath,
      dateAdded: doc.uploadedAt,
      fileSize: doc.fileSizeBytes,
    );
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(
          doc: pdfDoc,
          initialPage: initialPage,
          initialBytes: cached,
        ),
      ),
    );
  }

  Future<void> _showGeneratePapersDialog() async {
    final project = _activeProject;
    if (project == null) return;

    final remaining = _repo.remainingPapersToday();
    if (remaining <= 0) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Daily Limit Reached (2 / 2)'),
          content: const Text(ExamIntelligenceRepository.testingPhaseNotice),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Understood'),
            ),
          ],
        ),
      );
      return;
    }

    final selectedStrategies = <PaperStrategy>{
      PaperStrategy.highPriorityPredicted,
      if (remaining >= 2) PaperStrategy.historicalPattern,
    };
    var includeNumericals = true;
    var includeApplications = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final colors = Theme.of(ctx).colorScheme;
          return AlertDialog(
            title: const Text('Generate Predicted Question Papers'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.adaptive(
                          ctx,
                          AppColors.warning,
                        ).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AppColors.adaptive(ctx, AppColors.warning),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${ExamIntelligenceRepository.testingPhaseNotice} ($remaining remaining today)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Select up to $remaining paper strategy${remaining == 1 ? '' : 'ies'} to generate now:',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final s in PaperStrategy.values)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${s.code} — ${s.title}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          s.description,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        value: selectedStrategies.contains(s),
                        onChanged: (v) {
                          setLocal(() {
                            if (v == true) {
                              if (selectedStrategies.length < remaining) {
                                selectedStrategies.add(s);
                              }
                            } else {
                              selectedStrategies.remove(s);
                            }
                          });
                        },
                      ),
                    const Divider(),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Include numerical / quantitative problems',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: includeNumericals,
                      onChanged: (v) => setLocal(() => includeNumericals = v),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Include application-based questions',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: includeApplications,
                      onChanged: (v) => setLocal(() => includeApplications = v),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: selectedStrategies.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: Text(
                  'Generate ${selectedStrategies.length} Paper${selectedStrategies.length == 1 ? '' : 's'}',
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || selectedStrategies.isEmpty) return;

    setState(() {
      _busy = true;
      _busyStatus =
          'Generating ${selectedStrategies.length} predicted paper(s) & linked answer keys…';
    });

    try {
      final newPapers = await _engine.generatePapers(
        project: project,
        strategies: selectedStrategies.toList(),
        includeNumericals: includeNumericals,
        includeApplications: includeApplications,
      );
      final updated = project.copyWith(
        generatedPapers: [...project.generatedPapers, ...newPapers],
      );
      await _repo.saveProject(updated);
      _reloadProjects(selectId: updated.id);
      setState(() => _tab = _WorkspaceTab.papers);
      _showToast(
        'Generated ${newPapers.length} predicted paper(s) with downloadable PDFs & answer keys!',
      );
    } catch (e) {
      _showToast(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyStatus = '';
        });
      }
    }
  }

  Future<void> _previewGeneratedPdf({
    required String title,
    required Uint8List bytes,
  }) async {
    final doc = PdfDoc(
      id: _uuid.v4(),
      filename: '$title.pdf',
      displayName: title,
      subjectId: _activeProject?.subject ?? 'exam',
      localPath: 'generated://$title.pdf',
      dateAdded: DateTime.now(),
      fileSize: bytes.length,
    );
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(doc: doc, initialBytes: bytes),
      ),
    );
  }

  Future<void> _downloadPdfBytes({
    required String filename,
    required Uint8List bytes,
  }) async {
    AppHaptics.confirm();
    try {
      await Share.shareXFiles([
        XFile.fromData(
          bytes,
          mimeType: 'application/pdf',
          name: filename.endsWith('.pdf') ? filename : '$filename.pdf',
        ),
      ]);
    } catch (e) {
      _showToast('Could not open download/share sheet: $e');
    }
  }

  Future<void> _convertProbableToFlashcards() async {
    final project = _activeProject;
    if (project == null || project.probableQuestions.isEmpty) {
      _showToast('Analyze at least one paper first to extract probable questions.');
      return;
    }
    final service = ref.read(flashcardServiceProvider);
    final cards = project.probableQuestions.take(15).map((p) {
      return GeneratedCard(
        question: p.question,
        answer:
            'Key Focus (${p.topic}): ${p.reason}\nPrepare balanced equations, mechanisms, and key derivations for ${p.suggestedMarks} marks.',
        topic: p.topic,
        subject: project.subject,
        explanation: p.reason,
        difficulty: p.priority == HistoricalPriority.veryHigh
            ? FlashcardDifficulty.hard
            : FlashcardDifficulty.medium,
        cardType: FlashcardType.examQuestion,
      );
    }).toList();

    await service.saveGeneratedSet(
      title: '${project.subject} — Predicted Exam Deck',
      sourceFileName: project.examName,
      topic: project.subject,
      subject: project.subject,
      generated: cards,
    );
    _showToast('Saved ${cards.length} probable questions into Smart Flashcards!');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final remaining = _repo.remainingPapersToday();

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        title: Text(
          _activeProject == null
              ? 'Exam Intelligence'
              : _activeProject!.examName,
          overflow: TextOverflow.ellipsis,
        ),
        leading: _activeProject != null
            ? IconButton(
                tooltip: 'All Projects',
                onPressed: () => setState(() => _activeProject = null),
                icon: const Icon(Icons.arrow_back_rounded),
              )
            : null,
        actions: [
          if (_activeProject != null)
            IconButton(
              tooltip: 'Edit Project Settings',
              onPressed: () => _showProjectDialog(existing: _activeProject),
              icon: const Icon(Icons.settings_outlined),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _showProjectDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New Project'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Testing-phase 2-papers/day policy banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: LiquidGlassContainer(
              borderRadius: 14,
              enableBlur: false,
              backgroundColor: colors.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.science_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      ExamIntelligenceRepository.testingPhaseNotice,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: remaining > 0
                          ? colors.primaryContainer
                          : AppColors.adaptive(
                              context,
                              AppColors.danger,
                            ).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$remaining / ${ExamIntelligenceRepository.maxPapersPerDay} left today',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: remaining > 0
                            ? colors.onPrimaryContainer
                            : AppColors.adaptive(context, AppColors.danger),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: LinearProgressIndicator(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          if (_busy && _busyStatus.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                _busyStatus,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),

          Expanded(
            child: _activeProject == null
                ? _buildProjectListView(context)
                : _buildProjectWorkspace(context, _activeProject!),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectListView(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_projects.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GlowCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_graph_rounded,
                    size: 46,
                    color: colors.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'ChemBuddy Exam Intelligence',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Upload 5–6 years of previous-year question papers, answer keys, notes & syllabus. Discover repeated concepts, historical marks patterns, and generate downloadable predicted exam PDFs.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Create Your First Exam Project',
                    icon: Icons.add_rounded,
                    onPressed: () => _showProjectDialog(),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      itemCount: _projects.length,
      itemBuilder: (context, idx) {
        final p = _projects[idx];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlowCard(
            onTap: () => setState(() {
              _activeProject = p;
              _tab = _WorkspaceTab.overview;
            }),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.school_outlined,
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.examName,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${p.subject} · ${p.totalMarks} Marks · ${p.documents.length} docs · ${p.generatedPapers.length} generated paper(s)',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') _showProjectDialog(existing: p);
                    if (v == 'delete') _confirmDeleteProject(p);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit / Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete Project')),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProjectWorkspace(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              for (final entry in const [
                (_WorkspaceTab.overview, 'Overview', Icons.dashboard_outlined),
                (_WorkspaceTab.documents, 'Documents', Icons.upload_file_outlined),
                (_WorkspaceTab.questions, 'Questions', Icons.list_alt_rounded),
                (_WorkspaceTab.trends, 'Trends', Icons.bar_chart_rounded),
                (_WorkspaceTab.probable, 'Probable', Icons.auto_awesome_outlined),
                (_WorkspaceTab.papers, 'Papers & PDFs', Icons.picture_as_pdf_outlined),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: Icon(entry.$3, size: 16),
                    label: Text(entry.$2, style: const TextStyle(fontSize: 12)),
                    selected: _tab == entry.$1,
                    onSelected: (_) => setState(() => _tab = entry.$1),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: switch (_tab) {
            _WorkspaceTab.overview => _buildOverviewTab(context, project),
            _WorkspaceTab.documents => _buildDocumentsTab(context, project),
            _WorkspaceTab.questions => _buildQuestionsTab(context, project),
            _WorkspaceTab.trends => _buildTrendsTab(context, project),
            _WorkspaceTab.probable => _buildProbableTab(context, project),
            _WorkspaceTab.papers => _buildPapersTab(context, project),
          },
        ),
      ],
    );
  }

  Widget _buildOverviewTab(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    final colors = Theme.of(context).colorScheme;
    final analysis = project.analysis;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        GlowCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${project.subject} · ${project.degree} (${project.semester})',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${project.university.isEmpty ? "University Examination" : project.university} · Target ${project.targetYear} · ${project.totalMarks} Marks · ${project.durationMinutes} min',
                style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatChip(
                    'Documents',
                    '${project.documents.length}',
                    colors.primary,
                  ),
                  _StatChip(
                    'Extracted Qs',
                    '${project.extractedQuestions.length}',
                    AppColors.adaptive(context, AppColors.blue),
                  ),
                  _StatChip(
                    'Years Covered',
                    analysis == null || analysis.yearsCovered.isEmpty
                        ? '—'
                        : '${analysis.yearsCovered.first}–${analysis.yearsCovered.last}',
                    AppColors.adaptive(context, AppColors.warning),
                  ),
                  _StatChip(
                    'Generated Papers',
                    '${project.generatedPapers.length}',
                    AppColors.adaptive(context, AppColors.success),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () =>
                              _uploadDocuments(ExamDocCategory.previousYearPaper),
                    icon: const Icon(Icons.upload_file_rounded, size: 17),
                    label: const Text('Upload Past Papers (PDF)'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _showGeneratePapersDialog,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: const Text('Generate Predicted Papers'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (analysis != null && analysis.topicStats.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Top Historically Important Topics',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          for (final t in analysis.topicStats.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlowCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.topic,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${t.appearances} appearances · ${t.totalMarks} total marks · ${t.trendLabel}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (t.yearsAppeared.isNotEmpty)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '${t.yearsAppeared.length} yr(s)',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildDocumentsTab(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Upload Examination Documents',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Upload 5–6 years of previous-year papers, answer keys, lecture notes, and official syllabus (PDF or TXT).',
                style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in ExamDocCategory.values)
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : () => _uploadDocuments(cat),
                      icon: const Icon(Icons.upload_rounded, size: 16),
                      label: Text(
                        cat.label,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (project.documents.isEmpty)
          GlowCard(
            child: Text(
              'No documents uploaded yet. Start by uploading previous-year question paper PDFs above.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          )
        else
          for (final doc in project.documents)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlowCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      color: colors.primary,
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            doc.filename,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${doc.category.label} · ${doc.pageCount}p · ${(doc.fileSizeBytes / 1024).toStringAsFixed(0)} KB · ${doc.stage.label}${doc.inferredYear != null ? " · ${doc.inferredYear}" : ""}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: doc.stage == DocProcessingStage.failed
                                  ? AppColors.adaptive(
                                      context,
                                      AppColors.danger,
                                    )
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Preview in PDF Viewer',
                      onPressed: () => _openDocumentInPdfViewer(doc),
                      icon: const Icon(Icons.visibility_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Remove document',
                      onPressed: () => _removeDocument(doc),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppColors.adaptive(context, AppColors.danger),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildQuestionsTab(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (project.extractedQuestions.isEmpty) {
      return Center(
        child: Text(
          'Upload previous-year question papers to view extracted questions & marks.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      itemCount: project.extractedQuestions.length,
      itemBuilder: (context, idx) {
        final q = project.extractedQuestions[idx];
        final sourceDoc = project.documents
            .where((d) => d.id == q.docId)
            .firstOrNull;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlowCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${q.questionNumber} · ${q.marks}M',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(q.topic, style: const TextStyle(fontSize: 11)),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        q.type.label,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    if (q.needsReview)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: AppColors.adaptive(
                          context,
                          AppColors.warning,
                        ).withValues(alpha: 0.18),
                        label: const Text(
                          'Needs Review',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(q.text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Source: ${q.docFilename} · Page ${q.pageNumber}${q.examYear != null ? " (${q.examYear})" : ""}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (sourceDoc != null)
                      TextButton(
                        onPressed: () => _openDocumentInPdfViewer(
                          sourceDoc,
                          initialPage: q.pageNumber,
                        ),
                        child: const Text(
                          'Open Page',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrendsTab(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    final colors = Theme.of(context).colorScheme;
    final analysis = project.analysis;
    if (analysis == null || analysis.topicStats.isEmpty) {
      return Center(
        child: Text(
          'Upload and process question papers to view historical trends.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }

    final chapters = analysis.chapterMarks.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topChapters = chapters.take(6).toList();
    final maxM = topChapters.fold<int>(10, (m, e) => e.value > m ? e.value : m);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        GlowCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chapter-Wise Marks Distribution',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 190,
                child: BarChart(
                  BarChartData(
                    maxY: maxM.toDouble() + 5,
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
                          getTitlesWidget: (v, _) {
                            final i = v.toInt();
                            if (i < 0 || i >= topChapters.length) {
                              return const SizedBox.shrink();
                            }
                            final label = topChapters[i].key.split(' ').first;
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(topChapters.length, (i) {
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: topChapters[i].value.toDouble(),
                            color: colors.primary,
                            width: 22,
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
        const SizedBox(height: 16),
        if (analysis.repeatedClusters.isNotEmpty) ...[
          Text(
            'Repeated Questions & Recurring Concepts (${analysis.repeatedClusters.length})',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          for (final rc in analysis.repeatedClusters)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlowCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${rc.canonicalConcept} · Repeated ${rc.occurrences}x (${rc.totalMarks} marks)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rc.representativeQuestion,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (analysis.uncoveredSyllabusTopics.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Official Syllabus Topics Not Yet in Uploaded Papers',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final st in analysis.uncoveredSyllabusTopics)
                Chip(label: Text(st, style: const TextStyle(fontSize: 11.5))),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildProbableTab(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (project.probableQuestions.isEmpty) {
      return Center(
        child: Text(
          'Upload previous-year papers to generate evidence-based probable questions.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Evidence-Based Probable Questions (${project.probableQuestions.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: colors.onSurface,
                ),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _convertProbableToFlashcards,
              icon: const Icon(Icons.style_outlined, size: 16),
              label: const Text('Save to Flashcards'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final pq in project.probableQuestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlowCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: pq.priority == HistoricalPriority.veryHigh
                            ? AppColors.adaptive(
                                context,
                                AppColors.danger,
                              ).withValues(alpha: 0.16)
                            : colors.primaryContainer,
                        label: Text(
                          pq.priority.label,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '${pq.suggestedMarks}M · ${pq.evidenceLevel.label}',
                          style: const TextStyle(fontSize: 10.5),
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          pq.origin.label,
                          style: const TextStyle(fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pq.question,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    pq.reason,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPapersTab(
    BuildContext context,
    ExamIntelligenceProject project,
  ) {
    final colors = Theme.of(context).colorScheme;
    final papers = project.generatedPapers;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Generate Predicted Practice Question Papers',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15.5,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Creates university-formatted, distinct practice papers with linked Answer Keys & downloadable PDFs. ${ExamIntelligenceRepository.testingPhaseNotice}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _showGeneratePapersDialog,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: const Text('Generate Predicted Papers'),
                  ),
                  if (papers.length >= 2) ...[
                    OutlinedButton.icon(
                      onPressed: () {
                        final bytes =
                            ExamPdfGenerator.generateCombinedPapersPdf(papers);
                        _downloadPdfBytes(
                          filename: '${project.subject}_Combined_Papers.pdf',
                          bytes: bytes,
                        );
                      },
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('All Papers PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        final bytes =
                            ExamPdfGenerator.generateCombinedAnswerKeysPdf(
                              papers,
                            );
                        _downloadPdfBytes(
                          filename:
                              '${project.subject}_Combined_Answer_Keys.pdf',
                          bytes: bytes,
                        );
                      },
                      icon: const Icon(Icons.fact_check_outlined, size: 16),
                      label: const Text('All Answer Keys PDF'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (papers.isEmpty)
          GlowCard(
            child: Text(
              'No predicted papers generated yet. Click "Generate Predicted Papers" above to create your first paper.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          )
        else
          for (final paper in papers)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlowCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            paper.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${paper.computedTotalMarks} Marks · ${paper.durationMinutes}m',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${paper.questions.length} questions · Generated ${DateFormat.yMMMd().add_jm().format(paper.generatedAt)} · Engine: ${paper.modelUsed}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final bytes =
                                ExamPdfGenerator.generateQuestionPaperPdf(
                                  paper,
                                );
                            _previewGeneratedPdf(
                              title: paper.title,
                              bytes: bytes,
                            );
                          },
                          icon: const Icon(Icons.visibility_outlined, size: 16),
                          label: const Text('Preview PDF'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final bytes =
                                ExamPdfGenerator.generateQuestionPaperPdf(
                                  paper,
                                );
                            _downloadPdfBytes(
                              filename:
                                  '${paper.subject}_${paper.strategy.code}.pdf',
                              bytes: bytes,
                            );
                          },
                          icon: const Icon(Icons.download_rounded, size: 16),
                          label: const Text('Paper PDF'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            final bytes =
                                ExamPdfGenerator.generateAnswerKeyPdf(paper);
                            _downloadPdfBytes(
                              filename:
                                  '${paper.subject}_${paper.strategy.code}_AnswerKey.pdf',
                              bytes: bytes,
                            );
                          },
                          icon: const Icon(Icons.fact_check_outlined, size: 16),
                          label: const Text('Answer Key PDF'),
                        ),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => ExamIntelligenceRunnerScreen(
                                  project: project,
                                  paper: paper,
                                  onAttemptSaved: (record) async {
                                    final updated = project.copyWith(
                                      attempts: [...project.attempts, record],
                                    );
                                    await _repo.saveProject(updated);
                                    _reloadProjects(selectId: updated.id);
                                  },
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 17),
                          label: const Text('Attempt Exam'),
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
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
