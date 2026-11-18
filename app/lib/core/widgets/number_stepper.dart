import 'dart:async';

import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// − 숫자 + . 꾹 누르면 연속으로 바뀐다. 값이 없으면 '—'.
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 30,
    this.allowEmpty = false,
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final int min;
  final int max;
  final bool allowEmpty;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  Timer? _repeat;

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _step(int delta) {
    final value = widget.value;
    int? next;
    if (value == null) {
      next = delta > 0 ? widget.min : null;
    } else if (value + delta < widget.min) {
      next = widget.allowEmpty ? null : widget.min;
    } else {
      next = (value + delta).clamp(widget.min, widget.max);
    }
    if (next != value) widget.onChanged(next);
  }

  void _startRepeat(int delta) {
    _repeat = Timer.periodic(
      const Duration(milliseconds: 120),
      (_) => _step(delta),
    );
  }

  void _stopRepeat() {
    _repeat?.cancel();
    _repeat = null;
  }

  Widget _button(IconData icon, int delta) {
    return GestureDetector(
      onTap: () => _step(delta),
      onLongPressStart: (_) => _startRepeat(delta),
      onLongPressEnd: (_) => _stopRepeat(),
      onLongPressCancel: _stopRepeat,
      child: Container(
        width: 56,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.fill,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _button(Icons.remove, -1),
        SizedBox(
          width: 72,
          child: Text(
            widget.value?.toString() ?? '—',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
        ),
        _button(Icons.add, 1),
      ],
    );
  }
}
