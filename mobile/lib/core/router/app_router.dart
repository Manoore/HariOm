import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_home.dart';
import '../../features/astrologer/presentation/astrologer_home.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/domain/app_user.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/phone_auth_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/common/presentation/chat_screens.dart';
import '../../features/common/presentation/notifications_screen.dart';
import '../../features/common/presentation/settings_screen.dart';
import '../../features/devotee/presentation/booking_screen.dart';
import '../../features/devotee/presentation/cart_screen.dart';
import '../../features/devotee/presentation/devotee_home.dart';
import '../../features/devotee/presentation/my_activity_screens.dart';
import '../../features/devotee/presentation/priest_detail_screen.dart';
import '../../features/devotee/presentation/wallet_screen.dart';
import '../../features/priest/presentation/priest_home.dart';
import '../../features/shop_owner/presentation/shop_home.dart';
import '../../features/video/video_room_screen.dart';
import '../../shared/models.dart';

/// Home route for each role (as `DashboardPage.js` does on the web).
String homeFor(UserRole role) => switch (role) {
      UserRole.devotee => '/devotee',
      UserRole.priest => '/priest',
      UserRole.astrologer => '/astrologer',
      UserRole.shopOwner => '/shop',
      UserRole.admin || UserRole.superAdmin => '/admin',
    };

const _rolePrefixes = ['/devotee', '/priest', '/astrologer', '/shop', '/admin'];

/// Re-runs go_router redirects whenever auth state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
    ref.listen(splashDoneProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (auth.isLoading && !auth.hasValue) {
        return loc == '/splash' ? null : '/splash';
      }
      // Let the opening screen finish its welcome on cold start.
      if (loc == '/splash' && !ref.read(splashDoneProvider)) return null;
      final user = auth.value;
      final onLogin = loc == '/login' || loc.startsWith('/login/');
      if (user == null) {
        return onLogin ? null : '/login';
      }
      final home = homeFor(user.role);
      if (onLogin || loc == '/splash') return home;
      // Keep users inside their own role's area.
      for (final prefix in _rolePrefixes) {
        if (loc.startsWith(prefix) && !home.startsWith(prefix)) return home;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
        routes: [
          GoRoute(
            path: 'phone',
            builder: (_, s) => PhoneAuthScreen(
              args: s.extra is PhoneAuthArgs
                  ? s.extra! as PhoneAuthArgs
                  : const PhoneAuthArgs(),
            ),
          ),
        ],
      ),

      // ------------------------------------------------------- devotee
      GoRoute(
        path: '/devotee',
        builder: (_, _) => const DevoteeHome(),
        routes: [
          GoRoute(
            path: 'priests/:id',
            builder: (_, s) => PriestDetailScreen(
              priestId: s.pathParameters['id']!,
              initial: s.extra is Priest ? s.extra! as Priest : null,
            ),
          ),
          GoRoute(
            path: 'book',
            builder: (_, s) {
              final args = s.extra! as BookingArgs;
              return BookingScreen(args: args);
            },
          ),
          GoRoute(path: 'cart', builder: (_, _) => const CartScreen()),
          GoRoute(
            path: 'checkout',
            builder: (_, _) => const CheckoutScreen(),
          ),
          GoRoute(
            path: 'bookings',
            builder: (_, _) => const MyBookingsScreen(),
          ),
          GoRoute(path: 'orders', builder: (_, _) => const MyOrdersScreen()),
          GoRoute(path: 'wallet', builder: (_, _) => const WalletScreen()),
        ],
      ),

      // ------------------------------------------------ provider roles
      GoRoute(path: '/priest', builder: (_, _) => const PriestHome()),
      GoRoute(path: '/astrologer', builder: (_, _) => const AstrologerHome()),
      GoRoute(path: '/shop', builder: (_, _) => const ShopHome()),
      GoRoute(path: '/admin', builder: (_, _) => const AdminHome()),

      // ------------------------------------------------------- shared
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/chat',
        builder: (_, _) => const ChatListScreen(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, s) => ChatRoomScreen(
              roomId: s.pathParameters['id']!,
              room: s.extra is ChatRoom ? s.extra! as ChatRoom : null,
            ),
          ),
        ],
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(
        path: '/video',
        builder: (_, s) => VideoRoomScreen(args: s.extra! as VideoRoomArgs),
      ),
    ],
  );
});
