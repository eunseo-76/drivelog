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
            const SettingsTile(label: '거래처'),
            const SettingsTile(label: '품목 · 단위'),
            const SettingsTile(label: '고객사'),
            const SettingsTile(label: '차량'),
            const SettingsSection(title: '관리자'),
            const SettingsTile(label: '수정 이력', subtitle: '기록 수정·삭제 전체 · 감사용'),
          ],
          const SettingsSection(title: '내 계정'),
          SettingsTile(
            label: '내 정보 · 비밀번호 변경',
            subtitle: user == null ? null : '${user.name} · ${user.username}',
            onTap: () => context.push('/password'),
          ),
          // 계정 고르기·PIN(#28) 전까지 임시
          SettingsTile(
            label: '다른 계정으로 로그인',
            onTap: () => context.push('/login'),
          ),
          SettingsTile(label: '로그아웃', onTap: () => confirmLogout(context, ref)),
        ],
      ),
    );
  }
}
