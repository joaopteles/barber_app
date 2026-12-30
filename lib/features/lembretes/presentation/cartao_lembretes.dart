import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../../data/repositorio.dart';
import '../data/notificacoes_locais.dart';
import '../domain/lembretes.dart';

/// Convite curto para ativar os lembretes (feature 13): aparece
/// onde faz sentido — confirmação do agendamento, Meus
/// agendamentos e painel do dono — só quando há atendimento
/// futuro para lembrar.
///
/// Ativar pede a permissão do navegador, agenda as notificações
/// locais (1 dia e 2 horas antes) neste aparelho e, com conta
/// logada e chave VAPID configurada, registra o token FCM no
/// Firestore para o envio servidor futuro. Sem permissão ou sem
/// suporte, some sem insistir.
class CartaoLembretes extends StatefulWidget {
  const CartaoLembretes({
    super.key,
    required this.agendamentos,
    required this.papel,
  });

  /// Atendimentos futuros confirmados a lembrar.
  final List<Agendamento> agendamentos;

  /// Quem recebe neste aparelho: cliente ou dono/barbeiro.
  final PapelDestinatario papel;

  @override
  State<CartaoLembretes> createState() => _CartaoLembretesState();
}

class _CartaoLembretesState extends State<CartaoLembretes> {
  String _permissao = permissaoNotificacao();
  bool _ativando = false;

  List<LembretePendente> get _lembretes {
    final repo = context.read<AppCubit>().repo;
    return [
      for (final ag in widget.agendamentos)
        ...montarLembretes(repo, ag)
            .where((l) => l.papelDestinatario == widget.papel),
    ];
  }

  @override
  void initState() {
    super.initState();
    // Permissão já dada antes: reagenda neste aparelho e renova
    // o token, sem pedir nada de novo.
    if (_permissao == 'granted') {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _ativar(silencioso: true));
    }
  }

  Future<void> _ativar({bool silencioso = false}) async {
    if (_ativando) return;
    setState(() => _ativando = true);
    final cubit = context.read<AppCubit>();
    final permissao =
        silencioso ? _permissao : await pedirPermissaoNotificacao();
    if (permissao == 'granted') {
      for (final lembrete in _lembretes) {
        agendarNotificacaoLocal(
          id: lembrete.id,
          quando: lembrete.enviarEm,
          expiraEm: lembrete.inicioAgendamento,
          titulo: lembrete.titulo,
          corpo: lembrete.corpo,
        );
      }
      await _registrarToken(cubit);
    }
    if (!mounted) return;
    setState(() {
      _permissao = permissao;
      _ativando = false;
    });
    if (!silencioso && permissao == 'granted') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lembretes ativados.')),
      );
    }
  }

  /// Token FCM só com conta logada (é a quem o servidor futuro
  /// endereça o push) e chave VAPID configurada no ambiente.
  Future<void> _registrarToken(AppCubit cubit) async {
    final usuario = cubit.state.usuario;
    if (usuario == null || Env.fcmVapidKey.isEmpty) return;
    final opcoes = Env.firebaseOptions;
    final token = await registrarTokenPush(
      vapidKey: Env.fcmVapidKey,
      configJson: jsonEncode({
        'apiKey': opcoes.apiKey,
        'authDomain': opcoes.authDomain,
        'projectId': opcoes.projectId,
        'storageBucket': opcoes.storageBucket,
        'messagingSenderId': opcoes.messagingSenderId,
        'appId': opcoes.appId,
      }),
    );
    if (token == null || token.isEmpty) return;
    await cubit.repo.salvarTokenPush(TokenPush(
      uid: usuario.id,
      token: token,
      papel: usuario.papel.name,
      barbeariaId: usuario.barbeariaId,
      atualizadoEm: DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_permissao == 'unsupported' || _lembretes.isEmpty) {
      return const SizedBox.shrink();
    }
    final ativado = _permissao == 'granted';
    final bloqueado = _permissao == 'denied';
    return Card(
      child: ListTile(
        leading: Icon(
          ativado ? Icons.notifications_active : Icons.notifications_none,
          color: AppColors.ambar,
        ),
        title: const Text('Lembretes'),
        subtitle: Text(
          ativado
              ? 'Ativados · 1 dia e 2h antes'
              : bloqueado
                  ? 'Bloqueados no navegador'
                  : '1 dia e 2h antes do horário',
        ),
        trailing: ativado || bloqueado
            ? null
            : FilledButton(
                onPressed: _ativando ? null : () => _ativar(),
                child: const Text('Ativar'),
              ),
      ),
    );
  }
}
