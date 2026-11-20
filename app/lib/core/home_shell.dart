import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 하단 탭 하나. [branch]는 router의 StatefulShellRoute 가지 순서.
typedef _Tab = ({int branch, String label});

const _drive = (branch: 0, label: '운행');
const _status = (branch: 1, label: '현황');
const _analysis = (branch: 2, label: '분석');
const _manage = (branch: 3, label: '설정');

/// 하단 탭 틀. 기사만인 계정은 탭 없이 운행 화면만 보인다.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAccountProvider)?.user;
    final managing = user != null && (user.isAdmin || user.isViewer);
    if (!managing) return shell;

    final tabs = <_Tab>[if (user.canDrive) _drive, _status, _analysis, _manage];
    return Scaffold(
      body: shell,
      bottomNavigationBar: _BottomTabs(
        tabs: tabs,
        current: shell.currentIndex,
        onSelect: (branch) => shell.goBranch(
          branch,
          initialLocation: branch == shell.currentIndex,
        ),
      ),
    );
  }
}

/// 설계서 13의 하단 메뉴: 글자만, 고른 탭은 굵은 글자 + 위에 짧은 굵은 선.
class _BottomTabs extends StatelessWidget {
  const _BottomTabs({
    required this.tabs,
    required this.current,
    required this.onSelect,
  });

  final List<_Tab> tabs;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.fill)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              for (final tab in tabs)
                Expanded(
                  child: _TabItem(
                    label: tab.label,
                    selected: tab.branch == current,
                    onTap: () => onSelect(tab.branch),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textPrimary : AppColors.textMuted;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 20,
            height: 3,
            decoration: BoxDecoration(
              color: selected ? AppColors.textPrimary : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
