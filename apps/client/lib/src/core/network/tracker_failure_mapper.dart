import 'package:dio/dio.dart';

import '../errors/either.dart';
import '../errors/failure.dart';

abstract final class TrackerFailureMapper {
  static Future<Either<Failure, T>> guard<T>(
    Future<T> Function() action, {
    required String apiBaseUrl,
  }) async {
    try {
      return Right(await action());
    } catch (error, stackTrace) {
      if (error is! DioException) {
        return Left(Failure.fromException(error, stackTrace));
      }

      final response = error.response;
      final body = response?.data;
      final bodyMessage = switch (body) {
        Map() => body['error'] ?? body['message'],
        String() => body.trim(),
        _ => null,
      };
      final message = bodyMessage is String && bodyMessage.isNotEmpty
          ? bodyMessage
          : response == null
          ? 'Cannot reach the API service at $apiBaseUrl. Check that the gateway is running and that TRACKER_API_URL points to the correct host.'
          : 'API request failed (${response.statusCode ?? 'unknown status'}): ${error.message ?? 'No error details returned.'}';

      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return Left(
          TimeoutFailure(message, cause: error, stackTrace: stackTrace),
        );
      }
      if (error.type == DioExceptionType.cancel) {
        return Left(
          CancelledFailure(message, cause: error, stackTrace: stackTrace),
        );
      }
      if (response == null) {
        return Left(
          NetworkFailure(message, cause: error, stackTrace: stackTrace),
        );
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        return Left(
          AuthorizationFailure(message, cause: error, stackTrace: stackTrace),
        );
      }
      if (response.statusCode == 404) {
        return Left(
          NotFoundFailure(message, cause: error, stackTrace: stackTrace),
        );
      }
      if (response.statusCode != null &&
          response.statusCode! >= 400 &&
          response.statusCode! < 500) {
        return Left(
          ValidationFailure(message, cause: error, stackTrace: stackTrace),
        );
      }
      return Left(
        ServerFailure(
          message,
          statusCode: response.statusCode,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }
}
