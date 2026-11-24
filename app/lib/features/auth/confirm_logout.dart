import 'package:drivelog/core/widgets/confirm_dialog.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 확인 창을 띄우고, [로그아웃]을 누르면 지금 계정을 로그아웃한다. 기사·대표 설정 공용.
Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  final ok = await showConfirmDialog(
    context,
    title: '로그아웃할까요?',
    message: '이 폰에서 계정이 지워집니다. 다시 쓰려면 비밀번호로 로그인해야 합니다.',
    confirmLabel: '로그아웃',
  );
  if (ok) await ref.read(authRepositoryProvider).logout();
}
