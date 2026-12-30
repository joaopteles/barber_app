import 'dart:js_interop';

/// Ponte com o script de lembretes em `web/index.html`
/// (Notification API + timers + token FCM).
@JS('renteNotifPermissao')
external String _permissao();

@JS('renteNotifPedir')
external JSPromise<JSString> _pedir();

@JS('renteNotifAgendar')
external void _agendar(
  String id,
  double quandoMs,
  double expiraMs,
  String titulo,
  String corpo,
);

@JS('renteNotifCancelar')
external void _cancelar(String prefixo);

@JS('rentePushToken')
external JSPromise<JSString?> _pushToken(String configJson, String vapidKey);

/// `granted`, `denied`, `default` ou `unsupported`.
String permissaoNotificacao() {
  try {
    return _permissao();
  } catch (_) {
    return 'unsupported';
  }
}

Future<String> pedirPermissaoNotificacao() async {
  try {
    return (await _pedir().toDart).toDart;
  } catch (_) {
    return permissaoNotificacao();
  }
}

/// Agenda a notificação neste aparelho. [expiraEm] é o início do
/// atendimento: depois disso o lembrete não faz mais sentido e é
/// descartado em vez de disparar atrasado.
void agendarNotificacaoLocal({
  required String id,
  required DateTime quando,
  required DateTime expiraEm,
  required String titulo,
  required String corpo,
}) {
  try {
    _agendar(
      id,
      quando.millisecondsSinceEpoch.toDouble(),
      expiraEm.millisecondsSinceEpoch.toDouble(),
      titulo,
      corpo,
    );
  } catch (_) {}
}

/// Cancela os lembretes locais cujo id começa com [prefixoId]
/// (o id do agendamento).
void cancelarNotificacoesLocais(String prefixoId) {
  try {
    _cancelar(prefixoId);
  } catch (_) {}
}

/// Registra o service worker do FCM e devolve o token deste
/// aparelho, ou null sem chave VAPID/sem suporte. O token é
/// salvo no Firestore para o envio servidor futuro; hoje nenhum
/// servidor envia (Spark sem Cloud Functions).
Future<String?> registrarTokenPush({
  required String configJson,
  required String vapidKey,
}) async {
  if (vapidKey.isEmpty) return null;
  try {
    final token = await _pushToken(configJson, vapidKey).toDart;
    return token?.toDart;
  } catch (_) {
    return null;
  }
}
