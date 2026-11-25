import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/confirm_dialog.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 계정 고르기(설계서 43). 잠겼을 때, 또는 설정의 계정 바꾸기로 연다.
/// 계정 바꾸기로 열면 지금 계정은 그대로 열려 있고, 뒤로 가면 돌아간다.
class AccountPickerScreen extends ConsumerWidget {
  const AccountPickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value ?? const [];
    final current = ref.watch(currentAccountProvider);
    final switching = current != null;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: switching),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          children: [
            const Text(
              '두발',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              '로그인할 계정을 선택해 주세요',
              style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 28),
            for (final account in accounts) ...[
              _AccountCard(
                account: account,
                isCurrent: account.user.id == current?.user.id,
              ),
              const SizedBox(height: 10),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push('/login'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  textStyle: const TextStyle(fontSize: 15),
                ),
                child: const Text('+ 다른 계정 추가'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 계정 카드. 누르면 PIN 입력, ⋮에서 이 폰에서 지우기.
class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.account, required this.isCurrent});

  final SavedAccount account;

  /// 계정 바꾸기로 열었을 때 지금 쓰는 계정. 누르면 PIN 없이 돌아간다.
  final bool isCurrent;

  void _open(BuildContext context) {
    final id = account.user.id;
    if (isCurrent) {
      context.pop();
    } else if (account.isLocked) {
      context.push('/login?user=$id&reason=locked');
    } else {
      context.push('/unlock/$id');
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: '이 폰에서 지울까요?',
      message: '${account.user.name} 계정이 이 폰에서 지워집니다. 다시 쓰려면 비밀번호로 로그인해야 합니다.',
      confirmLabel: '지우기',
    );
    if (!ok || !context.mounted) return;
    // 지금 계정을 지우면 잠긴다. router의 '계정이 하나면 바로 PIN 입력'은 앱을 켤 때·근무 종료용이라,
    // 먼저 ← 없는 계정 고르기로 바꿔 두어 남은 계정이 하나여도 여기 머문다.
    if (isCurrent) context.go('/accounts');
    await ref.read(authRepositoryProvider).removeFromPhone(account);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const shape = RoundedRectangleBorder(
      side: BorderSide(color: AppColors.borderSoft),
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    return Material(
      shape: shape,
      color: AppColors.background,
      child: InkWell(
        customBorder: shape,
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.only(left: 18, right: 4),
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    account.user.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                PopupMenuButton<void>(
                  icon: const Icon(Icons.more_vert),
                  color: AppColors.background,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      onTap: () => _remove(context, ref),
                      child: const Text('이 폰에서 지우기'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
