import 'package:flutter_test/flutter_test.dart';
import 'package:navalha/data/models.dart';

void main() {
  group('montarLinkPublico', () {
    test('produção no GitHub Pages preserva o caminho /barber_app/', () {
      expect(
        montarLinkPublico(
          'domcorte',
          base: Uri.parse('https://joaopteles.github.io/barber_app/'),
        ),
        'https://joaopteles.github.io/barber_app/#/b/domcorte',
      );
    });

    test('QA/local usa a origem atual', () {
      expect(
        montarLinkPublico(
          'domcorte',
          base: Uri.parse('http://localhost:8080/'),
        ),
        'http://localhost:8080/#/b/domcorte',
      );
    });

    test('base sem barra final ganha barra antes da rota', () {
      expect(
        montarLinkPublico(
          'domcorte',
          base: Uri.parse('https://joaopteles.github.io/barber_app'),
        ),
        'https://joaopteles.github.io/barber_app/#/b/domcorte',
      );
    });

    test('fora da web (sem base http) cai para produção', () {
      expect(
        montarLinkPublico('domcorte', base: Uri.parse('file:///app/')),
        'https://joaopteles.github.io/barber_app/#/b/domcorte',
      );
    });

    test('QA em /qa/ gera link dentro do QA', () {
      expect(
        montarLinkPublico(
          'domcorte',
          base: Uri.parse('https://joaopteles.github.io/barber_app/qa/'),
        ),
        'https://joaopteles.github.io/barber_app/qa/#/b/domcorte',
      );
    });

    test('nunca aponta para navalha.app (outra empresa)', () {
      const b = Barbearia(
        id: '1',
        nome: 'Dom Corte',
        bairro: 'Centro',
        cidade: 'Juatuba',
        slug: 'domcorte',
      );
      expect(b.linkPublico, isNot(contains('navalha.app')));
      expect(b.linkPublico, contains('/#/b/domcorte'));
    });
  });
}
