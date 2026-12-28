/// Ambiente do app, definido em tempo de build:
/// `flutter run --dart-define=ENVIRONMENT=qa` (ou `prod`).
/// Sem a flag, assume QA para nunca cair em produção por acidente.
enum AppEnvironment { qa, prod }

class Env {
  static const String _raw =
      String.fromEnvironment('ENVIRONMENT', defaultValue: 'qa');

  static AppEnvironment get current =>
      _raw.toLowerCase() == 'prod' ? AppEnvironment.prod : AppEnvironment.qa;

  static bool get isProd => current == AppEnvironment.prod;
  static String get label => isProd ? 'PROD' : 'QA';

  // Config do Firebase por ambiente (preencher via --dart-define quando os
  // projetos QA/prod existirem; ver docs/ambientes.md). Sem config, o app
  // roda com dados seed em memória.
  static const String firebaseApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String firebaseAppId =
      String.fromEnvironment('FIREBASE_APP_ID');

  static bool get hasFirebaseConfig =>
      firebaseApiKey.isNotEmpty &&
      firebaseProjectId.isNotEmpty &&
      firebaseAppId.isNotEmpty;
}
