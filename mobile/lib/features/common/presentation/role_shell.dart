import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_nav_bar/google_nav_bar.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../data/common_repository.dart';

class ShellTab {
  const ShellTab({
    required this.label,
    required this.icon,
    required this.builder,
    this.selectedIcon,
  });
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final WidgetBuilder builder;
}

final unreadNotificationsProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(commonRepositoryProvider).unreadCount(),
);

/// Round icon button used in the header (cart, chat, notifications…).
class HeaderAction extends StatelessWidget {
  const HeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Tooltip(
        message: tooltip,
        child: Pressable(
          onTap: onTap,
          scale: 0.9,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: AppColors.softShadow(),
            ),
            child: Badge(
              isLabelVisible: badge > 0,
              backgroundColor: AppColors.sindoor,
              label: Text('$badge'),
              child: Icon(icon, color: AppColors.textPrimary, size: 19),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom-navigation shell shared by every role's home. Header actions open
/// notifications, messages and settings.
class RoleShell extends ConsumerStatefulWidget {
  const RoleShell({
    super.key,
    required this.title,
    required this.tabs,
    this.showChat = true,
    this.extraActions = const [],
  });

  final String title;
  final List<ShellTab> tabs;
  final bool showChat;
  final List<Widget> extraActions;

  @override
  ConsumerState<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends ConsumerState<RoleShell> {
  int _index = 0;
  final _built = <int, Widget>{};

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    final tab = widget.tabs[_index];
    _built.putIfAbsent(_index, () => tab.builder(context));
    final isHome = _index == 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          centerTitle: false,
          titleSpacing: 20,
          title: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: isHome
                ? _BrandTitle(key: const ValueKey('brand'), text: widget.title)
                : FittedBox(
                    key: ValueKey(tab.label),
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tab.label,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
          ),
          actions: [
            ...widget.extraActions,
            if (widget.showChat)
              HeaderAction(
                tooltip: 'Messages',
                icon: Icons.chat_bubble_outline_rounded,
                onTap: () => context.push('/chat'),
              ),
            HeaderAction(
              tooltip: 'Notifications',
              icon: Icons.notifications_none_rounded,
              badge: unread,
              onTap: () async {
                await context.push('/notifications');
                ref.invalidate(unreadNotificationsProvider);
              },
            ),
            HeaderAction(
              tooltip: 'Settings',
              icon: Icons.person_outline_rounded,
              onTap: () => context.push('/settings'),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < widget.tabs.length; i++)
              _built[i] ?? const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: widget.tabs.length < 2
            ? null
            : _PillTabBar(tabs: widget.tabs, index: _index, onSelect: _select),
      ),
    );
  }
}

class _BrandTitle extends StatelessWidget {
  const _BrandTitle({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: AppColors.templeGradient,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: AppColors.maroon.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Text(
            'ॐ',
            style: TextStyle(fontSize: 22, color: AppColors.gold, height: 1.1),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: AppTheme.brandTitle.copyWith(
                fontSize: 22,
                letterSpacing: 0.4,
                color: AppColors.maroon,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Animated pill tab bar (google_nav_bar) on a white bar with a soft top
/// shadow.
class _PillTabBar extends StatelessWidget {
  const _PillTabBar({
    required this.tabs,
    required this.index,
    required this.onSelect,
  });

  final List<ShellTab> tabs;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.saffronDark.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: GNav(
            selectedIndex: index,
            onTabChange: onSelect,
            gap: 6,
            iconSize: 23,
            haptic: false, // RoleShell fires its own selection haptic
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            color: AppColors.textSecondary,
            activeColor: Colors.white,
            tabBorderRadius: 22,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            textStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
            tabs: [
              for (var i = 0; i < tabs.length; i++)
                GButton(
                  icon: i == index
                      ? (tabs[i].selectedIcon ?? tabs[i].icon)
                      : tabs[i].icon,
                  text: tabs[i].label,
                  backgroundGradient: AppColors.saffronGradient,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
