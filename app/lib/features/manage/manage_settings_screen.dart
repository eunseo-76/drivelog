import 'package:drivelog/core/widgets/settings_tile.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/confirm_logout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 대표 설정(설계서 28).
class ManageSettingsScreen extends ConsumerWidget {
  const ManageSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAccountProvider)?.user;
    final isAdmin = user?.isAdmin ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('설정'), automaticallyImplyLeading: false),
      body: ListView(
        children: [
          if (isAdmin) ...[
            const SettingsSection(title: '기준 정보'),
            SettingsTile(
              label: '거래처',
              onTap: () => context.push('/manage/places'),
            ),
            SettingsTile(
              label: '품목 · 단위',
              onTap: () => context.push('/manage/items'),
            ),
            SettingsTile(
              label: '고객사',
              onTap: () => context.push('/manage/customers'),
            ),
            SettingsTile(
              label: '차량',
              onTap: () => context.push('/manage/vehicles'),
            ),
            const SettingsSection(title: '관리자'),
            const SettingsTile(label: '수정 이력'),
          ],
          const SettingsSection(title: '내 계정'),
          SettingsTile(
            label: '내 정보 · 비밀번호 변경',
            onTap: () => context.push('/password'),
          ),
          SettingsTile(
            label: 'PIN 바꾸기',
            onTap: () => context.push('/pin/change'),
          ),
          SettingsTile(label: '계정 바꾸기', onTap: () => context.push('/accounts')),
          SettingsTile(label: '로그아웃', onTap: () => confirmLogout(context, ref)),
        ],
      ),
    );
  }
}
