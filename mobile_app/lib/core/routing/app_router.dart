import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/presentation/auth_controller.dart';
import '../../features/authentication/presentation/login_screen.dart';
import '../../features/authentication/presentation/register_screen.dart';
import '../../features/authentication/presentation/splash_screen.dart';
import '../../features/authentication/presentation/verify_phone_screen.dart';
import '../../features/customer/addresses/addresses_screen.dart';
import '../../features/customer/bookings/booking_detail_screen.dart';
import '../../features/customer/bookings/create_booking_screen.dart';
import '../../features/customer/home/categories_list_screen.dart';
import '../../features/customer/home/customer_home_screen.dart';
import '../../features/customer/models/customer_models.dart';
import '../../features/customer/notifications/notifications_screen.dart';
import '../../features/customer/technician_profiles/technician_profile_screen.dart';
import '../../features/technician/dashboard/technician_dashboard_screen.dart';
import '../../features/technician/earnings/technician_earnings_screen.dart';
import '../../features/technician/profile/technician_verification_screen.dart';
import '../../features/technician/requests/technician_booking_detail_screen.dart';

class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable(this._ref) {
    _ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (prev?.status != next.status || prev?.user?.role != next.user?.role) {
        notifyListeners();
      }
    });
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
      final isGuestPublicRoute = loc == '/customer' ||
          loc == '/customer/categories' ||
          loc.startsWith('/customer/technicians/');

      if (authState.status == AuthStatus.unauthenticated) {
        if (loc == '/splash') {
          return '/customer';
        }
        if (authRoutes.contains(loc) || isGuestPublicRoute) {
          return null;
        }
        return '/login';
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
        builder: (context, state) => const SplashScreen(),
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
        path: '/customer/categories',
        builder: (context, state) => const CategoriesListScreen(),
      ),
      GoRoute(
        path: '/customer/addresses',
        builder: (context, state) => const AddressesScreen(),
      ),
      GoRoute(
        path: '/customer/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/customer/technicians/:id',
        builder: (context, state) => TechnicianProfileScreen(
          technicianId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/customer/book/:technicianId',
        builder: (context, state) => CreateBookingScreen(
          technicianId: state.pathParameters['technicianId']!,
          initialTechnician: state.extra as PublicTechnicianModel?,
        ),
      ),
      GoRoute(
        path: '/customer/bookings/:id',
        builder: (context, state) => BookingDetailScreen(
          bookingId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/technician',
        builder: (context, state) => const TechnicianDashboardScreen(),
      ),
      GoRoute(
        path: '/technician/verification',
        builder: (context, state) => const TechnicianVerificationScreen(),
      ),
      GoRoute(
        path: '/technician/earnings',
        builder: (context, state) => const TechnicianEarningsScreen(),
      ),
      GoRoute(
        path: '/technician/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/technician/bookings/:id',
        builder: (context, state) => TechnicianBookingDetailScreen(
          bookingId: state.pathParameters['id']!,
        ),
      ),
    ],
  );
});
