import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glow_card.dart';
import '../../providers/admin_providers.dart';

class StudentManagementScreen extends ConsumerWidget {
  const StudentManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentsAsync = ref.watch(studentsProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(studentsProvider.future),
      child: studentsAsync.when(
        loading: () =>  Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary)),
        error: (err, stack) => Center(child: Text('Error: $err', style:  TextStyle(color: AppColors.adaptive(context, AppColors.danger)))),
        data: (students) {
          if (students.isEmpty) {
            return  Center(child: Text('No students found', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: students.length,
            itemBuilder: (context, index) {
              final student = students[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlowCard(
                  child: ListTile(
                    leading:  CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(Icons.person, color: Theme.of(context).colorScheme.onPrimaryContainer),
                    ),
                    title: Text(student['full_name'] ?? 'Unknown', style:  TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                    subtitle: Text(student['register_number'] ?? '', style:  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Student options',
                      icon: Icon(
                        Icons.more_vert,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      onSelected: (role) async {
                        final id = student['id']?.toString();
                        if (id == null || id.isEmpty) return;
                        try {
                          await ref
                              .read(adminRepositoryProvider)
                              .updateStudentRole(id, role);
                          ref.invalidate(studentsProvider);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Updated role to $role.'),
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed to update role: $e')),
                            );
                          }
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'admin',
                          child: Text('Promote to Admin'),
                        ),
                        PopupMenuItem(
                          value: 'student',
                          child: Text('Keep as Student'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
