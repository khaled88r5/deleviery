class ServerException implements Exception {
  final String message;
  final String? code;
  ServerException(this.message, {this.code});
  @override
  String toString() => message;
}

class LocationException implements Exception {
  final String message;
  LocationException(this.message);
  @override
  String toString() => message;
}

class ValidationException implements Exception {
  final String message;
  ValidationException(this.message);
  @override
  String toString() => message;
}
