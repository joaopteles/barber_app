import 'dart:js_interop';

/// Ponte com o script em web/index.html que captura o
/// `beforeinstallprompt` (botão "Instalar app" estilo Santander).
@JS('navalhaPwaInstalavel')
external bool _instalavel();

@JS('navalhaPwaEhIos')
external bool _ehIos();

@JS('navalhaPwaInstalar')
external JSPromise<JSBoolean> _instalar();

bool pwaInstalavel() {
  try {
    return _instalavel();
  } catch (_) {
    return false;
  }
}

bool pwaEhIos() {
  try {
    return _ehIos();
  } catch (_) {
    return false;
  }
}

Future<bool> pwaInstalar() async {
  try {
    final resultado = await _instalar().toDart;
    return resultado.toDart;
  } catch (_) {
    return false;
  }
}
