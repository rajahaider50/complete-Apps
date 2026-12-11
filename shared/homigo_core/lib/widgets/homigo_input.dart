import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../design/homigo_colors.dart';
import '../design/homigo_motion.dart';
import '../design/homigo_spacing.dart';
import '../design/homigo_typography.dart';
import '../utils/phone_utils.dart';

/// Input field with label above, 16dp radius, 2px primary border on focus,
/// and inline error with Lucide alert icon (§7.4).
class HomigoTextField extends StatelessWidget {
  const HomigoTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.readOnly = false,
    this.prefixIcon,
    this.onChanged,
    this.inputFormatters,
    this.textDirection,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? errorText;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;
  final bool readOnly;
  final IconData? prefixIcon;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: HomigoColors.ink,
              ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          maxLines: maxLines,
          maxLength: maxLength,
          onChanged: onChanged,
          inputFormatters: inputFormatters,
          textDirection: textDirection,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: readOnly ? HomigoColors.slate : HomigoColors.ink,
              ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: HomigoColors.slate.withValues(alpha: 0.65),
                ),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 20, color: HomigoColors.slate)
                : null,
            fillColor: readOnly ? HomigoColors.bg : HomigoColors.surface,
            counterText: maxLength != null ? null : '',
          ),
        ),
        if (errorText != null && errorText!.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.circleAlert,
                size: 15,
                color: HomigoColors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  errorText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: HomigoColors.error,
                      ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Pakistani phone number field (`+92` fixed LTR chip + `03XX-XXXXXXX`, §4.4 & §7.4).
class HomigoPhoneField extends StatelessWidget {
  const HomigoPhoneField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    this.errorText,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: <Widget>[
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: HomigoColors.tealTint,
                  borderRadius: BorderRadius.circular(HomigoSpacing.radiusInput),
                  border: Border.all(color: HomigoColors.line),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+92',
                  style: HomigoTypography.tabular.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: HomigoColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.phone,
                  autofillHints: const <String>[AutofillHints.telephoneNumber],
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(12),
                  ],
                  onChanged: (String value) {
                    final String formatted = PhoneUtils.formatInput03xx(value);
                    if (formatted != value) {
                      controller.value = TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(
                          offset: formatted.length,
                        ),
                      );
                    }
                    onChanged?.call(formatted);
                  },
                  style: HomigoTypography.tabular.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: HomigoColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    prefixIcon: const Icon(
                      LucideIcons.phone,
                      size: 19,
                      color: HomigoColors.slate,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (errorText != null && errorText!.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.circleAlert,
                size: 15,
                color: HomigoColors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  errorText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: HomigoColors.error,
                      ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 6-cell OTP input with auto-advance, paste support, pop animation, shake on
/// wrong code, and green cells on success (§7.4 & §7.6).
class HomigoOtpField extends StatefulWidget {
  const HomigoOtpField({
    super.key,
    required this.onCompleted,
    this.hasError = false,
    this.isSuccess = false,
    this.onChanged,
  });

  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final bool hasError;
  final bool isSuccess;

  @override
  State<HomigoOtpField> createState() => HomigoOtpFieldState();
}

class HomigoOtpFieldState extends State<HomigoOtpField>
    with SingleTickerProviderStateMixin {
  final List<TextEditingController> _controllers =
      List<TextEditingController>.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
      List<FocusNode>.generate(6, (_) => FocusNode());
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void didUpdateWidget(covariant HomigoOtpField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasError && !oldWidget.hasError) {
      HapticFeedback.mediumImpact();
      _shakeController.forward(from: 0);
    }
  }

  void setCode(String code) {
    final String digits = code.replaceAll(RegExp(r'[^0-9]'), '');
    for (int i = 0; i < 6; i++) {
      _controllers[i].text = i < digits.length ? digits[i] : '';
    }
    setState(() {});
    widget.onChanged?.call(currentCode);
    if (digits.length >= 6) {
      FocusScope.of(context).unfocus();
      widget.onCompleted(digits.substring(0, 6));
    }
  }

  String get currentCode =>
      _controllers.map((TextEditingController c) => c.text).join();

  void clear() {
    for (final TextEditingController c in _controllers) {
      c.clear();
    }
    _focusNodes.first.requestFocus();
    setState(() {});
    widget.onChanged?.call('');
  }

  @override
  void dispose() {
    _shakeController.dispose();
    for (final TextEditingController c in _controllers) {
      c.dispose();
    }
    for (final FocusNode f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedBuilder(
        animation: _shakeController,
        builder: (BuildContext context, Widget? child) {
          final double t = _shakeController.value;
          final double dx = (t > 0 && t < 1)
              ? 6.0 * (1 - t) * ((t * 6).floor().isEven ? 1 : -1)
              : 0.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List<Widget>.generate(6, (int index) {
            final bool filled = _controllers[index].text.isNotEmpty;
            final Color borderColor = widget.isSuccess
                ? HomigoColors.success
                : widget.hasError
                    ? HomigoColors.error
                    : filled
                        ? HomigoColors.primary
                        : HomigoColors.line;
            final Color bgColor = widget.isSuccess
                ? HomigoColors.successTint
                : HomigoColors.surface;

            return SizedBox(
              width: 48,
              height: 56,
              child: AnimatedScale(
                scale: filled ? 1.03 : 1.0,
                duration: HomigoMotion.fast,
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  autofillHints: index == 0
                      ? const <String>[AutofillHints.oneTimeCode]
                      : null,
                  style: HomigoTypography.tabular.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: widget.isSuccess
                        ? HomigoColors.success
                        : HomigoColors.ink,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: bgColor,
                    contentPadding: EdgeInsets.zero,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor, width: 1.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: widget.hasError
                            ? HomigoColors.error
                            : HomigoColors.primary,
                        width: 2,
                      ),
                    ),
                  ),
                  onChanged: (String val) {
                    if (val.length > 1) {
                      setCode(val);
                      return;
                    }
                    if (val.isEmpty && index > 0) {
                      _focusNodes[index - 1].requestFocus();
                    } else if (val.isNotEmpty && index < 5) {
                      _focusNodes[index + 1].requestFocus();
                    }
                    setState(() {});
                    final String code = currentCode;
                    widget.onChanged?.call(code);
                    if (code.length == 6) {
                      FocusScope.of(context).unfocus();
                      widget.onCompleted(code);
                    }
                  },
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
