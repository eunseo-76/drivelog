import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/number_stepper.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:drivelog/core/widgets/secondary_button.dart';
import 'package:drivelog/core/widgets/settings_button.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/cargo/cargo_repository.dart';
import 'package:drivelog/features/cargo/loaded_cargo_tile.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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

enum _Panel { main, arrive, fix }

class _HomeBody extends ConsumerStatefulWidget {
  const _HomeBody({required this.progress});

  final ShiftProgress progress;

  @override
  ConsumerState<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends ConsumerState<_HomeBody> {
  _Panel _panel = _Panel.main;

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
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
          child: switch (_panel) {
            _Panel.main => _MainArea(
              progress: progress,
              places: places,
              onArrive: () => setState(() => _panel = _Panel.arrive),
              onFix: () => setState(() => _panel = _Panel.fix),
            ),
            _Panel.arrive => _PlacePicker(
              shift: progress.shift,
              places: places,
              onClose: () => setState(() => _panel = _Panel.main),
            ),
            _Panel.fix => _PlacePicker(
              shift: progress.shift,
              places: places,
              fixing: progress.lastStop,
              onClose: () => setState(() => _panel = _Panel.main),
            ),
          },
        ),
      ],
    );
  }
}

/// 평소 화면: 상태 카드와 아래 버튼(인수·출발 / 도착).
class _MainArea extends StatelessWidget {
  const _MainArea({
    required this.progress,
    required this.places,
    required this.onArrive,
    required this.onFix,
  });

  final ShiftProgress progress;
  final List<Place> places;
  final VoidCallback onArrive;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final stop = progress.lastStop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatusCard(progress: progress, places: places, onFix: onFix),
                if (stop != null && stop.departedAt == null)
                  _RecordedHere(stop: stop),
                _LoadedCargos(
                  openStop: stop != null && stop.departedAt == null
                      ? stop
                      : null,
                ),
              ],
            ),
          ),
        ),
        if (stop != null && stop.departedAt == null)
          _BottomActions(stop: stop)
        else if (stop != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: PrimaryButton(label: '도착', onPressed: onArrive),
          ),
      ],
    );
  }
}

/// 도착 장소 고르기(설계서 05). 고르면 바로 기록한다.
/// [fixing]이 있으면 그 정차의 장소를 고치거나 도착을 취소한다(여기가 아닙니다).
class _PlacePicker extends ConsumerStatefulWidget {
  const _PlacePicker({
    required this.shift,
    required this.places,
    required this.onClose,
    this.fixing,
  });

  final Shift shift;
  final List<Place> places;
  final VoidCallback onClose;
  final Stop? fixing;

  @override
  ConsumerState<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends ConsumerState<_PlacePicker> {
  final _stopId = const Uuid().v4();
  final _arrivedAt = DateTime.now();
  bool _loading = false;
  String? _error;

  Future<void> _pick(Place place) {
    final repository = ref.read(shiftRepositoryProvider);
    final fixing = widget.fixing;
    return _run(
      () => fixing == null
          ? repository.arrive(
              id: _stopId,
              shiftId: widget.shift.id,
              placeId: place.id,
              arriveSource: 'manual',
              arrivedAt: _arrivedAt,
            )
          : repository.changeStopPlace(stop: fixing, placeId: place.id),
    );
  }

  Future<void> _cancelArrival() {
    final repository = ref.read(shiftRepositoryProvider);
    return _run(() => repository.deleteStop(widget.fixing!));
  }

  /// 요청을 보내고, 새 상태를 받은 뒤 닫는다. 실패하면 안내 문구.
  Future<void> _run(Future<Object?> Function() request) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      try {
        await request();
      } on ApiError catch (e) {
        // 이미 지워진 정차를 다시 지우려 한 것: 원하던 결과
        if (e.statusCode != 404) rethrow;
      }
      ref.invalidate(shiftProgressProvider);
      await ref.read(shiftProgressProvider.future);
      if (!mounted) return;
      widget.onClose();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.hasCode('version_conflict')) ref.invalidate(shiftProgressProvider);
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 골라 주세요.';
    }
    if (error.hasCode('version_conflict')) {
      return '다른 곳에서 고친 기록입니다. 다시 확인해 주세요.';
    }
    if (error.hasCode('stop_has_cargo_events')) {
      return '이 장소에서 한 인수·인계가 있어 바꿀 수 없습니다. 그 기록을 먼저 취소해 주세요.';
    }
    if (error.hasCode('base_change_not_allowed')) {
      return '기지와 다른 장소 사이로는 바꿀 수 없습니다. 관리자에게 문의하세요.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final fixing = widget.fixing;
    final others = widget.places
        .where((p) => !p.isBase && p.id != fixing?.placeId)
        .toList();
    final bases = widget.places.where((p) => p.isBase).toList();
    final onPick = _loading ? null : _pick;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  fixing == null ? '도착 장소' : '어디에 도착했나요?',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _PlaceGroup(title: '자주 가는 곳', places: others, onPick: onPick),
                const SizedBox(height: 18),
                if (fixing == null)
                  _PlaceGroup(title: '기지', places: bases, onPick: onPick)
                else ...[
                  const Text(
                    '아직 이동 중이라면',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: _loading ? null : _cancelArrival,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      child: const Text('도착 기록 지우기'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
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
              SecondaryButton(
                label: '취소',
                onPressed: _loading ? null : widget.onClose,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 장소 버튼 묶음. 회색 작은 제목 + 2열.
class _PlaceGroup extends StatelessWidget {
  const _PlaceGroup({
    required this.title,
    required this.places,
    required this.onPick,
  });

  final String title;
  final List<Place> places;
  final ValueChanged<Place>? onPick;

  @override
  Widget build(BuildContext context) {
    final onPick = this.onPick;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 52,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: places.length,
          itemBuilder: (context, index) {
            final place = places[index];
            return OutlinedButton(
              onPressed: onPick == null ? null : () => onPick(place),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              child: Text(place.label),
            );
          },
        ),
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
                // 설정 화면(27)이 생기기 전까지 임시로 내 기록으로 간다
                SettingsButton(onPressed: () => context.push('/records')),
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
                  onPressed: () => context.push('/shift/end'),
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
  const _StatusCard({
    required this.progress,
    required this.places,
    required this.onFix,
  });

  final ShiftProgress progress;
  final List<Place> places;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final stop = progress.lastStop;
    if (stop == null) return _BaseStopRecovery(shift: progress.shift);
    final place = places.where((p) => p.id == stop.placeId).firstOrNull;
    final arrivedAt = formatTime(stop.arrivedAt);

    final String label;
    String? suffix;
    String? detail;
    var canFix = false;
    var canCancel = false;
    if (stop.departedAt != null) {
      label = '이동 중';
      suffix = '에서 출발';
    } else if (place?.isBase ?? false) {
      label = '기지에 있음';
      final isShiftStart = stop.arrivedAt.isAtSameMomentAs(
        progress.shift.startedAt,
      );
      detail = isShiftStart ? '$arrivedAt 근무 시작' : '$arrivedAt 도착';
      canCancel = isShiftStart && progress.runs.isEmpty;
    } else {
      label = '도착함';
      detail = '$arrivedAt 도착';
      canFix = true;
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
          Row(
            children: [
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                ),
              ),
              if (canFix) ...[
                const SizedBox(width: 10),
                _PillButton(label: '여기가 아닙니다', onPressed: onFix),
              ],
              if (canCancel) ...[
                const SizedBox(width: 10),
                _CancelShiftButton(shift: progress.shift),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// 근무 시작 취소(ADR 0010). 이 근무에 인수·인계가 없을 때만 보인다.
class _CancelShiftButton extends ConsumerStatefulWidget {
  const _CancelShiftButton({required this.shift});

  final Shift shift;

  @override
  ConsumerState<_CancelShiftButton> createState() => _CancelShiftButtonState();
}

class _CancelShiftButtonState extends ConsumerState<_CancelShiftButton> {
  bool _loading = false;

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('근무 시작을 취소할까요?'),
        content: const Text('이 근무 기록이 지워집니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('아니요'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('근무 시작 취소'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _loading = true);
    try {
      try {
        await ref.read(shiftRepositoryProvider).cancel(widget.shift);
      } on ApiError catch (e) {
        // 이미 취소된 근무: 원하던 결과
        if (e.statusCode != 404) rethrow;
      }
      ref.invalidate(vehiclesProvider);
      ref.invalidate(currentShiftProvider);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.kind != ApiErrorKind.network) {
        ref.invalidate(shiftProgressProvider);
        refreshCargos(ref);
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_messageFor(e))));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 눌러 주세요.';
    }
    if (error.hasCode('shift_has_records')) {
      return '이미 기록이 있어 취소할 수 없습니다.';
    }
    if (error.hasCode('version_conflict')) {
      return '다른 곳에서 고친 기록입니다. 다시 확인해 주세요.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final cargos = ref.watch(shiftCargosProvider).value;
    if (cargos == null || cargos.isNotEmpty) return const SizedBox.shrink();
    return _PillButton(
      label: _loading ? '취소 중…' : '근무 시작 취소',
      onPressed: _loading ? null : _cancel,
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
              Expanded(
                child: SecondaryButton(
                  label: '인수',
                  onPressed: () => context.push('/shift/pickup'),
                ),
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

/// 작은 둥근 회색 버튼(여기가 아닙니다 등).
class _PillButton extends StatelessWidget {
  const _PillButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.fill,
        foregroundColor: AppColors.textPrimary,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 13),
      ),
      child: Text(label),
    );
  }
}

/// 실린 물건. 도착해 있으면 '여기서 내릴 물건'과 '그 밖에'로 나누고 인계 버튼을 붙인다.
class _LoadedCargos extends ConsumerWidget {
  const _LoadedCargos({required this.openStop});

  final Stop? openStop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cargos = ref.watch(loadedCargosProvider).value ?? const <Cargo>[];
    if (cargos.isEmpty) return const SizedBox.shrink();

    Widget tile(Cargo cargo, {bool? planned}) {
      final stop = openStop;
      return Padding(
        key: ValueKey(cargo.id),
        padding: const EdgeInsets.only(top: 8),
        child: LoadedCargoTile(
          cargo: cargo,
          footer: stop == null || planned == null
              ? null
              : _DropOffActions(cargo: cargo, stop: stop, planned: planned),
          highlighted: planned ?? false,
        ),
      );
    }

    final stop = openStop;
    if (stop == null) {
      return _CargoSection(
        title: '실린 물건 ${cargos.length}건',
        children: [for (final cargo in cargos) tile(cargo)],
      );
    }
    final here = cargos.where((c) => c.destinationId == stop.placeId).toList();
    final others = cargos
        .where((c) => c.destinationId != stop.placeId)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (here.isNotEmpty)
          _CargoSection(
            title: '여기서 내릴 물건 ${here.length}건',
            children: [for (final cargo in here) tile(cargo, planned: true)],
          ),
        if (others.isNotEmpty)
          _CargoSection(
            title: here.isEmpty
                ? '실린 물건 ${others.length}건'
                : '그 밖에 실린 물건 ${others.length}건',
            children: [for (final cargo in others) tile(cargo, planned: false)],
          ),
      ],
    );
  }
}

class _CargoSection extends StatelessWidget {
  const _CargoSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// 물건 카드 아래 인계 버튼. 계획된 목적지면 전체 인계 + 일부, 아니면 여기서 인계.
class _DropOffActions extends ConsumerStatefulWidget {
  const _DropOffActions({
    required this.cargo,
    required this.stop,
    required this.planned,
  });

  final Cargo cargo;
  final Stop stop;
  final bool planned;

  @override
  ConsumerState<_DropOffActions> createState() => _DropOffActionsState();
}

class _DropOffActionsState extends ConsumerState<_DropOffActions> {
  String _eventId = const Uuid().v4();
  DateTime? _recordedAt;
  bool _loading = false;
  String? _error;

  /// 인계를 보낸다. [amount]가 남은 양보다 적으면 일부 인계, 아니면 전체 인계.
  Future<void> _send([int? amount]) async {
    final cargo = widget.cargo;
    final partial = amount != null && amount < (cargo.remaining ?? 0);
    final byLot = cargo.lotCount != null;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(cargoRepositoryProvider)
          .dropOff(
            id: _eventId,
            cargoId: cargo.id,
            stopId: widget.stop.id,
            kind: partial ? 'partial_dropoff' : 'dropoff',
            lotCount: partial && byLot ? amount : null,
            qty: partial && !byLot ? amount : null,
            recordedAt: _recordedAt ??= DateTime.now(),
          );
      // 일부 인계는 같은 카드에서 또 할 수 있으므로 다음 기록은 새 id
      _eventId = const Uuid().v4();
      _recordedAt = null;
      refreshCargos(ref);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.hasCode('cargo_already_dropped')) {
        refreshCargos(ref);
        return;
      }
      final changed =
          e.hasCode('partial_exceeds_lot') || e.hasCode('partial_exceeds_qty');
      if (changed) refreshCargos(ref);
      setState(
        () => _error = e.kind == ApiErrorKind.network
            ? '서버에 연결할 수 없습니다. 다시 눌러 주세요.'
            : changed
            ? '남은 양이 바뀌었습니다. 다시 확인해 주세요.'
            : '잠시 후 다시 시도해 주세요.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 일부 인계를 한 적이 있는지
  bool get _partlyDropped {
    final cargo = widget.cargo;
    final total = cargo.lotCount ?? cargo.qty;
    final remaining = cargo.remaining;
    return total != null && remaining != null && remaining < total;
  }

  Future<void> _openPartial(int remaining) async {
    final cargo = widget.cargo;
    final itemType = (ref.read(itemTypesProvider).value ?? const <ItemType>[])
        .where((i) => i.id == cargo.itemTypeId)
        .firstOrNull;
    final process = (ref.read(processesProvider).value ?? const <Process>[])
        .where((p) => p.id == cargo.processId)
        .firstOrNull;
    final amount = await showModalBottomSheet<int>(
      context: context,
      builder: (_) => _PartialSheet(
        name: process?.name ?? itemType?.name ?? '',
        unit: cargo.lotCount != null ? 'LOT' : itemType?.unit ?? '',
        remaining: remaining,
      ),
    );
    if (amount == null || !mounted) return;
    await _send(amount);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final onDrop = _loading ? null : _send;
    final remaining = widget.cargo.remaining ?? 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          Text(
            error,
            style: const TextStyle(fontSize: 13, color: AppColors.error),
          ),
          const SizedBox(height: 6),
        ],
        if (widget.planned)
          Row(
            children: [
              Expanded(
                flex: 2,
                child: PrimaryButton(
                  label: _partlyDropped ? '나머지 인계' : '전체 인계',
                  height: 52,
                  onPressed: onDrop,
                ),
              ),
              if (remaining >= 2) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: SecondaryButton(
                    label: '일부',
                    height: 52,
                    onPressed: _loading ? null : () => _openPartial(remaining),
                  ),
                ),
              ],
            ],
          )
        else
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: onDrop,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.background,
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('여기서 인계'),
            ),
          ),
      ],
    );
  }
}

/// 이 정차에서 한 인수·인계(설계서 07). 잘못 기록했으면 여기서 취소한다.
class _RecordedHere extends ConsumerWidget {
  const _RecordedHere({required this.stop});

  final Stop stop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cargos = ref.watch(shiftCargosProvider).value ?? const <Cargo>[];
    final customers = ref.watch(customersProvider).value ?? const <Customer>[];
    final itemTypes = ref.watch(itemTypesProvider).value ?? const <ItemType>[];
    final processes = ref.watch(processesProvider).value ?? const <Process>[];
    final records = [
      for (final cargo in cargos)
        for (final event in cargo.events)
          if (event.stopId == stop.id) (cargo: cargo, event: event),
    ]..sort((a, b) => a.event.recordedAt.compareTo(b.event.recordedAt));
    if (records.isEmpty) return const SizedBox.shrink();

    return _CargoSection(
      title: '이 장소에서 기록함 ${records.length}건',
      children: [
        for (final (:cargo, :event) in records)
          _RecordRow(
            key: ValueKey(event.id),
            cargo: cargo,
            event: event,
            customer: customers
                .where((c) => c.id == cargo.customerId)
                .firstOrNull,
            title: _recordTitle(
              cargo,
              event,
              itemTypes.where((i) => i.id == cargo.itemTypeId).firstOrNull,
              processes.where((p) => p.id == cargo.processId).firstOrNull,
            ),
          ),
      ],
    );
  }
}

/// 기록 한 줄: 종류 꼬리표, 고객사, 물건, 취소.
class _RecordRow extends ConsumerStatefulWidget {
  const _RecordRow({
    super.key,
    required this.cargo,
    required this.event,
    required this.customer,
    required this.title,
  });

  final Cargo cargo;
  final CargoEvent event;
  final Customer? customer;
  final String title;

  @override
  ConsumerState<_RecordRow> createState() => _RecordRowState();
}

class _RecordRowState extends ConsumerState<_RecordRow> {
  bool _loading = false;
  String? _error;

  Future<void> _cancel() async {
    final event = widget.event;
    final kindLabel = _kindLabel(event.kind);
    final hasDropOff = widget.cargo.events.any((e) => !e.isPickup);
    final message = event.isPickup
        ? hasDropOff
              ? '이 물건의 인계 기록도 함께 지워집니다.'
              : '이 물건은 없던 것이 됩니다.'
        : '이 물건은 다시 실린 물건이 됩니다.';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${widget.title} $kindLabel을 취소할까요?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('아니요'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('$kindLabel 취소'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    final repository = ref.read(cargoRepositoryProvider);
    try {
      try {
        if (event.isPickup) {
          await repository.cancelPickUp(widget.cargo);
        } else {
          await repository.cancelDropOff(event);
        }
      } on ApiError catch (e) {
        // 이미 지워진 기록: 원하던 결과
        if (e.statusCode != 404) rethrow;
      }
      refreshCargos(ref);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.hasCode('version_conflict')) refreshCargos(ref);
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다. 다시 눌러 주세요.';
    }
    if (error.hasCode('version_conflict')) {
      return '다른 곳에서 고친 기록입니다. 다시 확인해 주세요.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final customer = widget.customer;
    final tag = event.isPickup ? AppColors.pickupTag : AppColors.dropoffTag;
    final error = _error;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: tag.bg,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  child: Text(
                    _kindLabel(event.kind),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tag.text,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (customer != null) ...[
                CustomerChip(label: customer.shortName, color: customer.color),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: _loading ? null : _cancel,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  textStyle: const TextStyle(
                    fontSize: 14,
                    decoration: TextDecoration.underline,
                  ),
                ),
                child: Text(_loading ? '취소 중…' : '취소'),
              ),
            ],
          ),
          if (error != null)
            Text(
              error,
              style: const TextStyle(fontSize: 13, color: AppColors.error),
            ),
        ],
      ),
    );
  }
}

String _kindLabel(String kind) => switch (kind) {
  'pickup' => '인수',
  'partial_dropoff' => '일부 인계',
  _ => '인계',
};

/// 일부 인계 수 고르기. 고른 수를 돌려준다.
class _PartialSheet extends StatefulWidget {
  const _PartialSheet({
    required this.name,
    required this.unit,
    required this.remaining,
  });

  final String name;
  final String unit;
  final int remaining;

  @override
  State<_PartialSheet> createState() => _PartialSheetState();
}

class _PartialSheetState extends State<_PartialSheet> {
  int _value = 1;

  @override
  Widget build(BuildContext context) {
    final all = _value == widget.remaining;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.name} 몇 ${widget.unit} 내리나요?',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '남은 ${_amount(widget.remaining, widget.unit)}',
              style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            NumberStepper(
              value: _value,
              max: widget.remaining,
              onChanged: (value) => setState(() => _value = value ?? 1),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: all ? '전부 인계' : '${_amount(_value, widget.unit)} 인계',
              onPressed: () => Navigator.pop(context, _value),
            ),
          ],
        ),
      ),
    );
  }
}

/// 4 LOT, 2종처럼 단위를 붙인다.
String _amount(int n, String unit) => unit == 'LOT' ? '$n LOT' : '$n$unit';

/// 기록 제목. 일부 인계는 내린 양, 그 밖에는 물건 전체.
String _recordTitle(
  Cargo cargo,
  CargoEvent event,
  ItemType? itemType,
  Process? process,
) {
  final name = process?.name ?? itemType?.name ?? '';
  final unit = cargo.lotCount != null ? 'LOT' : itemType?.unit ?? '';
  if (event.kind == 'partial_dropoff') {
    final amount = event.lotCount ?? event.qty;
    if (amount != null) return '$name ${_amount(amount, unit)}';
  }
  final partials = cargo.events.where((e) => e.kind == 'partial_dropoff');
  final total = cargo.lotCount ?? cargo.qty;
  if (event.kind == 'dropoff' && partials.isNotEmpty && total != null) {
    final done = partials.fold(0, (sum, e) => sum + (e.lotCount ?? e.qty ?? 0));
    return '$name 나머지 ${_amount(total - done, unit)}';
  }
  return cargoTitle(cargo, itemType, process, showRemaining: false);
}
