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
import 'package:rente/features/auth/domain/auth_repository.dart';
import 'package:rente/features/gestao/presentation/gestao_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(AppCubit cubit, Widget filho) {
  return BlocProvider.value(
    value: cubit,
    child: MaterialApp(theme: renteTheme(), home: filho),
  );
}

void _telaAlta(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('conta de cliente (fake)', () {
    test('cadastro de cliente nasce sem barbearia e loga de novo', () async {
      final auth = AuthRepositoryFake();
      final cliente = await auth.cadastrarCliente(
        nome: 'Ana',
        email: 'ana@exemplo.com',
        senha: 'segredo',
      );
      expect(cliente.ehCliente, isTrue);
      expect(cliente.barbeariaId, isNull);
      expect(cliente.ehDono, isFalse);

      await auth.sair();
      final logada = await auth.entrar(
        email: 'ana@exemplo.com',
        senha: 'segredo',
      );
      expect(logada.ehCliente, isTrue);
      expect(logada.barbeariaId, isNull);
    });

    test('conta demo de cliente entra e é cliente', () async {
      final auth = AuthRepositoryFake();
      final cliente = await auth.entrar(
        email: AuthRepositoryFake.emailDemoCliente,
        senha: AuthRepositoryFake.senhaDemoCliente,
      );
      expect(cliente.id, AuthRepositoryFake.idDemoCliente);
      expect(cliente.ehCliente, isTrue);
      expect(auth.contaDemoCliente?.email, AuthRepositoryFake.emailDemoCliente);
    });
  });

  group('agendamento com e sem conta', () {
    test('sem conta continua: clienteUid nulo', () {
      final repo = RepositorioSeed();
      final ag = repo.criarAgendamento(
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Sem Conta',
        clienteTelefone: '(31) 98888-7777',
        inicio: DateTime.now().add(const Duration(days: 1)),
        duracaoMinutos: 30,
      );
      expect(ag.clienteUid, isNull);
    });

    test('logado agenda amarrado à conta e aparece nos dele', () {
      final repo = RepositorioSeed();
      final ag = repo.criarAgendamento(
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Ana',
        clienteTelefone: '(31) 98888-7777',
        clienteUid: 'u-ana',
        inicio: DateTime.now().add(const Duration(days: 1)),
        duracaoMinutos: 30,
      );
      expect(ag.clienteUid, 'u-ana');
      expect(
        repo.agendamentosDoCliente('u-ana').map((a) => a.id),
        contains(ag.id),
      );
      expect(repo.agendamentosDoCliente('u-outro'), isEmpty);
    });

    test('vincula local sem conta só com mesmo WhatsApp', () async {
      final repo = RepositorioSeed();
      final ag = repo.criarAgendamento(
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Ana',
        clienteTelefone: '(31) 98888-7777',
        inicio: DateTime.now().add(const Duration(days: 1)),
        duracaoMinutos: 30,
      );

      final errados = await repo.vincularAgendamentosLocais(
        clienteUid: 'u-ana',
        telefone: '(31) 90000-0000',
        agendamentosLocaisIds: [ag.id],
      );
      expect(errados, 0);
      expect(repo.agendamentosDoCliente('u-ana'), isEmpty);

      final vinculados = await repo.vincularAgendamentosLocais(
        clienteUid: 'u-ana',
        telefone: '31988887777',
        agendamentosLocaisIds: [ag.id],
      );
      expect(vinculados, 1);
      expect(
        repo.agendamentosDoCliente('u-ana').map((a) => a.id),
        contains(ag.id),
      );
    });

    test('serialização: clienteUid vai e volta; ocupação sem cliente', () {
      final ag = Agendamento(
        id: 'agx',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Ana',
        clienteTelefone: '(31) 98888-7777',
        clienteUid: 'u-ana',
        inicio: DateTime(2026, 12, 30, 10),
        fim: DateTime(2026, 12, 30, 10, 30),
      );
      final volta = agendamentoDeMap('agx', agendamentoParaMap(ag));
      expect(volta.clienteUid, 'u-ana');

      final ocupacao = ocupacaoParaMap(ag);
      expect(ocupacao.keys, isNot(contains('clienteNome')));
      expect(ocupacao.keys, isNot(contains('clienteTelefone')));
      expect(ocupacao.keys, isNot(contains('clienteUid')));
      final cega = ocupacaoDeMap('agx', ocupacao);
      expect(cega.clienteNome, isEmpty);
      expect(cega.inicio, ag.inicio);
    });
  });

  testWidgets('visitante cria conta de cliente a partir de Meus agendamentos',
      (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), AuthRepositoryFake());
    await tester.pumpWidget(_app(cubit, const MeusAgendamentosPage()));
    await tester.pump();

    expect(find.text('Entrar'), findsOneWidget);
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    // Login do cliente oferece a demo de cliente, não a do dono.
    expect(find.textContaining(AuthRepositoryFake.emailDemoCliente),
        findsOneWidget);
    expect(find.textContaining(AuthRepositoryFake.emailDemo), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, 'Criar conta'));
    await tester.pumpAndSettle();
    // Cadastro de cliente não pede nome da barbearia.
    expect(find.text('Nome da barbearia'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Seu nome'),
      'Ana Cliente',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      'ana@exemplo.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Senha'),
      'segredo',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Criar conta'));
    await tester.pumpAndSettle();

    // Volta para Meus agendamentos logada como cliente.
    expect(find.text('Meus agendamentos'), findsOneWidget);
    expect(find.text('Olá, Ana Cliente'), findsOneWidget);
    expect(cubit.state.ehCliente, isTrue);
    expect(cubit.state.usuario?.barbeariaId, isNull);
  });

  testWidgets('cliente logado vê só os próprios agendamentos', (tester) async {
    _telaAlta(tester);
    final repo = RepositorioSeed();
    final amanha = DateTime.now().add(const Duration(days: 1));
    repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Ana',
      clienteTelefone: '(31) 98888-7777',
      clienteUid: 'u-ana',
      inicio: DateTime(amanha.year, amanha.month, amanha.day, 10),
      duracaoMinutos: 30,
    );
    repo.criarAgendamento(
      barbeariaId: 'b2',
      barbeiroId: 'bar4',
      servicoId: 's4',
      clienteNome: 'Outra Pessoa',
      clienteTelefone: '(31) 97777-6666',
      clienteUid: 'u-outra',
      inicio: DateTime(amanha.year, amanha.month, amanha.day, 11),
      duracaoMinutos: 30,
    );

    final auth = AuthRepositoryFake();
    final cubit = AppCubit(repo, auth);
    await cubit.cadastrarCliente(
      nome: 'Ana',
      email: 'ana@exemplo.com',
      senha: 'segredo',
    );
    // O cadastro gera outro uid; usa o uid do agendamento para
    // simular a mesma conta em outro aparelho.
    final cubitAna = AppCubit(repo, _AuthSessaoCliente());
    await tester.pumpWidget(_app(cubitAna, const MeusAgendamentosPage()));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Dom Corte'), findsWidgets);
    expect(find.textContaining('Studio Ouro'), findsNothing);
  });

  testWidgets(
      'cliente não acessa gestão alheia, mas cria a própria barbearia',
      (tester) async {
    _telaAlta(tester);
    final cubit = AppCubit(RepositorioSeed(), _AuthSessaoCliente());
    await tester.pumpWidget(_app(cubit, const GestaoPage()));
    await tester.pump();
    await tester.pump();

    // Sem gestão de outra barbearia e sem beco sem saída: caminho
    // para criar a dela, ver agendamentos ou trocar de conta.
    expect(find.text('Novo agendamento'), findsNothing);
    expect(find.text('Nome da barbearia'), findsOneWidget);
    expect(find.text('Meus agendamentos'), findsOneWidget);
    expect(find.text('Trocar de conta'), findsOneWidget);

    final usuario = await cubit.criarMinhaBarbearia('Barbearia da Ana');
    expect(usuario.ehCliente, isFalse);
    expect(usuario.ehDono, isTrue);
    expect(usuario.barbeariaId, isNotNull);
  });
}

/// Sessão fixa de cliente (uid u-ana), sem Firebase.
class _AuthSessaoCliente extends AuthRepositoryFake {
  @override
  Future<Usuario?> sessaoAtual() async => const Usuario(
        id: 'u-ana',
        nome: 'Ana',
        email: 'ana@exemplo.com',
        papel: Papel.cliente,
      );
}
