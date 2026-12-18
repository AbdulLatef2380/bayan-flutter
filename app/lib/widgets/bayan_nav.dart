import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bayan_ui.dart';

class BayanNavItem {
  const BayanNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Animated bottom navigation bar with a gradient "pill" indicator.
class BayanBottomBar extends StatelessWidget {
  const BayanBottomBar({
    super.key,
    required this.items,
    required this.index,
    required this.onSelect,
  });

  final List<BayanNavItem> items;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(color: cs.onSurface.withValues(alpha: 0.08)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: _BottomItem(
                    item: items[i],
                    selected: i == index,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final BayanNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final idle = theme.hintColor;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                width: selected ? 62 : 40,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: selected ? BayanGradients.hero(cs) : null,
                  color: selected ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: AnimatedScale(
                  scale: selected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    selected ? item.selectedIcon : item.icon,
                    size: 24,
                    color: selected ? cs.onPrimary : idle,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected ? cs.primary : idle,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Side navigation used on tablets / desktop / web (>= 840 px wide).
class BayanSideRail extends StatelessWidget {
  const BayanSideRail({
    super.key,
    required this.items,
    required this.index,
    required this.onSelect,
    required this.extended,
    required this.title,
    required this.onSearch,
    required this.onSettings,
    required this.searchLabel,
    required this.settingsLabel,
  });

  final List<BayanNavItem> items;
  final int index;
  final ValueChanged<int> onSelect;
  final bool extended;
  final String title;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final String searchLabel;
  final String settingsLabel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final brand = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: BayanGradients.hero(cs),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.calculate_outlined, color: cs.onPrimary),
          ),
          if (extended) ...[
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ],
        ],
      ),
    );

    final trailing = Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '$searchLabel (Ctrl+K)',
            icon: const Icon(Icons.search_outlined),
            onPressed: onSearch,
          ),
          IconButton(
            tooltip: '$settingsLabel (Ctrl+,)',
            icon: const Icon(Icons.settings_outlined),
            onPressed: onSettings,
          ),
        ],
      ),
    );

    return NavigationRail(
      selectedIndex: index,
      onDestinationSelected: (i) {
        HapticFeedback.selectionClick();
        onSelect(i);
      },
      extended: extended,
      labelType: extended
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      backgroundColor: cs.surface,
      indicatorColor: cs.primary.withValues(alpha: 0.22),
      leading: brand,
      trailing: trailing,
      destinations: [
        for (final it in items)
          NavigationRailDestination(
            icon: Icon(it.icon),
            selectedIcon: Icon(it.selectedIcon),
            label: Text(it.label),
          ),
      ],
    );
  }
}
