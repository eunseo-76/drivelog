import 'package:drivelog/core/widgets/name_avatar.dart';
import 'package:drivelog/core/widgets/text_link.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:drivelog/features/auth/pin_entry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// PIN 입력(설계서 44). 맞으면 그 계정으로 바꾸고 첫 화면으로 간다.
class PinUnlockScreen extends ConsumerStatefulWidget {
  const PinUnlockScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<PinUnlockScreen> createState() => _PinUnlockScreenState();
}

class _PinUnlockScreenState extends ConsumerState<PinUnlockScreen> {
  String? _error;

  Future<void> _onCompleted(String pin) async {
    final accounts = ref.read(accountsProvider).value ?? const [];
    final account = accounts.where((a) => a.user.id == widget.userId);
    if (account.isEmpty) return;
    final result = await ref
        .read(authRepositoryProvider)
        .unlock(account.first, pin);
    if (!mounted) return;
    switch (result) {
      case PinOk():
        context.go('/landing');
      case PinWrong(:final remaining):
        setState(() => _error = 'PIN이 틀렸습니다 · $remaining번 남음');
      case PinLocked():
        context.go('/login?user=${widget.userId}&reason=locked');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const [];
    final account = accounts.where((a) => a.user.id == widget.userId);
    final name = account.firstOrNull?.user.name ?? '';
    return Scaffold(
      body: SafeArea(
        child: PinEntryView(
          top: NameAvatar(name: name, size: 56),
          title: name,
          guide: 'PIN 4자리를 입력하세요',
          message: _error,
          isError: _error != null,
          footer: _footer(accounts.length > 1),
          onCompleted: _onCompleted,
        ),
      ),
    );
  }

  Widget _footer(bool manyAccounts) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 20,
        children: [
          TextLink(
            label: 'PIN을 잊었어요',
            onTap: () =>
                context.push('/login?user=${widget.userId}&reason=forgot'),
          ),
          manyAccounts
              ? TextLink(label: '계정 바꾸기', onTap: _switchAccount)
              : TextLink(
                  label: '다른 계정 추가',
                  onTap: () => context.push('/login'),
                ),
        ],
      ),
    );
  }

  void _switchAccount() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/accounts');
    }
  }
}
