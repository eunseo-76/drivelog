import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/settings_tile.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/confirm_logout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 기사 설정(설계서 27).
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
            SettingsTile(label: '내 기록', onTap: () => context.push('/records')),
            SettingsTile(
              label: '비밀번호 변경',
              onTap: () => context.push('/password'),
            ),
            const SettingsTile(label: '관리자에게 문의', trailing: '전화'),
            SettingsTile(
              label: '로그아웃',
              showChevron: false,
              onTap: () => confirmLogout(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
