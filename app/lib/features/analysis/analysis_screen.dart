import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_header.dart';
import 'package:drivelog/features/analysis/customer_tab.dart';
import 'package:drivelog/features/analysis/driver_tab.dart';
import 'package:drivelog/features/analysis/vehicle_tab.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 탭 하나: 이름 + 내용.
typedef _Tab = ({String label, Widget body});

const _customers = (label: '고객사', body: CustomerTab());
const _patterns = (label: '운행 패턴', body: _NotYet());
const _drivers = (label: '기사', body: DriverTab());
const _vehicles = (label: '차량', body: VehicleTab());

/// 분석(설계서 14~17). 위쪽 기간·차량·탭은 고정, 탭 내용만 스크롤. 뷰어는 기사 탭이 없다.
class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentAccountProvider)?.user;
    final tabs = <_Tab>[
      _customers,
      _patterns,
      if (user?.isAdmin ?? false) _drivers,
      _vehicles,
    ];
    final current = _tab < tabs.length ? _tab : 0;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '분석',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  const PeriodBar(),
                  const SizedBox(height: 10),
                  const VehiclePill(),
                  const SizedBox(height: 10),
                  UnderlineTabs(
                    labels: [for (final t in tabs) t.label],
                    current: current,
                    onSelect: (index) => setState(() => _tab = index),
                  ),
                ],
              ),
            ),
            Expanded(child: tabs[current].body),
          ],
        ),
      ),
    );
  }
}

/// 아직 만들지 않은 탭.
class _NotYet extends StatelessWidget {
  const _NotYet();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text('준비 중', style: TextStyle(color: AppColors.textMuted)),
    );
  }
}
