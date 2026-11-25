import 'package:drivelog/core/home_shell.dart';
import 'package:drivelog/features/analysis/analysis_screen.dart';
import 'package:drivelog/features/analysis/customer_detail_screen.dart';
import 'package:drivelog/features/analysis/driver_detail_screen.dart';
import 'package:drivelog/features/analysis/vehicle_detail_screen.dart';
import 'package:drivelog/features/auth/account_picker_screen.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:drivelog/features/auth/landing_screen.dart';
import 'package:drivelog/features/auth/login_screen.dart';
import 'package:drivelog/features/auth/pin_create_screen.dart';
import 'package:drivelog/features/auth/pin_unlock_screen.dart';
import 'package:drivelog/features/cargo/pickup_screen.dart';
import 'package:drivelog/features/logbook/my_records_screen.dart';
import 'package:drivelog/features/logbook/run_detail_screen.dart';
import 'package:drivelog/features/logbook/shift_runs_screen.dart';
import 'package:drivelog/features/manage/customer_form_screen.dart';
import 'package:drivelog/features/manage/customer_settings_screen.dart';
import 'package:drivelog/features/manage/item_form_screen.dart';
import 'package:drivelog/features/manage/item_settings_screen.dart';
import 'package:drivelog/features/manage/manage_settings_screen.dart';
import 'package:drivelog/features/manage/owner_runs_screen.dart';
import 'package:drivelog/features/manage/place_form_screen.dart';
import 'package:drivelog/features/manage/place_settings_screen.dart';
import 'package:drivelog/features/manage/process_form_screen.dart';
import 'package:drivelog/features/manage/status_screen.dart';
import 'package:drivelog/features/manage/vehicle_form_screen.dart';
import 'package:drivelog/features/manage/vehicle_settings_screen.dart';
import 'package:drivelog/features/settings/password_change_screen.dart';
import 'package:drivelog/features/settings/pin_change_screen.dart';
import 'package:drivelog/features/settings/settings_screen.dart';
import 'package:drivelog/features/shift/shift_end_screen.dart';
import 'package:drivelog/features/shift/shift_home_screen.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:drivelog/features/shift/shift_start_screen.dart';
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
      final current = ref.read(currentAccountProvider);
      if (current == null) return _lockedRedirect(accounts.value!, here);
      if (!current.hasPin) {
        return here == '/pin/create' ? null : '/pin/create';
      }
      if (here == '/pin/create') return '/landing';
      return _homeRedirect(current.user, ref.read(currentShiftProvider), here);
    },
    routes: [
      GoRoute(
        path: '/landing',
        builder: (context, state) => const LandingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return LoginScreen(
            userId: query['user'],
            reason: ReloginReason.values.asNameMap()[query['reason']],
          );
        },
      ),
      GoRoute(
        path: '/accounts',
        builder: (context, state) => const AccountPickerScreen(),
      ),
      GoRoute(
        path: '/unlock/:userId',
        builder: (context, state) =>
            PinUnlockScreen(userId: state.pathParameters['userId']!),
      ),
      GoRoute(
        path: '/pin/create',
        builder: (context, state) => const PinCreateScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/shift/start',
                builder: (context, state) => const ShiftStartScreen(),
              ),
              GoRoute(
                path: '/shift/home',
                builder: (context, state) => const ShiftHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/status',
                builder: (context, state) => const StatusScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/analysis',
                builder: (context, state) => const AnalysisScreen(),
                routes: [
                  GoRoute(
                    path: 'vehicles/:vehicleId',
                    builder: (context, state) => VehicleDetailScreen(
                      vehicleId: state.pathParameters['vehicleId']!,
                    ),
                  ),
                  GoRoute(
                    path: 'drivers/:driverId',
                    builder: (context, state) => DriverDetailScreen(
                      driverId: state.pathParameters['driverId']!,
                    ),
                  ),
                  GoRoute(
                    path: 'customers/:customerId',
                    builder: (context, state) => CustomerDetailScreen(
                      customerId: state.pathParameters['customerId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/manage',
                builder: (context, state) => const ManageSettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/shift/pickup',
        builder: (context, state) => const PickupScreen(),
      ),
      GoRoute(
        path: '/shift/end',
        builder: (context, state) => const ShiftEndScreen(),
      ),
      GoRoute(
        path: '/records',
        builder: (context, state) => const MyRecordsScreen(),
      ),
      GoRoute(
        path: '/logbook/:shiftId',
        builder: (context, state) =>
            ShiftRunsScreen(shiftId: state.pathParameters['shiftId']!),
      ),
      GoRoute(
        path: '/logbook/:shiftId/runs/:runId',
        builder: (context, state) => RunDetailScreen(
          shiftId: state.pathParameters['shiftId']!,
          runId: state.pathParameters['runId']!,
        ),
      ),
      GoRoute(
        path: '/manage/customers',
        builder: (context, state) => const CustomerSettingsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const CustomerFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                CustomerFormScreen(customerId: state.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/manage/items',
        builder: (context, state) => const ItemSettingsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const ItemFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                ItemFormScreen(itemTypeId: state.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/manage/processes/new',
        builder: (context, state) => const ProcessFormScreen(),
      ),
      GoRoute(
        path: '/manage/processes/:id',
        builder: (context, state) =>
            ProcessFormScreen(processId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/manage/places',
        builder: (context, state) => const PlaceSettingsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const PlaceFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                PlaceFormScreen(placeId: state.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/manage/vehicles',
        builder: (context, state) => const VehicleSettingsScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const VehicleFormScreen(),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                VehicleFormScreen(vehicleId: state.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: '/manage/logbook',
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return OwnerRunsScreen(
            shiftId: query['shift'],
            filter: (vehicleId: query['vehicle'], driverId: query['driver']),
          );
        },
      ),
      GoRoute(
        path: '/pin/change',
        builder: (context, state) => const PinChangeScreen(),
      ),
      GoRoute(
        path: '/password',
        builder: (context, state) => const PasswordChangeScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
  ref.listen(accountsProvider, (_, _) => router.refresh());
  ref.listen(currentShiftProvider, (_, _) => router.refresh());
  ref.listen(currentAccountProvider, (_, _) => router.refresh());
  ref.onDispose(router.dispose);
  return router;
});

/// 역할과 근무 상태에 따른 첫 화면(설계서 01).
/// 기사: 근무 시작 / 근무 중이면 운행 홈. 대표: 현황 / 근무 중이면 운행. 뷰어: 현황.
/// 잠겼을 때: 계정이 하나면 바로 그 계정의 PIN 입력, 여럿이면 계정 고르기.
String? _lockedRedirect(List<SavedAccount> accounts, String here) {
  if (here == '/login' || here == '/accounts' || here.startsWith('/unlock/')) {
    return null;
  }
  if (accounts.length > 1) return '/accounts';
  final only = accounts.single;
  if (only.isLocked) return '/login?user=${only.user.id}&reason=locked';
  return '/unlock/${only.user.id}';
}

String? _homeRedirect(User? user, AsyncValue<Shift?> shift, String here) {
  const driveRoutes = ['/shift/start', '/shift/home'];
  const manageRoutes = ['/status', '/analysis', '/manage'];
  final canDrive = user?.canDrive ?? false;
  final managing = user != null && (user.isAdmin || user.isViewer);

  if (!canDrive) {
    final driving = here == '/landing' || here.startsWith('/shift/');
    return driving ? '/status' : null;
  }
  final onManageRoute =
      manageRoutes.contains(here) ||
      here.startsWith('/manage/') ||
      here.startsWith('/analysis/');
  if (!managing && onManageRoute) return '/landing';
  if (here != '/landing' && !driveRoutes.contains(here)) return null;
  if (shift.isLoading) return null;

  final bool onShift = shift.hasError || shift.value != null;
  if (here == '/landing' && managing && !onShift) return '/status';
  final target = onShift ? '/shift/home' : '/shift/start';
  return here == target ? null : target;
}
