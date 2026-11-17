abstract class Failure {
  const Failure(this.message, {this.cause, this.stackTrace});

  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  static Failure fromException(Object error, StackTrace stackTrace) {
    if (error is FormatException) {
      return ParsingFailure(
        error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (error is ArgumentError) {
      return ValidationFailure(
        error.message?.toString() ?? 'The request contains invalid values.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
    return UnknownFailure(
      'An unexpected error occurred: $error',
      cause: error,
      stackTrace: stackTrace,
    );
  }

  @override
  String toString() => message;
}

class NetworkFailure extends Failure {
  const NetworkFailure(super.message, {super.cause, super.stackTrace});
}

class TimeoutFailure extends Failure {
  const TimeoutFailure(super.message, {super.cause, super.stackTrace});
}

class AuthorizationFailure extends Failure {
  const AuthorizationFailure(super.message, {super.cause, super.stackTrace});
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message, {super.cause, super.stackTrace});
}

class ServerFailure extends Failure {
  const ServerFailure(
    super.message, {
    this.statusCode,
    super.cause,
    super.stackTrace,
  });

  final int? statusCode;
}

class ParsingFailure extends Failure {
  const ParsingFailure(super.message, {super.cause, super.stackTrace});
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.cause, super.stackTrace});
}

class CancelledFailure extends Failure {
  const CancelledFailure(super.message, {super.cause, super.stackTrace});
}

class UnknownFailure extends Failure {
  const UnknownFailure(super.message, {super.cause, super.stackTrace});
}
