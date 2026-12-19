import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/haptics.dart';
import '../../core/widgets/app_error_boundary.dart';
import '../../core/widgets/branding/chembuddy_logo.dart';
import '../../core/widgets/hex_background.dart';
import '../../core/widgets/liquid_glass.dart';
import '../../core/theme/appearance.dart';
import '../../core/widgets/expressive_motion.dart';
import '../providers/app_providers.dart';
import '../screens/ask_chembuddy_screen.dart';
import '../screens/classes_hub_screen.dart';
import '../screens/home_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/resources_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  final Set<int> _visited = {};
  static const _tabNames = [
    'Home',
    'Classes & Attendance',
    'Ask AI',
    'Library',
    'Profile',
  ];

  static const _tabs = [
    HomeScreen(), // 0: Home
    ClassesHubScreen(), // 1: Classes & Attendance
    AskChemBuddyScreen(), // 2: Ask AI
    ResourcesScreen(), // 3: Library
    ProfileScreen(), // 4: Profile
  ];

  void _goTo(int i) {
    final current = ref.read(shellTabProvider);
    final clamped = i.clamp(0, _tabs.length - 1);
    if (current == clamped) {
      return;
    }

    if (clamped == 2) {
      AppHaptics.confirm();
    } else {
      AppHaptics.selection();
    }
    ref.read(shellTabProvider.notifier).state = clamped;
  }

  @override
  Widget build(BuildContext context) {
    final rawIndex = ref.watch(shellTabProvider);
    final safeIndex = rawIndex.clamp(0, _tabs.length - 1);
    _visited.add(safeIndex);

    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 880;
    final content = _AnimatedFadeIndexedStack(
      index: safeIndex,
      children: [
        for (var i = 0; i < _tabs.length; i++)
          if (!_visited.contains(i))
            const SizedBox.shrink()
          else
            TickerMode(
              enabled: i == safeIndex,
              child: ExcludeFocus(
                excluding: i != safeIndex,
                child: RepaintBoundary(
                  child: AppErrorBoundary(
                    screenName: _tabNames[i],
                    child: useRail
                        ? Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1180),
                              child: _tabs[i],
                            ),
                          )
                        : _tabs[i],
                  ),
                ),
              ),
            ),
      ],
    );

    return HexBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: useRail
              ? Row(
                  children: [
                    _LiquidGlassNavRail(
                      selectedIndex: safeIndex,
                      onTabSelected: _goTo,
                    ),
                    Expanded(child: content),
                  ],
                )
              : content,
        ),
        bottomNavigationBar: useRail || MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : _Material3ExpressiveNavBar(
                selectedIndex: safeIndex,
                onTabSelected: _goTo,
              ),
      ),
    );
  }
}

/// iOS + Pixel Material 3 Expressive Floating Capsule Navigation Bar
///
/// Uses real spring simulation physics for the sliding tonal indicator pill,
/// tactile press scaling, and clean typography without neon border clutter.
class _Material3ExpressiveNavBar extends StatefulWidget {
  const _Material3ExpressiveNavBar({
    required this.selectedIndex,
    required this.onTabSelected,
  });
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  static const labels = ['Home', 'Classes', 'Ask AI', 'Library', 'Profile'];
  static const icons = [
    Icons.home_outlined,
    Icons.calendar_month_outlined,
    Icons.chat_bubble_outline_rounded,
    Icons.menu_book_outlined,
    Icons.person_outline_rounded,
  ];
  static const activeIcons = [
    Icons.home_rounded,
    Icons.calendar_month_rounded,
    Icons.chat_bubble_rounded,
    Icons.menu_book_rounded,
    Icons.person_rounded,
  ];

  @override
  State<_Material3ExpressiveNavBar> createState() =>
      _Material3ExpressiveNavBarState();
}

class _Material3ExpressiveNavBarState extends State<_Material3ExpressiveNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillSpring = AnimationController.unbounded(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  );

  @override
  void didUpdateWidget(covariant _Material3ExpressiveNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      final target = widget.selectedIndex.toDouble();
      if (MediaQuery.disableAnimationsOf(context)) {
        _pillSpring.stop();
        _pillSpring.value = target;
      } else {
        _pillSpring.animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 420, damping: 33),
            _pillSpring.value,
            target,
            _pillSpring.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _pillSpring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final prism = PrismTokens.of(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final height =
        62.0 + (MediaQuery.textScalerOf(context).scale(11) - 11).clamp(0, 28);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: LiquidGlassContainer(
        margin: const EdgeInsets.symmetric(horizontal: 14),
        borderRadius: 34,
        blurSigma: 20,
        enableBlur: true,
        backgroundColor: colors.surfaceContainer,
        borderColor: colors.outlineVariant.withValues(alpha: .42),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: colors.brightness == Brightness.light ? .06 : .22,
            ),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth =
                constraints.maxWidth / _Material3ExpressiveNavBar.labels.length;
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned(
                    left: 2,
                    top: 2,
                    bottom: 2,
                    width: itemWidth - 4,
                    child: AnimatedBuilder(
                      animation: _pillSpring,
                      builder: (context, child) {
                        final clampedPos = _pillSpring.value.clamp(
                          -0.15,
                          _Material3ExpressiveNavBar.labels.length - 0.85,
                        );
                        // Subtle horizontal stretch while gliding at high velocity
                        final velocityStretch =
                            (1.0 + (_pillSpring.velocity.abs() * 0.012)).clamp(
                              1.0,
                              1.08,
                            );
                        return Transform.translate(
                          offset: Offset(clampedPos * itemWidth, 0),
                          child: Transform.scale(
                            scaleX: reduced ? 1.0 : velocityStretch,
                            scaleY: reduced
                                ? 1.0
                                : (2.0 - velocityStretch).clamp(0.94, 1.0),
                            child: child,
                          ),
                        );
                      },
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          color: prism.enabled
                              ? Color.alphaBlend(
                                  prism.colors.first.withValues(alpha: .12),
                                  colors.secondaryContainer,
                                )
                              : colors.secondaryContainer,
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(
                      _Material3ExpressiveNavBar.labels.length,
                      (i) {
                        final selected = i == widget.selectedIndex;
                        final label = _Material3ExpressiveNavBar.labels[i];
                        return Expanded(
                          child: Semantics(
                            button: true,
                            selected: selected,
                            label: label,
                            onTap: () => widget.onTabSelected(i),
                            child: ExcludeSemantics(
                              child: SpringPress(
                                pressedScale: .94,
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => widget.onTabSelected(i),
                                    borderRadius: BorderRadius.circular(28),
                                    child: SizedBox(
                                      height: height,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          AnimatedScale(
                                            scale: selected ? 1.06 : 1.0,
                                            duration: duration,
                                            curve: kExpressiveCurve,
                                            child: Icon(
                                              selected
                                                  ? _Material3ExpressiveNavBar
                                                        .activeIcons[i]
                                                  : _Material3ExpressiveNavBar
                                                        .icons[i],
                                              size: 22,
                                              color: selected
                                                  ? colors.onSecondaryContainer
                                                  : colors.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              letterSpacing: -0.1,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? colors.onSecondaryContainer
                                                  : colors.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Desktop/tablet Liquid Glass navigation rail for wide viewports (≥ 880px).
class _LiquidGlassNavRail extends StatelessWidget {
  const _LiquidGlassNavRail({
    required this.selectedIndex,
    required this.onTabSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 200);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: LiquidGlassContainer(
        borderRadius: 30,
        blurSigma: 20,
        enableBlur: true,
        backgroundColor: colors.surfaceContainer,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              const ChemBuddyLogo(
                size: 46,
                animated: true,
                showBadge: true,
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    for (var i = 0; i < _Material3ExpressiveNavBar.labels.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _RailItem(
                          label: _Material3ExpressiveNavBar.labels[i],
                          icon: _Material3ExpressiveNavBar.icons[i],
                          activeIcon: _Material3ExpressiveNavBar.activeIcons[i],
                          selected: i == selectedIndex,
                          duration: duration,
                          onTap: () => onTabSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: SpringPress(
          pressedScale: .94,
          child: AnimatedContainer(
            duration: duration,
            curve: kExpressiveCurve,
            decoration: BoxDecoration(
              color: selected ? colors.secondaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: 68,
                height: 58,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      selected ? activeIcon : icon,
                      size: 22,
                      color: selected
                          ? colors.onSecondaryContainer
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? colors.onSecondaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Retains tab state with direction-aware expressive glide, without full-page
/// opacity layer allocation or scaling text during navigation.
class _AnimatedFadeIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const _AnimatedFadeIndexedStack({
    required this.index,
    required this.children,
  });

  @override
  State<_AnimatedFadeIndexedStack> createState() =>
      _AnimatedFadeIndexedStackState();
}

class _AnimatedFadeIndexedStackState extends State<_AnimatedFadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  int _activeChildIndex = 0;

  @override
  void initState() {
    super.initState();
    _activeChildIndex = widget.index;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(.016, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: kExpressiveCurve));
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(covariant _AnimatedFadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != _activeChildIndex) {
      final direction = widget.index > _activeChildIndex ? 1.0 : -1.0;
      _activeChildIndex = widget.index;
      _slideAnimation = Tween<Offset>(
        begin: Offset(.016 * direction, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: _controller, curve: kExpressiveCurve));
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slideAnimation,
      child: IndexedStack(index: _activeChildIndex, children: widget.children),
    );
  }
}
