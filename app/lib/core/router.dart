import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/landing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:drivelog/features/auth/login_screen.dart';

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
        builder: (context, state) => const _ShiftStartPlaceholder(),
      ),
    ],
  );
  ref.listen(accountsProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

class _ShiftStartPlaceholder extends StatelessWidget {
  const _ShiftStartPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('근무 시작')),
      body: Center(
        child: FilledButton(
          onPressed: () => context.go('/login'),
          child: const Text('로그인 화면으로'),
        ),
      ),
    );
  }
}
