import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/shift/start',
        builder: (context, state) => const _ShiftStartPlaceholder(),
      ),
    ],
  );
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
