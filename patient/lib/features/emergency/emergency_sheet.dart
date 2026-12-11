import 'package:flutter/material.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Emergency Info Sheet ([ADD-01] / P-EMERG) — never claims ambulance dispatch.
Future<void> showEmergencySheet(
  BuildContext context, {
  required LanguageCode lang,
  required String emergencyNumber,
  EmergencyContact? emergencyContact,
}) {
  return showHomigoModalSheet<void>(
    context: context,
    builder: (BuildContext ctx) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: HomigoColors.errorTint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: HomigoColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.triangleAlert,
                    size: 26,
                    color: HomigoColors.error,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      HomigoStrings.tr(lang, 'emergency_title'),
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            color: HomigoColors.error,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              HomigoStrings.tr(lang, 'emergency_sheet_body'),
              style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(
                    color: HomigoColors.ink,
                  ),
            ),
            const SizedBox(height: 20),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: HomigoSpacing.buttonHeight,
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: HomigoColors.error,
                  foregroundColor: Colors.white,
                  shape: HomigoSpacing.pillShape(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
                onPressed: () async {
                  await NativeBridge.openDialer(emergencyNumber);
                },
                icon: const Icon(LucideIcons.phoneCall, size: 20),
                label: Text(
                  '${HomigoStrings.tr(lang, 'call_1122_cta')} ($emergencyNumber)',
                ),
              ),
            ),
            if (emergencyContact != null &&
                emergencyContact.phone.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              HomigoSecondaryButton(
                label:
                    '${HomigoStrings.tr(lang, 'call_emergency_contact')}: ${emergencyContact.name}',
                icon: LucideIcons.userCheck,
                onPressed: () async {
                  await NativeBridge.openDialer(emergencyContact.phone);
                },
              ),
            ],
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(HomigoStrings.tr(lang, 'close')),
            ),
          ],
        ),
      );
    },
  );
}
