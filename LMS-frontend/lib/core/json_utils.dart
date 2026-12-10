class JsonUtils {
  JsonUtils._();

  static String readString(dynamic value, {String fallback = ''}) {
    if (value is String) {
      return value;
    }
    if (value is num) {
      return value.toString();
    }
    if (value is bool) {
      return value.toString();
    }
    return fallback;
  }

  static String? readNullableString(dynamic value) {
    if (value is String) {
      if (value.trim().isEmpty) {
        return null;
      }
      return value;
    }
    if (value is num) {
      return value.toString();
    }
    return null;
  }

  static int readInt(dynamic value, {int fallback = 0}) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      final int? parsed = int.tryParse(value);
      if (parsed != null) {
        return parsed;
      }
    }
    return fallback;
  }

  static double readDouble(dynamic value, {double fallback = 0}) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      final double? parsed = double.tryParse(value);
      if (parsed != null) {
        return parsed;
      }
    }
    return fallback;
  }

  static bool readBool(dynamic value, {bool fallback = false}) {
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    if (value is String) {
      final String normalized = value.toLowerCase().trim();
      if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
        return true;
      }
      if (normalized == 'false' || normalized == '0' || normalized == 'no') {
        return false;
      }
    }
    return fallback;
  }

  static Map<String, dynamic> readMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map<String, dynamic>((dynamic key, dynamic item) {
        return MapEntry<String, dynamic>(key.toString(), item);
      });
    }
    return <String, dynamic>{};
  }

  static List<dynamic> readList(dynamic value) {
    if (value is List) {
      return value;
    }
    return <dynamic>[];
  }
}
