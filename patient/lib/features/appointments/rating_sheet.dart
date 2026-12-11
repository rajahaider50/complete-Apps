import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// 5-star visit rating bottom sheet updating reviews + appointment + pro avgRating (P10).
Future<void> showRatingSheet(
  BuildContext context, {
  required WidgetRef ref,
  required Appointment appointment,
  required String patientName,
  required LanguageCode lang,
}) {
  return showHomigoModalSheet<void>(
    context: context,
    builder: (BuildContext ctx) {
      return _RatingSheetBody(
        ref: ref,
        appointment: appointment,
        patientName: patientName,
        lang: lang,
      );
    },
  );
}

class _RatingSheetBody extends StatefulWidget {
  const _RatingSheetBody({
    required this.ref,
    required this.appointment,
    required this.patientName,
    required this.lang,
  });

  final WidgetRef ref;
  final Appointment appointment;
  final String patientName;
  final LanguageCode lang;

  @override
  State<_RatingSheetBody> createState() => _RatingSheetBodyState();
}

class _RatingSheetBodyState extends State<_RatingSheetBody> {
  final TextEditingController _commentCtrl = TextEditingController();
  int _stars = 5;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.ref.read(patientRepositoryProvider).submitRatingTransaction(
            appointment: widget.appointment,
            stars: _stars,
            comment: _commentCtrl.text.trim(),
            patientName: widget.patientName,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(HomigoStrings.tr(widget.lang, 'rating_thanks')),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = ErrorMapper.localize(e, widget.lang));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            HomigoStrings.tr(widget.lang, 'rate_visit_title'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.appointment.professionalName} · ${widget.appointment.date}',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: HomigoColors.slate),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(5, (int i) {
              final int val = i + 1;
              final bool filled = val <= _stars;
              return IconButton(
                tooltip: '$val',
                iconSize: 36,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => setState(() => _stars = val),
                icon: AnimatedScale(
                  scale: filled ? 1.1 : 0.95,
                  duration: HomigoMotion.fast,
                  child: Icon(
                    LucideIcons.star,
                    color: filled ? HomigoColors.warning : HomigoColors.line,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          HomigoTextField(
            label: HomigoStrings.tr(widget.lang, 'rate'),
            controller: _commentCtrl,
            hint: HomigoStrings.tr(widget.lang, 'rate_comment_hint'),
            maxLines: 3,
            maxLength: 200,
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: HomigoColors.error),
            ),
          ],
          const SizedBox(height: 16),
          HomigoPrimaryButton(
            label: HomigoStrings.tr(widget.lang, 'submit_rating'),
            loading: _submitting,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
