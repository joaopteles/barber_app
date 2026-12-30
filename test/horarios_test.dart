import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rente/app_state.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/agendamento/domain/agenda.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/gestao/presentation/horarios_section.dart';
import 'package:rente/features/horarios/data/feriados_api.dart';
import 'package:rente/features/horarios/domain/feriados.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Segunda-feira, 5 de janeiro de 2026.
  final segunda = DateTime(2026, 1, 5);
  final barbeiro = Barbeiro(
    id: 'bar1',
    barbeariaId: 'b1',
    nome: 'Zé',
    jornada: {
      1: [(8 * 60, 20 * 60)],
    },
  );
  const corte = Servico(
    id: 's1',
    barbeariaId: 'b1',
    nome: 'Corte',
    duracaoMinutos: 30,
    preco: 35,
  );

  Barbearia barbeariaCom({
    Map<int, List<(int, int)>>? funcionamento,
    Map<String, ExcecaoHorario> excecoes = const {},
  }) =>
      Barbearia(
        id: 'b1',
        nome: 'Barbearia do Zé',
        bairro: 'Centro',
        cidade: 'Juatuba',
        funcionamento: funcionamento ??
            {
              1: [(9 * 60, 12 * 60), (13 * 60, 19 * 60)],
            },
        excecoesHorario: excecoes,
      );

  List<DateTime> livres(Barbearia barbearia, {DateTime? dia}) => horariosLivres(
        barbeiro: barbeiro,
        servico: corte,
        dia: dia ?? segunda,
        agendamentos: const [],
        barbearia: barbearia,
        agora: DateTime(2026, 1, 1),
      );

  test('grade respeita abertura, pausa e fechamento da barbearia', () {
    final horarios = livres(barbeariaCom());
    // Jornada do barbeiro é 8h–20h, mas a barbearia abre 9h,
    // pausa 12h–13h e fecha 19h.
    expect(horarios.first, DateTime(2026, 1, 5, 9));
    expect(horarios, isNot(contains(DateTime(2026, 1, 5, 8, 30))));
    expect(horarios, isNot(contains(DateTime(2026, 1, 5, 11, 40))));
    expect(horarios, contains(DateTime(2026, 1, 5, 11, 30)));
    expect(horarios, isNot(contains(DateTime(2026, 1, 5, 12, 30))));
    expect(horarios.last, DateTime(2026, 1, 5, 18, 30));
  });

  test('dia fechado na semana e exceção fechada não têm horários', () {
    final domingo = DateTime(2026, 1, 4);
    expect(livres(barbeariaCom(), dia: domingo), isEmpty);

    final fechada = barbeariaCom(excecoes: {
      chaveData(segunda): const ExcecaoHorario(
        tipo: TipoExcecaoHorario.fechado,
        motivo: 'Folga',
      ),
    });
    expect(livres(fechada), isEmpty);
  });

  test('horário especial limita a grade àquele dia', () {
    final especial = barbeariaCom(excecoes: {
      chaveData(segunda): const ExcecaoHorario(
        tipo: TipoExcecaoHorario.especial,
        intervalos: [(10 * 60, 14 * 60)],
        motivo: 'Véspera',
      ),
    });
    final horarios = livres(especial);
    expect(horarios.first, DateTime(2026, 1, 5, 10));
    expect(horarios.last, DateTime(2026, 1, 5, 13, 30));
  });

  test('exceção aberto mantém o horário normal da semana', () {
    final aberta = barbeariaCom(excecoes: {
      chaveData(segunda): const ExcecaoHorario(
        tipo: TipoExcecaoHorario.aberto,
        motivo: 'Feriado',
      ),
    });
    expect(livres(aberta).first, DateTime(2026, 1, 5, 9));
  });

  test('feriado da API fake é marcado e fechar preserva decisão', () {
    final feriados = parseFeriados(
      '[{"date":"2026-01-05","name":"Feriado Teste","type":"national"},'
      '{"date":"2026-12-25","name":"Natal","type":"national"},'
      '{"date":"invalida","name":"Quebrado"}]',
    );
    expect(feriados.length, 2);
    expect(feriados.first.nome, 'Feriado Teste');

    // Dono já decidiu abrir no Natal: aplicar "fechar nos
    // feriados" não sobrescreve a decisão dele.
    final barbearia = barbeariaCom(excecoes: {
      '2026-12-25': const ExcecaoHorario(
        tipo: TipoExcecaoHorario.aberto,
        motivo: 'Natal',
      ),
    });
    expect(feriadosPendentes(barbearia, feriados).length, 1);

    final fechada = fecharNosFeriados(barbearia, feriados);
    expect(
      fechada.excecoesHorario['2026-01-05']?.tipo,
      TipoExcecaoHorario.fechado,
    );
    expect(
      fechada.excecoesHorario['2026-12-25']?.tipo,
      TipoExcecaoHorario.aberto,
    );
    expect(livres(fechada), isEmpty);
  });

  test('falha da API não quebra: sem cache devolve vazio', () async {
    SharedPreferences.setMockInitialValues({});
    final feriados = await buscarFeriados(
      2026,
      buscador: (_) async => throw StateError('sem rede'),
    );
    expect(feriados, isEmpty);
  });

  test('cache local segura feriados quando a API falha depois', () async {
    SharedPreferences.setMockInitialValues({});
    const json = '[{"date":"2026-12-25","name":"Natal"}]';
    final primeira = await buscarFeriados(2026, buscador: (_) async => json);
    expect(primeira.single.nome, 'Natal');

    // Cache fresco: nem chama a API.
    var chamou = false;
    final segundaBusca = await buscarFeriados(
      2026,
      buscador: (_) async {
        chamou = true;
        throw StateError('sem rede');
      },
    );
    expect(segundaBusca.single.nome, 'Natal');
    expect(chamou, isFalse);
  });

  test('serialização Firestore de funcionamento e exceções', () {
    final barbearia = barbeariaCom(excecoes: {
      '2026-12-25': const ExcecaoHorario(
        tipo: TipoExcecaoHorario.especial,
        intervalos: [(9 * 60, 14 * 60)],
        motivo: 'Natal',
      ),
    });
    final volta = barbeariaDeMap('b1', barbeariaParaMap(barbearia));
    expect(volta.funcionamento[1], [(9 * 60, 12 * 60), (13 * 60, 19 * 60)]);
    expect(
      volta.excecoesHorario['2026-12-25']?.tipo,
      TipoExcecaoHorario.especial,
    );
    expect(
      volta.intervalosNoDia(DateTime(2026, 12, 25)),
      [(9 * 60, 14 * 60)],
    );

    // Documento antigo sem os campos: funcionamento padrão.
    final antiga = barbeariaDeMap('b1', {'nome': 'Antiga'});
    expect(antiga.funcionamento, funcionamentoPadrao);
    expect(antiga.excecoesHorario, isEmpty);
  });

  testWidgets('seção Horários mostra semana, calendário e feriado',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = RepositorioSeed();
    final cubit = AppCubit(repo, AuthRepositoryFake());
    addTearDown(cubit.close);
    final hoje = DateTime.now();
    final feriadoHoje =
        '[{"date":"${chaveData(hoje)}","name":"Feriado de Hoje"}]';

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SecaoHorarios(
                  barbearia: repo.barbearias().first,
                  buscadorFeriados: (_) async => feriadoHoje,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Segunda'), findsOneWidget);
    expect(find.text('Domingo'), findsOneWidget);
    expect(find.textContaining('sem decisão'), findsOneWidget);
    expect(find.text('Fechar nos feriados'), findsWidgets);
    expect(find.textContaining('Feriados nacionais'), findsOneWidget);
  });
}
