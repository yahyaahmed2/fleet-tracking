import 'package:client/src/core/errors/failure.dart';
import 'package:client/src/features/fleet/data/data_sources/tracker_remote_data_source.dart';
import 'package:client/src/features/fleet/data/repositories/fleet_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converts an invalid API response into a parsing failure', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(requestOptions: options, data: <String, Object?>{}),
          );
        },
      ),
    );
    final repository = FleetRepositoryImpl(TrackerRemoteDataSource(dio: dio));

    final result = await repository.fetchDevices();

    expect(result.isLeft, isTrue);
    result.fold(
      (failure) => expect(failure, isA<ParsingFailure>()),
      (_) => fail('Expected the invalid response to produce a failure.'),
    );
  });

  test('converts connection errors into network failures', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://tracker.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              message: 'offline',
            ),
          );
        },
      ),
    );
    final repository = FleetRepositoryImpl(TrackerRemoteDataSource(dio: dio));

    final result = await repository.fetchDevices();

    expect(result.isLeft, isTrue);
    result.fold((failure) {
      expect(failure, isA<NetworkFailure>());
      expect(failure.message, contains('https://tracker.test'));
    }, (_) => fail('Expected the connection error to produce a failure.'));
  });
}
