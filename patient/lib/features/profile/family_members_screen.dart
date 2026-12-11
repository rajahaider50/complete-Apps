import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// My Family Members sub-screen CRUD (`patients/{uid}/familyMembers`, P12).
class FamilyMembersScreen extends ConsumerWidget {
  const FamilyMembersScreen({super.key});

  Future<void> _openAddSheet(
    BuildContext context,
    WidgetRef ref,
    String uid,
    LanguageCode lang,
  ) {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController relCtrl = TextEditingController();
    final TextEditingController ageCtrl = TextEditingController();
    String? error;

    return showHomigoModalSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModal) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    HomigoStrings.tr(lang, 'add_family_member'),
                    style: Theme.of(sCtx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  HomigoTextField(
                    label: HomigoStrings.tr(lang, 'other_family_name'),
                    controller: nameCtrl,
                    prefixIcon: LucideIcons.user,
                  ),
                  const SizedBox(height: 12),
                  HomigoTextField(
                    label: HomigoStrings.tr(lang, 'relation_label'),
                    controller: relCtrl,
                    prefixIcon: LucideIcons.users,
                  ),
                  const SizedBox(height: 12),
                  HomigoTextField(
                    label: HomigoStrings.tr(lang, 'age'),
                    controller: ageCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                  ),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      error!,
                      style: Theme.of(sCtx)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: HomigoColors.error),
                    ),
                  ],
                  const SizedBox(height: 18),
                  HomigoPrimaryButton(
                    label: HomigoStrings.tr(lang, 'save'),
                    onPressed: () async {
                      final int? age = int.tryParse(ageCtrl.text.trim());
                      if (nameCtrl.text.trim().length < 2 ||
                          relCtrl.text.trim().isEmpty ||
                          age == null ||
                          age < 1 ||
                          age > 120) {
                        setModal(() => error = 'Enter valid name, relation, and age.');
                        return;
                      }
                      await ref.read(patientRepositoryProvider).addFamilyMember(
                            uid,
                            name: nameCtrl.text.trim(),
                            relation: relCtrl.text.trim(),
                            age: age,
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final user = ref.watch(authUserProvider).valueOrNull;
    final AsyncValue<List<FamilyMember>> familyAsync =
        ref.watch(familyMembersProvider);

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'family_members_title'),
        showBack: true,
        actions: <Widget>[
          if (user != null)
            IconButton(
              tooltip: HomigoStrings.tr(lang, 'add_family_member'),
              onPressed: () => _openAddSheet(context, ref, user.uid, lang),
              icon: const Icon(LucideIcons.plus, size: 22),
            ),
        ],
      ),
      body: familyAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: HomigoListSkeleton(count: 3),
        ),
        error: (Object err, _) => HomigoErrorState(
          message: ErrorMapper.localize(err, lang),
          retryLabel: HomigoStrings.tr(lang, 'retry'),
          onRetry: () => ref.invalidate(familyMembersProvider),
        ),
        data: (List<FamilyMember> list) {
          if (list.isEmpty) {
            return HomigoEmptyState(
              icon: LucideIcons.users,
              message: HomigoStrings.tr(lang, 'no_family_members'),
              actionLabel: user != null
                  ? HomigoStrings.tr(lang, 'add_family_member')
                  : null,
              onAction: user != null
                  ? () => _openAddSheet(context, ref, user.uid, lang)
                  : null,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (BuildContext ctx, int i) {
              final FamilyMember fm = list[i];
              return HomigoCard(
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: HomigoColors.tealTint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.userRound,
                        size: 20,
                        color: HomigoColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            fm.name,
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          Text(
                            '${fm.relation} · ${fm.age} ${HomigoStrings.tr(lang, 'years_short')}',
                            style: Theme.of(ctx)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: HomigoColors.slate),
                          ),
                        ],
                      ),
                    ),
                    if (user != null)
                      IconButton(
                        tooltip: HomigoStrings.tr(lang, 'cancel'),
                        onPressed: () => ref
                            .read(patientRepositoryProvider)
                            .deleteFamilyMember(user.uid, fm.id),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 18,
                          color: HomigoColors.error,
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
