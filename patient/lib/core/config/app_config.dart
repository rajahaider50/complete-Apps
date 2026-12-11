/// Build-time non-secret configuration injected via `--dart-define`.
abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'HOMIGO_API_BASE_URL',
    defaultValue: 'https://homigo-care-admin.vercel.app/api',
  );

  static const String cloudinaryCloudName = String.fromEnvironment(
    'HOMIGO_CLOUDINARY_CLOUD_NAME',
    defaultValue: '',
  );

  static const String firestoreDatabaseId = String.fromEnvironment(
    'HOMIGO_FIRESTORE_DATABASE_ID',
    defaultValue:
        'ai-studio-android-homigoca-24b3df66-dda1-4227-8dd0-2416c1259fb7',
  );
}
