import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/features/masters/master_list_view.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/master_row.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 설정 · 고객사 목록(설계서 39)
class CustomerSettingsScreen extends ConsumerWidget {
  const CustomerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(allCustomersProvider);
    final count = customers.value?.length;
    return MasterListScaffold(
      title: '고객사',
      count: count == null ? null : '$count곳',
      onAdd: () => context.push('/manage/customers/new'),
      body: SingleChildScrollView(
        child: MasterRows<Customer>(
          value: customers,
          onRetry: () => ref.invalidate(allCustomersProvider),
          isActive: (customer) => customer.active,
          rowBuilder: (customer) => MasterRow(
            name: customer.name,
            active: customer.active,
            chips: [
              CustomerChip(label: customer.shortName, color: customer.color),
            ],
            onTap: () => context.push('/manage/customers/${customer.id}'),
          ),
        ),
      ),
    );
  }
}
