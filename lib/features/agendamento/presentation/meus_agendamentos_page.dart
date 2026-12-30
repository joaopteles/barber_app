import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/presentation/login_page.dart';
import '../domain/agenda.dart';
import 'agendar_page.dart';

/// Agendamentos do cliente. Logado (conta opcional, feature 19),
/// mostra os vinculados à conta em qualquer aparelho; sem conta,
/// os guardados neste aparelho (ids locais + nome/WhatsApp).
class MeusAgendamentosPage extends StatelessWidget {
  const MeusAgendamentosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final usuario = cubit.state.usuario;
    final nome = cubit.state.clienteNome;
    final telefone = cubit.state.clienteTelefone;
    final idsLocais = cubit.state.agendamentosLocaisIds;

    final itens = <(Barbearia, Agendamento)>[];
    final vistos = <String>{};
    for (final b in repo.barbearias()) {
      for (final a in repo.agendamentos(b.id)) {
        // Ocupação pública (sem cliente) nunca é "meu".
        if (a.clienteNome.isEmpty) continue;
        final bool ehMeu;
        if (usuario != null) {
          // Logado: só a conta e o que foi feito neste aparelho.
          // Nome/WhatsApp sozinhos não mostram agendamento de
          // outra pessoa com o mesmo nome.
          ehMeu = a.clienteUid == usuario.id || idsLocais.contains(a.id);
        } else {
          ehMeu = idsLocais.contains(a.id) ||
              (telefone != null &&
                  telefone.isNotEmpty &&
                  a.clienteTelefone == telefone) ||
              (nome != null && a.clienteNome == nome) ||
              (nome == null && a.clienteNome == 'Você (demo)');
        }
        if (ehMeu && vistos.add(a.id)) itens.add((b, a));
      }
    }
    itens.sort((x, y) => x.$2.inicio.compareTo(y.$2.inicio));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus agendamentos'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            _CartaoConta(usuario: usuario),
            const SizedBox(height: AppSpacing.md),
            if (itens.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.event_note,
                      size: 56,
                      color: AppColors.dourado,
                    ),
                    SizedBox(height: AppSpacing.md),
                    Text(
                      'Nenhum agendamento ainda',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              )
            else
              for (final (barbearia, ag) in itens)
                _CartaoAgendamento(barbearia: barbearia, agendamento: ag),
          ],
        ),
      ),
    );
  }
}

/// Entrada da conta opcional do cliente: visitante pode entrar/
/// criar conta; cliente logado vê o nome e pode sair. Dono logado
/// não precisa do cartão aqui.
class _CartaoConta extends StatelessWidget {
  const _CartaoConta({required this.usuario});

  final Usuario? usuario;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    if (usuario == null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.person, color: AppColors.ambar),
          title: const Text('Entrar'),
          subtitle: const Text('Veja seus agendamentos em qualquer aparelho.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const LoginPage(comoCliente: true),
            ),
          ),
        ),
      );
    }
    if (!usuario!.ehCliente) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: AvatarRente(nome: usuario!.nome),
        title: Text('Olá, ${usuario!.nome}'),
        subtitle: Text(usuario!.email),
        trailing: TextButton(
          onPressed: () => cubit.sair(),
          child: const Text('Sair'),
        ),
      ),
    );
  }
}

/// Atendimento já passado (ou concluído) pode ser avaliado;
/// futuro confirmado mantém remarcar/cancelar.
bool podeAvaliar(Agendamento ag) =>
    ag.status == StatusAgendamento.concluido ||
    (ag.status == StatusAgendamento.confirmado &&
        ag.fim.isBefore(DateTime.now()));

class _CartaoAgendamento extends StatelessWidget {
  const _CartaoAgendamento(
      {required this.barbearia, required this.agendamento});

  final Barbearia barbearia;
  final Agendamento agendamento;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final ag = agendamento;
    final servico = repo
        .servicos(barbearia.id)
        .where((s) => s.id == ag.servicoId)
        .primeiroOuNulo;
    final barbeiro = repo
        .barbeiros(barbearia.id)
        .where((b) => b.id == ag.barbeiroId)
        .primeiroOuNulo;
    final avaliacao = repo.avaliacaoDoAgendamento(ag.id);
    final futuro = ag.status == StatusAgendamento.confirmado &&
        !ag.fim.isBefore(DateTime.now());

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: AvatarRente(
                nome: barbearia.nome,
                fotoUrl: barbearia.fotoUrl,
              ),
              title: Text(
                '${servico?.nome ?? 'Serviço'} · ${barbearia.nome}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${formatarDataLonga(ag.inicio)} às ${formatarHora(ag.inicio)}'
                '${barbeiro == null ? '' : ' · com ${barbeiro.nome}'}'
                '${ag.status == StatusAgendamento.cancelado ? ' · cancelado' : ''}',
              ),
              trailing: futuro
                  ? PopupMenuButton<String>(
                      onSelected: (acao) {
                        if (!podeCancelar(
                          agendamento: ag,
                          barbearia: barbearia,
                        )) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Cancelamento até '
                                '${barbearia.antecedenciaCancelamentoHoras}h antes.',
                              ),
                            ),
                          );
                          return;
                        }
                        repo.cancelarAgendamento(ag.id);
                        cubit.recarregar();
                        if (acao == 'remarcar') {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AgendarPage(
                                barbeariaId: barbearia.id,
                                servicoInicialId: ag.servicoId,
                              ),
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'remarcar',
                          child: Text('Remarcar'),
                        ),
                        PopupMenuItem(
                          value: 'cancelar',
                          child: Text('Cancelar'),
                        ),
                      ],
                    )
                  : null,
            ),
            if (avaliacao != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Text(
                  'Sua avaliação: ★ ${avaliacao.notaBarbearia} barbearia'
                  ' · ★ ${avaliacao.notaBarbeiro} ${barbeiro?.nome ?? 'barbeiro'}',
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else if (podeAvaliar(ag))
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.star_border),
                  label: const Text('Avaliar'),
                  onPressed: () => mostrarModalAvaliacao(
                    context,
                    barbearia: barbearia,
                    agendamento: ag,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Modal de avaliação: estrelas da barbearia e do barbeiro,
/// comentário opcional. Uma por agendamento.
Future<void> mostrarModalAvaliacao(
  BuildContext context, {
  required Barbearia barbearia,
  required Agendamento agendamento,
}) async {
  final cubit = context.read<AppCubit>();
  final barbeiro = cubit.repo
      .barbeiros(barbearia.id)
      .where((b) => b.id == agendamento.barbeiroId)
      .primeiroOuNulo;
  final enviada = await showDialog<bool>(
    context: context,
    builder: (_) => _ModalAvaliacao(
      barbearia: barbearia,
      agendamento: agendamento,
      nomeBarbeiro: barbeiro?.nome ?? 'Barbeiro',
    ),
  );
  if (enviada == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Avaliação enviada. Obrigado!')),
    );
  }
}

class _ModalAvaliacao extends StatefulWidget {
  const _ModalAvaliacao({
    required this.barbearia,
    required this.agendamento,
    required this.nomeBarbeiro,
  });

  final Barbearia barbearia;
  final Agendamento agendamento;
  final String nomeBarbeiro;

  @override
  State<_ModalAvaliacao> createState() => _ModalAvaliacaoState();
}

class _ModalAvaliacaoState extends State<_ModalAvaliacao> {
  final _comentario = TextEditingController();
  int _notaBarbearia = 0;
  int _notaBarbeiro = 0;
  String? _erro;
  bool _enviando = false;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_notaBarbearia == 0 || _notaBarbeiro == 0) {
      setState(
        () => _erro = 'Dê uma nota para a barbearia e para o barbeiro.',
      );
      return;
    }
    setState(() {
      _enviando = true;
      _erro = null;
    });
    final cubit = context.read<AppCubit>();
    try {
      await cubit.repo.criarAvaliacao(
        agendamento: widget.agendamento,
        notaBarbearia: _notaBarbearia,
        notaBarbeiro: _notaBarbeiro,
        comentario: _comentario.text,
      );
      cubit.recarregar();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _enviando = false;
          _erro = e is StateError
              ? e.message
              : 'Não foi possível enviar. Tente de novo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: 'Avaliar atendimento',
      rotuloPrincipal: _enviando ? 'Enviando...' : 'Enviar avaliação',
      onPrincipal: _enviando ? null : _enviar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.barbearia.nome,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          EstrelasAvaliacao(
            rotulo: 'barbearia',
            nota: _notaBarbearia,
            onNota: (n) => setState(() => _notaBarbearia = n),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            widget.nomeBarbeiro,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          EstrelasAvaliacao(
            rotulo: 'barbeiro',
            nota: _notaBarbeiro,
            onNota: (n) => setState(() => _notaBarbeiro = n),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _comentario,
            maxLength: 280,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Comentário (opcional)',
              prefixIcon: Icon(Icons.rate_review),
            ),
          ),
          if (_erro != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_erro!, style: const TextStyle(color: AppColors.erro)),
          ],
        ],
      ),
    );
  }
}
