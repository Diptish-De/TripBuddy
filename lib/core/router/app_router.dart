import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/shell/shell_providers.dart';

/// Becomes true once the short start-up animation has played.
final splashDoneProvider = StateProvider<bool>((ref) => false);

/// Bridges Riverpod state to GoRouter so routes re-evaluate on sign in/out.
class RouterRefreshNotifier extends ChangeNotifier {
  RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthStatus>(authProvider.select((s) => s.status), (_, _) => notifyListeners());
    ref.listen<bool>(splashDoneProvider, (_, _) => notifyListeners());
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final status = ref.read(authProvider).status;
      final splashDone = ref.read(splashDoneProvider);
      final location = state.matchedLocation;
      final isSplash = location == '/splash';
      final isLogin = location == '/login';

      if (status == AuthStatus.initial || !splashDone) return isSplash ? null : '/splash';
      if (status == AuthStatus.unauthenticated) return isLogin ? null : '/login';
      if (isSplash || isLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', pageBuilder: (context, state) => _fade(state, const LoginScreen())),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => _fade(state, const AppShell()),
        routes: [
          // Old links like /trip/<id> open that trip in the Trips tab.
          GoRoute(
            path: 'trip/:id',
            redirect: (context, state) {
              final id = state.pathParameters['id']!;
              Future.microtask(() {
                ref.read(currentTripIdProvider.notifier).select(id);
                ref.read(shellTabProvider.notifier).state = ShellTab.trips;
              });
              return '/';
            },
          ),
        ],
      ),
    ],
  );
});

CustomTransitionPage<void> _fade(GoRouterState state, Widget child) => CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
    );
