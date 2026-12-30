import 'package:firebase_core/firebase_core.dart';

/// Ambiente do app, definido em tempo de build:
/// `flutter run --dart-define=ENVIRONMENT=qa` (ou `prod`).
/// Sem a flag, assume QA para nunca cair em produção por acidente.
///
/// Configs web do Firebase (criadas 28/12/2026, plano Spark):
/// QA = projeto `navalha-qa`; produção = `navalha-prod-485b0`
/// (`navalha-prod` já estava em uso). A apiKey web identifica o
/// projeto, não é segredo de servidor — quem protege os dados são
/// as regras do Firestore (firestore.rules) e o Auth. Qualquer
/// valor pode ser sobrescrito por --dart-define.
enum AppEnvironment { qa, prod }

class Env {
  static const String _raw =
      String.fromEnvironment('ENVIRONMENT', defaultValue: 'qa');

  static AppEnvironment get current =>
      _raw.toLowerCase() == 'prod' ? AppEnvironment.prod : AppEnvironment.qa;

  static bool get isProd => current == AppEnvironment.prod;
  static String get label => isProd ? 'PROD' : 'QA';

  static const String _apiKeyDefine =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String _projectIdDefine =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _appIdDefine = String.fromEnvironment('FIREBASE_APP_ID');

  static bool get hasFirebaseConfig => true;

  /// Chave VAPID (Web Push) do Cloud Messaging, por ambiente.
  /// Chaves públicas geradas em 30/12/2026 nos consoles Firebase
  /// (Configurações do projeto → Cloud Messaging → Certificados
  /// push da Web) dos projetos navalha-qa e navalha-prod-485b0.
  /// Pode ser sobrescrita por --dart-define=FCM_VAPID_KEY=...
  static const String _vapidQa =
      'BNzZN9dwTvtwvnqUYLbDvH0irl0UvZmmCQQRVk1sEX3jYz69IJAPwbcxiy9iVE8vLyj0Sc--Ar2oyWDaiRqsY5k';
  static const String _vapidProd =
      'BAQQROjOiaIsP3lwwus8T16noX7no3BUNxhRg5pLgANdh7MU0wgD0vQDDitIk9CW4hi0lfRpMNHmI9-sBpO2Ecs';
  static const String _vapidDefine = String.fromEnvironment('FCM_VAPID_KEY');

  static String get fcmVapidKey =>
      _vapidDefine.isNotEmpty ? _vapidDefine : (isProd ? _vapidProd : _vapidQa);

  static FirebaseOptions get firebaseOptions {
    if (isProd) {
      return FirebaseOptions(
        apiKey: _apiKeyDefine.isNotEmpty
            ? _apiKeyDefine
            : 'AIzaSyAdQY5csDiKVs4pGclzlrUA1bdJ3Pwy2vc',
        authDomain: 'navalha-prod-485b0.firebaseapp.com',
        projectId: _projectIdDefine.isNotEmpty
            ? _projectIdDefine
            : 'navalha-prod-485b0',
        storageBucket: 'navalha-prod-485b0.firebasestorage.app',
        messagingSenderId: '219706247494',
        appId: _appIdDefine.isNotEmpty
            ? _appIdDefine
            : '1:219706247494:web:9c3418ec3d7fb44bf0bd47',
      );
    }
    return FirebaseOptions(
      apiKey: _apiKeyDefine.isNotEmpty
          ? _apiKeyDefine
          : 'AIzaSyB9LROz0Kwjp7Zjx65csJeZwX0g_Hi0XFU',
      authDomain: 'navalha-qa.firebaseapp.com',
      projectId: _projectIdDefine.isNotEmpty ? _projectIdDefine : 'navalha-qa',
      storageBucket: 'navalha-qa.firebasestorage.app',
      messagingSenderId: '529215092751',
      appId: _appIdDefine.isNotEmpty
          ? _appIdDefine
          : '1:529215092751:web:22a0f37d005e992724cb7a',
    );
  }
}
