import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:drivelog/core/widgets/secondary_button.dart';
import 'package:drivelog/core/widgets/settings_button.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// 운행 홈. 지금 어디 있는지, 몇 회차인지 보여 주고 출발·도착을 누른다.
class ShiftHomeScreen extends ConsumerWidget {
  const ShiftHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(shiftProgressProvider);
    final value = progress.value;
    final Widget body;
    if (value != null) {
      body = _HomeBody(progress: value);
    } else if (progress.hasError) {
      body = Center(
        child: TextButton(
          onPressed: () => ref.invalidate(currentShiftProvider),
          child: const Text('근무를 불러오지 못했습니다. 다시 시도'),
        ),
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return Scaffold(body: SafeArea(child: body));
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.progress});

  final ShiftProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(currentAccountProvider)?.user.name ?? '';
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final places = ref.watch(placesProvider).value ?? const <Place>[];
    final vehicle = vehicles
        .where((v) => v.id == progress.shift.vehicleId)
        .firstOrNull;
    final vehicleText = vehicle == null
        ? ''
        : '${vehicle.modelName} ${vehicle.name}';
    final title = progress.hasOpenRun
        ? '${progress.runs.length}회차 운행 중'
        : '회차 시작 전';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(subtitle: '$vehicleText · $name', title: title),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: _StatusCard(progress: progress, places: places),
          ),
        ),
        if (progress.lastStop case final stop? when stop.departedAt == null)
          _BottomActions(stop: stop),
      ],
    );
  }
}

/// 맨 위: 차·기사, 회차, 근무 종료.
class _Header extends StatelessWidget {
  const _Header({required this.subtitle, required this.title});

  final String subtitle;
  final String title;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SettingsButton(),
              ],
            ),
            Row(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(fontSize: 13),
                  ),
                  child: const Text('근무 종료'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 지금 상태: 기지에 있음 / 도착함 / 이동 중.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.progress, required this.places});

  final ShiftProgress progress;
  final List<Place> places;

  @override
  Widget build(BuildContext context) {
    final stop = progress.lastStop;
    if (stop == null) return _BaseStopRecovery(shift: progress.shift);
    final place = places.where((p) => p.id == stop.placeId).firstOrNull;
    final arrivedAt = formatTime(stop.arrivedAt);

    final String label;
    String? suffix;
    String? detail;
    if (stop.departedAt != null) {
      label = '이동 중';
      suffix = '에서 출발';
    } else if (place?.isBase ?? false) {
      label = '기지에 있음';
      final isShiftStart = stop.arrivedAt.isAtSameMomentAs(
        progress.shift.startedAt,
      );
      detail = isShiftStart ? '$arrivedAt 근무 시작' : '$arrivedAt 도착';
    } else {
      label = '도착함';
      detail = '$arrivedAt 도착';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            children: [
              TextSpan(text: place?.name ?? '장소 미정'),
              if (suffix != null)
                TextSpan(
                  text: suffix,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                  ),
                ),
            ],
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 6),
          Text(
            detail,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// 정차 없는 근무 복구 (ADR 0006). 기지 도착을 다시 보낸다.
class _BaseStopRecovery extends ConsumerStatefulWidget {
  const _BaseStopRecovery({required this.shift});

  final Shift shift;

  @override
  ConsumerState<_BaseStopRecovery> createState() => _BaseStopRecoveryState();
}

class _BaseStopRecoveryState extends ConsumerState<_BaseStopRecovery> {
  final _stopId = const Uuid().v4();
  String? _error;

  @override
  void initState() {
    super.initState();
    _send();
  }

  Future<void> _send() async {
    try {
      final base = await ref.read(basePlaceProvider.future);
      if (base == null) {
        if (mounted) {
          setState(() => _error = '기지가 등록되어 있지 않습니다. 관리자에게 문의하세요.');
        }
        return;
      }
      await ref
          .read(shiftRepositoryProvider)
          .arriveAtBase(id: _stopId, shift: widget.shift, base: base);
      if (!mounted) return;
      ref.invalidate(shiftProgressProvider);
    } on ApiError {
      if (mounted) setState(() => _error = '기지 도착을 기록하지 못했습니다.');
    }
  }

  void _retry() {
    setState(() => _error = null);
    _send();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    if (error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(error, style: const TextStyle(color: AppColors.error)),
        TextButton(onPressed: _retry, child: const Text('다시 시도')),
      ],
    );
  }
}

/// 맨 아래 버튼: 인수, 출발.
class _BottomActions extends ConsumerStatefulWidget {
  const _BottomActions({required this.stop});

  final Stop stop;

  @override
  ConsumerState<_BottomActions> createState() => _BottomActionsState();
}

class _BottomActionsState extends ConsumerState<_BottomActions> {
  bool _loading = false;
  String? _error;

  Future<void> _depart() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(shiftRepositoryProvider)
          .depart(stopId: widget.stop.id, departedAt: DateTime.now());
      if (!mounted) return;
      ref.invalidate(shiftProgressProvider);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.hasCode('stop_already_departed')) {
        ref.invalidate(shiftProgressProvider);
        return;
      }
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 눌러 주세요.';
    }
    if (error.hasCode('depart_in_future')) {
      return '폰 시계가 맞지 않습니다. 설정에서 자동 시간을 켜 주세요.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null) ...[
            Text(
              error,
              style: const TextStyle(fontSize: 14, color: AppColors.error),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              const Expanded(
                child: SecondaryButton(label: '인수', onPressed: null),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: _loading ? '출발 중…' : '출발',
                  onPressed: _loading ? null : _depart,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
