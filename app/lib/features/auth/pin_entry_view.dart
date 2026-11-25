import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/pin_dots.dart';
import 'package:drivelog/core/widgets/pin_pad.dart';
import 'package:flutter/material.dart';

/// PIN 자리 수(ADR 0005)
const pinLength = 4;

/// PIN 화면 공통 틀(설계서 42·44·46): 안내 → 동그라미 → 메시지 → 숫자 패드 → 아래 링크.
/// 4자리가 차면 [onCompleted]를 부르고 입력을 비운다.
class PinEntryView extends StatefulWidget {
  const PinEntryView({
    super.key,
    this.top,
    required this.title,
    required this.guide,
    this.message,
    this.isError = false,
    this.footer,
    required this.onCompleted,
  });

  /// 제목 위 칸. 예: 이름 첫 글자 동그라미
  final Widget? top;
  final String title;
  final String guide;

  /// 동그라미 아래 한 줄. [isError]면 빨간 글씨, 다시 누르기 시작하면 사라진다.
  final String? message;
  final bool isError;

  /// 숫자 패드 아래. 예: PIN을 잊었어요 · 계정 바꾸기
  final Widget? footer;
  final Future<void> Function(String pin) onCompleted;

  @override
  State<PinEntryView> createState() => _PinEntryViewState();
}

class _PinEntryViewState extends State<PinEntryView> {
  String _pin = '';
  bool _busy = false;

  bool get _showError => widget.isError && _pin.isEmpty;

  Future<void> _add(String digit) async {
    if (_busy || _pin.length >= pinLength) return;
    setState(() => _pin += digit);
    if (_pin.length < pinLength) return;
    _busy = true;
    try {
      await widget.onCompleted(_pin);
    } finally {
      _busy = false;
      if (mounted) setState(() => _pin = '');
    }
  }

  void _delete() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: _guide()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: PinPad(onDigit: _add, onDelete: _delete),
        ),
        ?widget.footer,
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _guide() {
    final message = widget.message;
    final showMessage = message != null && (!widget.isError || _showError);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 14,
        children: [
          ?widget.top,
          Text(
            widget.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(
            widget.guide,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          PinDots(length: pinLength, filled: _pin.length, error: _showError),
          SizedBox(
            height: 20,
            child: showMessage
                ? Text(
                    message,
                    style: TextStyle(
                      fontSize: 14,
                      color: _showError
                          ? AppColors.error
                          : AppColors.textSecondary,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
