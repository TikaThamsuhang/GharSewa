import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gharsewa_app/app.dart';
import 'package:gharsewa_app/core/networking/api_client.dart';
import 'package:gharsewa_app/core/storage/token_storage.dart';
import 'package:gharsewa_app/core/theme/app_theme.dart';
import 'package:gharsewa_app/features/authentication/presentation/auth_controller.dart';
import 'package:gharsewa_app/features/authentication/presentation/login_screen.dart';
import 'package:gharsewa_app/features/customer/addresses/addresses_screen.dart';
import 'package:gharsewa_app/features/customer/bookings/booking_detail_screen.dart';
import 'package:gharsewa_app/features/customer/bookings/bookings_list_screen.dart';
import 'package:gharsewa_app/features/customer/home/categories_list_screen.dart';
import 'package:gharsewa_app/features/customer/home/customer_home_screen.dart';
import 'package:gharsewa_app/features/customer/models/customer_models.dart';
import 'package:gharsewa_app/features/customer/notifications/notifications_screen.dart';
import 'package:gharsewa_app/features/customer/service_search/technician_search_screen.dart';
import 'package:gharsewa_app/features/technician/models/technician_models.dart';
import 'package:gharsewa_app/features/technician/requests/technician_booking_detail_screen.dart';
import 'package:gharsewa_app/shared/models/user_model.dart';
import 'package:gharsewa_app/shared/services/health_service.dart';
import 'package:gharsewa_app/shared/widgets/async_state_view.dart';
import 'package:gharsewa_app/shared/widgets/status_badge.dart';

class _FakeTokenStorage extends TokenStorage {
  _FakeTokenStorage() : super(const FlutterSecureStorage());

  String? _access;
  String? _refresh;

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<String?> getRefreshToken() async => _refresh;

  @override
  Future<void> clearTokens() async {
    _access = null;
    _refresh = null;
  }
}

class _FakeHealthService extends HealthService {
  _FakeHealthService(super.client);

  @override
  Future<Map<String, dynamic>> checkHealth() async {
    return {'status': 'healthy', 'service': 'gharsewa-api', 'database': 'connected'};
  }
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._initialState);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;
}

void main() {
  test('UserModel parses backend JSON accurately', () {
    final user = UserModel.fromJson({
      'id': '123e4567-e89b-12d3-a456-426614174000',
      'phone_number': '+9779841234567',
      'email': null,
      'first_name': 'Sita',
      'last_name': 'Pun',
      'full_name': 'Sita Pun',
      'role': 'CUSTOMER',
      'phone_verified': true,
      'is_active': true,
    });

    expect(user.phoneNumber, '+9779841234567');
    expect(user.role, 'CUSTOMER');
    expect(user.phoneVerified, isTrue);
  });

  test('Stage G models parse Technician, Booking, and Quotation JSON accurately', () {
    final tech = PublicTechnicianModel.fromJson({
      'id': 'tech-1',
      'full_name': 'Ramesh Magar',
      'bio': 'Plumbing specialist',
      'years_experience': 6,
      'is_verified': true,
      'is_available': true,
      'average_rating': '4.80',
      'total_reviews': 12,
      'services': [
        {
          'id': 'ts-1',
          'service_id': 'svc-1',
          'service_name': 'Pipe Leak Repair',
          'category_name': 'Plumbing',
          'category_slug': 'plumbing',
          'min_price': '500.00',
          'max_price': '1500.00',
        },
      ],
      'service_areas': [
        {'id': 'area-1', 'city': 'Ghorahi', 'district': 'Dang', 'ward_number': 15},
      ],
    });
    expect(tech.isVerified, isTrue);
    expect(tech.services.first.priceRangeLabel, 'NPR 500.00 – 1500.00');
    expect(tech.serviceAreas.first.label, 'Ghorahi-15, Dang');

    final quote = QuotationModel.fromJson({
      'id': 'q-1',
      'booking_id': 'b-1',
      'version': 1,
      'labour_cost': '800.00',
      'material_cost': '400.00',
      'additional_cost': '50.00',
      'total_amount': '1250.00',
      'description': 'Pipe + elbow joint',
      'valid_until': '2026-12-06T12:00:00Z',
      'status': 'PENDING',
    });
    expect(quote.version, 1);
    expect(quote.totalAmount, '1250.00');
  });

  testWidgets('Unauthenticated app boots into Guest Customer Home safely', (tester) async {
    final fakeStorage = _FakeTokenStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeStorage),
          customerCategoriesProvider.overrideWith((ref) async => []),
          verifiedTechniciansProvider(const TechnicianSearchParams()).overrideWith((ref) async => []),
        ],
        child: const GharSewaApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Namaste, Guest'), findsOneWidget);
    expect(find.text('Browse categories'), findsOneWidget);
  });

  testWidgets('LoginScreen displays API health status and Guest browse option', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.unauthenticated)),
          ),
          healthServiceProvider.overrideWith((ref) => _FakeHealthService(ref.watch(apiClientProvider))),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('GHARSEWA'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create New Account'), findsOneWidget);
    expect(find.text('Browse services as Guest'), findsOneWidget);
    expect(find.text('API: Connected (connected)'), findsOneWidget);
  });

  testWidgets('BookingDetailScreen displays itemized quotation breakdown and actions', (tester) async {
    const booking = BookingModel(
      id: 'b-1',
      bookingType: 'QUOTE_REQUIRED',
      status: 'QUOTATION_SENT',
      technicianId: 'tech-1',
      technicianName: 'Ramesh Magar',
      technicianVerified: true,
      serviceName: 'Pipe Leak Repair',
      address: AddressModel(
        id: 'addr-1',
        label: 'Home',
        streetAddress: 'Sahid Gate',
        wardNumber: 15,
        city: 'Ghorahi',
        district: 'Dang',
        province: 'Lumbini',
        isDefault: true,
      ),
      description: 'Sink leaking',
      preferredDatetime: '2026-12-05T10:00:00Z',
      createdAt: '2026-12-04T10:00:00Z',
    );

    const quote = QuotationModel(
      id: 'q-1',
      bookingId: 'b-1',
      version: 1,
      labourCost: '800.00',
      materialCost: '400.00',
      additionalCost: '50.00',
      totalAmount: '1250.00',
      description: 'Pipe replacement',
      validUntil: '2026-12-06T12:00:00Z',
      status: 'PENDING',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingDetailProvider('b-1').overrideWith((ref) async => booking),
          bookingQuotationsProvider('b-1').overrideWith((ref) async => [quote]),
          bookingHistoryProvider('b-1').overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: BookingDetailScreen(bookingId: 'b-1')),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Pipe Leak Repair'), findsOneWidget);
    expect(find.text('Quotation v1'), findsOneWidget);
    expect(find.text('NPR 1250.00'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
  });

  testWidgets('Reusable badges and AsyncStateView retry work properly', (tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const AppStatusBadge(status: 'INSPECTION_COMPLETED'),
              const VerifiedBadge(),
              Expanded(
                child: AsyncStateView(
                  icon: Icons.wifi_off,
                  title: 'Offline',
                  message: 'Check connection',
                  isError: true,
                  onRetry: () => retried = true,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('INSPECTION COMPLETED'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);

    await tester.tap(find.text('Try Again'));
    expect(retried, isTrue);
  });

  testWidgets('TechnicianBookingDetailScreen renders INSPECTION_COMPLETED direct agreement & quote actions', (tester) async {
    final ownProfile = TechnicianOwnProfileModel.fromJson({
      'id': 'tech-1',
      'phone_number': '+9779841000202',
      'full_name': 'Bikash Chaudhary',
      'bio': 'AC Expert',
      'years_experience': 5,
      'verification_status': 'VERIFIED',
      'verification_note': '',
      'is_verified': true,
      'id_document_type': 'CITIZENSHIP',
      'has_id_document': true,
      'is_available': true,
      'average_rating': '4.75',
      'total_reviews': 8,
      'services': [],
      'service_areas': [],
    });
    expect(ownProfile.isVerified, isTrue);

    const inspectionBooking = BookingModel(
      id: 'b-2',
      bookingType: 'INSPECTION_FIRST',
      status: 'INSPECTION_COMPLETED',
      technicianId: 'tech-1',
      technicianName: 'Bikash Chaudhary',
      technicianVerified: true,
      serviceName: 'AC Servicing & Cleaning',
      address: AddressModel(
        id: 'addr-1',
        label: 'Home',
        streetAddress: 'Tulsipur Chowk',
        wardNumber: 15,
        city: 'Ghorahi',
        district: 'Dang',
        province: 'Lumbini',
        isDefault: true,
      ),
      description: 'AC not cooling',
      preferredDatetime: '2026-12-05T10:00:00Z',
      createdAt: '2026-12-04T10:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingDetailProvider('b-2').overrideWith((ref) async => inspectionBooking),
          bookingQuotationsProvider('b-2').overrideWith((ref) async => []),
          bookingHistoryProvider('b-2').overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: TechnicianBookingDetailScreen(bookingId: 'b-2')),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('AC Servicing & Cleaning'), findsOneWidget);
    expect(find.text('Propose Direct Price Agreement'), findsOneWidget);
    expect(find.text('Submit Itemized Quotation'), findsOneWidget);
  });

  testWidgets('CustomerHomeScreen Screen 1 renders cleanly on compact 360dp phone with 1.2x text scale', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final categories = [
      const ServiceCategoryModel(id: 'c1', name: 'Plumbing', slug: 'plumbing', description: 'Pipes and taps'),
      const ServiceCategoryModel(id: 'c2', name: 'Electrical Services', slug: 'electrical', description: 'Wiring'),
      const ServiceCategoryModel(id: 'c3', name: 'Home Appliance Repair', slug: 'appliance', description: 'Washers'),
      const ServiceCategoryModel(id: 'c4', name: 'AC & Refrigerator', slug: 'ac-refrigerator', description: 'Cooling'),
      const ServiceCategoryModel(id: 'c5', name: 'Water Pump & Motor', slug: 'water-pump', description: 'Motors'),
      const ServiceCategoryModel(id: 'c6', name: 'Carpentry', slug: 'carpentry', description: 'Woodwork'),
      const ServiceCategoryModel(id: 'c7', name: 'Painting', slug: 'painting', description: 'Walls'),
      const ServiceCategoryModel(id: 'c8', name: 'General Maintenance', slug: 'maintenance', description: 'Fixtures'),
      const ServiceCategoryModel(id: 'c9', name: 'Cleaning Services', slug: 'cleaning', description: 'Deep clean'),
    ];

    const addr = AddressModel(
      id: 'addr-1',
      label: 'Home',
      streetAddress: 'Tulsipur Chowk',
      wardNumber: 15,
      city: 'Ghorahi',
      district: 'Dang',
      province: 'Lumbini',
      isDefault: true,
    );

    const activeBooking = BookingModel(
      id: 'b-active',
      bookingType: 'QUOTE_REQUIRED',
      status: 'QUOTED',
      technicianId: 'tech-1',
      technicianName: 'Ramesh Tharu',
      technicianVerified: true,
      serviceName: 'Pipe Leak Repair',
      address: addr,
      description: 'Kitchen tap leak',
      preferredDatetime: '2026-12-06T10:00:00Z',
      createdAt: '2026-12-05T10:00:00Z',
    );

    const verifiedTech = PublicTechnicianModel(
      id: 'tech-1',
      fullName: 'Ramesh Tharu',
      bio: 'Senior plumber in Ghorahi',
      yearsExperience: 7,
      isVerified: true,
      isAvailable: true,
      averageRating: '4.9',
      totalReviews: 14,
      services: [
        TechnicianServiceModel(
          id: 'ts-1',
          serviceId: 's-1',
          serviceName: 'Pipe Leak Repair',
          categoryName: 'Plumbing',
          categorySlug: 'plumbing',
          minPrice: '500',
          maxPrice: '1200',
        ),
      ],
      serviceAreas: [
        TechnicianAreaModel(id: 'a-1', city: 'Ghorahi', district: 'Dang', wardNumber: 15),
      ],
    );

    const unreadNotif = NotificationModel(
      id: 'n-1',
      title: 'Quotation Received',
      body: 'Ramesh sent a quote',
      notificationType: 'QUOTATION_SENT',
      isRead: false,
      createdAt: '2026-12-05T11:00:00Z',
    );

    const guestOrCustomerUser = UserModel(
      id: 'u-1',
      phoneNumber: '+9779800000001',
      firstName: 'Sita',
      lastName: 'Pun',
      fullName: 'Sita Pun',
      role: 'CUSTOMER',
      phoneVerified: true,
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_FakeTokenStorage()),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(
              const AuthState(status: AuthStatus.authenticated, user: guestOrCustomerUser),
            ),
          ),
          customerCategoriesProvider.overrideWith((ref) async => categories),
          customerAddressesProvider.overrideWith((ref) async => [addr]),
          customerBookingsProvider.overrideWith((ref) async => [activeBooking]),
          notificationsListProvider.overrideWith((ref) async => [unreadNotif]),
          verifiedTechniciansProvider(const TechnicianSearchParams()).overrideWith((ref) async => [verifiedTech]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const CustomerHomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Ghorahi-15'), findsOneWidget);
    expect(find.text('Browse categories'), findsOneWidget);
    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Pipe Leak Repair • Ramesh Tharu'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Ramesh Tharu'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Featured technicians'), findsOneWidget);
    expect(find.text('Ramesh Tharu'), findsOneWidget);
  });

  testWidgets('CategoriesListScreen displays all service categories cleanly', (tester) async {
    final categories = [
      const ServiceCategoryModel(id: 'c1', name: 'Plumbing', slug: 'plumbing', description: 'Pipes and taps'),
      const ServiceCategoryModel(id: 'c9', name: 'Cleaning Services', slug: 'cleaning', description: 'Deep clean'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerCategoriesProvider.overrideWith((ref) async => categories),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const CategoriesListScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Cleaning Services'), findsOneWidget);
  });
}
