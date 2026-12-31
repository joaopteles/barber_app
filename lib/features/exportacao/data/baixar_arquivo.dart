/// Download de arquivo gerado no app (CSV de exportação).
/// Na web baixa pelo navegador; fora da web (testes/nativo
/// futuro) devolve false e a tela avisa.
export 'baixar_arquivo_stub.dart'
    if (dart.library.js_interop) 'baixar_arquivo_web.dart';
