import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 기사 설정(설계서 27). 지금은 내 기록만 열린다.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAccountProvider)?.user;
    final name = user?.name ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: SafeArea(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      name.isEmpty ? '' : name.characters.first,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textOnPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '아이디 ${user?.username ?? ''}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.divider),
            _SettingsItem(label: '내 기록', onTap: () => context.push('/records')),
            const _SettingsItem(label: '비밀번호 변경'),
            const _SettingsItem(label: '관리자에게 문의', trailing: '전화'),
            const _SettingsItem(label: '로그아웃', showChevron: false),
          ],
        ),
      ),
    );
  }
}

/// 설정 한 줄. [onTap]이 없으면 회색으로 눌리지 않는다.
class _SettingsItem extends StatelessWidget {
  const _SettingsItem({
    required this.label,
    this.onTap,
    this.trailing,
    this.showChevron = true,
  });

  final String label;
  final VoidCallback? onTap;
  final String? trailing;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? AppColors.textMuted : AppColors.textPrimary;
    return ListTile(
      onTap: onTap,
      enabled: onTap != null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Text(label, style: TextStyle(fontSize: 16, color: color)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing case final text?)
            Text(text, style: TextStyle(fontSize: 14, color: color)),
          if (showChevron) Icon(Icons.chevron_right, color: color),
        ],
      ),
    );
  }
}
