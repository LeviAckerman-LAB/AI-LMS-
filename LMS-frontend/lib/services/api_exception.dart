class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  bool get isUnauthorized {
    if (statusCode == 401) {
      return true;
    } else {
      return false;
    }
  }

  bool get isForbidden {
    if (statusCode == 403) {
      return true;
    } else {
      return false;
    }
  }

  bool get isNotFound {
    if (statusCode == 404) {
      return true;
    } else {
      return false;
    }
  }

  bool get isConflict {
    if (statusCode == 409) {
      return true;
    } else {
      return false;
    }
  }

  factory ApiException.network() {
    return const ApiException(
      'We could not reach the AI-LMS server. Check your connection and make sure the backend is running.',
      isNetworkError: true,
    );
  }

  factory ApiException.timeout() {
    return const ApiException(
      'The server took too long to respond. Please try again.',
      isNetworkError: true,
    );
  }

  @override
  String toString() {
    return message;
  }
}
