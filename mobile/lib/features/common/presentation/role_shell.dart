import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

/// Bottom-navigation shell shared by every role's home. App-bar actions
/// open notifications, messages and settings.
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

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    final tab = widget.tabs[_index];
    _built.putIfAbsent(_index, () => tab.builder(context));

    return Scaffold(
      appBar: AppBar(
        title: Text(_index == 0 ? widget.title : tab.label),
        actions: [
          ...widget.extraActions,
          if (widget.showChat)
            IconButton(
              tooltip: 'Messages',
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => context.push('/chat'),
            ),
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_none),
            ),
            onPressed: () async {
              await context.push('/notifications');
              ref.invalidate(unreadNotificationsProvider);
            },
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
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
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final t in widget.tabs)
                  NavigationDestination(
                    icon: Icon(t.icon),
                    selectedIcon: Icon(t.selectedIcon ?? t.icon),
                    label: t.label,
                  ),
              ],
            ),
    );
  }
}
