import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/config/app_config.dart';
import '../../core/providers/app_providers.dart';
import '../../core/widgets/patient_avatar.dart';

/// Create or edit Patient profile with avatar presets or Cloudinary photo upload (P3 & P12).
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({
    super.key,
    this.isEditing = false,
  });

  final bool isEditing;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final TextEditingController _emNameCtrl = TextEditingController();
  final TextEditingController _emPhoneCtrl = TextEditingController();

  Gender _gender = Gender.male;
  String _city = HomigoConstants.cities.first;
  String _avatarStyle = PatientAvatarPresets.ids.first;
  String? _avatarUrl;
  bool _hydrated = false;
  bool _uploading = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _notesCtrl.dispose();
    _emNameCtrl.dispose();
    _emPhoneCtrl.dispose();
    super.dispose();
  }

  void _hydrate(Patient p) {
    if (_hydrated) return;
    _hydrated = true;
    _nameCtrl.text = p.fullName;
    _ageCtrl.text = p.age > 0 ? p.age.toString() : '';
    _gender = p.gender;
    _city = HomigoConstants.cities.contains(p.city)
        ? p.city
        : HomigoConstants.cities.first;
    _avatarStyle = p.avatarStyle ?? PatientAvatarPresets.ids.first;
    _avatarUrl = p.avatarUrl;
    _notesCtrl.text = p.medicalNotes ?? '';
    _emNameCtrl.text = p.emergencyContact?.name ?? '';
    _emPhoneCtrl.text = p.emergencyContact?.phone ?? '';
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    final LanguageCode lang = ref.read(languageProvider);
    final XFile? file = await ImagePicker().pickImage(source: source);
    if (file == null) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      final String compressedPath = await NativeBridge.compressImage(
        file.path,
        maxBytes: 400 * 1024,
        maxSide: 800,
      );
      final User? user = FirebaseAuth.instance.currentUser;
      final String? token = await user?.getIdToken();
      if (token == null) throw Exception('Not signed in');

      final SignedUploadParams signed =
          await ref.read(apiClientProvider).signUpload(
                idToken: token,
                kind: 'avatar',
              );
      final String cloudName = signed.cloudName.isNotEmpty
          ? signed.cloudName
          : AppConfig.cloudinaryCloudName;
      if (cloudName.isEmpty) {
        throw Exception('Cloudinary not configured in Admin Integrations');
      }

      final CloudinaryUploadResult uploaded =
          await ref.read(apiClientProvider).uploadFileToCloudinary(
                file: File(compressedPath),
                cloudName: cloudName,
                signed: signed,
              );
      if (!mounted) return;
      setState(() => _avatarUrl = uploaded.secureUrl);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = ErrorMapper.localize(e, lang));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save(Patient current) async {
    final LanguageCode lang = ref.read(languageProvider);
    final String name = _nameCtrl.text.trim();
    final int? age = int.tryParse(_ageCtrl.text.trim());
    if (name.length < 2) {
      setState(() => _error = '${HomigoStrings.tr(lang, 'full_name')} required');
      return;
    }
    if (age == null || age < 1 || age > 120) {
      setState(() => _error = '${HomigoStrings.tr(lang, 'age')} (1–120)');
      return;
    }

    final String emPhoneRaw = _emPhoneCtrl.text.trim();
    EmergencyContact? emergencyContact;
    if (_emNameCtrl.text.trim().isNotEmpty || emPhoneRaw.isNotEmpty) {
      final String? norm = PhoneUtils.normalizePkPhone(emPhoneRaw);
      if (norm == null) {
        setState(() => _error = HomigoStrings.tr(lang, 'phone_invalid'));
        return;
      }
      emergencyContact = EmergencyContact(
        name: _emNameCtrl.text.trim().isEmpty
            ? 'Emergency Contact'
            : _emNameCtrl.text.trim(),
        phone: PhoneUtils.formatDisplay03xx(norm),
      );
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final Patient updated = current.copyWith(
        fullName: name,
        age: age,
        gender: _gender,
        city: _city,
        medicalNotes: _notesCtrl.text.trim(),
        clearMedicalNotes: _notesCtrl.text.trim().isEmpty,
        emergencyContact: emergencyContact,
        clearEmergencyContact: emergencyContact == null,
        avatarUrl: _avatarUrl,
        clearAvatarUrl: _avatarUrl == null,
        avatarStyle: _avatarStyle,
        languagePref: lang,
      );
      await ref.read(patientRepositoryProvider).saveProfile(updated);
      if (!mounted) return;
      if (widget.isEditing) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(HomigoStrings.tr(lang, 'profile_saved'))),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = ErrorMapper.localize(e, lang));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Patient? patient = ref.watch(currentPatientProvider).valueOrNull;
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;

    if (patient != null) {
      _hydrate(patient);
    }

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: widget.isEditing
            ? HomigoStrings.tr(lang, 'edit_profile')
            : HomigoStrings.tr(lang, 'patient_profile_setup_title'),
        showBack: widget.isEditing,
      ),
      body: patient == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (offline) ...<Widget>[
                      HomigoOfflineBanner(lang: lang),
                      const SizedBox(height: 12),
                    ],
                    if (!widget.isEditing) ...<Widget>[
                      Text(
                        HomigoStrings.tr(lang, 'patient_profile_setup_sub'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: HomigoColors.slate,
                            ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            HomigoStrings.tr(lang, 'avatar_choose_label'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: PatientAvatarWidget(
                              avatarUrl: _avatarUrl,
                              avatarStyle: _avatarStyle,
                              size: 84,
                            ),
                          ),
                          const SizedBox(height: 14),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: PatientAvatarPresets.ids
                                  .map((String preset) {
                                final bool selected =
                                    _avatarUrl == null && _avatarStyle == preset;
                                return Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                      end: 10),
                                  child: InkWell(
                                    onTap: () => setState(() {
                                      _avatarUrl = null;
                                      _avatarStyle = preset;
                                    }),
                                    borderRadius: BorderRadius.circular(99),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: selected
                                              ? HomigoColors.primary
                                              : Colors.transparent,
                                          width: 2.2,
                                        ),
                                      ),
                                      child: PatientAvatarWidget(
                                        avatarStyle: preset,
                                        size: 48,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: HomigoSecondaryButton(
                                  label: HomigoStrings.tr(lang, 'take_photo'),
                                  icon: LucideIcons.camera,
                                  onPressed: _uploading || offline
                                      ? null
                                      : () => _pickAndUploadPhoto(
                                          ImageSource.camera),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: HomigoSecondaryButton(
                                  label:
                                      HomigoStrings.tr(lang, 'choose_gallery'),
                                  icon: LucideIcons.image,
                                  onPressed: _uploading || offline
                                      ? null
                                      : () => _pickAndUploadPhoto(
                                          ImageSource.gallery),
                                ),
                              ),
                            ],
                          ),
                          if (_uploading) ...<Widget>[
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  HomigoStrings.tr(lang, 'uploading_photo'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          HomigoTextField(
                            label: '${HomigoStrings.tr(lang, 'full_name')} *',
                            controller: _nameCtrl,
                            prefixIcon: LucideIcons.user,
                          ),
                          const SizedBox(height: 14),
                          HomigoTextField(
                            label: '${HomigoStrings.tr(lang, 'age')} *',
                            controller: _ageCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(3),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '${HomigoStrings.tr(lang, 'gender')} *',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: Gender.values.map((Gender g) {
                              final String label = switch (g) {
                                Gender.male =>
                                  HomigoStrings.tr(lang, 'gender_male'),
                                Gender.female =>
                                  HomigoStrings.tr(lang, 'gender_female'),
                                Gender.other =>
                                  HomigoStrings.tr(lang, 'gender_other'),
                              };
                              return HomigoFilterChip(
                                label: label,
                                selected: _gender == g,
                                onTap: () => setState(() => _gender = g),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '${HomigoStrings.tr(lang, 'city')} *',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: _city,
                            items: HomigoConstants.cities
                                .map(
                                  (String c) => DropdownMenuItem<String>(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (String? next) {
                              if (next != null) setState(() => _city = next);
                            },
                          ),
                          const SizedBox(height: 14),
                          HomigoTextField(
                            label: HomigoStrings.tr(lang, 'phone_label'),
                            controller: TextEditingController(
                              text: PhoneUtils.formatDisplay03xx(patient.phone),
                            ),
                            readOnly: true,
                            prefixIcon: LucideIcons.phone,
                            textDirection: TextDirection.ltr,
                          ),
                          const SizedBox(height: 14),
                          HomigoTextField(
                            label: HomigoStrings.tr(
                                lang, 'optional_medical_notes'),
                            controller: _notesCtrl,
                            maxLines: 3,
                            maxLength: 300,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            HomigoStrings.tr(lang, 'emergency_contact_section'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          HomigoTextField(
                            label:
                                HomigoStrings.tr(lang, 'emergency_contact_name'),
                            controller: _emNameCtrl,
                            prefixIcon: LucideIcons.userCheck,
                          ),
                          const SizedBox(height: 12),
                          HomigoTextField(
                            label: HomigoStrings.tr(
                                lang, 'emergency_contact_phone'),
                            controller: _emPhoneCtrl,
                            hint: '03XX-XXXXXXX',
                            keyboardType: TextInputType.phone,
                            prefixIcon: LucideIcons.phoneCall,
                            textDirection: TextDirection.ltr,
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: HomigoColors.error),
                      ),
                    ],
                    const SizedBox(height: 20),
                    HomigoPrimaryButton(
                      label: HomigoStrings.tr(lang, 'patient_save_profile'),
                      loading: _saving,
                      onPressed: offline ? null : () => _save(patient),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
