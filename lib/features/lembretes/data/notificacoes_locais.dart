/// Ponte de notificações do aparelho (feature 13).
///
/// Na web, fala com o script em `web/index.html`: permissão da
/// Notification API, lembretes locais agendados (guardados no
/// navegador e reagendados ao reabrir o app) e registro do token
/// FCM com service worker em escopo próprio. Fora da web (testes,
/// app nativo futuro) é no-op: push nativo entra com as lojas.
export 'notificacoes_locais_stub.dart'
    if (dart.library.js_interop) 'notificacoes_locais_web.dart';
