import '../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/atom_logo.dart';
import '../../core/widgets/glow_card.dart';
import '../../data/services/study_analytics_service.dart';

class StudyPrioritiesCard extends StatelessWidget {
  const StudyPrioritiesCard({
    super.key,
    required this.weakTopics,
    required this.moderateTopics,
    this.onTopicTap,
    this.hasStudyData = true,
  });

  final bool hasStudyData;
  final List<TopicMastery> weakTopics;
  final List<TopicMastery> moderateTopics;
  final void Function(String topic)? onTopicTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasPriorities = weakTopics.isNotEmpty || moderateTopics.isNotEmpty;

    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: weakTopics.isNotEmpty
                      ? AppColors.adaptive(
                          context,
                          AppColors.statusDanger,
                        ).withValues(alpha: 0.12)
                      : colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  weakTopics.isNotEmpty
                      ? Icons.flag_rounded
                      : Icons.task_alt_rounded,
                  color: weakTopics.isNotEmpty
                      ? AppColors.adaptive(context, AppColors.statusDanger)
                      : colors.onSecondaryContainer,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Study Priorities',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      weakTopics.isNotEmpty
                          ? '${weakTopics.length} topic${weakTopics.length == 1 ? "" : "s"} need reinforcement'
                          : (hasPriorities
                                ? 'Reinforce moderate topics'
                                : (hasStudyData
                                      ? 'Your progress, at a glance'
                                      : 'Ready when you are')),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!hasPriorities)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.adaptive(context, AppColors.statusSuccess),
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hasStudyData
                          ? 'Keep building on your progress with a short review.'
                          : 'Start with a note, a class, or a short study session.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            ...weakTopics
                .take(3)
                .map(
                  (w) => _buildTopicRow(
                    context,
                    w.topic,
                    '${w.accuracy.toStringAsFixed(0)}% accuracy',
                    AppColors.adaptive(context, AppColors.statusDanger),
                    'Focus',
                  ),
                ),
            ...moderateTopics
                .take(2)
                .map(
                  (m) => _buildTopicRow(
                    context,
                    m.topic,
                    '${m.accuracy.toStringAsFixed(0)}% accuracy',
                    AppColors.adaptive(context, AppColors.statusWarning),
                    'Review',
                  ),
                ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopicRow(
    BuildContext context,
    String topic,
    String subtitle,
    Color color,
    String badge,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTopicTap == null ? null : () => onTopicTap!(topic),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        topic,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.readableText(context, color),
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
}

class HomeGreetingHeader extends StatelessWidget {
  const HomeGreetingHeader({
    super.key,
    required this.name,
    required this.university,
    required this.semester,
    this.onAvatarTap,
  });

  final String name;
  final String university;
  final int semester;
  final VoidCallback? onAvatarTap;

  @override
  Widget build(BuildContext context) {
    final displayName = name.trim().isEmpty ? 'MSc Chemist' : name.trim();
    final subInfo =
        '${university.isNotEmpty ? university : "MSc Chemistry"} · Semester $semester';

    return Row(
      children: [
        SpringPress(
          child: GestureDetector(
            onTap: onAvatarTap,
            child: const AtomLogo(size: 46),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, $displayName',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subInfo,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
