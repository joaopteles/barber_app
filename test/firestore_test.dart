import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rente/core/env.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio_firestore.dart';

void main() {
  group('serialização Firestore', () {
    test('barbearia vai e volta', () {
      const b = Barbearia(
        id: 'b1',
        nome: 'Dom Corte',
        slug: 'domcorte',
        bairro: 'Centro',
        cidade: 'Juatuba',
        nota: 4.9,
        avaliacoes: 312,
      );
      final volta = barbeariaDeMap('b1', barbeariaParaMap(b));
      expect(volta.nome, 'Dom Corte');
      expect(volta.slug, 'domcorte');
      expect(volta.nota, 4.9);
      expect(volta.linkPublico,
          'https://joaopteles.github.io/barber_app/#/b/domcorte');
    });

    test('barbeiro com jornada vai e volta', () {
      final b = Barbeiro(
        id: 'bar1',
        barbeariaId: 'b1',
        nome: 'Dom',
        papel: Papel.dono,
        jornada: {
          1: [(540, 720), (780, 1140)],
          6: [(480, 960)],
        },
      );
      final volta = barbeiroDeMap('bar1', barbeiroParaMap(b));
      expect(volta.jornada[1], [(540, 720), (780, 1140)]);
      expect(volta.jornada[6], [(480, 960)]);
      expect(volta.papel, Papel.dono);
    });

    test('agendamento com Timestamp vai e volta', () {
      final a = Agendamento(
        id: 'ag1',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Carlos',
        clienteTelefone: '(31) 99999-8888',
        inicio: DateTime(2026, 12, 29, 10),
        fim: DateTime(2026, 12, 29, 10, 30),
      );
      final mapa = agendamentoParaMap(a);
      expect(mapa['inicio'], isA<Timestamp>());
      final volta = agendamentoDeMap('ag1', mapa);
      expect(volta.inicio, a.inicio);
      expect(volta.clienteTelefone, '(31) 99999-8888');
      expect(volta.status, StatusAgendamento.confirmado);
    });
  });

  group('config Firebase por ambiente', () {
    test('QA aponta para navalha-qa por padrão', () {
      // Sem --dart-define ENVIRONMENT, o padrão é QA.
      expect(Env.isProd, isFalse);
      expect(Env.firebaseOptions.projectId, 'navalha-qa');
    });
  });
}
