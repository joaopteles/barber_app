import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/core/design_system/widgets.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/features/agendamento/presentation/confirmacao_page.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/barbearias/presentation/barbearia_page.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:rente/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget filho) {
  return BlocProvider(
    create: (_) => AppCubit(RepositorioSeed(), AuthRepositoryFake()),
    child: MaterialApp(theme: renteTheme(), home: filho),
  );
}

/// Gestão exige dono vinculado à barbearia (sem fallback demo):
/// entra com a conta demo da Dom Corte (barbeariaId b1).
Widget _appDono(Widget filho) {
  final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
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

  testWidgets('home simplificada mostra marca, perfis e selo QA',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(const RenteApp());
    await tester.pump();
    expect(find.text('RENTE'), findsWidgets);
    expect(find.text('Dom Corte'), findsNothing);
    expect(find.text('SOU CLIENTE'), findsOneWidget);
    expect(find.text('SOU BARBEIRO'), findsOneWidget);
    expect(find.text('Cadastrar minha barbearia'), findsOneWidget);
    expect(find.text('SOU BARBEARIA'), findsNothing);
    // Fundo limpo: nenhuma foto atrás da frase principal.
    expect(find.byType(FotoRente), findsNothing);
    expect(find.text('QA'), findsOneWidget);
    expect(find.textContaining('AMBIENTE QA'), findsNothing);
    expect(find.textContaining('dados de teste'), findsNothing);
  });

  testWidgets('home: frase fixa no topo, só o conteúdo abaixo rola',
      (tester) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const RenteApp());
    await tester.pump();
    final frase = find.textContaining('SEU PRÓXIMO CORTE');
    expect(frase, findsOneWidget);
    final topoAntes = tester.getRect(frase).top;
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    // A frase não sai do lugar nem é coberta pelo scroll.
    expect(frase, findsOneWidget);
    expect(tester.getRect(frase).top, topoAntes);
    expect(tester.takeException(), isNull);
  });

  testWidgets('página da barbearia pelo slug tem identidade e serviços',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const BarbeariaPage(slug: 'domcorte')));
    await tester.pump();
    expect(find.text('DOM CORTE'), findsOneWidget);
    expect(find.text('ÁREA DO CLIENTE'), findsNothing);
    expect(find.text('QA'), findsOneWidget);
    expect(find.text('4,7 (6)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Corte + Barba'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Corte + Barba'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Agendar horário'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Agendar horário'), findsOneWidget);
  });

  testWidgets('slug inexistente mostra erro amigável', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const BarbeariaPage(slug: 'naoexiste')));
    await tester.pump();
    expect(find.text('Barbearia não encontrada'), findsOneWidget);
  });

  testWidgets('confirmação mostra resumo e pagamento no local', (tester) async {
    await tester.pumpWidget(
      _app(const ConfirmacaoPage(barbeariaId: 'b1', agendamentoId: 'ag2')),
    );
    await tester.pump();
    expect(find.textContaining('TÁ AGENDADO'), findsOneWidget);
    expect(find.textContaining('no local'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Remarcar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Adicionar ao calendário'), findsOneWidget);
    expect(find.text('Remarcar'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
  });

  testWidgets('painel do dono mostra faturamento e abas', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    expect(find.text('PAINEL DO DIA'), findsNothing);
    expect(find.text('PAINEL DA BARBEARIA'), findsNothing);
    expect(find.text('DOM CORTE'), findsOneWidget);
    expect(find.text('QA'), findsOneWidget);
    expect(find.text('Faturamento'), findsOneWidget);
    expect(find.text('Meu link'), findsOneWidget);
    expect(find.text('Ajustes'), findsOneWidget);
  });

  testWidgets('escolha Sou cliente leva para a lista de barbearias',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(const RenteApp());
    await tester.pump();
    await tester.tap(find.text('Ver barbearias'));
    await tester.pumpAndSettle();
    expect(find.text('BARBEARIAS'), findsOneWidget);
    expect(find.text('Buscar barbearia'), findsOneWidget);
    expect(find.text('Dom Corte'), findsOneWidget);
    expect(find.text('Studio Ouro'), findsOneWidget);
  });

  testWidgets('gestão: novo serviço pede nome, preço e duração juntos',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Serviços'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Adicionar serviço'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Adicionar serviço'));
    await tester.pumpAndSettle();
    expect(find.text('Novo serviço'), findsOneWidget);
    expect(find.text('Nome do serviço'), findsOneWidget);
    expect(find.text('Preço (R\$)'), findsOneWidget);
    expect(find.text('Duração (min)'), findsOneWidget);
    expect(find.text('Salvar serviço'), findsOneWidget);
    expect(find.text('Voltar'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome do serviço'),
      'Sobrancelha',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Preço (R\$)'),
      '20,00',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Duração (min)'),
      '15',
    );
    await tester.tap(find.text('Salvar serviço'));
    await tester.pumpAndSettle();
    expect(find.text('Sobrancelha'), findsOneWidget);
    expect(find.textContaining('15 min'), findsWidgets);
  });

  testWidgets('gestão: excluir serviço pede confirmação com aviso',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Serviços'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Excluir Corte'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Excluir Corte'));
    await tester.pumpAndSettle();
    expect(find.text('Excluir serviço'), findsOneWidget);
    expect(find.textContaining('Excluir "Corte"'), findsWidgets);
    expect(find.text('Excluir'), findsOneWidget);
    expect(find.text('Voltar'), findsOneWidget);
    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();
    expect(find.text('Corte'), findsWidgets);
  });

  testWidgets('gestão: editar barbeiro oferece foto com preview',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipe e comissões'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rafael Souza').first);
    await tester.pumpAndSettle();
    expect(find.text('Editar barbeiro'), findsOneWidget);
    expect(find.text('Escolher foto'), findsOneWidget);
    expect(find.text('URL da foto'), findsOneWidget);
    expect(find.text('Salvar barbeiro'), findsOneWidget);
  });

  testWidgets('viewport larga: home ocupa a tela toda, sem teto de 1040',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const RenteApp());
    await tester.pump();
    expect(find.text('SOU CLIENTE'), findsOneWidget);
    expect(find.text('SOU BARBEIRO'), findsOneWidget);
    // Fundo/contêiner de ponta a ponta.
    expect(tester.getSize(find.byType(ConteudoCentral)).width, 1920);
    expect(tester.getSize(find.byType(ListView)).width, 1920);
    // Conteúdo interno só com o padding confortável (48 de cada
    // lado em 1920), bem além do antigo limite de 1040.
    final grade = tester.getRect(find.byType(GradeResponsiva).first);
    expect(grade.left, 48);
    expect(grade.width, 1920 - 96);
    expect(grade.width, greaterThan(1040));
    // Os dois cartões de perfil dividem a largura lado a lado.
    final cliente = tester.getRect(find.text('SOU CLIENTE'));
    final barbearia = tester.getRect(find.text('SOU BARBEIRO'));
    expect(barbearia.left, greaterThan(960));
    expect((cliente.top - barbearia.top).abs(), lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('grade responsiva: 4 colunas no desktop, 1 no celular',
      (tester) async {
    Widget grade() => MaterialApp(
          theme: renteTheme(),
          home: Scaffold(
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                GradeResponsiva(filhos: [
                  for (var i = 0; i < 6; i++)
                    SizedBox(
                      key: ValueKey('item-$i'),
                      height: 80,
                      child: Text('Item $i'),
                    ),
                ]),
              ],
            ),
          ),
        );

    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(grade());
    await tester.pump();
    final primeiro = tester.getRect(find.byKey(const ValueKey('item-0')));
    final quarto = tester.getRect(find.byKey(const ValueKey('item-3')));
    final quinto = tester.getRect(find.byKey(const ValueKey('item-4')));
    // 4 na primeira linha, ocupando a largura toda.
    expect(quarto.top, primeiro.top);
    expect(quarto.right, closeTo(1920, 1));
    expect(quinto.top, greaterThan(primeiro.top));
    expect(tester.takeException(), isNull);

    // Celular: volta a 1 coluna, largura total sem overflow.
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(grade());
    await tester.pump();
    final itemCelular = tester.getRect(find.byKey(const ValueKey('item-0')));
    final segundoCelular = tester.getRect(find.byKey(const ValueKey('item-1')));
    expect(itemCelular.width, 390);
    expect(segundoCelular.top, greaterThan(itemCelular.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('gestão sem vínculo não cai na Dom Corte e pede criar',
      (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_app(const GestaoPage()));
    await tester.pump();
    expect(find.text('SUA BARBEARIA'), findsOneWidget);
    expect(find.text('Rafael Souza'), findsNothing);
    expect(find.byTooltip('Excluir Rafael Souza'), findsNothing);
  });

  testWidgets('gestão: excluir barbeiro e serviço de verdade', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipe e comissões'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Excluir Rafael Souza'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(find.text('Rafael Souza'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Serviços'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Excluir Barba'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Excluir Barba'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Excluir Barba'), findsNothing);
  });

  testWidgets('hoje: novo agendamento manual pelo modal', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Novo agendamento'));
    await tester.pumpAndSettle();
    expect(find.text('Nome do cliente'), findsOneWidget);
    expect(find.text('WhatsApp com DDD'), findsOneWidget);
    expect(find.text('Serviço'), findsOneWidget);
    expect(find.text('Barbeiro'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome do cliente'),
      'Cliente Balcão',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'WhatsApp com DDD'),
      '31999990000',
    );
    // Amanhã em diante (pula domingo fechado) e primeiro horário livre.
    var horario = find.byWidgetPredicate(
      (w) => w.key.toString().contains('hora-manual-'),
    );
    for (var d = 1; d <= 7 && horario.evaluate().isEmpty; d++) {
      await tester.tap(find.byKey(ValueKey('dia-manual-$d')));
      await tester.pumpAndSettle();
      horario = find.byWidgetPredicate(
        (w) => w.key.toString().contains('hora-manual-'),
      );
    }
    expect(horario, findsWidgets);
    await tester.ensureVisible(horario.first);
    await tester.tap(horario.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agendar'));
    await tester.pumpAndSettle();
    expect(find.text('Agendamento criado.'), findsOneWidget);
  });

  testWidgets('hoje: manual em dia passado registra atendimento feito',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final cubit = AppCubit(repo, AuthRepositoryFake());
    cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(theme: renteTheme(), home: const GestaoPage()),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Novo agendamento'));
    await tester.pumpAndSettle();
    // Abre em Hoje, com Ontem ao lado para rolar/registrar passado.
    expect(find.textContaining('Ontem'), findsOneWidget);
    // "Hoje" também é o nome da aba atrás do modal.
    expect(find.textContaining('Hoje'), findsWidgets);
    expect(find.textContaining('Amanhã'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome do cliente'),
      'Cliente de Ontem',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'WhatsApp com DDD'),
      '31999990000',
    );
    // Ontem para trás (pula domingo fechado) e primeiro horário livre.
    var horario = find.byWidgetPredicate(
      (w) => w.key.toString().contains('hora-manual-'),
    );
    for (var d = -1; d >= -7; d--) {
      await tester.tap(find.byKey(ValueKey('dia-manual-$d')));
      await tester.pumpAndSettle();
      horario = find.byWidgetPredicate(
        (w) => w.key.toString().contains('hora-manual-'),
      );
      if (horario.evaluate().isNotEmpty) break;
    }
    expect(horario, findsWidgets);
    await tester.ensureVisible(horario.first);
    await tester.tap(horario.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agendar'));
    await tester.pumpAndSettle();
    expect(find.text('Agendamento criado.'), findsOneWidget);
    final hoje = DateTime.now();
    final registro = repo
        .agendamentos('b1')
        .where((a) => a.clienteNome == 'Cliente de Ontem')
        .single;
    expect(registro.manual, isTrue);
    expect(
      registro.inicio.isBefore(DateTime(hoje.year, hoje.month, hoje.day)),
      isTrue,
    );
  });

  testWidgets('hoje: manual passado de hoje conta no faturamento',
      (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final agora = DateTime.now();
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Atendido Cedo',
      clienteTelefone: '(31) 99999-0000',
      inicio: DateTime(agora.year, agora.month, agora.day, 0, 30),
      duracaoMinutos: 30,
      manual: true,
    );
    final cubit = AppCubit(repo, AuthRepositoryFake());
    cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(theme: renteTheme(), home: const GestaoPage()),
      ),
    );
    await tester.pump();
    // Seed de hoje soma R$ 95; o registro passado de R$ 35 entra junto.
    expect(find.text('R\$ 130,00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Atendido Cedo'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Atendido Cedo'), findsOneWidget);
    expect(find.text('Manual'), findsOneWidget);
  });

  testWidgets('hoje: selo Manual e cancelar pelo dono libera', (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final agora = DateTime.now();
    final manual = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Cliente Manual',
      clienteTelefone: '(31) 99999-0000',
      inicio: DateTime(agora.year, agora.month, agora.day, 18),
      duracaoMinutos: 30,
      manual: true,
    );
    final cubit = AppCubit(repo, AuthRepositoryFake());
    cubit.entrar(AuthRepositoryFake.emailDemo, AuthRepositoryFake.senhaDemo);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: renteTheme(),
          home: const GestaoPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Cliente Manual').first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Manual'), findsOneWidget);
    // Cancelar mora no menu do atendimento (feature 17).
    await tester.tap(
      find.byTooltip('Marcar atendimento de Cliente Manual'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar agendamento'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelar agendamento'), findsWidgets);
    await tester.tap(find.text('Cancelar agendamento').last);
    await tester.pumpAndSettle();
    expect(find.text('Cliente Manual'), findsNothing);
    expect(
      repo.agendamentos('b1').firstWhere((a) => a.id == manual.id).status.name,
      'cancelado',
    );
  });

  testWidgets('aba Meu link mostra o link público e copiar', (tester) async {
    _telaAlta(tester);
    await tester.pumpWidget(_appDono(const GestaoPage()));
    await tester.pump();
    await tester.tap(find.text('Meu link'));
    await tester.pump();
    expect(find.text('https://joaopteles.github.io/barber_app/#/b/domcorte'),
        findsOneWidget);
    expect(find.text('Copiar link'), findsOneWidget);
  });
}
