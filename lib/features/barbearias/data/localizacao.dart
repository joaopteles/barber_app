/// Localização atual do aparelho/navegador (feature 21).
///
/// Na web usa a Geolocation API do navegador (script em
/// `web/index.html`), sem chave de API: o navegador pede a
/// permissão e devolve latitude/longitude, ou null se a pessoa
/// negar, não houver suporte ou estourar o tempo. Fora da web
/// (testes, app nativo futuro) é null — a lista continua sem
/// ordenação por distância.
export 'localizacao_stub.dart'
    if (dart.library.js_interop) 'localizacao_web.dart';
