import 'package:dio/dio.dart';

/// Shared HTTP client setup for tracker API feature data sources.
class TrackerApiClient {
  TrackerApiClient._();

  static Dio create({required String baseUrl, String? token}) => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    ),
  );
}
