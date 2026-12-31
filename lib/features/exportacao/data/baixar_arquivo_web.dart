import 'dart:js_interop';

/// Ponte com `window.renteBaixarArquivo` em `web/index.html`:
/// cria um Blob com o conteúdo e dispara o download no
/// navegador. BOM no início para o Excel abrir acentos certos.
@JS('renteBaixarArquivo')
external void _baixar(JSString nome, JSString conteudo);

Future<bool> baixarArquivo(String nome, String conteudo) async {
  try {
    _baixar(nome.toJS, '\uFEFF$conteudo'.toJS);
    return true;
  } catch (_) {
    return false;
  }
}
