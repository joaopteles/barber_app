import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/agendamento/presentation/meus_agendamentos_page.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/barbearias/presentation/barbearia_page.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(RepositorioSeed repo, Widget filho) {
  return BlocProvider(
    create: (_) => AppCubit(repo, AuthRepositoryFake()),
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

  test('médias do seed saem das avaliações, sem nota inventada', () {
    final repo = RepositorioSeed();
    final avaliacoes = repo.avaliacoes('b1');
    expect(avaliacoes.length, 6);
    final geral = resumoBarbearia(avaliacoes);
    expect(geral.quantidade, 6);
    expect(geral.media, closeTo(28 / 6, 0.001)); // 5+5+4+5+5+4
    expect(resumoBarbeiro(avaliacoes, 'bar1').media, 5);
    expect(resumoBarbeiro(avaliacoes, 'bar2').media, 4.5);
    expect(resumoBarbeiro(avaliacoes, 'bar3').quantidade, 2);
    // Barbearia/barbeiro sem avaliação: média zero, quantidade zero.
    expect(resumoBarbearia(const []).temAvaliacoes, isFalse);
    expect(resumoBarbeiro(avaliacoes, 'ninguem').temAvaliacoes, isFalse);
  });

  test('criar avaliação grava e duplicar é bloqueado', () async {
    final repo = RepositorioSeed();
    final passado = repo.agendamentos('b1').firstWhere((a) => a.id == 'ag0');
    final avaliacao = await repo.criarAvaliacao(
      agendamento: passado,
      notaBarbearia: 5,
      notaBarbeiro: 4,
      comentario: '  Muito bom  ',
    );
    expect(avaliacao.comentario, 'Muito bom');
    expect(repo.avaliacaoDoAgendamento('ag0')?.notaBarbeiro, 4);
    expect(repo.avaliacoes('b1').length, 7);
    expect(
      () => repo.criarAvaliacao(
        agendamento: passado,
        notaBarbearia: 1,
        notaBarbeiro: 1,
      ),
      throwsStateError,
    );
  });

  test('nota inválida, futuro e cancelado não avaliam', () async {
    final repo = RepositorioSeed();
    final passado = repo.agendamentos('b1').firstWhere((a) => a.id == 'ag0');
    expect(
      () => repo.criarAvaliacao(
        agendamento: passado,
        notaBarbearia: 0,
        notaBarbeiro: 5,
      ),
      throwsStateError,
    );
    final futuro = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Cliente Futuro',
      inicio: DateTime.now().add(const Duration(days: 3)),
      duracaoMinutos: 30,
    );
    expect(
      () => repo.criarAvaliacao(
        agendamento: futuro,
        notaBarbearia: 5,
        notaBarbeiro: 5,
      ),
      throwsStateError,
    );
    repo.cancelarAgendamento(passado.id);
    final cancelado = repo.agendamentos('b1').firstWhere((a) => a.id == 'ag0');
    expect(
      () => repo.criarAvaliacao(
        agendamento: cancelado,
        notaBarbearia: 5,
        notaBarbeiro: 5,
      ),
      throwsStateError,
    );
  });

  test('avaliação vai e volta no mapa do Firestore', () {
    final avaliacao = Avaliacao(
      id: 'ag9',
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      agendamentoId: 'ag9',
      clienteNome: 'Carlos M.',
      notaBarbearia: 5,
      notaBarbeiro: 4,
      comentario: 'Top',
      criadoEm: DateTime(2026, 12, 20, 12),
    );
    final volta = avaliacaoDeMap('ag9', avaliacaoParaMap(avaliacao));
    expect(volta.barbeariaId, 'b1');
    expect(volta.barbeiroId, 'bar1');
    expect(volta.agendamentoId, 'ag9');
    expect(volta.notaBarbearia, 5);
    expect(volta.notaBarbeiro, 4);
    expect(volta.comentario, 'Top');
    expect(volta.criadoEm, avaliacao.criadoEm);
  });

  testWidgets('página pública mostra média, quantidade e equipe',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(
      _app(RepositorioSeed(), const BarbeariaPage(slug: 'domcorte')),
    );
    await tester.pump();
    // Média geral 28/6 = 4,7 com 6 avaliações; Dom Ferreira 5,0 (2).
    expect(find.text('4,7 (6)'), findsOneWidget);
    expect(find.text('5,0 (2)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('AVALIAÇÕES'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Navalha quente impecável'), findsOneWidget);
  });

  testWidgets('cliente avalia atendimento passado e não duplica',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    await tester.pumpWidget(_app(repo, const MeusAgendamentosPage()));
    await tester.pump();
    // Destaque no topo, sem caçar em Anteriores.
    expect(find.text('Avalie seu atendimento'), findsOneWidget);
    expect(find.text('Avaliar agora'), findsOneWidget);
    await tester.tap(find.text('Avaliar agora'));
    await tester.pumpAndSettle();
    expect(find.text('Avaliar atendimento'), findsWidgets);
    // Sem nota, não envia.
    await tester.tap(find.text('Enviar avaliação'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dê uma nota'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('estrela-barbearia-5')));
    await tester.tap(find.byKey(const ValueKey('estrela-barbeiro-4')));
    await tester.enterText(
      find.widgetWithText(TextField, 'Comentário (opcional)'),
      'Corte perfeito',
    );
    await tester.tap(find.text('Enviar avaliação'));
    await tester.pumpAndSettle();
    expect(find.text('Avaliação enviada. Obrigado!'), findsOneWidget);
    expect(find.text('Avaliar agora'), findsNothing);
    expect(find.textContaining('Sua avaliação: ★ 5'), findsOneWidget);
    expect(repo.avaliacaoDoAgendamento('ag0')?.comentario, 'Corte perfeito');
  });

  testWidgets('dono vê médias e lista de avaliações na Gestão', (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(theme: renteTheme(), home: const GestaoPage()),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Avaliações'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('AVALIAÇÕES'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('4,7'), findsWidgets);
    expect(find.textContaining('6 avaliação(ões)'), findsOneWidget);
    expect(find.textContaining('Dom Ferreira: ★ 5,0 (2)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Navalha quente impecável'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Carlos M.'), findsWidgets);
  });
}
