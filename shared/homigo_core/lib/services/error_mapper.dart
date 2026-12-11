import '../l10n/homigo_strings.dart';
import '../models/enums.dart';
import 'api_client.dart';

/// Maps backend error codes and network exceptions to localized EN/UR messages (§4.4).
abstract final class ErrorMapper {
  static String localize(Object error, LanguageCode lang) {
    if (error is ApiException) {
      switch (error.code) {
        case 'OTP_COOLDOWN':
          return HomigoStrings.tr(lang, 'otp_cooldown');
        case 'OTP_LOCKED':
          return HomigoStrings.tr(lang, 'otp_locked');
        case 'OTP_EXPIRED':
          return HomigoStrings.tr(lang, 'otp_expired');
        case 'OTP_INVALID':
          return HomigoStrings.tr(lang, 'otp_invalid');
        case 'WHATSAPP_DELIVERY_FAILED':
          return HomigoStrings.tr(lang, 'whatsapp_failed');
        case 'ACCOUNT_SUSPENDED':
          return HomigoStrings.tr(lang, 'account_suspended');
        case 'INVALID_PHONE':
          return HomigoStrings.tr(lang, 'phone_invalid');
        default:
          return error.message;
      }
    }
    return error.toString();
  }
}
