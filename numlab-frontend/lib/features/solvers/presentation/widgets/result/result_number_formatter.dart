import 'package:flutter/services.dart';

/// Formatting and clipboard helpers shared by numerical result widgets.
abstract final class ResultNumberFormatter {
  static const int defaultSignificantDigits = 8;

  static String format(
    dynamic value, {
    int significantDigits = defaultSignificantDigits,
  }) {
    if (value == null) return '—';
    if (value is bool) return value ? 'True' : 'False';
    if (value is num) return _formatNumber(value, significantDigits);
    if (value is List) {
      if (value.isEmpty) return '[]';
      if (value.every(_isPoint)) {
        return value.map(_formatPoint).join(' → ');
      }
      if (value.first is List) {
        if (value.every((item) => item is List && item.length >= 2)) {
          return value.map((item) => _formatPoint(item as List)).join(' → ');
        }
        return value.map(_formatListItem).join('\n');
      }
      if (value.first is Map) {
        return value.map(format).join(', ');
      }
      return '[ ${value.map(format).join(', ')} ]';
    }
    if (value is Map) {
      if (value.isEmpty) return '{}';
      if (_isPoint(value)) return _formatPoint(value);
      return value.entries
          .where((entry) => entry.value != null)
          .map(
            (entry) =>
                '${formatKeyLabel(entry.key.toString())}: ${format(entry.value)}',
          )
          .join(', ');
    }
    return value.toString();
  }

  static String fullPrecision(dynamic value) {
    if (value is num) return value.toString();
    return format(value);
  }

  static Future<void> copy(dynamic value) {
    return Clipboard.setData(ClipboardData(text: fullPrecision(value)));
  }

  static String formatKeyLabel(String key) {
    final buffer = StringBuffer();
    for (var index = 0; index < key.length; index++) {
      final char = key[index];
      if (index > 0 &&
          char.toUpperCase() == char &&
          char.toLowerCase() != char &&
          key[index - 1] != '_') {
        buffer.write(' ');
      }
      buffer.write(char == '_' ? ' ' : char);
    }
    final title = buffer.toString().trim();
    if (title.isEmpty) return key;
    return title[0].toUpperCase() + title.substring(1);
  }

  static bool _isPoint(dynamic value) {
    if (value is Map) {
      return (value.containsKey('x') || value.containsKey('X')) &&
          (value.containsKey('y') || value.containsKey('Y')) &&
          value.length == 2;
    }
    return value is List &&
        value.length >= 2 &&
        value[0] is num &&
        value[1] is num;
  }

  static String _formatPoint(dynamic value) {
    late final dynamic x;
    late final dynamic y;
    if (value is Map) {
      final point = Map<dynamic, dynamic>.from(value);
      x = point['x'] ?? point['X'];
      y = point['y'] ?? point['Y'];
    } else {
      final point = value as List<Object?>;
      x = point[0];
      y = point[1];
    }
    return '(${_formatPointCoordinate(x)}, ${_formatPointCoordinate(y)})';
  }

  static String _formatPointCoordinate(dynamic value) {
    if (value is! num || value == value.roundToDouble()) {
      return format(value);
    }
    return value.toStringAsFixed(4);
  }

  static String _formatListItem(dynamic row) {
    if (row is List) {
      return '[ ${row.map(format).join(', ')} ]';
    }
    return format(row);
  }

  static String _formatNumber(num value, int significantDigits) {
    if (value is double && !value.isFinite) return value.toString();
    if (value == 0) return '0';
    if (value is int ||
        (value.abs() <= 9007199254740991 && value == value.roundToDouble())) {
      return value.toInt().toString();
    }

    final magnitude = value.abs();
    if (magnitude >= 1000000 || magnitude < 0.0001) {
      return _formatScientific(value, significantDigits);
    }

    final text = value.toStringAsPrecision(significantDigits);
    if (text.contains('e')) return _normalizeExponent(text);
    return _trimTrailingZeros(text);
  }

  static String _formatScientific(num value, int significantDigits) {
    final text = value.toStringAsExponential(significantDigits - 1);
    final parts = text.split('e');
    final mantissa = _trimTrailingZeros(parts.first);
    final exponent = int.parse(parts.last);
    return '$mantissa × 10${_superscript(exponent)}';
  }

  static String _normalizeExponent(String value) {
    final parts = value.split('e');
    final mantissa = _trimTrailingZeros(parts.first);
    final exponent = int.tryParse(parts.last);
    return exponent == null ? value : '$mantissa × 10${_superscript(exponent)}';
  }

  static String _trimTrailingZeros(String value) {
    if (!value.contains('.')) return value;
    return value
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  static String _superscript(int value) {
    const digits = {
      '0': '⁰',
      '1': '¹',
      '2': '²',
      '3': '³',
      '4': '⁴',
      '5': '⁵',
      '6': '⁶',
      '7': '⁷',
      '8': '⁸',
      '9': '⁹',
      '-': '⁻',
    };
    return value.toString().split('').map((char) => digits[char]).join();
  }
}
