/// Pakistani mobile phone formatting & normalization utilities (§4.4).
abstract final class PhoneUtils {
  /// Normalises 03XX-XXXXXXX, 03XXXXXXXXX, 923XXXXXXXXX, or +923XXXXXXXXX
  /// to canonical E.164 `+923XXXXXXXXX`. Returns null if invalid.
  static String? normalizePkPhone(String raw) {
    final String digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 11 && digits.startsWith('03')) {
      return '+92${digits.substring(1)}';
    }
    if (digits.length == 10 && digits.startsWith('3')) {
      return '+92$digits';
    }
    if (digits.length == 12 && digits.startsWith('923')) {
      return '+$digits';
    }
    return null;
  }

  /// Strips +92 / 0 and formats user typing as `03XX-XXXXXXX`.
  static String formatInput03xx(String raw) {
    String digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('92') && digits.length >= 12) {
      digits = '0${digits.substring(2)}';
    } else if (digits.startsWith('3') && digits.length <= 10) {
      digits = '0$digits';
    }
    if (digits.length > 11) {
      digits = digits.substring(0, 11);
    }
    if (digits.length <= 4) return digits;
    return '${digits.substring(0, 4)}-${digits.substring(4)}';
  }

  static String formatDisplay03xx(String raw) => toDisplay(raw);

  static bool isDemoPhone(String raw, {List<String>? whitelist}) {
    final String? normalized = normalizePkPhone(raw);
    if (normalized == null) return false;
    return (whitelist ?? const <String>[]).any(
      (String phone) => normalizePkPhone(phone) == normalized,
    );
  }

  static bool isValidPkPhone(String raw) => normalizePkPhone(raw) != null;

  static String toDisplay(String phoneE164) {
    final String? normalized = normalizePkPhone(phoneE164);
    if (normalized == null) return phoneE164;
    final String national = '0${normalized.substring(3)}';
    return '${national.substring(0, 4)}-${national.substring(4)}';
  }

  static String maskCnic(String raw) {
    final String digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 4) return '*****';
    return '*****-*******-${digits.substring(digits.length - 1)}';
  }
}
