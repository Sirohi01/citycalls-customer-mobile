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
  _NavEntry(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Bookings'),
  _NavEntry(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Categories'),
  _NavEntry(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
];

const _selectedFill = Color(0xFFEFEFEF);
const _activeIcon = Color(0xFF16A34A);
const _ink = Color(0xFF1F1F1F);
const _idle = Color(0xFF5B5B5B);

/// Floating pill bottom bar with a round shortcut button on the right
/// (layout.navBubble — Help by default; admin can point it at an offer).
class StoreNavBar extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  const StoreNavBar({super.key, required this.currentIndex, required this.onSelect});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bubble = ref.watch(storefrontLayoutProvider).navBubble;
    final inset = MediaQuery.paddingOf(context).bottom;
    final shadow = [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.14),
        blurRadius: 22,
        offset: const Offset(0, 8),
      ),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, inset > 0 ? inset : 10),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 64,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: const Color(0xFFEDEDED)),
                boxShadow: shadow,
              ),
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
                ],
              ),
            ),
          ),
          if (bubble != null) ...[
            const SizedBox(width: 10),
            _NavBubble(item: bubble, shadow: shadow),
          ],
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({required this.entry, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: entry.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected ? _selectedFill : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  selected ? entry.activeIcon : entry.icon,
                  size: 23,
                  color: selected ? _activeIcon : _idle,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? _ink : _idle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBubble extends ConsumerWidget {
  final StoreItem item;
  final List<BoxShadow> shadow;
  const _NavBubble({required this.item, required this.shadow});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = item.color ?? _activeIcon;
    return Semantics(
      button: true,
      label: item.title,
      child: GestureDetector(
        onTap: () => runStoreAction(context, ref, item.action),
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFEDEDED)),
            boxShadow: shadow,
          ),
          child: item.image != null
              ? ClipOval(child: StoreImage(item.image, fit: BoxFit.cover))
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(storeIcon(item.icon), size: 18, color: color),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.title ?? '',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
