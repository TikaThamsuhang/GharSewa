import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gharsewa_app/app.dart';
import 'package:gharsewa_app/core/networking/api_client.dart';
import 'package:gharsewa_app/core/storage/token_storage.dart';
import 'package:gharsewa_app/features/customer/bookings/booking_detail_screen.dart';
import 'package:gharsewa_app/features/customer/models/customer_models.dart';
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

  testWidgets('Unauthenticated app boots to LoginScreen with API health status', (tester) async {
    final fakeStorage = _FakeTokenStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(fakeStorage),
          healthServiceProvider.overrideWith((ref) => _FakeHealthService(ref.watch(apiClientProvider))),
        ],
        child: const GharSewaApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('GHARSEWA'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create New Account'), findsOneWidget);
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
}
