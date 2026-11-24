import 'package:drivelog/features/auth/account_store.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
