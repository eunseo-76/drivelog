import 'package:drivelog/features/logbook/shift_runs_view.dart';
import 'package:flutter/material.dart';

/// 근무 하나의 회차 목록. 월별에서 근무를 누르면 온다.
class ShiftRunsScreen extends StatelessWidget {
  const ShiftRunsScreen({super.key, required this.shiftId});

  final String shiftId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('근무 기록')),
      body: SafeArea(child: ShiftRunsView(shiftId: shiftId)),
    );
  }
}
