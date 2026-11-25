import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:flutter/material.dart';

/// 거래처의 연결 고객사 고르기(설계서 50). 체크한 고객사 중 기본은 늘 하나.
/// 처음 체크한 것이 기본, 기본을 빼면 남은 것 중 첫 번째가 기본.
class CustomerLinkPicker extends StatelessWidget {
  const CustomerLinkPicker({
    super.key,
    required this.customers,
    required this.links,
    required this.onChanged,
    this.errorText,
  });

  final List<Customer> customers;
  final List<CustomerLink> links;
  final ValueChanged<List<CustomerLink>> onChanged;
  final String? errorText;

  CustomerLink? _linkOf(Customer customer) =>
      links.where((link) => link.customerId == customer.id).firstOrNull;

  void _toggle(Customer customer) {
    final link = _linkOf(customer);
    if (link == null) {
      final first = links.isEmpty;
      onChanged([
        ...links,
        CustomerLink(customerId: customer.id, isDefault: first),
      ]);
      return;
    }
    final rest = links.where((l) => l.customerId != customer.id).toList();
    if (link.isDefault && rest.isNotEmpty) {
      rest[0] = CustomerLink(customerId: rest[0].customerId, isDefault: true);
    }
    onChanged(rest);
  }

  void _makeDefault(Customer customer) {
    onChanged([
      for (final link in links)
        CustomerLink(
          customerId: link.customerId,
          isDefault: link.customerId == customer.id,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final errorText = this.errorText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '연결 고객사',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          '이 거래처에서 물건을 싣고 내리는 고객사 · 기본은 인수 때 먼저 골라 둠',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        for (final customer in customers)
          _LinkRow(
            customer: customer,
            link: _linkOf(customer),
            onToggle: () => _toggle(customer),
            onDefault: () => _makeDefault(customer),
          ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText,
            style: const TextStyle(fontSize: 13, color: AppColors.error),
          ),
        ],
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.customer,
    required this.link,
    required this.onToggle,
    required this.onDefault,
  });

  final Customer customer;
  final CustomerLink? link;
  final VoidCallback onToggle;
  final VoidCallback onDefault;

  @override
  Widget build(BuildContext context) {
    final link = this.link;
    final checked = link != null;
    return InkWell(
      onTap: onToggle,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          spacing: 10,
          children: [
            _CheckBox(checked: checked),
            Expanded(
              child: Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(customer.name, style: const TextStyle(fontSize: 15)),
                  CustomerChip(
                    label: customer.shortName,
                    color: customer.color,
                  ),
                ],
              ),
            ),
            if (link != null)
              _DefaultButton(selected: link.isDefault, onTap: onDefault),
          ],
        ),
      ),
    );
  }
}

class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: checked ? AppColors.primary : AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: checked
            ? null
            : Border.all(color: AppColors.borderSoft, width: 1.5),
      ),
      child: checked
          ? const Text(
              '✓',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textOnPrimary,
              ),
            )
          : null,
    );
  }
}

class _DefaultButton extends StatelessWidget {
  const _DefaultButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.fill,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            '기본',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected
                  ? AppColors.textOnPrimary
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
