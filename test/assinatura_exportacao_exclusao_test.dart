import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rente/app_state.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/assinatura/domain/assinatura.dart';
import 'package:rente/features/assinatura/presentation/plano_section.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/auth/domain/auth_repository.dart';
import 'package:rente/features/exportacao/domain/exportacao_csv.dart';
import 'package:shared_preferences/shared_preferences.dart';

Barbearia _barbearia({
  StatusAssinatura status = StatusAssinatura.teste,
  DateTime? ate,
  bool cancelada = false,
}) =>
    Barbearia(
      id: 'bx',
      nome: 'Teste',
      bairro: 'Centro',
      cidade: 'Juatuba',
      slug: 'teste',
      statusAssinatura: status,
      assinaturaAte: ate,
      assinaturaCancelada: cancelada,
    );

void main() {
  group('assinatura sem fidelidade (11+26+27)', () {
    test('preço por barbeiros, configurável num lugar só', () {
      expect(AssinaturaConfig.diasTeste, 3);
      expect(precoAssinatura(totalBarbeiros: 1), 39.90);
      expect(precoAssinatura(totalBarbeiros: 2), 54.80);
      expect(precoAssinatura(totalBarbeiros: 4), 84.60);
      expect(precoAssinatura(totalBarbeiros: 0), 39.90);
    });

    test('transições teste -> carência -> bloqueio brando', () {
      final agora = DateTime(2026, 12, 31, 12);
      final emTeste = _barbearia(ate: agora.add(const Duration(days: 2)));
      expect(emTeste.statusEfetivo(agora: agora), StatusAssinatura.teste);
      expect(emTeste.assinaturaLiberadaEm(agora: agora), isTrue);

      final vencida = _barbearia(
        status: StatusAssinatura.ativa,
        ate: agora.subtract(const Duration(days: 2)),
      );
      expect(vencida.statusEfetivo(agora: agora), StatusAssinatura.carencia);
      expect(vencida.assinaturaLiberadaEm(agora: agora), isTrue);

      final bloqueada = _barbearia(
        status: StatusAssinatura.ativa,
        ate: agora.subtract(const Duration(days: 6)),
      );
      expect(bloqueada.statusEfetivo(agora: agora), StatusAssinatura.bloqueada);
      expect(bloqueada.assinaturaLiberadaEm(agora: agora), isFalse);
    });

    test('cancelada vale até o fim do período, depois bloqueia', () {
      final agora = DateTime(2026, 12, 31, 12);
      final cancelada = _barbearia(
        status: StatusAssinatura.ativa,
        ate: agora.add(const Duration(days: 10)),
        cancelada: true,
      );
      expect(cancelada.statusEfetivo(agora: agora), StatusAssinatura.cancelada);
      expect(cancelada.assinaturaLiberadaEm(agora: agora), isTrue);
      expect(
        cancelada.statusEfetivo(agora: agora.add(const Duration(days: 11))),
        StatusAssinatura.bloqueada,
      );
      expect(descricaoAssinatura(cancelada, agora: agora),
          contains('sem cobrança nova'));
    });

    test('barbearia nova nasce em teste de 3 dias', () {
      final repo = RepositorioSeed();
      final antes = DateTime.now();
      final criada =
          repo.criarBarbearia(nomeBarbearia: 'Nova', nomeDono: 'Dono');
      expect(criada.statusAssinatura, StatusAssinatura.teste);
      expect(criada.assinaturaAte, isNotNull);
      final dias = criada.assinaturaAte!.difference(antes).inDays;
      expect(dias, 3);
    });

    test('bloqueada não recebe agendamento novo, mas agenda segue visível',
        () async {
      final repo = RepositorioSeed();
      final bloqueada = repo.barbearias().first.copyWith(
            statusAssinatura: StatusAssinatura.ativa,
            assinaturaAte: DateTime.now().subtract(const Duration(days: 30)),
          );
      repo.atualizarBarbearia(bloqueada);
      expect(bloqueada.assinaturaLiberada, isFalse);
      expect(
        () => repo.criarAgendamento(
          barbeariaId: bloqueada.id,
          barbeiroId: repo.barbeiros(bloqueada.id).first.id,
          servicoId: repo.servicos(bloqueada.id).first.id,
          clienteNome: 'Cliente',
          inicio: DateTime.now().add(const Duration(days: 1)),
          duracaoMinutos: 30,
        ),
        throwsStateError,
      );
      // Agenda existente continua legível (modo leitura) e
      // lançamento manual passado continua permitido.
      expect(repo.agendamentos(bloqueada.id), isNotEmpty);
      final passado = repo.criarAgendamento(
        barbeariaId: bloqueada.id,
        barbeiroId: repo.barbeiros(bloqueada.id).first.id,
        servicoId: repo.servicos(bloqueada.id).first.id,
        clienteNome: 'Registro',
        inicio: DateTime.now().subtract(const Duration(days: 1)),
        duracaoMinutos: 30,
        manual: true,
      );
      expect(passado.manual, isTrue);
    });

    test('cancelar assinatura marca cancelada sem mudar prazo', () async {
      final repo = RepositorioSeed();
      final criada =
          repo.criarBarbearia(nomeBarbearia: 'Cancela', nomeDono: 'Dono');
      await repo.cancelarAssinatura(criada.id);
      final depois = repo.barbearias().firstWhere((b) => b.id == criada.id);
      expect(depois.assinaturaCancelada, isTrue);
      expect(depois.assinaturaAte, criada.assinaturaAte);
      expect(depois.statusEfetivo(), StatusAssinatura.cancelada);
    });

    test('serialização Firestore da assinatura ida e volta', () {
      final ate = DateTime(2027, 1, 3, 12);
      final b =
          _barbearia(status: StatusAssinatura.ativa, ate: ate, cancelada: true);
      final volta = barbeariaDeMap('bx', barbeariaParaMap(b));
      expect(volta.statusAssinatura, StatusAssinatura.ativa);
      expect(volta.assinaturaAte, ate);
      expect(volta.assinaturaCancelada, isTrue);
    });

    testWidgets('tela Plano Rente mostra preço, estado e cancelar',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final repo = RepositorioSeed();
      final cubit = AppCubit(repo, AuthRepositoryFake());
      addTearDown(cubit.close);
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(
              body: PlanoRenteSection(barbearia: repo.barbearias().first),
            ),
          ),
        ),
      );
      await tester.pump();
      // Dom Corte seed tem 3 barbeiros: 39,90 + 2 x 14,90.
      expect(find.textContaining('Plano Rente:'), findsOneWidget);
      expect(find.textContaining('sem fidelidade'), findsWidgets);
      expect(find.text('Assinar / pagar'), findsOneWidget);
      expect(find.text('Cancelar assinatura'), findsOneWidget);
    });
  });

  group('exportação de dados (28)', () {
    test('CSVs do dono têm clientes, agendamentos e comissões', () {
      final repo = RepositorioSeed();
      final b = repo.barbearias().first;
      final agendamentos = repo.agendamentos(b.id);
      final equipe = repo.barbeiros(b.id);
      final servicos = repo.servicos(b.id);

      final clientes = csvClientes(agendamentos);
      expect(clientes, contains('nome;whatsapp'));
      expect(clientes, contains('Carlos M.'));

      final agenda = csvAgendamentos(
        agendamentos: agendamentos,
        equipe: equipe,
        servicos: servicos,
      );
      expect(agenda, contains('inicio;fim;cliente'));
      expect(agenda, contains('Carlos M.'));
      expect(agenda, contains('Concluído'));

      final agora = DateTime.now();
      final comissoes = csvComissoes(
        equipe: equipe,
        agendamentos: agendamentos,
        servicos: servicos,
        inicio: DateTime(agora.year, agora.month - 1),
        fim: DateTime(agora.year, agora.month + 1),
      );
      expect(comissoes, contains('barbeiro'));
      expect(comissoes, contains('Dom Ferreira'));
    });

    test('CSV do cliente traz conta e agendamentos dele', () {
      final repo = RepositorioSeed();
      final csv = csvDadosCliente(
        nome: 'Você (demo)',
        email: 'cliente@demo.com.br',
        telefone: '(31) 99999-9999',
        agendamentos: repo.agendamentosDoCliente('u-cliente-demo'),
        nomeBarbeariaPorId: {'b1': 'Dom Corte'},
        nomeServicoPorId: {'s1': 'Corte', 's3': 'Corte + Barba'},
      );
      expect(csv, contains('cliente@demo.com.br'));
      expect(csv, contains('Dom Corte'));
    });
  });

  group('exclusão de conta (LGPD)', () {
    test('cliente: dados anonimizados, futuro cancelado, nota fica', () async {
      final repo = RepositorioSeed();
      final b = repo.barbearias().first;
      await repo.criarAvaliacao(
        agendamento: repo.agendamentos(b.id).firstWhere((a) => a.id == 'ag0'),
        notaBarbearia: 5,
        notaBarbeiro: 5,
      );
      await repo.excluirDadosCliente('u-cliente-demo');
      final meus = repo.agendamentosDoCliente('u-cliente-demo');
      expect(meus, isEmpty);
      final anonimos = repo
          .agendamentos(b.id)
          .where((a) => a.id == 'ag0' || a.id == 'ag2')
          .toList();
      for (final a in anonimos) {
        expect(a.clienteNome, 'Cliente');
        expect(a.clienteTelefone, '');
        expect(a.clienteUid, isNull);
      }
      expect(
        anonimos.firstWhere((a) => a.id == 'ag2').status,
        StatusAgendamento.cancelado,
      );
      final avaliacao = repo.avaliacaoDoAgendamento('ag0');
      expect(avaliacao, isNotNull);
      expect(avaliacao!.clienteNome, 'Cliente');
      expect(avaliacao.notaBarbearia, 5);
    });

    test('dono: excluir barbearia apaga tudo dela', () async {
      final repo = RepositorioSeed();
      await repo.excluirBarbearia('b1');
      expect(repo.barbearias().any((b) => b.id == 'b1'), isFalse);
      expect(repo.barbeiros('b1'), isEmpty);
      expect(repo.servicos('b1'), isEmpty);
      expect(repo.agendamentos('b1'), isEmpty);
      expect(repo.avaliacoes('b1'), isEmpty);
      // Outras barbearias intactas.
      expect(repo.barbearias().length, 3);
    });

    test('conta fake excluída não entra mais', () async {
      SharedPreferences.setMockInitialValues({});
      final auth = AuthRepositoryFake();
      await auth.cadastrarCliente(
        nome: 'Cliente Teste',
        email: 'cliente@teste.com',
        senha: 'senha123',
      );
      await auth.excluirConta();
      expect(await auth.sessaoAtual(), isNull);
      expect(
        () => auth.entrar(email: 'cliente@teste.com', senha: 'senha123'),
        throwsA(isA<AuthException>()),
      );
    });
  });
}
