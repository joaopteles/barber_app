import 'dart:js_interop';

/// Ponte com o script em web/index.html que captura o
/// `beforeinstallprompt` (botão "Instalar app" estilo Santander).
@JS('rentePwaInstalavel')
external bool _instalavel();

@JS('rentePwaEhIos')
external bool _ehIos();

@JS('rentePwaInstalar')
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
