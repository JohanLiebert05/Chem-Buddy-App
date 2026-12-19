import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glow_card.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../../data/models/beta_analytics_models.dart';
import '../../../data/services/beta_analytics_service.dart';
import '../../providers/app_providers.dart';

enum _AdminAnalyticsTab { overview, features, users, feedback }

/// Private, role-gated ChemBuddy Admin Analytics Dashboard (`/admin/analytics`).
/// Connected strictly to real stored analytics events & tester feedback.
class AdminAnalyticsScreen extends ConsumerStatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  ConsumerState<AdminAnalyticsScreen> createState() =>
      _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends ConsumerState<AdminAnalyticsScreen> {
  final TextEditingController _userSearchCtrl = TextEditingController();
  _AdminAnalyticsTab _tab = _AdminAnalyticsTab.overview;
  int _rangeDays = 30;
  FeedbackCategory? _feedbackCategoryFilter;
  bool _loading = true;
  String? _error;
  AdminAnalyticsSnapshot? _snapshot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _userSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final isAdmin = ref.read(appControllerProvider).profile.role == 'admin';
    if (!isAdmin) {
      setState(() {
        _loading = false;
        _error = 'Administrator privileges are required to access this page.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await BetaAnalyticsService.instance.loadAdminSnapshot(
        isAdmin: isAdmin,
        rangeDays: _rangeDays,
      );
      if (mounted) {
        setState(() {
          _snapshot = snap;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Bad state: ', '');
          _loading = false;
        });
      }
    }
  }

  String _formatDuration(int sec) {
    if (sec < 60) return '${sec}s';
    final m = sec ~/ 60;
    final rem = sec % 60;
    return '${m}m ${rem}s';
  }

  Future<void> _editFeedbackDialog(BetaFeedbackItem item) async {
    var status = item.status;
    final notesCtrl = TextEditingController(text: item.adminNotes);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Manage Feedback · ${item.category.label}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(item.message, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 14),
                DropdownButtonFormField<FeedbackStatus>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: FeedbackStatus.values
                      .map(
                        (s) => DropdownMenuItem(value: s, child: Text(s.label)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => status = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Internal Admin Notes',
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
      await BetaAnalyticsService.instance.updateFeedbackStatus(
        item: item,
        status: status,
        adminNotes: notesCtrl.text.trim(),
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isAdmin = ref.watch(appControllerProvider).profile.role == 'admin';

    if (!isAdmin) {
      return Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(title: const Text('ChemBuddy Admin Dashboard')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GlowCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 44,
                      color: AppColors.adaptive(context, AppColors.danger),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Admin Access Required',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'This private analytics dashboard is restricted to verified ChemBuddy administrators.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
        children: [
          // Header + Date Range Filter
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ChemBuddy Admin Analytics',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      _snapshot == null
                          ? 'Loading real telemetry…'
                          : _snapshot!.isCloudConnected
                          ? 'Live Supabase telemetry · Updated ${DateFormat.jm().format(_snapshot!.generatedAt)}'
                          : 'Local buffered telemetry (sign in as Supabase admin for multi-user cloud view)',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Refresh analytics',
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in const [
                (1, 'Today'),
                (7, '7 Days'),
                (30, '30 Days'),
                (90, '90 Days'),
              ])
                ChoiceChip(
                  label: Text(d.$2, style: const TextStyle(fontSize: 12)),
                  selected: _rangeDays == d.$1,
                  onSelected: (_) {
                    setState(() => _rangeDays = d.$1);
                    _load();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),

          LiquidGlassContainer(
            borderRadius: 16,
            enableBlur: false,
            padding: const EdgeInsets.all(6),
            backgroundColor: colors.surfaceContainerLow,
            child: SegmentedButton<_AdminAnalyticsTab>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _AdminAnalyticsTab.overview,
                  label: Text('Overview'),
                ),
                ButtonSegment(
                  value: _AdminAnalyticsTab.features,
                  label: Text('Features'),
                ),
                ButtonSegment(
                  value: _AdminAnalyticsTab.users,
                  label: Text('Users'),
                ),
                ButtonSegment(
                  value: _AdminAnalyticsTab.feedback,
                  label: Text('Feedback'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
          const SizedBox(height: 16),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            GlowCard(
              child: Text(
                _error!,
                style: TextStyle(
                  color: AppColors.adaptive(context, AppColors.danger),
                ),
              ),
            )
          else if (_snapshot != null)
            switch (_tab) {
              _AdminAnalyticsTab.overview => _buildOverview(context, _snapshot!),
              _AdminAnalyticsTab.features => _buildFeatures(context, _snapshot!),
              _AdminAnalyticsTab.users => _buildUsers(context, _snapshot!),
              _AdminAnalyticsTab.feedback => _buildFeedback(context, _snapshot!),
            },
        ],
      ),
    );
  }

  Widget _buildOverview(BuildContext context, AdminAnalyticsSnapshot snap) {
    final colors = Theme.of(context).colorScheme;
    final maxY = snap.dailyTrend
        .map((d) => d.events)
        .fold<int>(4, (a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _KpiCard(
              'Registered Users',
              '${snap.totalRegisteredUsers}',
              colors.primary,
            ),
            _KpiCard(
              'First App Opens',
              '${snap.firstAppOpens}',
              AppColors.adaptive(context, AppColors.blue),
            ),
            _KpiCard(
              'Active Today',
              '${snap.activeToday}',
              AppColors.adaptive(context, AppColors.success),
            ),
            _KpiCard(
              'Weekly Active',
              '${snap.activeWeekly}',
              AppColors.adaptive(context, AppColors.success),
            ),
            _KpiCard(
              'Monthly Active',
              '${snap.activeMonthly}',
              colors.tertiary,
            ),
            _KpiCard(
              'Total Sessions',
              '${snap.totalSessions}',
              colors.primary,
            ),
            _KpiCard(
              'Avg Session',
              _formatDuration(snap.avgSessionSeconds),
              AppColors.adaptive(context, AppColors.warning),
            ),
            _KpiCard(
              'Reported Errors',
              '${snap.errorCount}',
              AppColors.adaptive(context, AppColors.danger),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // 7-Day Activity Chart
        GlowCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '7-Day Engagement Trend',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 180,
                child: BarChart(
                  BarChartData(
                    maxY: maxY.toDouble() + 2,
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
                            if (i < 0 || i >= snap.dailyTrend.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                snap.dailyTrend[i].label,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(snap.dailyTrend.length, (i) {
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: snap.dailyTrend[i].events.toDouble(),
                            color: colors.primary,
                            width: 18,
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
        const SizedBox(height: 14),

        // Retention & Version Distribution
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cohort Retention',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Percentage of users returning on or after Day N since first launch.',
                style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MiniMetric(
                      'Day 1',
                      '${snap.day1RetentionPercent.toStringAsFixed(0)}%',
                    ),
                  ),
                  Expanded(
                    child: _MiniMetric(
                      'Day 7',
                      '${snap.day7RetentionPercent.toStringAsFixed(0)}%',
                    ),
                  ),
                  Expanded(
                    child: _MiniMetric(
                      'Day 30',
                      '${snap.day30RetentionPercent.toStringAsFixed(0)}%',
                    ),
                  ),
                ],
              ),
              if (snap.versionDistribution.isNotEmpty) ...[
                const Divider(height: 24),
                Text(
                  'Version Distribution',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final entry in snap.versionDistribution.entries)
                      Chip(
                        label: Text(
                          'v${entry.key}: ${entry.value} user(s)',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFeatures(BuildContext context, AdminAnalyticsSnapshot snap) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlowCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Feature Usage Rankings',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              if (snap.featureRankings.isEmpty)
                Text(
                  'No feature interaction events recorded in this date range yet.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                )
              else
                for (final f in snap.featureRankings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.featureName.replaceAll('_', ' ').toUpperCase(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              Text(
                                '${f.activeUsers} active user(s) · ${f.opens} opens · ${f.adoptionPercent.toStringAsFixed(0)}% adoption',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${f.interactions} events',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _FunnelCard(title: 'Core App Funnel', steps: snap.appFunnel),
        const SizedBox(height: 14),
        _FunnelCard(title: 'Exam Intelligence Funnel', steps: snap.examFunnel),
      ],
    );
  }

  Widget _buildUsers(BuildContext context, AdminAnalyticsSnapshot snap) {
    final colors = Theme.of(context).colorScheme;
    final q = _userSearchCtrl.text.trim().toLowerCase();
    final rows = snap.userActivity.where((u) {
      if (q.isEmpty) return true;
      return u.displayName.toLowerCase().contains(q) ||
          u.topFeature.toLowerCase().contains(q) ||
          u.appVersion.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _userSearchCtrl,
          decoration: const InputDecoration(
            isDense: true,
            prefixIcon: Icon(Icons.search_rounded, size: 18),
            hintText: 'Filter by user ID, version, or top feature…',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          GlowCard(
            child: Text(
              'No user activity recorded yet.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          )
        else
          for (final u in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlowCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            u.displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            u.accountStatus,
                            style: const TextStyle(fontSize: 10.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'v${u.appVersion} · ${u.sessions} session(s) · ${u.interactions} events · Top: ${u.topFeature}',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      'First seen ${DateFormat.yMMMd().format(u.firstSeenAt)} · Last active ${DateFormat.yMMMd().add_jm().format(u.lastActiveAt)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildFeedback(BuildContext context, AdminAnalyticsSnapshot snap) {
    final colors = Theme.of(context).colorScheme;
    final items = _feedbackCategoryFilter == null
        ? snap.feedbackItems
        : snap.feedbackItems
              .where((f) => f.category == _feedbackCategoryFilter)
              .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: const Text('All'),
                  selected: _feedbackCategoryFilter == null,
                  onSelected: (_) =>
                      setState(() => _feedbackCategoryFilter = null),
                ),
              ),
              for (final cat in FeedbackCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(cat.label),
                    selected: _feedbackCategoryFilter == cat,
                    onSelected: (_) =>
                        setState(() => _feedbackCategoryFilter = cat),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          GlowCard(
            child: Text(
              'No tester feedback submitted yet.',
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          )
        else
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlowCard(
                onTap: () => _editFeedbackDialog(item),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            item.category.label,
                            style: const TextStyle(fontSize: 10.5),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor:
                              item.status == FeedbackStatus.resolved
                              ? AppColors.adaptive(
                                  context,
                                  AppColors.success,
                                ).withValues(alpha: 0.16)
                              : colors.primaryContainer,
                          label: Text(
                            item.status.label,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          DateFormat.yMMMd().format(item.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.message,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (item.adminNotes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Admin note: ${item.adminNotes}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 156,
      child: LiquidGlassContainer(
        borderRadius: 16,
        enableBlur: false,
        padding: const EdgeInsets.all(14),
        backgroundColor: colors.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: colors.primary,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _FunnelCard extends StatelessWidget {
  const _FunnelCard({required this.title, required this.steps});
  final String title;
  final List<FunnelStep> steps;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          for (final s in steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.label,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${s.users} (${s.conversionPercent.toStringAsFixed(0)}%)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (s.conversionPercent / 100.0).clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: colors.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
