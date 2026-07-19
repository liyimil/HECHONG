class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.statusCode, this.details});

  final String code;
  final String message;
  final int? statusCode;
  final Object? details;

  bool get isRetryable => statusCode == null || statusCode! >= 500;

  @override
  String toString() => '$code: $message';
}
