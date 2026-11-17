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
}

final accountsProvider =
    AsyncNotifierProvider<AccountsNotifier, List<SavedAccount>>(
      AccountsNotifier.new,
    );
