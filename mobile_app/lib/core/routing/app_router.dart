import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/presentation/auth_controller.dart';
import '../../features/authentication/presentation/login_screen.dart';
import '../../features/authentication/presentation/register_screen.dart';
import '../../features/authentication/presentation/verify_phone_screen.dart';
import '../../features/customer/home/customer_home_screen.dart';
import '../../features/technician/dashboard/technician_dashboard_screen.dart';

class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable(this._ref) {
    _ref.listen<AuthState>(authControllerProvider, (_, _) => notifyListeners());
  }

  final Ref _ref;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _RouterRefreshListenable(ref);
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (authState.status == AuthStatus.initial) {
        return loc == '/splash' ? null : '/splash';
      }

      const authRoutes = {'/login', '/register', '/verify-phone'};
      if (authState.status == AuthStatus.unauthenticated) {
        return authRoutes.contains(loc) ? null : '/login';
      }

      final role = authState.user?.role ?? 'CUSTOMER';
      final targetHome = role == 'TECHNICIAN' ? '/technician' : '/customer';
      if (loc == '/splash' || authRoutes.contains(loc)) {
        return targetHome;
      }
      if (role == 'TECHNICIAN' && loc.startsWith('/customer')) {
        return '/technician';
      }
      if (role != 'TECHNICIAN' && loc.startsWith('/technician')) {
        return '/customer';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-phone',
        builder: (context, state) {
          final phone = (state.extra as String?) ??
              ref.read(authControllerProvider).pendingPhone ??
              '';
          return VerifyPhoneScreen(phoneNumber: phone);
        },
      ),
      GoRoute(
        path: '/customer',
        builder: (context, state) => const CustomerHomeScreen(),
      ),
      GoRoute(
        path: '/technician',
        builder: (context, state) => const TechnicianDashboardScreen(),
      ),
    ],
  );
});
