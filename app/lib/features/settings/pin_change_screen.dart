import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:drivelog/features/auth/pin_entry_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum _Step { current, next, confirm }

/// PIN 바꾸기(설계서 46). 현재 PIN → 새 PIN → 한 번 더.
class PinChangeScreen extends ConsumerStatefulWidget {
  const PinChangeScreen({super.key});

  @override
  ConsumerState<PinChangeScreen> createState() => _PinChangeScreenState();
}

class _PinChangeScreenState extends ConsumerState<PinChangeScreen> {
  _Step _step = _Step.current;
  String? _next;
  String? _error;

  Future<void> _onCompleted(String pin) async {
    final account = ref.read(currentAccountProvider);
    if (account == null) return;
    switch (_step) {
      case _Step.current:
        await _checkCurrent(pin);
      case _Step.next:
        setState(() {
          _next = pin;
          _error = null;
          _step = _Step.confirm;
        });
      case _Step.confirm:
        await _confirm(pin);
    }
  }

  Future<void> _checkCurrent(String pin) async {
    final account = ref.read(currentAccountProvider)!;
    final result = await ref.read(authRepositoryProvider).unlock(account, pin);
    if (!mounted) return;
    switch (result) {
      case PinOk():
        setState(() {
          _error = null;
          _step = _Step.next;
        });
      case PinWrong(:final remaining):
        setState(() => _error = 'PIN이 틀렸습니다 · $remaining번 남음');
      case PinLocked():
        context.go('/login?user=${account.user.id}&reason=locked');
    }
  }

  Future<void> _confirm(String pin) async {
    if (pin != _next) {
      setState(() {
        _next = null;
        _error = 'PIN이 다릅니다. 처음부터 다시 입력하세요';
        _step = _Step.next;
      });
      return;
    }
    final account = ref.read(currentAccountProvider)!;
    await ref.read(accountsProvider.notifier).setPin(account, pin);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('PIN을 바꿨습니다.')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final (title, guide) = switch (_step) {
      _Step.current => ('현재 PIN', '지금 쓰는 PIN 4자리'),
      _Step.next => ('새 PIN', '새로 쓸 숫자 4자리'),
      _Step.confirm => ('한 번 더 입력', '확인을 위해 같은 PIN을 한 번 더'),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('PIN 바꾸기')),
      body: SafeArea(
        child: PinEntryView(
          key: ValueKey(_step),
          title: title,
          guide: guide,
          message: _error,
          isError: _error != null,
          onCompleted: _onCompleted,
        ),
      ),
    );
  }
}
