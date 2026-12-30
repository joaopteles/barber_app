import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rente/app_state.dart';
import 'package:rente/core/design_system/tokens.dart';
import 'package:rente/data/models.dart';
import 'package:rente/data/repositorio.dart';
import 'package:rente/data/repositorio_firestore.dart';
import 'package:rente/features/auth/data/auth_fake.dart';
import 'package:rente/features/lembretes/domain/lembretes.dart';
import 'package:rente/features/lembretes/presentation/cartao_lembretes.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('momentos do lembrete', () {
    final agora = DateTime(2026, 12, 30, 10);

    test('1 dia e 2 horas antes, só os futuros', () {
      final inicio = DateTime(2027, 1, 2, 14);
      final momentos = momentosLembrete(inicio, agora: agora);
      expect(momentos, [
        (TipoLembrete.dia1, DateTime(2027, 1, 1, 14)),
        (TipoLembrete.horas2, DateTime(2027, 1, 2, 12)),
      ]);
    });

    test('agendou para hoje à tarde: só o de 2 horas', () {
      final momentos =
          momentosLembrete(DateTime(2026, 12, 30, 15), agora: agora);
      expect(momentos, [(TipoLembrete.horas2, DateTime(2026, 12, 30, 13))]);
    });

    test('em cima da hora ou passado: nenhum', () {
      expect(
          momentosLembrete(DateTime(2026, 12, 30, 11), agora: agora), isEmpty);
      expect(
          momentosLembrete(DateTime(2026, 12, 29, 11), agora: agora), isEmpty);
    });
  });

  group('fila de lembretes (seed)', () {
    test('agendar cria lembretes do cliente e do dono', () {
      final repo = RepositorioSeed();
      final inicio = DateTime.now().add(const Duration(days: 3));
      final ag = repo.criarAgendamento(
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Maria',
        clienteUid: 'u-maria',
        inicio: inicio,
        duracaoMinutos: 30,
      );

      final lembretes = repo.lembretesPendentes(agendamentoId: ag.id);
      expect(lembretes, hasLength(4));
      expect(
        lembretes.every((l) => l.status == StatusLembrete.pendente),
        isTrue,
      );
      final doCliente = lembretes
          .where((l) => l.papelDestinatario == PapelDestinatario.cliente)
          .toList();
      expect(doCliente.map((l) => l.tipo),
          containsAll([TipoLembrete.dia1, TipoLembrete.horas2]));
      expect(doCliente.every((l) => l.destinatarioUid == 'u-maria'), isTrue);
      expect(
        doCliente.firstWhere((l) => l.tipo == TipoLembrete.dia1).enviarEm,
        inicio.subtract(const Duration(days: 1)),
      );
      expect(doCliente.first.titulo, contains('Corte'));
      expect(doCliente.first.corpo, contains('Dom Corte'));

      final doDono = lembretes
          .where((l) => l.papelDestinatario == PapelDestinatario.dono)
          .toList();
      expect(doDono, hasLength(2));
      expect(doDono.first.titulo, contains('Maria'));
      // Barbearia demo não tem donoUid: servidor não teria para
      // quem enviar; o lembrete local do aparelho é quem cobre.
      expect(doDono.every((l) => l.destinatarioUid == null), isTrue);
    });

    test('cancelar marca os lembretes como cancelados', () {
      final repo = RepositorioSeed();
      final ag = repo.criarAgendamento(
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Maria',
        inicio: DateTime.now().add(const Duration(days: 2)),
        duracaoMinutos: 30,
      );
      repo.cancelarAgendamento(ag.id);
      final lembretes = repo.lembretesPendentes(agendamentoId: ag.id);
      expect(lembretes, isNotEmpty);
      expect(
        lembretes.every((l) => l.status == StatusLembrete.cancelado),
        isTrue,
      );
    });

    test('registro manual no passado não gera lembrete', () {
      final repo = RepositorioSeed();
      final ag = repo.criarAgendamento(
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        servicoId: 's1',
        clienteNome: 'Maria',
        inicio: DateTime.now().subtract(const Duration(days: 1)),
        duracaoMinutos: 30,
        manual: true,
      );
      expect(repo.lembretesPendentes(agendamentoId: ag.id), isEmpty);
    });

    test('token push salvo por usuário', () async {
      final repo = RepositorioSeed();
      await repo.salvarTokenPush(TokenPush(
        uid: 'u-maria',
        token: 'token-fcm-de-teste',
        papel: Papel.cliente.name,
        atualizadoEm: DateTime(2026, 12, 30),
      ));
      expect(repo.tokenPushDoUsuario('u-maria')?.token, 'token-fcm-de-teste');
      expect(repo.tokenPushDoUsuario('outro'), isNull);
    });
  });

  group('serialização Firestore', () {
    test('lembrete ida e volta', () {
      final lembrete = LembretePendente(
        id: 'ag1_cliente_1d',
        agendamentoId: 'ag1',
        barbeariaId: 'b1',
        barbeiroId: 'bar1',
        papelDestinatario: PapelDestinatario.cliente,
        destinatarioUid: 'u-maria',
        tipo: TipoLembrete.dia1,
        enviarEm: DateTime(2027, 1, 1, 14),
        inicioAgendamento: DateTime(2027, 1, 2, 14),
        titulo: 'Amanhã: Corte',
        corpo: 'Dom Corte · 14:00 com Dom Ferreira',
      );
      final volta = lembreteDeMap(lembrete.id, lembreteParaMap(lembrete));
      expect(volta.agendamentoId, 'ag1');
      expect(volta.papelDestinatario, PapelDestinatario.cliente);
      expect(volta.destinatarioUid, 'u-maria');
      expect(volta.tipo, TipoLembrete.dia1);
      expect(volta.enviarEm, lembrete.enviarEm);
      expect(volta.status, StatusLembrete.pendente);
    });

    test('token ida e volta', () {
      final token = TokenPush(
        uid: 'u-dono',
        token: 'token-fcm',
        papel: Papel.dono.name,
        barbeariaId: 'b1',
        atualizadoEm: DateTime(2026, 12, 30, 10),
      );
      final volta = tokenPushDeMap(token.uid, tokenPushParaMap(token));
      expect(volta.uid, 'u-dono');
      expect(volta.token, 'token-fcm');
      expect(volta.barbeariaId, 'b1');
    });
  });

  testWidgets('sem suporte a notificação, o cartão some', (tester) async {
    final repo = RepositorioSeed();
    final cubit = AppCubit(repo, AuthRepositoryFake());
    final ag = repo.criarAgendamento(
      barbeariaId: 'b1',
      barbeiroId: 'bar1',
      servicoId: 's1',
      clienteNome: 'Maria',
      inicio: DateTime.now().add(const Duration(days: 2)),
      duracaoMinutos: 30,
    );
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: renteTheme(),
          home: Scaffold(
            body: CartaoLembretes(
              agendamentos: [ag],
              papel: PapelDestinatario.cliente,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Lembretes'), findsNothing);
  });
}
