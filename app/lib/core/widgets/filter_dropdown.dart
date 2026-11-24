import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 고를 것 하나. id가 null이면 전체.
typedef FilterOption = ({String? id, String label});

/// 누르면 바로 아래에 목록이 펼쳐지는 고르기. 버튼 모양은 [button]이 정한다.
/// [menuWidth]가 없으면 목록 너비는 놓인 자리의 너비.
class FilterDropdown extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.button,
    this.menuWidth,
  });

  final List<FilterOption> options;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final Widget Function(String label, VoidCallback onTap) button;
  final double? menuWidth;

  @override
  Widget build(BuildContext context) {
    final current = options.where((o) => o.id == selected).firstOrNull;
    final width = menuWidth;
    if (width != null) return _menu(current, width);
    return LayoutBuilder(
      builder: (context, constraints) => _menu(current, constraints.maxWidth),
    );
  }

  Widget _menu(FilterOption? current, double width) {
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(AppColors.background),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: WidgetStatePropertyAll(Size(width, 0)),
        maximumSize: WidgetStatePropertyAll(Size(width, double.infinity)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: AppColors.borderSoft),
          ),
        ),
      ),
      menuChildren: [
        for (final option in options)
          MenuItemButton(
            onPressed: () => onSelected(option.id),
            style: ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(width, 44)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12),
              ),
              overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            ),
            child: Text(
              option.label,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textPrimary,
                fontWeight: option.id == selected
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => button(
        current?.label ?? '전체',
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
