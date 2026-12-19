import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'presentation/providers/appearance_provider.dart';
import 'core/widgets/app_error_boundary.dart';
import 'core/widgets/branding/chembuddy_logo.dart';
import 'data/local/local_store.dart';
import 'data/remote/notification_service.dart';
import 'data/remote/supabase_service.dart';
import 'data/services/beta_analytics_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Intercept Flutter framework render and layout errors with in-theme error card
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint(
      '[FlutterError] Caught framework error: ${details.exceptionAsString()}',
    );
  };

  // 2. Custom ErrorWidget to replace red/grey crash screen with ChemBuddy fallback card
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return AppErrorBoundary.errorWidgetBuilder(details);
  };

  // 3. Catch unhandled asynchronous Dart exceptions across isolates and futures
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint(
      '[PlatformDispatcher] Unhandled async exception: $error\n$stack',
    );
    // Return true to indicate the error has been handled and avoid terminating the app
    return true;
  };

  // Resolve saved appearance mode before first frame so the launch splash
  // matches the app theme from frame 1 (never flashing light + dark together).
  ThemeMode initialThemeMode = ThemeMode.dark;
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved =
        prefs.getStringList('appearance.v2') ??
        prefs.getStringList('appearance.v1');
    if (saved != null && saved.length == 3) {
      final modeName = saved[2];
      initialThemeMode = ThemeMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ThemeMode.dark,
      );
    }
  } catch (_) {}

  runApp(ChemBuddyBootstrap(initialThemeMode: initialThemeMode));
}

Future<Widget> initializeChemBuddy() async {
  // Start independent I/O together, after the first branded Flutter frame.
  final storage = HiveBoxes.openAll();
  final preferences = SharedPreferences.getInstance().then<SharedPreferences?>(
    (value) => value,
    onError: (Object error) {
      debugPrint('[Appearance] Preferences unavailable: $error');
      return null;
    },
  );
  final cloud = _initializeCloud();
  await storage;
  // Notification callbacks access Hive; initialize only after boxes are ready.
  await Future.wait([cloud, _initializeNotifications()]);
  BetaAnalyticsService.instance.startSession();
  final appearanceStorage = await preferences;
  return ProviderScope(
    overrides: [appearanceStorageProvider.overrideWithValue(appearanceStorage)],
    child: const ChemBuddyApp(),
  );
}

// A local-storage retry must not initialize the Supabase singleton twice.
Future<void>? _cloudInitialization;
Future<void> _initializeCloud() => _cloudInitialization ??= _setupCloud();

Future<void> _setupCloud() async {
  try {
    await SupabaseService.instance.init();
  } catch (e) {
    debugPrint('[Main] Error initializing Supabase: $e');
  }
}

Future<void> _initializeNotifications() async {
  try {
    await NotificationService.instance.init();
  } catch (e) {
    debugPrint('[Main] Error initializing Notifications: $e');
  }
}

/// Draw immediately with the animated ChemBuddy crystal lattice launch screen
/// while services initialize in parallel, then cross-fade seamlessly into the app.
class ChemBuddyBootstrap extends StatefulWidget {
  const ChemBuddyBootstrap({
    super.key,
    this.initialize = initializeChemBuddy,
    this.minSplashDuration = const Duration(milliseconds: 2600),
    this.initialThemeMode = ThemeMode.dark,
  });
  final Future<Widget> Function() initialize;
  final Duration minSplashDuration;
  final ThemeMode initialThemeMode;

  @override
  State<ChemBuddyBootstrap> createState() => _ChemBuddyBootstrapState();
}

class _ChemBuddyBootstrapState extends State<ChemBuddyBootstrap>
    with SingleTickerProviderStateMixin {
  Widget? _ready;
  bool _failed = false;
  late final AnimationController _wordmarkController;

  @override
  void initState() {
    super.initState();
    _wordmarkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Future<void>.delayed(const Duration(milliseconds: 340), () {
          if (mounted) _wordmarkController.forward();
        });
      }
      _start();
    });
  }

  @override
  void dispose() {
    _wordmarkController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    setState(() => _failed = false);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final minDelay = reduced ? Duration.zero : widget.minSplashDuration;
    try {
      final results = await Future.wait<dynamic>([
        widget.initialize(),
        if (minDelay > Duration.zero) Future<void>.delayed(minDelay),
      ]);
      final ready = results.first as Widget;
      if (mounted) setState(() => _ready = ready);
    } catch (error, stack) {
      debugPrint('[Startup] Local storage unavailable: $error\n$stack');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final isDark = switch (widget.initialThemeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    const seed = Color(0xFF5046E5);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: isDark ? Brightness.dark : Brightness.light,
      dynamicSchemeVariant: DynamicSchemeVariant.tonalSpot,
    );

    final splash = MaterialApp(
      key: const ValueKey('chembuddy-launch-splash'),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorScheme: scheme),
      home: Scaffold(
        backgroundColor: isDark
            ? const Color(0xFF0A0D18)
            : const Color(0xFFF8FAFF),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Soft atmospheric Liquid Glass radial aura
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.14),
                  radius: 0.95,
                  colors: [
                    const Color(
                      0xFF5046E5,
                    ).withValues(alpha: isDark ? 0.16 : 0.08),
                    const Color(
                      0xFF22D3EE,
                    ).withValues(alpha: isDark ? 0.07 : 0.045),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ChemBuddyLogo(
                      size: 132,
                      animated: true,
                      showBadge: true,
                      playLaunchIntro: true,
                    ),
                    const SizedBox(height: 24),
                    FadeTransition(
                      opacity: CurvedAnimation(
                        parent: _wordmarkController,
                        curve: Curves.easeOutCubic,
                      ),
                      child: SlideTransition(
                        position:
                            Tween<Offset>(
                              begin: const Offset(0, 0.18),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: _wordmarkController,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const ChemBuddyWordmark(fontSize: 31),
                            const SizedBox(height: 6),
                            Text(
                              'by Prajwal A Kambar',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    if (_failed) ...[
                      Text(
                        'Unable to open your saved data.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _start,
                        child: const Text('Try again'),
                      ),
                    ] else
                      SizedBox(
                        width: 84,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            backgroundColor: scheme.outlineVariant.withValues(
                              alpha: 0.35,
                            ),
                            color: const Color(0xFF5046E5),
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

    return AnimatedSwitcher(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _ready ?? splash,
    );
  }
}
