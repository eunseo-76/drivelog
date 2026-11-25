import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:flutter/material.dart';

/// 출발 기지 고르기(설계서 02). 기지가 2곳 이상일 때만 쓴다. 고른 것은 검정.
class BasePicker extends StatelessWidget {
  const BasePicker({
    super.key,
    required this.bases,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Place> bases;
  final String? selectedId;
  final ValueChanged<Place>? onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '출발 기지',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 56,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: bases.length,
          itemBuilder: (context, index) {
            final base = bases[index];
            return _BaseButton(
              name: base.name,
              selected: base.id == selectedId,
              onTap: onSelect == null ? null : () => onSelect!(base),
            );
          },
        ),
      ],
    );
  }
}

class _BaseButton extends StatelessWidget {
  const _BaseButton({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primary : AppColors.fill,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Center(
          child: Text(
            name,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.textOnPrimary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
