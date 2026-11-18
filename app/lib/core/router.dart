import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/landing_screen.dart';
import 'package:drivelog/features/auth/login_screen.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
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
      return _shiftRedirect(ref.read(currentShiftProvider), here);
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
  ref.listen(currentShiftProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

/// 근무 상태에 따른 이동. 랜딩·근무 시작·운행 홈에서만 정한다.
String? _shiftRedirect(AsyncValue<Shift?> shift, String here) {
  const decided = ['/landing', '/shift/start', '/shift/home'];
  if (!decided.contains(here) || shift.isLoading) return null;
  final String target;
  if (shift.hasError || shift.value != null) {
    target = '/shift/home';
  } else {
    target = '/shift/start';
  }
  return here == target ? null : target;
}

class _ShiftHomePlaceholder extends ConsumerWidget {
  const _ShiftHomePlaceholder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(currentShiftProvider);
    return Scaffold(
      body: Center(
        child: shift.hasError
            ? TextButton(
                onPressed: () => ref.invalidate(currentShiftProvider),
                child: const Text('근무를 불러오지 못했습니다. 다시 시도'),
              )
            : const Text('운행 홈 (준비 중)'),
      ),
    );
  }
}
