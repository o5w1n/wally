import 'package:flutter/services.dart';

/// Constrains monetary inputs to digits and at most one `.` with at most 2 decimals (ERR-1).
class AmountInputFormatter extends TextInputFormatter {
  static final RegExp _validPattern = RegExp(r'^\d*(?:\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty || _validPattern.hasMatch(text)) {
      return newValue;
    }
    return oldValue;
  }
}
