/// Fora da web não há Notification API nem FCM web.
String permissaoNotificacao() => 'unsupported';

Future<String> pedirPermissaoNotificacao() async => 'unsupported';

void agendarNotificacaoLocal({
  required String id,
  required DateTime quando,
  required DateTime expiraEm,
  required String titulo,
  required String corpo,
}) {}

void cancelarNotificacoesLocais(String prefixoId) {}

Future<String?> registrarTokenPush({
  required String configJson,
  required String vapidKey,
}) async =>
    null;
