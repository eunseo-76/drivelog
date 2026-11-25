import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/pin_entry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// PIN 만들기(설계서 42). 저장하면 router가 첫 화면으로 옮긴다.
class PinCreateScreen extends ConsumerStatefulWidget {
  const PinCreateScreen({super.key});

  @override
  ConsumerState<PinCreateScreen> createState() => _PinCreateScreenState();
}

class _PinCreateScreenState extends ConsumerState<PinCreateScreen> {
  String? _first;
  bool _mismatch = false;

  Future<void> _onCompleted(String pin) async {
    final first = _first;
    if (first == null) {
      setState(() {
        _first = pin;
        _mismatch = false;
      });
      return;
    }
    if (pin != first) {
      setState(() {
        _first = null;
        _mismatch = true;
      });
      return;
    }
    final account = ref.read(currentAccountProvider);
    if (account == null) return;
    await ref.read(accountsProvider.notifier).setPin(account, pin);
  }

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(currentAccountProvider)?.user.name ?? '';
    final confirming = _first != null;
    return Scaffold(
      body: SafeArea(
        child: PinEntryView(
          key: ValueKey(confirming),
          title: confirming ? '한 번 더 입력' : 'PIN 만들기',
          guide: confirming
              ? '확인을 위해 같은 PIN을 한 번 더'
              : '$name · 이 폰에서 계정을 열 때 쓸\n숫자 4자리',
          message: _mismatch ? 'PIN이 다릅니다. 처음부터 다시 입력하세요' : null,
          isError: _mismatch,
          onCompleted: _onCompleted,
        ),
      ),
    );
  }
}
