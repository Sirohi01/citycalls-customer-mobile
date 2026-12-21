import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../store_icons.dart';
import '../store_layout.dart';
import '../store_providers.dart';
import 'store_kit.dart';

class _NavEntry {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavEntry(this.icon, this.activeIcon, this.label);
}

// Order matches ShellTab (home, bookings, categories, profile).
const _entries = [
  _NavEntry(Icons.home_outlined, Icons.home_rounded, 'Home'),
  _NavEntry(
    Icons.receipt_long_outlined,
    Icons.receipt_long_rounded,
    'Bookings',
  ),
  _NavEntry(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Categories'),
  _NavEntry(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
];

const _pill = Color(0xFFDCFCE7);
const _activeIcon = Color(0xFF15803D);
const _ink = Color(0xFF0F172A);
const _idle = Color(0xFF64748B);

/// Bottom bar: the four tabs plus a shortcut slot at the end
/// (layout.navBubble — Help by default; admin can point it at an offer).
/// Equal slots on a full-width bar, so labels never squeeze on small phones.
class StoreNavBar extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  const StoreNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bubble = ref.watch(storefrontLayoutProvider).navBubble;
    final inset = MediaQuery.paddingOf(context).bottom;
    const radius = BorderRadius.vertical(top: Radius.circular(22));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      // A Material (not a plain box) so the tap ripples show on the bar.
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.fromLTRB(6, 6, 6, inset > 0 ? inset : 6),
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                for (var i = 0; i < _entries.length; i++)
                  Expanded(
                    child: _NavItem(
                      entry: _entries[i],
                      selected: currentIndex == i,
                      onTap: () => onSelect(i),
                    ),
                  ),
                if (bubble != null) Expanded(child: _NavShortcut(item: bubble)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: entry.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightShape: BoxShape.rectangle,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: selected ? 54 : 40,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? _pill : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                selected ? entry.activeIcon : entry.icon,
                size: 22,
                color: selected ? _activeIcon : _idle,
              ),
            ),
            const SizedBox(height: 3),
            _NavLabel(entry.label, selected: selected),
          ],
        ),
      ),
    );
  }
}

class _NavLabel extends StatelessWidget {
  final String text;
  final bool selected;
  const _NavLabel(this.text, {required this.selected});

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: 11,
        height: 1.1,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        color: selected ? _ink : _idle,
      ),
    ),
  );
}

/// The admin-set shortcut (Help by default) as the bar's last slot: a solid
/// coloured circle so it reads as an action, not a tab.
class _NavShortcut extends ConsumerWidget {
  final StoreItem item;
  const _NavShortcut({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = item.color ?? _activeIcon;
    final title = item.title?.trim().isNotEmpty == true
        ? item.title!.trim()
        : 'Help';
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => runStoreAction(context, ref, item.action),
        radius: 36,
        highlightShape: BoxShape.rectangle,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: item.image != null
                  ? StoreImage(
                      item.image,
                      fit: BoxFit.cover,
                      fallback: Icon(
                        storeIcon(item.icon),
                        size: 17,
                        color: Colors.white,
                      ),
                    )
                  : Icon(storeIcon(item.icon), size: 17, color: Colors.white),
            ),
            const SizedBox(height: 3),
            _NavLabel(title, selected: false),
          ],
        ),
      ),
    );
  }
}
