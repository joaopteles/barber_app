import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/agendamento/domain/agenda.dart';
import 'package:rente/features/gestao/presentation/horarios_section.dart';
import 'package:rente/features/horarios/domain/intervalos.dart';

void main() {
  // Segunda-feira, 5 de janeiro de 2026.
  final segunda = DateTime(2026, 1, 5);
  const corte = Servico(
    id: 's1',
    barbeariaId: 'b1',
    nome: 'Corte',
    duracaoMinutos: 30,
    preco: 35,
  );

  test('dois intervalos geram grade com buraco no almoço', () {
    final barbeiro = Barbeiro(
      id: 'bar1',
      barbeariaId: 'b1',
      nome: 'Zé',
      jornada: {
        1: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
      },
    );
    final livres = horariosLivres(
      barbeiro: barbeiro,
      servico: corte,
      dia: segunda,
      agendamentos: const [],
      agora: DateTime(2026, 1, 1),
    );
    expect(livres.first, DateTime(2026, 1, 5, 9));
    expect(livres, contains(DateTime(2026, 1, 5, 11, 30)));
    expect(livres, isNot(contains(DateTime(2026, 1, 5, 12))));
    expect(livres, isNot(contains(DateTime(2026, 1, 5, 12, 30))));
    expect(livres, contains(DateTime(2026, 1, 5, 13)));
    expect(livres.last, DateTime(2026, 1, 5, 18, 30));
  });

  test('normalizar ordena, funde sobrepostos e descarta inválidos', () {
    expect(
      normalizarIntervalos([(780, 1140), (540, 720), (700, 800), (900, 800)]),
      [(540, 1140)],
    );
    expect(intervalosValidos([(540, 720), (780, 1140)]), isTrue);
    expect(intervalosValidos([(540, 800), (780, 1140)]), isFalse);
    expect(intervalosValidos([(720, 540)]), isFalse);
  });

  test('aplicar a outros dias copia intervalos e fechado', () {
    final horarios = <int, List<(int, int)>>{
      1: [(540, 720), (780, 1140)],
      6: [(480, 960)],
    };
    final aplicado = aplicarIntervalosADias(
      horarios,
      origem: 1,
      destinos: [2, 3, 6],
    );
    expect(aplicado[2], [(540, 720), (780, 1140)]);
    expect(aplicado[3], [(540, 720), (780, 1140)]);
    expect(aplicado[6], [(540, 720), (780, 1140)]);

    final fechado = aplicarIntervalosADias(
      aplicado,
      origem: 7, // domingo fechado
      destinos: [6],
    );
    expect(fechado.containsKey(6), isFalse);
  });

  test('migração: formato antigo abre/pausa/volta/fecha vira intervalos', () {
    expect(
      intervalosDoFormatoAntigo(
        abre: 540,
        pausaInicio: 720,
        pausaFim: 780,
        fecha: 1140,
      ),
      [(540, 720), (780, 1140)],
    );
    expect(intervalosDoFormatoAntigo(abre: 480, fecha: 960), [(480, 960)]);
    expect(intervalosDoFormatoAntigo(), isEmpty);

    // Documento gravado no formato antigo, funcionamento e jornada.
    final barbearia = barbeariaDeMap('b1', {
      'nome': 'Antiga',
      'funcionamento': {
        '1': {'abre': 540, 'pausaInicio': 720, 'pausaFim': 780, 'fecha': 1140},
        '6': {'abre': 480, 'fecha': 960},
        '7': {'fechado': true},
      },
      'excecoesHorario': {
        '2026-12-24': {
          'tipo': 'especial',
          'motivo': 'Véspera',
          'intervalos': {'abre': 540, 'fecha': 840},
        },
      },
    });
    expect(barbearia.funcionamento[1], [(540, 720), (780, 1140)]);
    expect(barbearia.funcionamento[6], [(480, 960)]);
    expect(barbearia.intervalosNoDia(DateTime(2026, 12, 24)), [(540, 840)]);

    final barbeiro = barbeiroDeMap('bar1', {
      'barbeariaId': 'b1',
      'nome': 'Zé',
      'jornada': {
        '1': {
          'abre': 540,
          'pausa': {'inicio': 720, 'fim': 780},
          'fecha': 1140
        },
      },
    });
    expect(barbeiro.jornada[1], [(540, 720), (780, 1140)]);

    // Ao salvar, já grava no formato de intervalos.
    final mapa = barbeariaParaMap(barbearia);
    expect((mapa['funcionamento'] as Map)['1'], [
      {'inicio': 540, 'fim': 720},
      {'inicio': 780, 'fim': 1140},
    ]);
  });

  test('exceção com dois intervalos limita a grade aos dois', () {
    final barbeiro = Barbeiro(
      id: 'bar1',
      barbeariaId: 'b1',
      nome: 'Zé',
      jornada: {
        1: [(8 * 60, 20 * 60)],
      },
    );
    final barbearia = Barbearia(
      id: 'b1',
      nome: 'Barbearia do Zé',
      bairro: 'Centro',
      cidade: 'Juatuba',
      funcionamento: {
        1: [(9 * 60, 19 * 60)],
      },
      excecoesHorario: {
        chaveData(segunda): const ExcecaoHorario(
          tipo: TipoExcecaoHorario.especial,
          intervalos: [(10 * 60, 12 * 60), (14 * 60, 16 * 60)],
          motivo: 'Véspera',
        ),
      },
    );
    final livres = horariosLivres(
      barbeiro: barbeiro,
      servico: corte,
      dia: segunda,
      agendamentos: const [],
      barbearia: barbearia,
      agora: DateTime(2026, 1, 1),
    );
    expect(livres.first, DateTime(2026, 1, 5, 10));
    expect(livres, isNot(contains(DateTime(2026, 1, 5, 12, 30))));
    expect(livres, contains(DateTime(2026, 1, 5, 14)));
    expect(livres.last, DateTime(2026, 1, 5, 15, 30));
  });

  testWidgets('editor da semana: adicionar, remover, fechado e aplicar',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var horarios = <int, List<(int, int)>>{
      1: [(540, 720), (780, 1140)],
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: EditorHorariosSemana(
                horarios: horarios,
                onSalvar: (novos) => setState(() => horarios = novos),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Sem conceito de pausa na tela; intervalos como no Google.
    expect(find.text('Pausa'), findsNothing);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    expect(find.text('Fechado'), findsWidgets);

    // Adicionar intervalo na segunda: entra depois do último.
    await tester.tap(find.byKey(const ValueKey('adicionar-intervalo-dia-1')));
    await tester.pumpAndSettle();
    expect(horarios[1], [(540, 720), (780, 1140), (1200, 1260)]);

    // Remover o intervalo adicionado.
    await tester.tap(find.byKey(const ValueKey('remover-intervalo-dia-1-2')));
    await tester.pumpAndSettle();
    expect(horarios[1], [(540, 720), (780, 1140)]);

    // Aplicar a segunda para terça e quarta.
    await tester.tap(find.byKey(const ValueKey('aplicar-outros-1')));
    await tester.pumpAndSettle();
    expect(find.text('Aplicar a outros dias'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('aplicar-dia-2')));
    await tester.tap(find.byKey(const ValueKey('aplicar-dia-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(horarios[2], [(540, 720), (780, 1140)]);
    expect(horarios[3], [(540, 720), (780, 1140)]);

    // Interruptor Fechado fecha a terça; desligar reabre no padrão.
    await tester.tap(find.byKey(const ValueKey('fechado-2')));
    await tester.pumpAndSettle();
    expect(horarios.containsKey(2), isFalse);
    await tester.tap(find.byKey(const ValueKey('fechado-2')));
    await tester.pumpAndSettle();
    expect(horarios[2], funcionamentoPadrao[2]);
  });
}
