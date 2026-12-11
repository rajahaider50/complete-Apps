import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import 'public_preview_sheet.dart';

/// Professional Profile & Settings Screen (D9).
/// Supports live editing of all fields except phone (§6.1), photo replacement,
/// Public-profile preview ([ADD-11]), EN/UR toggle, Help/FAQ, Disclaimer, and Logout.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _hydratedProId;
  bool _editing = false;
  bool _saving = false;
  bool _uploadingPhoto = false;
  String? _errorText;

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _licenseCtrl = TextEditingController();
  final TextEditingController _expCtrl = TextEditingController();
  final TextEditingController _feeCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();

  Gender _gender = Gender.male;
  String _city = HomigoConstants.cities.first;
  ProfessionType _professionType = ProfessionType.doctor;
  String _specialty =
      HomigoConstants.specialtiesByType[ProfessionType.doctor]!.first;
  WorkMode _workMode = WorkMode.home;
  String _photoUrl = '';
  String _photoPublicId = '';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _ageCtrl.dispose();
    _licenseCtrl.dispose();
    _expCtrl.dispose();
    _feeCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _hydrateFrom(Professional pro) {
    if (_hydratedProId == pro.id && _editing) return;
    _hydratedProId = pro.id;
    _nameCtrl.text = pro.fullName;
    _emailCtrl.text = pro.email ?? '';
    _ageCtrl.text = pro.age > 0 ? pro.age.toString() : '';
    _licenseCtrl.text = pro.licenseNo ?? '';
    _expCtrl.text = pro.experienceYears.toString();
    _feeCtrl.text = pro.feePKR != null ? pro.feePKR.toString() : '';
    _bioCtrl.text = pro.bio ?? '';
    _gender = pro.gender;
    _city = HomigoConstants.cities.contains(pro.city)
        ? pro.city
        : HomigoConstants.cities.first;
    _professionType = pro.professionType;
    final List<String> specs =
        HomigoConstants.specialtiesByType[_professionType] ??
            const <String>['General Physician'];
    _specialty = specs.contains(pro.specialty) ? pro.specialty : specs.first;
    _workMode = pro.workMode;
    _photoUrl = pro.photoUrl;
    _photoPublicId = pro.photoPublicId;
  }

  Future<void> _replacePhoto(ImageSource source, LanguageCode lang) async {
    if (ref.read(isOfflineProvider).valueOrNull == true) {
      setState(() => _errorText = HomigoStrings.tr(lang, 'offline_action_disabled'));
      return;
    }
    try {
      final XFile? picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null) return;
      setState(() {
        _uploadingPhoto = true;
        _errorText = null;
      });
      final String compressedPath = await NativeBridge.compressImage(
        picked.path,
        maxBytes: 500 * 1024,
        maxSide: 1080,
      );
      final File file = File(compressedPath);
      final String? token =
          await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null || token.isEmpty) {
        throw Exception('Session expired.');
      }
      final api = ref.read(apiClientProvider);
      final SignedUploadParams signed = await api.signUpload(
        idToken: token,
        purpose: 'photo',
      );
      final CloudinaryUploadResult uploaded = await api.uploadToCloudinary(
        file: file,
        params: signed,
      );
      setState(() {
        _photoUrl = uploaded.secureUrl;
        _photoPublicId = uploaded.publicId;
      });
    } catch (e) {
      setState(() => _errorText = ErrorMapper.localize(e, lang));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _saveProfile(Professional pro, LanguageCode lang) async {
    final int? age = int.tryParse(_ageCtrl.text.trim());
    final int? exp = int.tryParse(_expCtrl.text.trim());
    final String feeText = _feeCtrl.text.trim();
    final int? fee = feeText.isEmpty ? null : int.tryParse(feeText);

    if (_nameCtrl.text.trim().length < 2 ||
        age == null ||
        age < 18 ||
        age > 80 ||
        exp == null ||
        exp < 0 ||
        exp > 40 ||
        (feeText.isNotEmpty && (fee == null || fee < 0))) {
      setState(() => _errorText = 'Please verify name, age (18-80), experience (0-40), and fee.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final Professional updated = pro.copyWith(
        fullName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        gender: _gender,
        city: _city,
        age: age,
        photoUrl: _photoUrl,
        photoPublicId: _photoPublicId,
        professionType: _professionType,
        specialty: _specialty,
        licenseNo: _licenseCtrl.text.trim(),
        experienceYears: exp,
        workMode: _workMode,
        feePKR: fee,
        clearFee: fee == null,
        bio: _bioCtrl.text.trim(),
      );

      await ref.read(professionalRepositoryProvider).updateProfile(updated);
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(HomigoStrings.tr(lang, 'profile_saved'))),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = ErrorMapper.localize(e, lang));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout(Professional? pro) async {
    if (pro != null) {
      await ref
          .read(professionalRepositoryProvider)
          .setOnlinePresence(pro.id, false);
    }
    ref.read(onlinePresenceProvider.notifier).state = false;
    ref.read(isEditModeReapplyProvider.notifier).state = false;
    await FirebaseAuth.instance.signOut();
    if (mounted) context.go('/login');
  }

  void _openHelpFaq(LanguageCode lang) {
    showHomigoModalSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                HomigoStrings.tr(lang, 'help_faq'),
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _FaqItem(
                q: HomigoStrings.tr(lang, 'faq_q1'),
                a: HomigoStrings.tr(lang, 'faq_a1'),
              ),
              _FaqItem(
                q: HomigoStrings.tr(lang, 'faq_q2'),
                a: HomigoStrings.tr(lang, 'faq_a2'),
              ),
              _FaqItem(
                q: HomigoStrings.tr(lang, 'faq_q3'),
                a: HomigoStrings.tr(lang, 'faq_a3'),
              ),
              const SizedBox(height: 12),
              HomigoSecondaryButton(
                label: HomigoStrings.tr(lang, 'close'),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final AsyncValue<Professional?> proAsync =
        ref.watch(currentProfessionalProvider);

    return Scaffold(
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'nav_profile'),
        actions: <Widget>[
          IconButton(
            tooltip: HomigoStrings.tr(lang, 'notifications'),
            onPressed: () => context.push('/notifications'),
            icon: const Icon(LucideIcons.bell, size: 22),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: HomigoLanguageToggle(
                current: lang,
                onChanged: (LanguageCode next) =>
                    ref.read(languageProvider.notifier).setLanguage(next),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (isOffline) HomigoOfflineBanner(lang: lang),
          Expanded(
            child: proAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(HomigoSpacing.screenGutter),
                child: HomigoListSkeleton(count: 3),
              ),
              error: (Object err, _) => HomigoErrorState(
                message: ErrorMapper.localize(err, lang),
                retryLabel: HomigoStrings.tr(lang, 'retry'),
                onRetry: () => ref.invalidate(currentProfessionalProvider),
              ),
              data: (Professional? pro) {
                if (pro == null) {
                  return HomigoEmptyState(
                    icon: LucideIcons.userRound,
                    message: HomigoStrings.tr(lang, 'locked_nav_desc'),
                    actionLabel: HomigoStrings.tr(lang, 'logout'),
                    onAction: () => _logout(null),
                  );
                }

                _hydrateFrom(pro);
                final List<String> specialties =
                    HomigoConstants.specialtiesByType[_professionType] ??
                        const <String>['General Physician'];

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    HomigoSpacing.screenGutter,
                    HomigoSpacing.screenGutter,
                    HomigoSpacing.screenGutter,
                    112,
                  ),
                  children: <Widget>[
                    // Summary Card
                    HomigoCard(
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: (_photoUrl.isNotEmpty
                                ? Image.network(
                                    _photoUrl,
                                    width: 68,
                                    height: 68,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _avatarFallback(),
                                  )
                                : _avatarFallback()),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  pro.fullName,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${pro.specialty} · ${pro.city}',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 4),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    pro.phone,
                                    style: HomigoTypography.tabular.copyWith(
                                      color: HomigoColors.slate,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          HomigoStatusPill(
                            status: pro.status.value,
                            lang: lang,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Action Buttons: Public Preview ([ADD-11]) + Edit Profile
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: HomigoSecondaryButton(
                            label: HomigoStrings.tr(lang, 'public_preview'),
                            icon: LucideIcons.eye,
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PublicPreviewSheet(
                                    pro: pro,
                                    lang: lang,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: HomigoSecondaryButton(
                            label: _editing
                                ? HomigoStrings.tr(lang, 'cancel')
                                : HomigoStrings.tr(lang, 'edit_profile'),
                            icon: _editing
                                ? LucideIcons.x
                                : LucideIcons.pencil,
                            onPressed: () => setState(() {
                              _errorText = null;
                              _editing = !_editing;
                              if (!_editing) {
                                _hydratedProId = null;
                                _hydrateFrom(pro);
                              }
                            }),
                          ),
                        ),
                      ],
                    ),

                    if (_editing) ...<Widget>[
                      const SizedBox(height: 14),
                      HomigoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              HomigoStrings.tr(lang, 'changes_live_notice'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: HomigoColors.primary),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: HomigoSecondaryButton(
                                    label: HomigoStrings.tr(lang, 'take_photo'),
                                    icon: LucideIcons.camera,
                                    loading: _uploadingPhoto,
                                    onPressed: isOffline
                                        ? null
                                        : () => _replacePhoto(
                                              ImageSource.camera,
                                              lang,
                                            ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: HomigoSecondaryButton(
                                    label: HomigoStrings.tr(
                                        lang, 'choose_gallery'),
                                    icon: LucideIcons.image,
                                    loading: _uploadingPhoto,
                                    onPressed: isOffline
                                        ? null
                                        : () => _replacePhoto(
                                              ImageSource.gallery,
                                              lang,
                                            ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            HomigoTextField(
                              controller: _nameCtrl,
                              label: HomigoStrings.tr(lang, 'full_name'),
                              prefixIcon: LucideIcons.userRound,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: HomigoTextField(
                                    controller: _ageCtrl,
                                    label: HomigoStrings.tr(lang, 'age'),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(2),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: _city,
                                    decoration: InputDecoration(
                                      labelText: HomigoStrings.tr(lang, 'city'),
                                    ),
                                    items: HomigoConstants.cities
                                        .map((String c) =>
                                            DropdownMenuItem<String>(
                                              value: c,
                                              child: Text(c),
                                            ))
                                        .toList(),
                                    onChanged: (String? v) {
                                      if (v != null) setState(() => _city = v);
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<Gender>(
                              value: _gender,
                              decoration: InputDecoration(
                                labelText: HomigoStrings.tr(lang, 'gender'),
                              ),
                              items: Gender.values
                                  .map((Gender g) => DropdownMenuItem<Gender>(
                                        value: g,
                                        child: Text(g.value),
                                      ))
                                  .toList(),
                              onChanged: (Gender? v) {
                                if (v != null) setState(() => _gender = v);
                              },
                            ),
                            const SizedBox(height: 12),
                            HomigoTextField(
                              controller: _emailCtrl,
                              label: HomigoStrings.tr(lang, 'email_optional'),
                              keyboardType: TextInputType.emailAddress,
                              prefixIcon: LucideIcons.mail,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<ProfessionType>(
                              value: _professionType,
                              decoration: InputDecoration(
                                labelText:
                                    HomigoStrings.tr(lang, 'profession_type'),
                              ),
                              items: ProfessionType.values
                                  .map((ProfessionType t) =>
                                      DropdownMenuItem<ProfessionType>(
                                        value: t,
                                        child: Text(t.value),
                                      ))
                                  .toList(),
                              onChanged: (ProfessionType? next) {
                                if (next == null) return;
                                final List<String> nextSpecs = HomigoConstants
                                        .specialtiesByType[next] ??
                                    const <String>['General Physician'];
                                setState(() {
                                  _professionType = next;
                                  _specialty = nextSpecs.first;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              value: _specialty,
                              decoration: InputDecoration(
                                labelText: HomigoStrings.tr(lang, 'specialty'),
                              ),
                              items: specialties
                                  .map((String s) => DropdownMenuItem<String>(
                                        value: s,
                                        child: Text(s),
                                      ))
                                  .toList(),
                              onChanged: (String? v) {
                                if (v != null) setState(() => _specialty = v);
                              },
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: HomigoTextField(
                                    controller: _expCtrl,
                                    label: HomigoStrings.tr(
                                        lang, 'experience_years'),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                      LengthLimitingTextInputFormatter(2),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: HomigoTextField(
                                    controller: _feeCtrl,
                                    label: HomigoStrings.tr(lang, 'fee_pkr'),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<WorkMode>(
                              value: _workMode,
                              decoration: InputDecoration(
                                labelText: HomigoStrings.tr(lang, 'work_mode'),
                              ),
                              items: WorkMode.values
                                  .map((WorkMode w) => DropdownMenuItem<WorkMode>(
                                        value: w,
                                        child: Text(w.value),
                                      ))
                                  .toList(),
                              onChanged: (WorkMode? v) {
                                if (v != null) setState(() => _workMode = v);
                              },
                            ),
                            const SizedBox(height: 12),
                            HomigoTextField(
                              controller: _licenseCtrl,
                              label: HomigoStrings.tr(lang, 'license_no'),
                            ),
                            const SizedBox(height: 12),
                            HomigoTextField(
                              controller: _bioCtrl,
                              label: HomigoStrings.tr(lang, 'bio'),
                              maxLines: 3,
                              maxLength: 300,
                            ),
                            if (_errorText != null) ...<Widget>[
                              const SizedBox(height: 8),
                              Text(
                                _errorText!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: HomigoColors.error),
                              ),
                            ],
                            const SizedBox(height: 14),
                            HomigoPrimaryButton(
                              label: HomigoStrings.tr(lang, 'save'),
                              icon: LucideIcons.check,
                              loading: _saving,
                              onPressed: isOffline
                                  ? null
                                  : () => _saveProfile(pro, lang),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Settings List Card
                    HomigoCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: <Widget>[
                          ListTile(
                            leading: const Icon(
                              LucideIcons.globe,
                              color: HomigoColors.primary,
                            ),
                            title: Text(HomigoStrings.tr(lang, 'language')),
                            trailing: HomigoLanguageToggle(
                              current: lang,
                              onChanged: (LanguageCode next) => ref
                                  .read(languageProvider.notifier)
                                  .setLanguage(next),
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              LucideIcons.circleHelp,
                              color: HomigoColors.primary,
                            ),
                            title: Text(HomigoStrings.tr(lang, 'help_faq')),
                            trailing: const Icon(LucideIcons.chevronRight, size: 18),
                            onTap: () => _openHelpFaq(lang),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              LucideIcons.logOut,
                              color: HomigoColors.error,
                            ),
                            title: Text(
                              HomigoStrings.tr(lang, 'logout'),
                              style: const TextStyle(color: HomigoColors.error),
                            ),
                            onTap: () => _logout(pro),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    HomigoDisclaimerBanner(
                      text: settings.disclaimer.resolve(lang),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarFallback() => Container(
        width: 68,
        height: 68,
        color: HomigoColors.tealTint,
        child: const Icon(
          LucideIcons.userRound,
          size: 30,
          color: HomigoColors.primary,
        ),
      );
}

class _FaqItem extends StatelessWidget {
  const _FaqItem({required this.q, required this.a});

  final String q;
  final String a;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            q,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: HomigoColors.primary,
                ),
          ),
          const SizedBox(height: 4),
          Text(a, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
