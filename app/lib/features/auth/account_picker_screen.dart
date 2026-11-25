import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/name_avatar.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 계정 고르기(설계서 43). 이 폰에 로그인해 둔 계정 중 쓸 계정을 고른다.
class AccountPickerScreen extends ConsumerWidget {
  const AccountPickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).value ?? const [];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 64, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '두발',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                '누구로 시작할까요?',
                style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 28),
              const Divider(height: 1, color: AppColors.divider),
              Expanded(
                child: ListView(
                  children: [
                    for (final account in accounts)
                      _AccountRow(account: account),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.push('/login'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                child: const Text('+ 다른 계정 추가'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 계정 한 줄. 잠긴 계정은 비밀번호로 다시 로그인으로 간다.
class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.account});

  final SavedAccount account;

  String get _caption {
    if (account.isLocked) return '잠김 · 비밀번호로 로그인';
    final user = account.user;
    if (user.isAdmin) return '대표';
    if (user.isViewer) return '뷰어';
    return '기사';
  }

  void _open(BuildContext context) {
    final id = account.user.id;
    if (account.isLocked) {
      context.push('/login?user=$id&reason=locked');
    } else {
      context.push('/unlock/$id');
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          spacing: 14,
          children: [
            NameAvatar(name: account.user.name),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    account.user.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _caption,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              '›',
              style: TextStyle(fontSize: 18, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
