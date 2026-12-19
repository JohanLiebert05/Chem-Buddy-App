import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'presentation/providers/appearance_provider.dart';
import 'core/widgets/app_error_boundary.dart';
import 'core/widgets/exit_confirmation.dart';
import 'core/widgets/hex_background.dart';
import 'core/widgets/remote_version_gate.dart';
import 'presentation/providers/app_providers.dart';
import 'presentation/screens/admin/admin_analytics_screen.dart';
import 'presentation/screens/admin/admin_shell.dart';
import 'presentation/screens/beta_download_screen.dart';
import 'presentation/screens/beta_feedback_screen.dart';
import 'presentation/screens/onboarding_flow.dart';
import 'presentation/shell/main_shell.dart';

class ChemBuddyApp extends ConsumerWidget {
  const ChemBuddyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      appControllerProvider.select(
        (state) => (
          loggedIn: state.profile.loggedIn,
          role: state.profile.role,
          onboarded: state.profile.onboarded,
          identity: state.profile.id ?? state.profile.registerNumber,
        ),
      ),
    );
    final appearance = ref.watch(appearanceProvider);
    Widget home;
    if (profile.loggedIn) {
      if (profile.role == 'admin') {
        home = AdminShell(key: ValueKey(profile.identity));
      } else {
        home = MainShell(key: ValueKey(profile.identity));
      }
    } else if (profile.onboarded) {
      home = const HexBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: LoginPage()),
        ),
      );
    } else {
      home = const OnboardingFlow();
    }

    return MaterialApp(
      title: 'Chem Buddy by Prajwal A Kambar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromAppearance(appearance, brightness: Brightness.light),
      darkTheme: AppTheme.fromAppearance(
        appearance,
        brightness: Brightness.dark,
      ),
      themeMode: appearance.mode,
      themeAnimationCurve: Curves.easeInOutCubic,
      themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 360),
      scrollBehavior: AppTheme.scrollBehavior,
      routes: {
        '/admin/analytics': (_) => const AdminAnalyticsScreen(),
        '/beta/feedback': (_) => const BetaFeedbackScreen(),
        '/beta/download': (_) => const BetaDownloadScreen(),
      },
      home: ExitConfirmation(
        child: RemoteVersionGate(
          child: AppErrorBoundary(screenName: 'ChemBuddy Home', child: home),
        ),
      ),
    );
  }
}
