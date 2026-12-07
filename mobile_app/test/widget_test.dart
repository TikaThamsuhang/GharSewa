import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gharsewa_app/app.dart';
import 'package:gharsewa_app/core/networking/api_client.dart';
import 'package:gharsewa_app/core/networking/api_exception.dart';
import 'package:gharsewa_app/core/storage/token_storage.dart';
import 'package:gharsewa_app/core/theme/app_theme.dart';
import 'package:gharsewa_app/features/authentication/data/auth_repository.dart';
import 'package:gharsewa_app/features/authentication/presentation/auth_controller.dart';
import 'package:gharsewa_app/features/authentication/presentation/login_screen.dart';
import 'package:gharsewa_app/features/authentication/presentation/register_screen.dart';
import 'package:gharsewa_app/features/authentication/presentation/verify_phone_screen.dart';
import 'package:gharsewa_app/features/customer/addresses/addresses_screen.dart';
import 'package:gharsewa_app/features/customer/bookings/booking_detail_screen.dart';
import 'package:gharsewa_app/features/customer/bookings/bookings_list_screen.dart';
import 'package:gharsewa_app/features/customer/bookings/create_booking_screen.dart';
import 'package:gharsewa_app/features/customer/data/customer_repository.dart';
import 'package:gharsewa_app/features/customer/home/categories_list_screen.dart';
import 'package:gharsewa_app/features/customer/home/customer_home_screen.dart';
import 'package:gharsewa_app/features/customer/models/customer_models.dart';
import 'package:gharsewa_app/features/customer/notifications/notifications_screen.dart';
import 'package:gharsewa_app/features/customer/service_search/technician_search_screen.dart';
import 'package:gharsewa_app/features/customer/technician_profiles/technician_profile_screen.dart';
import 'package:gharsewa_app/features/technician/dashboard/technician_dashboard_screen.dart';
import 'package:gharsewa_app/features/technician/data/technician_repository.dart';
import 'package:gharsewa_app/features/technician/earnings/technician_earnings_screen.dart';
import 'package:gharsewa_app/features/technician/models/technician_models.dart';
import 'package:gharsewa_app/features/technician/profile/technician_verification_screen.dart';
import 'package:gharsewa_app/features/technician/requests/technician_booking_detail_screen.dart';
import 'package:gharsewa_app/features/technician/requests/technician_requests_tab.dart';
import 'package:gharsewa_app/features/technician/services/technician_services_screen.dart';
import 'package:gharsewa_app/shared/models/user_model.dart';
import 'package:gharsewa_app/shared/services/health_service.dart';
import 'package:gharsewa_app/shared/widgets/async_state_view.dart';
import 'package:gharsewa_app/shared/widgets/gharsewa_loading_view.dart';
import 'package:gharsewa_app/shared/widgets/profile_photo_editor_screen.dart';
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

class _FakeBookingCustomerRepository extends CustomerRepository {
  _FakeBookingCustomerRepository(super.client);

  @override
  Future<BookingModel> createBooking({
    required String technicianId,
    required String serviceId,
    required String addressId,
    required String bookingType,
    required String description,
    required DateTime preferredDatetime,
  }) async {
    return BookingModel(
      id: 'b-new',
      bookingType: bookingType,
      status: 'REQUESTED',
      technicianId: technicianId,
      technicianName: 'Ramesh Tharu',
      technicianVerified: true,
      serviceName: 'Pipe Leak Repair',
      address: const AddressModel(
        id: 'addr-1',
        label: 'Home',
        streetAddress: 'Tulsipur Chowk',
        wardNumber: 15,
        city: 'Ghorahi',
        district: 'Dang',
        province: 'Lumbini',
        isDefault: true,
      ),
      description: description,
      preferredDatetime: preferredDatetime.toUtc().toIso8601String(),
      createdAt: '2026-12-07T10:00:00Z',
    );
  }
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

    expect(find.bySemanticsLabel('GHARSEWA Logo'), findsOneWidget);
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

  testWidgets('TechnicianSearchView renders Quick Search chips and discovery rows cleanly on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final categories = [
      const ServiceCategoryModel(id: 'c1', name: 'Plumbing', slug: 'plumbing', description: 'Pipes'),
      const ServiceCategoryModel(id: 'c2', name: 'Electrical Services', slug: 'electrical', description: 'Wiring'),
    ];
    const tech = PublicTechnicianModel(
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchCategoriesProvider.overrideWith((ref) async => categories),
          verifiedTechniciansProvider(const TechnicianSearchParams()).overrideWith((ref) async => [tech]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const Scaffold(body: TechnicianSearchView()),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('TRY SEARCHING'), findsOneWidget);
    expect(find.text('Pipe leak'), findsOneWidget);
    expect(find.text('All trades'), findsOneWidget);
    expect(find.text('Ramesh Tharu'), findsOneWidget);
    expect(find.text('NPR 500 – 1200'), findsOneWidget);
  });

  testWidgets('TechnicianProfileScreen renders tabs cleanly on 360dp and gates Guest booking', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const tech = PublicTechnicianModel(
      id: 'tech-1',
      fullName: 'Ramesh Tharu',
      bio: 'Senior plumber in Ghorahi',
      yearsExperience: 7,
      isVerified: true,
      isAvailable: true,
      averageRating: '4.9',
      totalReviews: 1,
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
    const rev = ReviewModel(
      id: 'rev-1',
      customerName: 'Sita Pun',
      rating: 5,
      comment: 'Very tidy plumbing repair.',
      createdAt: '2026-12-05T10:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.unauthenticated)),
          ),
          technicianDetailProvider('tech-1').overrideWith((ref) async => tech),
          technicianReviewsProvider('tech-1').overrideWith((ref) async => [rev]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const TechnicianProfileScreen(technicianId: 'tech-1'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Ramesh Tharu'), findsOneWidget);
    expect(find.text('CITIZENSHIP VERIFIED'), findsOneWidget);
    expect(find.text('QUOTE OR INSPECTION'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Reviews (1)'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Services (1)'), findsOneWidget);
    expect(find.text('Reviews (1)'), findsOneWidget);

    await tester.tap(find.text('Reviews (1)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Very tidy plumbing repair.'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Very tidy plumbing repair.'), findsOneWidget);

    await tester.tap(find.text('Book Service'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to book Ramesh Tharu'), findsOneWidget);
  });

  testWidgets('CreateBookingScreen submits and displays Booking Confirmation cleanly on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const tech = PublicTechnicianModel(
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerRepositoryProvider.overrideWith(
            (ref) => _FakeBookingCustomerRepository(ref.watch(apiClientProvider)),
          ),
          customerAddressesProvider.overrideWith((ref) async => [addr]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const CreateBookingScreen(
            technicianId: 'tech-1',
            initialTechnician: tech,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Quote First'), findsOneWidget);
    expect(find.text('Inspect First'), findsOneWidget);
    expect(find.text('Cash after completion'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).last,
      'Kitchen tap is leaking continuously',
    );
    await tester.tap(find.text('Submit Booking Request'));
    await tester.pumpAndSettle();

    expect(find.text('Booking request sent!'), findsOneWidget);
    expect(find.text('Back to home'), findsOneWidget);
    expect(find.text('View booking'), findsOneWidget);
  });

  testWidgets('CustomerBookingsTab renders redesigned booking cards cleanly on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const user = UserModel(
      id: 'u-1',
      phoneNumber: '+9779800000001',
      firstName: 'Sita',
      lastName: 'Pun',
      fullName: 'Sita Pun',
      role: 'CUSTOMER',
      phoneVerified: true,
      isActive: true,
    );

    const booking = BookingModel(
      id: 'abcdef12-3456-7890',
      bookingType: 'QUOTE_REQUIRED',
      status: 'QUOTATION_SENT',
      technicianId: 'tech-1',
      technicianName: 'Ramesh Tharu',
      technicianVerified: true,
      serviceName: 'Pipe Leak Repair',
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
      description: 'Kitchen tap leak',
      preferredDatetime: '2026-12-07T10:00:00Z',
      createdAt: '2026-12-07T08:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.authenticated, user: user)),
          ),
          customerBookingsProvider.overrideWith((ref) async => [booking]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const Scaffold(body: CustomerBookingsTab()),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('#ABCDEF'), findsOneWidget);
    expect(find.text('Pipe Leak Repair'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
  });

  testWidgets('BookingDetailScreen renders status banner and cancellation sheet on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const booking = BookingModel(
      id: 'abcdef12-3456-7890',
      bookingType: 'QUOTE_REQUIRED',
      status: 'QUOTATION_SENT',
      technicianId: 'tech-1',
      technicianName: 'Ramesh Tharu',
      technicianVerified: true,
      serviceName: 'Pipe Leak Repair',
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
      description: 'Kitchen tap leak',
      preferredDatetime: '2026-12-07T10:00:00Z',
      createdAt: '2026-12-07T08:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingDetailProvider('abcdef12-3456-7890').overrideWith((ref) async => booking),
          bookingQuotationsProvider('abcdef12-3456-7890').overrideWith((ref) async => []),
          bookingHistoryProvider('abcdef12-3456-7890').overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const BookingDetailScreen(bookingId: 'abcdef12-3456-7890'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('QUOTATION READY'), findsOneWidget);
    expect(find.text('BOOKING DETAILS'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Cancel Booking'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Cancel Booking'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel Booking'));
    await tester.pumpAndSettle();

    expect(find.text('Cancel this booking?'), findsOneWidget);
    expect(find.text('Confirm Cancellation'), findsOneWidget);
  });

  testWidgets('RegisterScreen and VerifyPhoneScreen render cleanly on 360dp with 1.2x text scale', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.unauthenticated)),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const RegisterScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Join GHARSEWA'), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
    expect(find.text('Technician'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.unauthenticated)),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const VerifyPhoneScreen(phoneNumber: '+9779800000001'),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Enter 6-digit OTP'), findsOneWidget);
    expect(find.text('Verify & Continue'), findsOneWidget);
  });

  testWidgets('Customer Profile tab displays booking counters and Address book on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const user = UserModel(
      id: 'u-1',
      phoneNumber: '+9779800000001',
      firstName: 'Sita',
      lastName: 'Pun',
      fullName: 'Sita Pun',
      role: 'CUSTOMER',
      phoneVerified: true,
      isActive: true,
    );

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

    const completedBooking = BookingModel(
      id: 'b-done',
      bookingType: 'QUOTE_REQUIRED',
      status: 'COMPLETED',
      technicianId: 'tech-1',
      technicianName: 'Ramesh Tharu',
      technicianVerified: true,
      serviceName: 'Pipe Leak Repair',
      address: addr,
      description: 'Fixed tap',
      preferredDatetime: '2026-12-06T10:00:00Z',
      finalPrice: '850.00',
      createdAt: '2026-12-05T10:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_FakeTokenStorage()),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.authenticated, user: user)),
          ),
          customerCategoriesProvider.overrideWith((ref) async => []),
          customerAddressesProvider.overrideWith((ref) async => [addr]),
          customerBookingsProvider.overrideWith((ref) async => [completedBooking]),
          notificationsListProvider.overrideWith((ref) async => []),
          verifiedTechniciansProvider(const TechnicianSearchParams()).overrideWith((ref) async => []),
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
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Sita Pun'), findsOneWidget);
    expect(find.text('Customer Account'), findsOneWidget);
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('Address book'), findsOneWidget);
    expect(find.text('Booking history'), findsOneWidget);
  });

  testWidgets('TechnicianDashboardScreen Overview & Requests tabs render on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const techUser = UserModel(
      id: 'tech-u1',
      phoneNumber: '+9779800000002',
      firstName: 'Bikram',
      lastName: 'Chaudhary',
      fullName: 'Bikram Chaudhary',
      role: 'TECHNICIAN',
      phoneVerified: true,
      isActive: true,
    );

    const profile = TechnicianOwnProfileModel(
      id: 'tp-1',
      phoneNumber: '+9779800000002',
      fullName: 'Bikram Chaudhary',
      bio: 'Licensed electrician in Ghorahi.',
      yearsExperience: 6,
      verificationStatus: 'VERIFIED',
      verificationNote: '',
      isVerified: true,
      idDocumentType: 'CITIZENSHIP',
      hasIdDocument: true,
      isAvailable: true,
      averageRating: '4.90',
      totalReviews: 18,
      services: [
        TechnicianServiceModel(
          id: 'ts-1',
          serviceId: 's-1',
          serviceName: 'MCB Panel Repair',
          categoryName: 'Electrical',
          categorySlug: 'electrical',
          description: 'Full breaker inspection',
          minPrice: '500',
          maxPrice: '1500',
        ),
      ],
      serviceAreas: [
        TechnicianAreaModel(
          id: 'ta-1',
          city: 'Ghorahi',
          district: 'Dang',
          wardNumber: 15,
        ),
      ],
    );

    const addr = AddressModel(
      id: 'addr-t1',
      label: 'Home',
      streetAddress: 'New Road',
      wardNumber: 14,
      city: 'Ghorahi',
      district: 'Dang',
      province: 'Lumbini',
      isDefault: true,
    );

    const reqBooking = BookingModel(
      id: 'b-req1',
      bookingType: 'INSPECTION_FIRST',
      status: 'REQUESTED',
      technicianId: 'tp-1',
      technicianName: 'Bikram Chaudhary',
      technicianVerified: true,
      serviceName: 'MCB Panel Repair',
      address: addr,
      description: 'Main switch tripping frequently',
      preferredDatetime: '2026-12-08T10:00:00Z',
      finalPrice: null,
      createdAt: '2026-12-07T09:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_FakeTokenStorage()),
          authControllerProvider.overrideWith(
            () => _FakeAuthController(const AuthState(status: AuthStatus.authenticated, user: techUser)),
          ),
          techOwnProfileProvider.overrideWith((ref) async => profile),
          technicianBookingsProvider.overrideWith((ref) async => [reqBooking]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const TechnicianDashboardScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Bikram Chaudhary'), findsOneWidget);
    expect(find.text('OPERATIONS'), findsOneWidget);
    expect(find.text('Incoming Job Requests'), findsOneWidget);
    expect(find.text('1 new'), findsOneWidget);

    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();
    expect(find.textContaining('#BREQ1'), findsOneWidget);
    expect(find.text('MCB Panel Repair'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);
  });

  testWidgets('TechnicianEarningsScreen renders confirmed total and records on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const records = [
      PaymentRecordModel(
        id: 'pay-1',
        bookingId: 'b-1',
        serviceName: 'Wiring Check',
        amount: '2400.00',
        currency: 'NPR',
        paymentMethod: 'CASH',
        status: 'PAID',
        createdAt: '2026-12-06T12:00:00Z',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianEarningsProvider.overrideWith((ref) async => records),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const TechnicianEarningsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Earnings & Payments'), findsOneWidget);
    expect(find.text('Confirmed Earnings'), findsOneWidget);
    expect(find.text('NPR 2400.00'), findsOneWidget);
    expect(find.text('Wiring Check'), findsOneWidget);
  });

  testWidgets('TechnicianVerificationScreen renders verification card on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const profile = TechnicianOwnProfileModel(
      id: 'tp-2',
      phoneNumber: '+9779800000003',
      fullName: 'Hari Oli',
      bio: 'Plumber',
      yearsExperience: 4,
      verificationStatus: 'VERIFIED',
      verificationNote: '',
      isVerified: true,
      idDocumentType: 'CITIZENSHIP',
      hasIdDocument: true,
      isAvailable: true,
      averageRating: '4.70',
      totalReviews: 9,
      services: [],
      serviceAreas: [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          techOwnProfileProvider.overrideWith((ref) async => profile),
          techVerificationLogsProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const TechnicianVerificationScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Identity Verification'), findsOneWidget);
    expect(find.text('Current Status'), findsOneWidget);
    expect(find.text('VERIFICATION HISTORY'), findsOneWidget);
  });

  testWidgets('Customer & Technician login navigation works and invalid credentials stay on Login', (tester) async {
    final fakeRepo = _ScriptedAuthRepository();
    final storage = _FakeTokenStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(fakeRepo),
          healthServiceProvider.overrideWith((ref) => _FakeHealthService(ref.watch(apiClientProvider))),
          customerCategoriesProvider.overrideWith((ref) async => const []),
          verifiedTechniciansProvider(const TechnicianSearchParams()).overrideWith((ref) async => const []),
          customerAddressesProvider.overrideWith((ref) async => const []),
          customerBookingsProvider.overrideWith((ref) async => const []),
          notificationsListProvider.overrideWith((ref) async => const []),
          technicianBookingsProvider.overrideWith((ref) async => const []),
          techOwnProfileProvider.overrideWith(
            (ref) async => const TechnicianOwnProfileModel(
              id: 'tp-live',
              phoneNumber: '+9779800000002',
              fullName: 'Bikram Tech',
              bio: 'Electrician',
              yearsExperience: 5,
              verificationStatus: 'VERIFIED',
              verificationNote: '',
              isVerified: true,
              idDocumentType: 'CITIZENSHIP',
              hasIdDocument: true,
              isAvailable: true,
              averageRating: '4.80',
              totalReviews: 12,
              services: [],
              serviceAreas: [],
            ),
          ),
        ],
        child: const GharSewaApp(),
      ),
    );

    await tester.pumpAndSettle();
    // Guest lands on CustomerHomeScreen with main logo branding
    expect(find.text('Namaste, Guest'), findsOneWidget);
    expect(find.bySemanticsLabel('GHARSEWA Logo'), findsOneWidget);

    // Go to Guest Profile -> centered layout + push('/login')
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Browsing as Guest'), findsOneWidget);
    final centerFinder = find.ancestor(
      of: find.text('Browsing as Guest'),
      matching: find.byType(Center),
    );
    expect(centerFinder, findsWidgets);

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    // 1. Invalid credentials stay on Login and show error
    await tester.enterText(find.widgetWithText(TextFormField, 'Mobile Number'), '9800000009');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'wrongpass');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid phone number or password.'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);

    // 2. Customer signs in cleanly -> lands on Customer Home
    await tester.enterText(find.widgetWithText(TextFormField, 'Mobile Number'), '9800000001');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'correct123');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Namaste, Sita'), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);

    // Logout back to Guest -> push('/login') -> sign in as Technician
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Photo'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sign Out'), 200);
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Mobile Number'), '9800000002');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'correct123');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Bikram Tech'), findsOneWidget);
    expect(find.text('OPERATIONS'), findsOneWidget);

    // Check Technician Profile has Edit Photo
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Photo'), findsOneWidget);
  });

  testWidgets('GharSewaLoadingView displays logo and Action Teal progress indicator', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: GharSewaLoadingView(message: 'Loading services...'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading services...'), findsOneWidget);
  });

  testWidgets('ProfilePhotoEditorScreen supports zoom, preview, Cancel, and Save', (tester) async {
    // Minimal 1x1 transparent PNG
    final samplePng = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    Uint8List? returned;
    bool closed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  returned = await Navigator.of(ctx).push<Uint8List?>(
                    MaterialPageRoute(
                      builder: (_) => ProfilePhotoEditorScreen(imageBytes: samplePng),
                    ),
                  );
                  closed = true;
                },
                child: const Text('Open Editor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Editor'));
    await tester.pumpAndSettle();
    expect(find.text('Adjust Profile Photo'), findsOneWidget);
    expect(find.text('1.0x'), findsOneWidget);

    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    expect(find.text('1.3x'), findsOneWidget);

    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Crop'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(returned, isNull);
  });

  testWidgets('TechnicianServicesAndAreasTab supports Close, spaced catalog options, Edit, and Delete confirm', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeTechRepo = _FakeTechnicianRepo();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianRepositoryProvider.overrideWithValue(fakeTechRepo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: TechnicianServicesAndAreasTab(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Tap & Pipe Repair'), findsOneWidget);
    expect(find.byTooltip('Edit Service'), findsOneWidget);
    expect(find.byTooltip('Delete Service'), findsOneWidget);

    // 1. Open Add Service Offer -> close button at top right + catalog options + unsaved warning
    await tester.tap(find.text('Add Service'));
    await tester.pumpAndSettle();
    expect(find.text('Add Service Offering'), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(find.text('CHOOSE SERVICE OPTION'), findsOneWidget);
    expect(find.text('MCB Panel Upgrade'), findsOneWidget);

    // Enter text then tap Close -> unsaved warning dialog appears
    await tester.enterText(find.widgetWithText(TextFormField, 'Min Price (NPR)'), '450');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard Changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Add Service Offering'), findsNothing);

    // 2. Edit existing service updates in-place (calls updateServiceOffering, never add)
    await tester.tap(find.byTooltip('Edit Service'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Service Offer'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Min Price (NPR)'), '650');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Changes'));
    await tester.pumpAndSettle();

    expect(fakeTechRepo.updateCalls, 1);
    expect(fakeTechRepo.addCalls, 0);
    expect(find.textContaining('NPR 650'), findsOneWidget);

    // 3. Delete opens confirmation dialog first
    await tester.tap(find.byTooltip('Delete Service'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Service?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(fakeTechRepo.deleteCalls, 1);
  });
}

class _ScriptedAuthRepository extends AuthRepository {
  _ScriptedAuthRepository()
      : super(
          ApiClient(_FakeTokenStorage()),
          _FakeTokenStorage(),
        );

  @override
  Future<UserModel> login({required String phoneNumber, required String password}) async {
    if (password != 'correct123') {
      throw const ApiException(
        code: 'INVALID_CREDENTIALS',
        message: 'Invalid phone number or password.',
        statusCode: 401,
      );
    }
    if (phoneNumber.endsWith('0002')) {
      return const UserModel(
        id: 'tech-live',
        phoneNumber: '+9779800000002',
        firstName: 'Bikram',
        lastName: 'Tech',
        fullName: 'Bikram Tech',
        role: 'TECHNICIAN',
        phoneVerified: true,
        isActive: true,
      );
    }
    return const UserModel(
      id: 'cust-live',
      phoneNumber: '+9779800000001',
      firstName: 'Sita',
      lastName: 'Pun',
      fullName: 'Sita Pun',
      role: 'CUSTOMER',
      phoneVerified: true,
      isActive: true,
    );
  }

  @override
  Future<void> logout() async {}
}

class _FakeTechnicianRepo extends TechnicianRepository {
  _FakeTechnicianRepo() : super(ApiClient(_FakeTokenStorage()));

  int addCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;

  List<TechnicianServiceModel> _services = [
    const TechnicianServiceModel(
      id: 'svc-offer-1',
      serviceId: 'cat-svc-1',
      serviceName: 'Tap & Pipe Repair',
      categoryName: 'Plumbing',
      categorySlug: 'plumbing',
      description: 'Quick tap and joint repair',
      minPrice: '400',
      maxPrice: '1200',
    ),
  ];

  @override
  Future<TechnicianOwnProfileModel> fetchOwnProfile() async {
    return TechnicianOwnProfileModel(
      id: 'tp-svc',
      phoneNumber: '+9779800000002',
      fullName: 'Hari Oli',
      bio: 'Master Plumber',
      yearsExperience: 7,
      verificationStatus: 'VERIFIED',
      verificationNote: '',
      isVerified: true,
      idDocumentType: 'CITIZENSHIP',
      hasIdDocument: true,
      isAvailable: true,
      averageRating: '4.90',
      totalReviews: 14,
      services: _services,
      serviceAreas: const [],
    );
  }

  @override
  Future<List<ServiceCatalogItemModel>> fetchAllActiveServices() async {
    return const [
      ServiceCatalogItemModel(
        id: 'cat-svc-1',
        categoryName: 'Plumbing',
        name: 'Tap & Pipe Repair',
        description: 'Leaky taps and joints',
      ),
      ServiceCatalogItemModel(
        id: 'cat-svc-2',
        categoryName: 'Electrical',
        name: 'MCB Panel Upgrade',
        description: 'Main breaker replacement & testing',
      ),
    ];
  }

  @override
  Future<void> addServiceOffering({
    required String serviceId,
    String description = '',
    String? minPrice,
    String? maxPrice,
  }) async {
    addCalls++;
  }

  @override
  Future<void> updateServiceOffering(
    String id, {
    String? description,
    String? minPrice,
    String? maxPrice,
    bool? isActive,
  }) async {
    updateCalls++;
    _services = _services
        .map(
          (s) => s.id == id
              ? TechnicianServiceModel(
                  id: s.id,
                  serviceId: s.serviceId,
                  serviceName: s.serviceName,
                  categoryName: s.categoryName,
                  categorySlug: s.categorySlug,
                  description: description ?? s.description,
                  minPrice: (minPrice == null || minPrice.isEmpty) ? null : minPrice,
                  maxPrice: (maxPrice == null || maxPrice.isEmpty) ? null : maxPrice,
                )
              : s,
        )
        .toList();
  }

  @override
  Future<void> deleteServiceOffering(String id) async {
    deleteCalls++;
    _services = _services.where((s) => s.id != id).toList();
  }
}
