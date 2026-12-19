import '../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/glow_card.dart';
import '../screens/reaction_mechanism_screen.dart';

class ReactionMechanismsCard extends StatelessWidget {
  const ReactionMechanismsCard({
    super.key,
    this.compact = false,
    this.highlightReaction,
    this.onNotifyTap,
  });

  final bool compact;
  final String? highlightReaction;
  final VoidCallback? onNotifyTap;

  static const _previewReactions = [
    ('sn2', 'SN2 Inversion'),
    ('sn1', 'SN1 Substitution'),
    ('e2', 'E2 Anti-Periplanar'),
    ('e1', 'E1 Elimination'),
    ('cannizzaro', 'Cannizzaro Redox'),
    ('wittig', 'Wittig Olefination'),
    ('diels_alder', 'Diels-Alder (4+2)'),
    ('grignard', 'Grignard Addition'),
    ('beckmann', 'Beckmann Rearrangement'),
    ('benzoin', 'Benzoin Condensation'),
  ];

  void _openMechanisms(BuildContext context, [String? query]) {
    AppHaptics.selection();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReactionMechanismsScreen(
          initialReactionId: query ?? highlightReaction,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (compact) {
      return GlowCard(
        padding: const EdgeInsets.all(14),
        onTap: () => _openMechanisms(context),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.science_rounded,
                size: 18,
                color: colors.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'REACTION MECHANISMS',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                      letterSpacing: 0.8,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Interactive curved-arrow pathways & transition states',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
          ],
        ),
      );
    }

    return GlowCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.science_rounded,
                  size: 22,
                  color: colors.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'REACTION MECHANISMS',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                        letterSpacing: 0.9,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Curved-Arrow Atlas',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        letterSpacing: -0.3,
                        color: colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Explore core MSc reaction mechanisms with step-by-step electron flow, transition states, and synthetic scope.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.42,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: _previewReactions.take(6).map((entry) {
              final id = entry.$1;
              final name = entry.$2;
              return SpringPress(
                child: Material(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    onTap: () => _openMechanisms(context, id),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: SpringPress(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: () => _openMechanisms(context),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text(
                  'Open Mechanism Atlas',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
