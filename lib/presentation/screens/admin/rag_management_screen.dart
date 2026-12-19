import '../../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glow_card.dart';
import '../../../data/remote/supabase_service.dart';
import '../../../data/services/document_ingestion_service.dart';
import '../../providers/admin_providers.dart';

class RagManagementScreen extends ConsumerWidget {
  const RagManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docsAsync = ref.watch(ragDocumentsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: PrimaryButton(
            onPressed: () async {
              if (kIsWeb) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Direct RAG PDF upload is supported on mobile/desktop builds.',
                    ),
                  ),
                );
                return;
              }
              final picked = await FilePicker.platform.pickFiles(
                type: FileType.custom,
                allowedExtensions: const ['pdf'],
              );
              final file = picked?.files.firstOrNull;
              if (file == null || file.path == null) return;
              try {
                final ingestion = DocumentIngestionService(
                  remote: SupabaseService.instance,
                );
                await ingestion.uploadDocument(
                  filePath: file.path!,
                  fileName: file.name,
                  title: file.name.replaceAll('.pdf', ''),
                );
                ref.invalidate(ragDocumentsProvider);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Uploaded ${file.name}.')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Upload failed: $e')),
                  );
                }
              }
            },
            icon: Icons.upload_file_rounded,
            label: 'Upload Document',
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(ragDocumentsProvider.future),
            child: docsAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              error: (err, _) => Center(
                child: Text(
                  'Error: $err',
                  style: TextStyle(
                    color: AppColors.adaptive(context, AppColors.danger),
                  ),
                ),
              ),
              data: (docs) {
                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'No documents uploaded',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GlowCard(
                        child: ListTile(
                          leading: Icon(
                            Icons.description,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            doc.title,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          subtitle: Text(
                            'Status: ${doc.status} | Chunks: ${doc.chunkCount}',
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          trailing: SpringPress(
                            child: IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                color: AppColors.adaptive(
                                  context,
                                  AppColors.danger,
                                ),
                              ),
                              onPressed: () async {
                                try {
                                  await SupabaseService.instance
                                      .remove('rag_documents', doc.id);
                                  ref.invalidate(ragDocumentsProvider);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Removed ${doc.title}.'),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Delete failed: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
