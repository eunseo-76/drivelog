import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/settings_tile.dart';
import 'package:drivelog/features/masters/master_list_view.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/master_row.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 설정 · 품목·단위 목록(설계서 30). 아래에 공정 묶음.
class ItemSettingsScreen extends ConsumerWidget {
  const ItemSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(allItemTypesProvider);
    final processes = ref.watch(allProcessesProvider);
    return MasterListScaffold(
      title: '품목 · 단위',
      count: _count(items.value, processes.value),
      onAdd: () => context.push('/manage/items/new'),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MasterRows<ItemType>(
              value: items,
              onRetry: () => ref.invalidate(allItemTypesProvider),
              isActive: (item) => item.active,
              header: const [SettingsSection(title: '품목 · 단위')],
              rowBuilder: (item) => MasterRow(
                name: item.name,
                active: item.active,
                chips: [_Unit(item.unit)],
                onTap: () => context.push('/manage/items/${item.id}'),
              ),
            ),
            MasterRows<Process>(
              value: processes,
              onRetry: () => ref.invalidate(allProcessesProvider),
              isActive: (process) => process.active,
              header: const [SettingsSection(title: '공정 (제품일 때 고름)')],
              footer: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: TextButton(
                      onPressed: () => context.push('/manage/processes/new'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        textStyle: const TextStyle(fontSize: 15),
                      ),
                      child: const Text('+ 공정 추가'),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: Text(
                    '새로 추가하면 맨 뒤에 붙습니다. 순서는 /admin에서 바꿉니다.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
              ],
              rowBuilder: (process) => MasterRow(
                name: process.name,
                active: process.active,
                onTap: () => context.push('/manage/processes/${process.id}'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 예: 6개 · 공정 4개
  String? _count(List<ItemType>? items, List<Process>? processes) {
    if (items == null || processes == null) return null;
    return '${items.length}개 · 공정 ${processes.length}개';
  }
}

/// 품목 이름 옆 단위 글씨. 예: PNL
class _Unit extends StatelessWidget {
  const _Unit(this.unit);

  final String unit;

  @override
  Widget build(BuildContext context) {
    return Text(
      unit,
      style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
    );
  }
}
