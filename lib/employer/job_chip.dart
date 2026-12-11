import 'package:flutter/material.dart';

import '../theme.dart';

/// Compact selectable pill matching the website's job labels and team choices.
class JobToggleChip extends StatelessWidget {
  const JobToggleChip({super.key, required this.label, required this.icon, required this.selected, required this.onChanged, this.urgent = false});
  final String label;
  final IconData icon;
  final bool selected, urgent;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? urgent
              ? XC.red
              : XC.primaryDark
        : XC.ink2;
    return FilterChip(
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      labelStyle: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      avatar: Icon(selected ? Icons.check_rounded : icon, size: 16, color: color),
      selected: selected,
      showCheckmark: false,
      onSelected: onChanged,
      backgroundColor: Colors.white,
      selectedColor: urgent ? XC.redSoft : XC.primarySoft,
      side: BorderSide(
        color: selected
            ? urgent
                  ? XC.red
                  : XC.primary
            : XC.line,
      ),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }
}
