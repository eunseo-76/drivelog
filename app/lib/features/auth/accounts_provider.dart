import 'package:drivelog/features/auth/account_store.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:drivelog/features/auth/pin_hash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// PIN을 이만큼 틀리면 비밀번호로 다시 로그인해야 한다(ADR 0005).
const maxPinFails = 5;

/// PIN 확인 결과
sealed class PinResult {
  const PinResult();
}

class PinOk extends PinResult {
  const PinOk();
}

class PinWrong extends PinResult {
  const PinWrong(this.remaining);

  /// 잠기기 전까지 남은 횟수
  final int remaining;
}

/// 토큰을 버렸다. 비밀번호로 다시 로그인해야 함.
class PinLocked extends PinResult {
  const PinLocked();
}

/// 이 폰에 저장된 계정 목록. 앱 시작 때 한 번 읽고, 바뀔 때마다 알린다.
class AccountsNotifier extends AsyncNotifier<List<SavedAccount>> {
  @override
  Future<List<SavedAccount>> build() {
    return ref.watch(accountStoreProvider).readAll();
  }

  Future<void> save(SavedAccount account) async {
    final store = ref.read(accountStoreProvider);
    await store.save(account);
    final accounts = await store.readAll();
    if (!ref.mounted) return;
    state = AsyncData(accounts);
  }

  /// PIN을 새로 정한다. 틀린 횟수는 0으로.
  Future<void> setPin(SavedAccount account, String pin) {
    return save(account.copyWith(pin: PinHash.create(pin), pinFails: 0));
  }

  /// PIN을 확인한다. 틀린 횟수는 바로 저장해서 앱을 다시 켜도 이어진다.
  /// [maxPinFails]번째로 틀리면 토큰과 PIN을 버려 잠근다.
  Future<PinResult> checkPin(SavedAccount account, String pin) async {
    if (account.pin?.matches(pin) ?? false) {
      if (account.pinFails > 0) await save(account.copyWith(pinFails: 0));
      return const PinOk();
    }
    final fails = account.pinFails + 1;
    if (fails >= maxPinFails) {
      await save(account.locked());
      return const PinLocked();
    }
    await save(account.copyWith(pinFails: fails));
    return PinWrong(maxPinFails - fails);
  }

  /// 이 폰에서 계정을 지운다. 로그아웃, 퇴사(401) 때.
  Future<void> remove(String userId) async {
    final store = ref.read(accountStoreProvider);
    await store.remove(userId);
    final accounts = await store.readAll();
    if (!ref.mounted) return;
    state = AsyncData(accounts);
  }
}

final accountsProvider =
    AsyncNotifierProvider<AccountsNotifier, List<SavedAccount>>(
      AccountsNotifier.new,
    );

/// TODO: 나중에 바꿀 것.
/// 지금 쓰는 계정. 요청에 이 계정의 토큰을 붙인다.
class CurrentAccountNotifier extends Notifier<SavedAccount?> {
  @override
  SavedAccount? build() {
    // PIN 화면 생기기 전까지 마지막으로 로그인 한 계정 씀
    return ref.watch(accountsProvider).value?.lastOrNull;
  }

  /// 계정 고르기 + PIN 통과하면 부른다.
  void select(SavedAccount account) => state = account;
}

final currentAccountProvider =
    NotifierProvider<CurrentAccountNotifier, SavedAccount?>(
      CurrentAccountNotifier.new,
    );
