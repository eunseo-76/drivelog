import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/features/masters/master_list_view.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/master_row.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 설정 · 거래처 목록(설계서 29). 이름 + 기지 칩 + 연결 고객사 칩.
class PlaceSettingsScreen extends ConsumerWidget {
  const PlaceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(allPlacesProvider);
    final customers = ref.watch(allCustomersProvider).value ?? const [];
    final count = places.value?.length;
    return MasterListScaffold(
      title: '거래처',
      count: count == null ? null : '$count곳',
      onAdd: () => context.push('/manage/places/new'),
      body: SingleChildScrollView(
        child: MasterRows<Place>(
          value: places,
          onRetry: () => ref.invalidate(allPlacesProvider),
          isActive: (place) => place.active,
          rowBuilder: (place) => MasterRow(
            name: place.name,
            active: place.active,
            chips: [
              if (place.isBase) const _BaseChip(),
              for (final link in place.customerLinks)
                if (customers.where((c) => c.id == link.customerId).firstOrNull
                    case final customer?)
                  CustomerChip(
                    label: customer.shortName,
                    color: customer.color,
                  ),
            ],
            onTap: () => context.push('/manage/places/${place.id}'),
          ),
        ),
      ),
    );
  }
}

class _BaseChip extends StatelessWidget {
  const _BaseChip();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(5),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          '기지',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.textOnPrimary,
          ),
        ),
      ),
    );
  }
}
