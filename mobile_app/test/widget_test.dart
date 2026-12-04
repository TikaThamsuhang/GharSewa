import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gharsewa_app/app.dart';
import 'package:gharsewa_app/core/networking/api_client.dart';
import 'package:gharsewa_app/core/storage/token_storage.dart';
import 'package:gharsewa_app/shared/models/user_model.dart';
import 'package:gharsewa_app/shared/services/health_service.dart';
import 'package:gharsewa_app/shared/widgets/async_state_view.dart';
import 'package:gharsewa_app/shared/widgets/status_badge.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
}
