import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/landing_screen.dart';
import 'package:drivelog/features/auth/login_screen.dart';
import 'package:drivelog/features/shift/shift_start_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/landing',
    redirect: (context, state) {
      final accounts = ref.read(accountsProvider);
      final here = state.matchedLocation;

      if (accounts.isLoading && !accounts.hasValue) {
        return here == '/landing' ? null : '/landing';
      }
      final hasAccount = accounts.value?.isNotEmpty ?? false;
      if (!hasAccount) {
        return here == '/login' ? null : '/login';
      }
      if (here == '/landing') return '/shift/start';
      return null;
    },
    routes: [
      GoRoute(
        path: '/landing',
        builder: (context, state) => const LandingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/shift/start',
        builder: (context, state) => const ShiftStartScreen(),
      ),
      GoRoute(
        path: '/shift/home',
        builder: (context, state) => const _ShiftHomePlaceholder(),
      ),
    ],
  );
  ref.listen(accountsProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

class _ShiftHomePlaceholder extends StatelessWidget {
  const _ShiftHomePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('운행 홈 (준비 중)')));
  }
}
