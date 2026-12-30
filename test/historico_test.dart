import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/agendamento/domain/agenda.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/gestao/domain/historico.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:rente/features/gestao/presentation/historico_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _appDono(Widget filho, RepositorioSeed repo) {
  final cubit = AppCubit(repo, AuthRepositoryFake());
  cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: filho),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('marcação de atendimento', () {
    test('compareceu, concluído com extra e faltou mudam o status', () async {
      final repo = RepositorioSeed();
      await repo.marcarAtendimento('ag1',
          status: StatusAgendamento.compareceu);
      expect(repo.agendamentos('b1').firstWhere((a) => a.id == 'ag1').status,
          StatusAgendamento.compareceu);

      await repo.marcarAtendimento(
        'ag1',
        status: StatusAgendamento.concluido,
        extras: const [ServicoExtra(nome: 'Barba', preco: 25, servicoId: 's2')],
      );
      final concluido =
          repo.agendamentos('b1').firstWhere((a) => a.id == 'ag1');
      expect(concluido.status, StatusAgendamento.concluido);
      expect(concluido.totalExtras, 25);
      // Corte 35 + extra 25.
      expect(valorAtendimento(concluido, repo.servicos('b1')), 60);

      await repo.marcarAtendimento('ag3', status: StatusAgendamento.falta);
      final falta = repo.agendamentos('b1').firstWhere((a) => a.id == 'ag3');
      expect(falta.status, StatusAgendamento.falta);
      expect(valorAtendimento(falta, repo.servicos('b1')), 0);
    });

    test('passado sem marcação pode ser marcado depois; corrigir vale',
        () async {
      final repo = RepositorioSeed();
      // ag0 é passado confirmado (sem marcação).
      await repo.marcarAtendimento('ag0', status: StatusAgendamento.falta);
      expect(repo.agendamentos('b1').firstWhere((a) => a.id == 'ag0').status,
          StatusAgendamento.falta);
      await repo.marcarAtendimento('ag0',
          status: StatusAgendamento.concluido);
      expect(repo.agendamentos('b1').firstWhere((a) => a.id == 'ag0').status,
          StatusAgendamento.concluido);
    });

    test('cancelado não marca e extra inválido é barrado', () async {
      final repo = RepositorioSeed();
      repo.cancelarAgendamento('ag1');
      expect(
        () => repo.marcarAtendimento('ag1',
            status: StatusAgendamento.concluido),
        throwsStateError,
      );
      expect(
        () => repo.marcarAtendimento(
          'ag3',
          status: StatusAgendamento.concluido,
          extras: const [ServicoExtra(nome: '', preco: -1)],
        ),
        throwsStateError,
      );
    });

    test('compareceu ocupa o horário; falta libera', () {
      final repo = RepositorioSeed();
      final barbeiro = repo.barbeiros('b1').first;
      final servico = repo.servicos('b1').first;
      final amanha = DateTime.now().add(const Duration(days: 1));
      final dia = DateTime(amanha.year, amanha.month, amanha.day);
      // Garante um dia útil com jornada: procura o próximo.
      var d = dia;
      while ((barbeiro.jornada[d.weekday] ?? const []).isEmpty) {
        d = d.add(const Duration(days: 1));
      }
      Agendamento em(StatusAgendamento status) => Agendamento(
            id: 'x',
            barbeariaId: 'b1',
            barbeiroId: barbeiro.id,
            servicoId: servico.id,
            clienteNome: 'Cliente',
            inicio: DateTime(d.year, d.month, d.day, 10),
            fim: DateTime(d.year, d.month, d.day, 10, 30),
            status: status,
          );
      bool livre10(StatusAgendamento status) => horariosLivres(
            barbeiro: barbeiro,
            servico: servico,
            dia: d,
            agendamentos: [em(status)],
          ).contains(DateTime(d.year, d.month, d.day, 10));
      expect(livre10(StatusAgendamento.compareceu), isFalse);
      expect(livre10(StatusAgendamento.falta), isTrue);
    });
  });

  group('histórico e balanceamento', () {
    test('histórico do cliente lista passados, extras e faltas', () {
      final repo = RepositorioSeed();
      final referencia =
          repo.agendamentos('b1').firstWhere((a) => a.id == 'ag1');
      final historico = historicoDoCliente(
        repo.agendamentos('b1'),
        referencia,
        repo.servicos('b1'),
      );
      // Carlos M.: hoje (ag1), há 7 dias concluído com extra (ag5)
      // e há 14 dias concluído (ag7).
      expect(historico.atendimentos.length, 3);
      expect(historico.concluidos, 2);
      expect(historico.faltas, 0);
      // (35+25) + 55 = 115.
      expect(historico.totalGasto, 115);
      expect(
        historico.atendimentos.any((a) => a.extras.isNotEmpty),
        isTrue,
      );

      final pedro = historicoDoCliente(
        repo.agendamentos('b1'),
        repo.agendamentos('b1').firstWhere((a) => a.id == 'ag3'),
        repo.servicos('b1'),
      );
      expect(pedro.faltas, 1);
    });

    test('extra soma na receita e na comissão do barbeiro', () async {
      final repo = RepositorioSeed();
      await repo.marcarAtendimento(
        'ag1',
        status: StatusAgendamento.concluido,
        extras: const [ServicoExtra(nome: 'Barba', preco: 25, servicoId: 's2')],
      );
      final hoje = DateTime.now();
      final carga = cargaEquipe(
        equipe: repo.barbeiros('b1'),
        agendamentos: repo.agendamentos('b1'),
        servicos: repo.servicos('b1'),
        inicio: DateTime(hoje.year, hoje.month, hoje.day),
        fim: DateTime(hoje.year, hoje.month, hoje.day + 1),
      );
      final dom = carga.firstWhere((c) => c.barbeiro.id == 'bar1');
      // Hoje: ag1 concluído 35+25; comissão padrão 50%.
      expect(dom.receita, 60);
      expect(dom.comissao, 30);
      expect(dom.concluidos, 1);
    });

    test('serialização Firestore leva status e extras; ocupação não',
        () {
      final a = Agendamento(
        id: 'ag9',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Carlos',
        inicio: DateTime(2026, 12, 30, 10),
        fim: DateTime(2026, 12, 30, 10, 30),
        status: StatusAgendamento.concluido,
        extras: const [
          ServicoExtra(nome: 'Barba', preco: 25, servicoId: 's2'),
          ServicoExtra(nome: 'Sobrancelha', preco: 15),
        ],
      );
      // agendamentoParaMap usa Timestamp: compara via mapa manual
      // dos campos novos usando as chaves que a função gera.
      final mapa = agendamentoParaMap(a);
      expect(mapa['status'], 'concluido');
      expect((mapa['extras'] as List).length, 2);
      final ocupacao = ocupacaoParaMap(a);
      expect(ocupacao.containsKey('extras'), isFalse);
      expect(ocupacao.containsKey('clienteNome'), isFalse);
    });
  });

  testWidgets('agenda do dono: menu marca compareceu e selo aparece',
      (tester) async {
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = RepositorioSeed();
    await tester.pumpWidget(_appDono(const GestaoPage(), repo));
    await tester.pump();

    await tester.tap(find.byTooltip('Marcar atendimento de Carlos M.').first);
    await tester.pumpAndSettle();
    expect(find.text('Compareceu'), findsOneWidget);
    expect(find.text('Concluir + extras'), findsOneWidget);
    expect(find.text('Faltou'), findsOneWidget);
    await tester.tap(find.text('Compareceu'));
    await tester.pumpAndSettle();
    expect(find.text('Compareceu'), findsWidgets);
    expect(
      repo.agendamentos('b1').firstWhere((a) => a.id == 'ag1').status,
      StatusAgendamento.compareceu,
    );

    // Sem marcação (ag0, passado) e equipe na semana aparecem.
    expect(find.text('SEM MARCAÇÃO'), findsOneWidget);
    expect(find.text('EQUIPE NA SEMANA'), findsOneWidget);
  });

  testWidgets('concluir com extra da lista soma no card', (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = RepositorioSeed();
    await tester.pumpWidget(_appDono(const GestaoPage(), repo));
    await tester.pump();

    await tester.tap(find.byTooltip('Marcar atendimento de Carlos M.').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Concluir + extras'));
    await tester.pumpAndSettle();
    expect(find.text('Concluir atendimento'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Barba'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Concluir ·'));
    await tester.pumpAndSettle();

    final ag1 = repo.agendamentos('b1').firstWhere((a) => a.id == 'ag1');
    expect(ag1.status, StatusAgendamento.concluido);
    expect(ag1.totalExtras, 25);
    expect(find.text('Concluído'), findsWidgets);
  });

  testWidgets('tocar no cliente abre o histórico dele', (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = RepositorioSeed();
    final barbearia = repo.barbearias().first;
    final referencia = repo.agendamentos('b1').firstWhere((a) => a.id == 'ag1');
    await tester.pumpWidget(_appDono(
      HistoricoClientePage(barbearia: barbearia, referencia: referencia),
      repo,
    ));
    await tester.pump();
    expect(find.text('Histórico do cliente'), findsOneWidget);
    expect(find.text('Carlos M.'), findsOneWidget);
    expect(find.textContaining('Total gasto'), findsOneWidget);
    expect(find.textContaining('+ Barba'), findsWidgets);
  });
}
