import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/agendamento/presentation/meus_agendamentos_page.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(AppCubit cubit) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(
      theme: renteTheme(),
      home: const MeusAgendamentosPage(),
    ),
  );
}

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

double _y(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('próximo em destaque, futuros agrupados e anteriores separados',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final hoje = DateTime.now();
    DateTime em(int dias, int hora, [int minuto = 0]) =>
        DateTime(hoje.year, hoje.month, hoje.day + dias, hora, minuto);

    // Seed já tem: amanhã 14:00 (ag2) e passado há 2 dias (ag0),
    // ambos do cliente demo.
    // Amanhã 09:00 vira o próximo (antes do das 14:00).
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Você (demo)',
      inicio: em(1, 9),
      duracaoMinutos: 30,
    );
    // Daqui a 3 dias: grupo "Esta semana".
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar2',
      servicoId: 's2',
      clienteNome: 'Você (demo)',
      inicio: em(3, 10, 30),
      duracaoMinutos: 20,
    );
    // Daqui a 10 dias: grupo pela data.
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Você (demo)',
      inicio: em(10, 11),
      duracaoMinutos: 30,
    );
    // Cancelado futuro não entra no caminho do próximo.
    final cancelado = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Você (demo)',
      inicio: em(2, 16),
      duracaoMinutos: 30,
    );
    repo.cancelarAgendamento(cancelado.id);

    final cubit = AppCubit(repo, AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit));
    await tester.pump();

    // Destaque do próximo: selo, horário e data relativa.
    final proximo = find.byKey(const ValueKey('proximo-agendamento'));
    expect(proximo, findsOneWidget);
    expect(
      find.descendant(of: proximo, matching: find.text('PRÓXIMO')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: proximo, matching: find.text('09:00')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: proximo,
        matching: find.textContaining('Amanhã'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: proximo, matching: find.text('Remarcar')),
      findsOneWidget,
    );

    // Ordem cronológica dos demais futuros, agrupados por data.
    expect(find.text('Amanhã'), findsOneWidget); // cabeçalho do grupo
    expect(find.text('Esta semana'), findsOneWidget);
    expect(_y(tester, find.text('14:00')),
        lessThan(_y(tester, find.text('Esta semana'))));
    expect(_y(tester, find.text('10:30')),
        lessThan(_y(tester, find.text('11:00'))));

    // Passado aguardando avaliação em destaque no TOPO, com
    // botão direto, antes até do próximo agendamento.
    expect(find.text('Avalie seu atendimento'), findsOneWidget);
    expect(find.text('Avaliar agora'), findsOneWidget);
    expect(_y(tester, find.text('Avaliar agora')),
        lessThan(_y(tester, find.text('PRÓXIMO'))));
    expect(find.text('Anteriores'), findsNothing);

    // Cancelado separado no fim e rotulado.
    expect(find.text('Cancelados'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(_y(tester, find.text('11:00')),
        lessThan(_y(tester, find.text('Cancelados'))));
    expect(_y(tester, find.text('Cancelados')),
        lessThan(_y(tester, find.text('16:00'))));
  });

  testWidgets('sem agendamentos mostra estado vazio', (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    // Conta de cliente nova: nenhum agendamento vinculado.
    await cubit.cadastrarCliente(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
    );
    await tester.pumpWidget(_app(cubit));
    await tester.pump();
    await tester.pump();

    expect(find.text('Nenhum agendamento ainda'), findsOneWidget);
    expect(find.text('PRÓXIMO'), findsNothing);
    expect(find.text('Anteriores'), findsNothing);
    // Sem beco sem saída: explica como trazer o histórico.
    expect(find.textContaining('Busque pelo WhatsApp'), findsWidgets);
  });

  testWidgets(
      'manual passado aparece para avaliar ao buscar pelo WhatsApp '
      'logado, e dá para avaliar', (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final hoje = DateTime.now();
    // Lançado pelo dono no balcão (manual, sem conta), já passado:
    // antes da feature 35 o cliente nunca via esse atendimento.
    final manual = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Ana',
      clienteTelefone: '(31) 98888-7777',
      inicio: DateTime(hoje.year, hoje.month, hoje.day - 1, 10),
      duracaoMinutos: 30,
      manual: true,
    );
    final cubit = AppCubit(repo, AuthRepositoryFake());
    await cubit.cadastrarCliente(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
    );
    await tester.pumpWidget(_app(cubit));
    await tester.pump();
    await tester.pump();

    // Ainda sem vínculo: não aparece, mas o caminho está na tela.
    expect(find.text('Anteriores'), findsNothing);
    expect(find.text('Não achou um agendamento?'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'WhatsApp com DDD'),
      '31988887777',
    );
    await tester.tap(find.text('Buscar'));
    await tester.pumpAndSettle();

    expect(find.text('Avalie seu atendimento'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('1 agendamento trazido'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('1 agendamento trazido'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Avaliar agora'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Avaliar agora'), findsOneWidget);
    expect(
      repo.agendamentosDoCliente(cubit.state.usuario!.id).map((a) => a.id),
      contains(manual.id),
    );

    // Avalia de verdade pelo botão em destaque.
    await tester.tap(find.text('Avaliar agora'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('estrela-barbearia-5')));
    await tester.tap(find.byKey(const ValueKey('estrela-barbeiro-5')));
    await tester.tap(find.text('Enviar avaliação'));
    await tester.pumpAndSettle();
    expect(repo.avaliacaoDoAgendamento(manual.id), isNotNull);
    expect(find.text('Avaliar agora'), findsNothing);
    // Avaliado, desce para Anteriores com a nota.
    expect(find.text('Anteriores'), findsOneWidget);
  });

  testWidgets('sem conta neste aparelho, passado aparece e avalia',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final hoje = DateTime.now();
    final passado = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar2',
      servicoId: 's2',
      clienteNome: 'Beto',
      clienteTelefone: '(31) 97777-6666',
      inicio: DateTime(hoje.year, hoje.month, hoje.day - 3, 11),
      duracaoMinutos: 20,
    );
    final cubit = AppCubit(repo, AuthRepositoryFake());
    // Como ao agendar: id guardado no aparelho + identificação.
    await cubit.registrarAgendamentoLocal(passado.id);
    await cubit.identificarCliente('Beto', '(31) 97777-6666');
    await tester.pumpWidget(_app(cubit));
    await tester.pump();
    await tester.pump();

    expect(find.text('Avalie seu atendimento'), findsOneWidget);
    expect(find.text('Avaliar agora'), findsOneWidget);
    // Visitante vê o convite para guardar o histórico na conta.
    expect(find.textContaining('Guarde seu histórico'), findsOneWidget);
  });

  testWidgets('logado, passado da conta aparece em qualquer aparelho',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final cubit = AppCubit(repo, AuthRepositoryFake());
    // Conta demo de cliente: ag0 (passado) já vinculado a ela.
    await cubit.entrar(
      AuthRepositoryFake.emailDemoCliente,
      AuthRepositoryFake.senhaDemoCliente,
    );
    await tester.pumpWidget(_app(cubit));
    await tester.pump();
    await tester.pump();

    expect(find.text('Avalie seu atendimento'), findsOneWidget);
    expect(find.text('Avaliar agora'), findsOneWidget);
  });
}
