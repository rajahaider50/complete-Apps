import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import 'registration_draft.dart';

/// 3-Step Professional Registration Wizard (D2 Personal, D3 Professional,
/// D4 Documents & Review). Supports both fresh onboarding and Rejected Re-apply.
class RegistrationWizardScreen extends ConsumerStatefulWidget {
  const RegistrationWizardScreen({super.key});

  @override
  ConsumerState<RegistrationWizardScreen> createState() =>
      _RegistrationWizardScreenState();
}

class _RegistrationWizardScreenState
    extends ConsumerState<RegistrationWizardScreen> {
  int _step = 0; // 0 = D2, 1 = D3, 2 = D4
  bool _initialized = false;
  bool _uploadingPhoto = false;
  String? _uploadingDocType;
  bool _submitting = false;
  String? _uploadError;
  String? _submitError;

  late RegistrationDraft _draft;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _licenseCtrl = TextEditingController();
  final TextEditingController _feeCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _draft = RegistrationDraft();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _hydrateDraft();
    }
  }

  void _hydrateDraft() {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? 'local';
    final prefs = ref.read(sharedPrefsProvider);
    final Professional? existing =
        ref.read(currentProfessionalProvider).valueOrNull;
    final RegistrationDraft? saved = RegistrationDraft.load(prefs, uid);

    if (existing != null &&
        (existing.status == ProfessionalStatus.rejected ||
            existing.fullName.isNotEmpty)) {
      _draft = RegistrationDraft.fromProfessional(existing);
      if (saved != null && saved.fullName.isNotEmpty) {
        _draft = saved;
      }
    } else if (saved != null) {
      _draft = saved;
    }

    _nameCtrl.text = _draft.fullName;
    _ageCtrl.text = _draft.ageText;
    _emailCtrl.text = _draft.email;
    _licenseCtrl.text = _draft.licenseNo;
    _feeCtrl.text = _draft.feePkrText;
    _bioCtrl.text = _draft.bio;
  }

  void _persistDraft() {
    _draft.fullName = _nameCtrl.text;
    _draft.ageText = _ageCtrl.text;
    _draft.email = _emailCtrl.text;
    _draft.licenseNo = _licenseCtrl.text;
    _draft.feePkrText = _feeCtrl.text;
    _draft.bio = _bioCtrl.text;
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? 'local';
    final prefs = ref.read(sharedPrefsProvider);
    _draft.save(prefs, uid);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _emailCtrl.dispose();
    _licenseCtrl.dispose();
    _feeCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  bool get _isStep1Valid {
    final int? age = int.tryParse(_ageCtrl.text.trim());
    return _nameCtrl.text.trim().length >= 2 &&
        age != null &&
        age >= 18 &&
        age <= 80 &&
        _draft.photoUrl.isNotEmpty;
  }

  bool get _isStep2Valid {
    final String feeText = _feeCtrl.text.trim();
    final bool feeOk = feeText.isEmpty ||
        (int.tryParse(feeText) != null && int.parse(feeText) >= 0);
    return _draft.specialty.isNotEmpty &&
        _draft.experienceYears >= 0 &&
        _draft.experienceYears <= 40 &&
        feeOk &&
        _bioCtrl.text.length <= 300;
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    final LanguageCode lang = ref.read(languageProvider);
    if (ref.read(isOfflineProvider).valueOrNull == true) {
      setState(() => _uploadError = HomigoStrings.tr(lang, 'offline_action_disabled'));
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
        _uploadError = null;
      });

      final String compressedPath = await NativeBridge.compressImage(
        picked.path,
        maxBytes: 500 * 1024,
        maxSide: 1080,
      );
      final File file = File(compressedPath);
      final int bytes = await file.length();
      if (bytes > 500 * 1024) {
        throw Exception('Compressed photo exceeds 500 KB limit.');
      }

      final User? user = FirebaseAuth.instance.currentUser;
      final String? token = await user?.getIdToken();
      if (token == null || token.isEmpty) {
        throw Exception('Session expired. Please log in again.');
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
        _draft.photoUrl = uploaded.secureUrl;
        _draft.photoPublicId = uploaded.publicId;
      });
      _persistDraft();
    } catch (e) {
      setState(() => _uploadError = e.toString());
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _pickAndUploadDocument(DocumentType docType) async {
    final LanguageCode lang = ref.read(languageProvider);
    if (ref.read(isOfflineProvider).valueOrNull == true) {
      setState(() => _uploadError = HomigoStrings.tr(lang, 'offline_action_disabled'));
      return;
    }

    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['jpg', 'jpeg', 'png', 'pdf'],
      );
      if (result == null || result.files.isEmpty) return;

      final PlatformFile picked = result.files.first;
      if (picked.path == null) return;

      setState(() {
        _uploadingDocType = docType.value;
        _uploadError = null;
      });

      File uploadFile = File(picked.path!);
      final String ext = (picked.extension ?? '').toLowerCase();
      if (ext == 'jpg' || ext == 'jpeg' || ext == 'png') {
        final String compressedPath = await NativeBridge.compressImage(
          picked.path!,
          maxBytes: 1800 * 1024,
          maxSide: 1600,
        );
        uploadFile = File(compressedPath);
      }

      final int len = await uploadFile.length();
      if (len > 2 * 1024 * 1024) {
        throw Exception('Document exceeds 2 MB limit.');
      }

      final String? token =
          await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null || token.isEmpty) {
        throw Exception('Session expired.');
      }

      final api = ref.read(apiClientProvider);
      final SignedUploadParams signed = await api.signUpload(
        idToken: token,
        purpose: 'doc',
        docType: docType.value,
      );
      final CloudinaryUploadResult uploaded = await api.uploadToCloudinary(
        file: uploadFile,
        params: signed,
      );

      final ProfessionalDocument docEntry = ProfessionalDocument(
        type: docType,
        fileName: picked.name,
        publicId: uploaded.publicId,
        uploadedAt: DateTime.now().toUtc().toIso8601String(),
      );

      setState(() {
        _draft.documents.removeWhere(
          (ProfessionalDocument d) => d.type == docType,
        );
        _draft.documents.add(docEntry);
      });
      _persistDraft();
    } catch (e) {
      setState(() => _uploadError = e.toString());
    } finally {
      if (mounted) setState(() => _uploadingDocType = null);
    }
  }

  Future<void> _submitApplication() async {
    final LanguageCode lang = ref.read(languageProvider);
    if (ref.read(isOfflineProvider).valueOrNull == true) {
      setState(() => _submitError = HomigoStrings.tr(lang, 'offline_action_disabled'));
      return;
    }
    if (!_isStep1Valid || !_isStep2Valid) return;

    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final Professional? existing =
          ref.read(currentProfessionalProvider).valueOrNull;
      final String phone =
          existing?.phone ?? user.phoneNumber ?? '+923000000000';

      final Professional nextProfile = Professional(
        id: user.uid,
        fullName: _nameCtrl.text.trim(),
        phone: phone,
        email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        gender: _draft.gender,
        city: _draft.city,
        age: int.parse(_ageCtrl.text.trim()),
        photoUrl: _draft.photoUrl,
        photoPublicId: _draft.photoPublicId,
        professionType: _draft.professionType,
        specialty: _draft.specialty,
        licenseNo: _licenseCtrl.text.trim().isEmpty
            ? null
            : _licenseCtrl.text.trim(),
        experienceYears: _draft.experienceYears,
        workMode: _draft.workMode,
        feePKR: _feeCtrl.text.trim().isEmpty
            ? null
            : int.parse(_feeCtrl.text.trim()),
        bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        availability: existing?.availability ?? const AvailabilitySchedule(),
        acceptingBookings: existing?.acceptingBookings ?? true,
        documents: _draft.documents,
        status: ProfessionalStatus.pending,
        searchName: _nameCtrl.text.trim().toLowerCase(),
      );

      await ref.read(professionalRepositoryProvider).submitRegistration(
            profile: nextProfile,
            existingHistory: existing?.statusHistory ?? const <Map<String, dynamic>>[],
          );

      await RegistrationDraft.clear(ref.read(sharedPrefsProvider), user.uid);
      ref.read(isEditModeReapplyProvider.notifier).state = false;

      if (!mounted) return;
      context.go('/status');
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final Professional? existing =
        ref.watch(currentProfessionalProvider).valueOrNull;

    final String stepTitle = switch (_step) {
      0 => HomigoStrings.tr(lang, 'reg_step_1'),
      1 => HomigoStrings.tr(lang, 'reg_step_2'),
      _ => HomigoStrings.tr(lang, 'reg_step_3'),
    };

    return Scaffold(
      appBar: HomigoAppBar(
        title: stepTitle,
        showBack: _step > 0 || ref.watch(isEditModeReapplyProvider),
        leading: _step > 0
            ? IconButton(
                onPressed: () => setState(() => _step -= 1),
                icon: Icon(
                  Directionality.of(context) == TextDirection.rtl
                      ? LucideIcons.arrowRight
                      : LucideIcons.arrowLeft,
                ),
              )
            : null,
        actions: <Widget>[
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
          // Linear 3-step stepper bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Row(
              children: List<Widget>.generate(3, (int i) {
                final bool active = i <= _step;
                return Expanded(
                  child: AnimatedContainer(
                    duration: HomigoMotion.base,
                    height: 5,
                    margin: EdgeInsetsDirectional.only(end: i < 2 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: active ? HomigoColors.primary : HomigoColors.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(HomigoSpacing.screenGutter),
              child: switch (_step) {
                0 => _buildStep1Personal(lang, existing?.phone ?? ''),
                1 => _buildStep2Professional(lang),
                _ => _buildStep3Documents(lang),
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              decoration: const BoxDecoration(
                color: HomigoColors.surface,
                border: Border(top: BorderSide(color: HomigoColors.line)),
              ),
              child: Row(
                children: <Widget>[
                  if (_step > 0) ...<Widget>[
                    Expanded(
                      child: HomigoSecondaryButton(
                        label: HomigoStrings.tr(lang, 'back'),
                        onPressed: () => setState(() => _step -= 1),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: _step < 2
                        ? HomigoPrimaryButton(
                            label: HomigoStrings.tr(lang, 'next'),
                            onPressed: (_step == 0 ? _isStep1Valid : _isStep2Valid)
                                ? () {
                                    _persistDraft();
                                    setState(() => _step += 1);
                                  }
                                : null,
                          )
                        : HomigoPrimaryButton(
                            label: HomigoStrings.tr(lang, 'submit'),
                            icon: LucideIcons.circleCheck,
                            loading: _submitting,
                            onPressed: isOffline ? null : _submitApplication,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1Personal(LanguageCode lang, String phone) {
    final String displayPhone =
        phone.isNotEmpty ? PhoneUtils.toDisplay(phone) : '+92 ...';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Photo Picker Card
        HomigoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${HomigoStrings.tr(lang, 'profile_photo')} *',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 80,
                      height: 80,
                      color: HomigoColors.tealTint,
                      child: _uploadingPhoto
                          ? const Center(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              ),
                            )
                          : _draft.photoUrl.isNotEmpty
                              ? Image.network(
                                  _draft.photoUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    LucideIcons.userRound,
                                    size: 32,
                                    color: HomigoColors.primary,
                                  ),
                                )
                              : const Icon(
                                  LucideIcons.camera,
                                  size: 28,
                                  color: HomigoColors.primary,
                                ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: HomigoSecondaryButton(
                                label: HomigoStrings.tr(lang, 'take_photo'),
                                icon: LucideIcons.camera,
                                onPressed: _uploadingPhoto
                                    ? null
                                    : () => _pickAndUploadPhoto(
                                          ImageSource.camera,
                                        ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: HomigoSecondaryButton(
                                label: HomigoStrings.tr(lang, 'choose_gallery'),
                                icon: LucideIcons.image,
                                onPressed: _uploadingPhoto
                                    ? null
                                    : () => _pickAndUploadPhoto(
                                          ImageSource.gallery,
                                        ),
                              ),
                            ),
                          ],
                        ),
                        if (_draft.photoUrl.isEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            HomigoStrings.tr(lang, 'photo_required'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (_uploadError != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _uploadError!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: HomigoColors.error),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        HomigoTextField(
          label: '${HomigoStrings.tr(lang, 'full_name')} *',
          controller: _nameCtrl,
          hint: 'Dr. Ayesha Khan',
          prefixIcon: LucideIcons.userRound,
          onChanged: (_) {
            setState(() {});
            _persistDraft();
          },
        ),
        const SizedBox(height: 14),
        HomigoTextField(
          label: HomigoStrings.tr(lang, 'phone_label'),
          controller: TextEditingController(text: displayPhone),
          readOnly: true,
          prefixIcon: LucideIcons.phone,
          textDirection: TextDirection.ltr,
        ),
        const SizedBox(height: 14),
        Text(
          '${HomigoStrings.tr(lang, 'gender')} *',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: Gender.values.map((Gender g) {
            final String label = switch (g) {
              Gender.male => HomigoStrings.tr(lang, 'gender_male'),
              Gender.female => HomigoStrings.tr(lang, 'gender_female'),
              Gender.other => HomigoStrings.tr(lang, 'gender_other'),
            };
            return HomigoFilterChip(
              label: label,
              selected: _draft.gender == g,
              onTap: () {
                setState(() => _draft.gender = g);
                _persistDraft();
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${HomigoStrings.tr(lang, 'city')} *',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _draft.city,
                    items: HomigoConstants.cities
                        .map(
                          (String c) => DropdownMenuItem<String>(
                            value: c,
                            child: Text(c),
                          ),
                        )
                        .toList(),
                    onChanged: (String? val) {
                      if (val != null) {
                        setState(() => _draft.city = val);
                        _persistDraft();
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: HomigoTextField(
                label: '${HomigoStrings.tr(lang, 'age')} *',
                controller: _ageCtrl,
                hint: '32',
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                onChanged: (_) {
                  setState(() {});
                  _persistDraft();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        HomigoTextField(
          label: HomigoStrings.tr(lang, 'email_optional'),
          controller: _emailCtrl,
          hint: 'doctor@example.com',
          keyboardType: TextInputType.emailAddress,
          prefixIcon: LucideIcons.mail,
          textDirection: TextDirection.ltr,
          onChanged: (_) => _persistDraft(),
        ),
      ],
    );
  }

  Widget _buildStep2Professional(LanguageCode lang) {
    final List<String> specialties =
        HomigoConstants.specialtiesByType[_draft.professionType] ??
            <String>['General Physician'];
    if (!specialties.contains(_draft.specialty)) {
      _draft.specialty = specialties.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '${HomigoStrings.tr(lang, 'profession_type')} *',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<ProfessionType>(
          value: _draft.professionType,
          items: ProfessionType.values
              .map(
                (ProfessionType t) => DropdownMenuItem<ProfessionType>(
                  value: t,
                  child: Text(t.value.replaceAll('_', ' ')),
                ),
              )
              .toList(),
          onChanged: (ProfessionType? next) {
            if (next != null) {
              setState(() {
                _draft.professionType = next;
                _draft.specialty =
                    (HomigoConstants.specialtiesByType[next] ?? <String>['Other'])
                        .first;
              });
              _persistDraft();
            }
          },
        ),
        const SizedBox(height: 14),
        Text(
          '${HomigoStrings.tr(lang, 'specialty')} *',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _draft.specialty,
          items: specialties
              .map(
                (String s) => DropdownMenuItem<String>(
                  value: s,
                  child: Text(s),
                ),
              )
              .toList(),
          onChanged: (String? next) {
            if (next != null) {
              setState(() => _draft.specialty = next);
              _persistDraft();
            }
          },
        ),
        const SizedBox(height: 14),
        HomigoTextField(
          label: HomigoStrings.tr(lang, 'license_no'),
          controller: _licenseCtrl,
          hint: 'PMDC-12345-DEMO',
          prefixIcon: LucideIcons.shieldCheck,
          textDirection: TextDirection.ltr,
          onChanged: (_) => _persistDraft(),
        ),
        const SizedBox(height: 14),
        HomigoCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${HomigoStrings.tr(lang, 'experience_years')} *',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_draft.experienceYears} ${HomigoStrings.tr(lang, 'years_short')} (0–40)',
                      style: HomigoTypography.tabular.copyWith(
                        color: HomigoColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: <Widget>[
                  IconButton.outlined(
                    onPressed: _draft.experienceYears > 0
                        ? () {
                            setState(() => _draft.experienceYears -= 1);
                            _persistDraft();
                          }
                        : null,
                    icon: const Icon(LucideIcons.minus, size: 18),
                  ),
                  const SizedBox(width: 6),
                  IconButton.outlined(
                    onPressed: _draft.experienceYears < 40
                        ? () {
                            setState(() => _draft.experienceYears += 1);
                            _persistDraft();
                          }
                        : null,
                    icon: const Icon(LucideIcons.plus, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          HomigoStrings.tr(lang, 'work_mode'),
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: WorkMode.values.map((WorkMode mode) {
            final String label = switch (mode) {
              WorkMode.home => HomigoStrings.tr(lang, 'work_home'),
              WorkMode.clinic => HomigoStrings.tr(lang, 'work_clinic'),
              WorkMode.both => HomigoStrings.tr(lang, 'work_both'),
            };
            return HomigoFilterChip(
              label: label,
              selected: _draft.workMode == mode,
              onTap: () {
                setState(() => _draft.workMode = mode);
                _persistDraft();
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        HomigoTextField(
          label: HomigoStrings.tr(lang, 'fee_pkr'),
          controller: _feeCtrl,
          hint: '2000',
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) {
            setState(() {});
            _persistDraft();
          },
        ),
        const SizedBox(height: 14),
        HomigoTextField(
          label: HomigoStrings.tr(lang, 'bio'),
          controller: _bioCtrl,
          maxLines: 3,
          maxLength: 300,
          onChanged: (_) {
            setState(() {});
            _persistDraft();
          },
        ),
      ],
    );
  }

  Widget _buildStep3Documents(LanguageCode lang) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HomigoCard(
          color: HomigoColors.warningTint,
          borderColor: HomigoColors.warning.withValues(alpha: 0.4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                LucideIcons.triangleAlert,
                size: 20,
                color: HomigoColors.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      HomigoStrings.tr(lang, 'docs_notice'),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      HomigoStrings.tr(lang, 'docs_subnote'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_uploadError != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _uploadError!,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: HomigoColors.error),
          ),
        ],
        const SizedBox(height: 14),
        ...DocumentType.values.map((DocumentType docType) {
          final ProfessionalDocument? existingDoc = _draft.documents
              .where((ProfessionalDocument d) => d.type == docType)
              .firstOrNull;
          final bool busy = _uploadingDocType == docType.value;
          final String title = switch (docType) {
            DocumentType.cnic => HomigoStrings.tr(lang, 'doc_cnic'),
            DocumentType.license => HomigoStrings.tr(lang, 'doc_license'),
            DocumentType.degree => HomigoStrings.tr(lang, 'doc_degree'),
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: HomigoCard(
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: existingDoc != null
                          ? HomigoColors.successTint
                          : HomigoColors.tealTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: busy
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            existingDoc != null
                                ? LucideIcons.circleCheck
                                : LucideIcons.fileUp,
                            color: existingDoc != null
                                ? HomigoColors.success
                                : HomigoColors.primary,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          existingDoc != null
                              ? '${existingDoc.fileName} · ${HomigoStrings.tr(lang, 'uploaded')}'
                              : HomigoStrings.tr(lang, 'upload_file'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: existingDoc != null
                                    ? HomigoColors.success
                                    : HomigoColors.slate,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed:
                        busy ? null : () => _pickAndUploadDocument(docType),
                    child: Text(
                      existingDoc != null ? 'Replace' : 'Upload',
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        HomigoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                HomigoStrings.tr(lang, 'review_summary'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              Text('${_nameCtrl.text.trim()} · ${_draft.city}'),
              Text(
                '${_draft.professionType.value} · ${_draft.specialty} · ${_draft.experienceYears} ${HomigoStrings.tr(lang, 'years_short')}',
              ),
              if (_feeCtrl.text.trim().isNotEmpty)
                Text('PKR ${_feeCtrl.text.trim()}'),
            ],
          ),
        ),
        if (_submitError != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _submitError!,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: HomigoColors.error),
          ),
        ],
      ],
    );
  }
}
