import '../../../core/widgets/expressive_motion.dart';

import 'package:flutter/material.dart';

import '../../../core/widgets/hex_background.dart';
import '../../../core/widgets/liquid_glass.dart';
import '../../shell/main_shell.dart';
import 'admin_analytics_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_releases_screen.dart';
import 'student_management_screen.dart';
import 'content_management_screen.dart';
import 'rag_management_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final PageController _pages = PageController();
  int _currentIndex = 0;
  bool _studentView = false;

  static const _tabs = [
    AdminDashboardScreen(),
    AdminAnalyticsScreen(),
    AdminReleasesScreen(),
    StudentManagementScreen(),
    ContentManagementScreen(),
    RagManagementScreen(),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    setState(() => _currentIndex = i);
    _pages.animateToPage(
      i,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_studentView) {
      return Scaffold(
        body: Stack(
          children: [
            const MainShell(),
            Positioned(
              top: MediaQuery.of(context).padding.top + 4,
              right: 8,
              child: Material(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(20),
                child: SpringPress(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _studentView = false),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.swap_horiz,
                            size: 16,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Admin',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final colors = Theme.of(context).colorScheme;
    final useRail = MediaQuery.sizeOf(context).width >= 880;
    final bodyContent = PageView(
      controller: _pages,
      physics: const BouncingScrollPhysics(),
      onPageChanged: (i) => setState(() => _currentIndex = i),
      children: [
        for (final tab in _tabs)
          useRail
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: tab,
                  ),
                )
              : tab,
      ],
    );

    return HexBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            'Admin Console',
            style: TextStyle(color: colors.primary),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            SpringPress(
              child: TextButton.icon(
                onPressed: () => setState(() => _studentView = true),
                icon: Icon(Icons.swap_horiz, color: colors.primary),
                label: Text(
                  'Student View',
                  style: TextStyle(color: colors.primary),
                ),
              ),
            ),
          ],
        ),
        body: useRail
            ? Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 6, 14),
                    child: LiquidGlassContainer(
                      borderRadius: 28,
                      blurSigma: 20,
                      enableBlur: true,
                      backgroundColor: colors.surfaceContainer,
                      child: NavigationRail(
                        backgroundColor: Colors.transparent,
                        selectedIndex: _currentIndex,
                        onDestinationSelected: _goTo,
                        labelType: NavigationRailLabelType.all,
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.dashboard_outlined),
                            selectedIcon: Icon(Icons.dashboard),
                            label: Text('Dashboard'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.insights_outlined),
                            selectedIcon: Icon(Icons.insights),
                            label: Text('Analytics'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.system_update_outlined),
                            selectedIcon: Icon(Icons.system_update),
                            label: Text('Releases'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.people_outline),
                            selectedIcon: Icon(Icons.people),
                            label: Text('Students'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.article_outlined),
                            selectedIcon: Icon(Icons.article),
                            label: Text('Content'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.auto_awesome_outlined),
                            selectedIcon: Icon(Icons.auto_awesome),
                            label: Text('Knowledge'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(child: bodyContent),
                ],
              )
            : bodyContent,
        bottomNavigationBar: useRail
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 10),
                child: LiquidGlassContainer(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  borderRadius: 30,
                  blurSigma: 20,
                  enableBlur: true,
                  backgroundColor: colors.surfaceContainer,
                  child: NavigationBar(
                    height: 68,
                    backgroundColor: Colors.transparent,
                    indicatorColor: colors.secondaryContainer,
                    selectedIndex: _currentIndex,
                    onDestinationSelected: _goTo,
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard),
                        label: 'Dashboard',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.insights_outlined),
                        selectedIcon: Icon(Icons.insights),
                        label: 'Analytics',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.system_update_outlined),
                        selectedIcon: Icon(Icons.system_update),
                        label: 'Releases',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.people_outline),
                        selectedIcon: Icon(Icons.people),
                        label: 'Students',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.article_outlined),
                        selectedIcon: Icon(Icons.article),
                        label: 'Content',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.auto_awesome_outlined),
                        selectedIcon: Icon(Icons.auto_awesome),
                        label: 'Knowledge',
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
