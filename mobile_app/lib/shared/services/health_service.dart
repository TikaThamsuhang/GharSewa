import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/networking/api_client.dart';
import '../../core/networking/api_exception.dart';

class HealthService {
  HealthService(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> checkHealth() async {
    try {
      final response = await _client.dio.get(ApiConstants.health);
      return _client.unwrapData<Map<String, dynamic>>(response);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

final healthServiceProvider = Provider<HealthService>((ref) {
  return HealthService(ref.watch(apiClientProvider));
});
