import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';
import '../domain/historico.dart';

/// Selo curto do status do atendimento (feature 17), para bater
/// o olho na agenda: compareceu/concluído verde, faltou vermelho.
class SeloStatus extends StatelessWidget {
  const SeloStatus({super.key, required this.status});

  final StatusAgendamento status;

  @override
  Widget build(BuildContext context) {
    if (status == StatusAgendamento.confirmado) {
      return const SizedBox.shrink();
    }
    final cor = switch (status) {
      StatusAgendamento.compareceu ||
      StatusAgendamento.concluido =>
        AppColors.sucesso,
      StatusAgendamento.falta || StatusAgendamento.cancelado => AppColors.erro,
      StatusAgendamento.confirmado => AppColors.cinza,
    };
    final icone = switch (status) {
      StatusAgendamento.compareceu => Icons.how_to_reg,
      StatusAgendamento.concluido => Icons.check_circle,
      StatusAgendamento.falta => Icons.person_off,
      StatusAgendamento.cancelado => Icons.event_busy,
      StatusAgendamento.confirmado => Icons.schedule,
    };
    return Chip(
      avatar: Icon(icone, size: 16, color: cor),
      label: Text(rotuloStatus(status)),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      side: BorderSide(color: cor.withValues(alpha: 0.6)),
    );
  }
}

String _descricaoAtendimento(
  Agendamento a,
  List<Servico> servicos,
  List<Barbeiro> equipe, {
  bool comCliente = false,
  bool comBarbeiro = true,
}) {
  final servico = servicos.where((s) => s.id == a.servicoId).primeiroOuNulo;
  final barbeiro = equipe.where((b) => b.id == a.barbeiroId).primeiroOuNulo;
  return [
    if (comCliente) a.clienteNome,
    servico?.nome ?? 'Serviço',
    for (final e in a.extras) '+ ${e.nome} ${formatarPreco(e.preco)}',
    if (comBarbeiro && barbeiro != null) 'com ${barbeiro.nome}',
  ].join(' · ');
}

class _LinhaHistorico extends StatelessWidget {
  const _LinhaHistorico({
    required this.agendamento,
    required this.servicos,
    required this.equipe,
    this.comCliente = false,
    this.comBarbeiro = true,
  });

  final Agendamento agendamento;
  final List<Servico> servicos;
  final List<Barbeiro> equipe;
  final bool comCliente;
  final bool comBarbeiro;

  @override
  Widget build(BuildContext context) {
    final a = agendamento;
    return Card(
      child: ListTile(
        leading: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              formatarHora(a.inicio),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              formatarData(a.inicio),
              style: const TextStyle(color: AppColors.cinza, fontSize: 11),
            ),
          ],
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                _descricaoAtendimento(
                  a,
                  servicos,
                  equipe,
                  comCliente: comCliente,
                  comBarbeiro: comBarbeiro,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SeloStatus(status: a.status),
          ],
        ),
        trailing: Text(
          formatarPreco(valorAtendimento(a, servicos)),
          style: const TextStyle(
            color: AppColors.ambar,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ResumoLinha extends StatelessWidget {
  const _ResumoLinha({required this.itens});

  final List<(String, String)> itens;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final (rotulo, valor) in itens)
          Chip(
            label: Text('$rotulo: $valor'),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

/// Histórico do cliente (feature 17): só o dono chega aqui, pela
/// agenda dele. Passados, serviços, extras e faltas.
class HistoricoClientePage extends StatelessWidget {
  const HistoricoClientePage({
    super.key,
    required this.barbearia,
    required this.referencia,
  });

  final Barbearia barbearia;
  final Agendamento referencia;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final servicos = repo.servicos(barbearia.id);
    final equipe = repo.barbeiros(barbearia.id);
    final historico = historicoDoCliente(
      repo.agendamentos(barbearia.id),
      referencia,
      servicos,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Histórico do cliente')),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            Text(
              historico.nome,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            if (historico.telefone.isNotEmpty)
              Text(
                historico.telefone,
                style: const TextStyle(color: AppColors.cinza),
              ),
            const SizedBox(height: AppSpacing.md),
            _ResumoLinha(itens: [
              ('Concluídos', '${historico.concluidos}'),
              ('Faltas', '${historico.faltas}'),
              ('Total gasto', formatarPreco(historico.totalGasto)),
              if (historico.ultimaVisita != null)
                ('Última visita', formatarData(historico.ultimaVisita!)),
            ]),
            const SecaoTitulo('Atendimentos'),
            if (historico.atendimentos.isEmpty)
              const Card(
                child: ListTile(title: Text('Nenhum atendimento ainda')),
              ),
            for (final a in historico.atendimentos)
              _LinhaHistorico(
                agendamento: a,
                servicos: servicos,
                equipe: equipe,
              ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

/// Histórico do barbeiro (feature 17): carga da semana para
/// balancear, faltas, avaliações e atendimentos recentes.
class HistoricoBarbeiroPage extends StatelessWidget {
  const HistoricoBarbeiroPage({
    super.key,
    required this.barbearia,
    required this.barbeiro,
  });

  final Barbearia barbearia;
  final Barbeiro barbeiro;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final servicos = repo.servicos(barbearia.id);
    final equipe = repo.barbeiros(barbearia.id);
    final agendamentos = repo.agendamentos(barbearia.id);
    final agora = DateTime.now();
    final inicioSemana =
        DateTime(agora.year, agora.month, agora.day - (agora.weekday - 1));
    final carga = cargaEquipe(
      equipe: [barbeiro],
      agendamentos: agendamentos,
      servicos: servicos,
      inicio: inicioSemana,
      fim: inicioSemana.add(const Duration(days: 7)),
    ).first;
    final cargaMes = cargaEquipe(
      equipe: [barbeiro],
      agendamentos: agendamentos,
      servicos: servicos,
      inicio: DateTime(agora.year, agora.month),
      fim: DateTime(agora.year, agora.month + 1),
    ).first;
    final resumo = resumoBarbeiro(repo.avaliacoes(barbearia.id), barbeiro.id);
    final recentes = atendimentosDoBarbeiro(agendamentos, barbeiro.id);

    return Scaffold(
      appBar: AppBar(title: const Text('Histórico do barbeiro')),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            Row(
              children: [
                AvatarRente(
                  nome: barbeiro.nome,
                  fotoUrl: barbeiro.fotoUrl,
                  tamanho: 48,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        barbeiro.nome,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        'Comissão ${barbeiro.comissaoPercentual}%'
                        '${resumo.temAvaliacoes ? ' · ★ ${formatarNota(resumo.media)} (${resumo.quantidade})' : ' · sem avaliações'}',
                        style: const TextStyle(color: AppColors.cinza),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SecaoTitulo('Esta semana'),
            _ResumoLinha(itens: [
              ('Atendimentos', '${carga.atendimentos}'),
              ('Receita', formatarPreco(carga.receita)),
              ('Comissão', formatarPreco(carga.comissao)),
              ('Concluídos', '${carga.concluidos}'),
              ('Faltas', '${carga.faltas}'),
            ]),
            const SecaoTitulo('Este mês'),
            _ResumoLinha(itens: [
              ('Atendimentos', '${cargaMes.atendimentos}'),
              ('Receita', formatarPreco(cargaMes.receita)),
              ('Comissão', formatarPreco(cargaMes.comissao)),
              ('Concluídos', '${cargaMes.concluidos}'),
              ('Faltas', '${cargaMes.faltas}'),
            ]),
            const SecaoTitulo('Atendimentos'),
            if (recentes.isEmpty)
              const Card(
                child: ListTile(title: Text('Nenhum atendimento ainda')),
              ),
            for (final a in recentes.take(50))
              _LinhaHistorico(
                agendamento: a,
                servicos: servicos,
                equipe: equipe,
                comCliente: true,
                comBarbeiro: false,
              ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

/// Concluir atendimento com serviços extras (feature 17): extras
/// da lista de serviços ou valor avulso, somando no total.
/// Retorna true se concluiu.
Future<bool> mostrarConcluirAtendimento(
  BuildContext context, {
  required Barbearia barbearia,
  required Agendamento agendamento,
}) async {
  final cubit = context.read<AppCubit>();
  final servicos = cubit.repo.servicos(barbearia.id);
  final servicoBase =
      servicos.where((s) => s.id == agendamento.servicoId).primeiroOuNulo;
  final selecionados = <String>{
    for (final e in agendamento.extras)
      if (e.servicoId != null) e.servicoId!,
  };
  final avulsoNome = TextEditingController(
    text: agendamento.extras
            .where((e) => e.servicoId == null)
            .primeiroOuNulo
            ?.nome ??
        '',
  );
  final avulsoValor = TextEditingController(
    text: () {
      final avulso =
          agendamento.extras.where((e) => e.servicoId == null).primeiroOuNulo;
      return avulso == null
          ? ''
          : avulso.preco.toStringAsFixed(2).replaceAll('.', ',');
    }(),
  );

  double total() {
    var soma = servicoBase?.preco ?? 0;
    for (final s in servicos) {
      if (selecionados.contains(s.id)) soma += s.preco;
    }
    soma += double.tryParse(avulsoValor.text.replaceAll(',', '.')) ?? 0;
    return soma;
  }

  final concluiu = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => ModalRente(
        titulo: 'Concluir atendimento',
        rotuloPrincipal: 'Concluir · ${formatarPreco(total())}',
        onPrincipal: () async {
          final extras = <ServicoExtra>[
            for (final s in servicos)
              if (selecionados.contains(s.id))
                ServicoExtra(nome: s.nome, preco: s.preco, servicoId: s.id),
          ];
          final nomeAvulso = avulsoNome.text.trim();
          final valorAvulso =
              double.tryParse(avulsoValor.text.replaceAll(',', '.'));
          if (nomeAvulso.isNotEmpty || (valorAvulso ?? 0) > 0) {
            if (nomeAvulso.isEmpty || valorAvulso == null || valorAvulso < 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Extra avulso precisa de nome e valor.'),
                ),
              );
              return;
            }
            extras.add(ServicoExtra(nome: nomeAvulso, preco: valorAvulso));
          }
          try {
            await cubit.repo.marcarAtendimento(
              agendamento.id,
              status: StatusAgendamento.concluido,
              extras: extras,
            );
            cubit.recarregar();
            if (context.mounted) Navigator.of(context).pop(true);
          } on StateError catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(e.message)),
              );
            }
          }
        },
        conteudo: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${agendamento.clienteNome} · ${servicoBase?.nome ?? 'Serviço'}'
              ' ${formatarPreco(servicoBase?.preco ?? 0)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Serviço extra feito na hora:',
              style: TextStyle(color: AppColors.cinza),
            ),
            for (final s in servicos)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(s.nome),
                subtitle: Text(formatarPreco(s.preco)),
                value: selecionados.contains(s.id),
                onChanged: (marcado) => setState(() {
                  if (marcado == true) {
                    selecionados.add(s.id);
                  } else {
                    selecionados.remove(s.id);
                  }
                }),
              ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: avulsoNome,
                    decoration: const InputDecoration(
                      labelText: 'Extra avulso',
                      hintText: 'Ex.: sobrancelha',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: avulsoValor,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Valor',
                      prefixText: 'R\$ ',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  avulsoNome.dispose();
  avulsoValor.dispose();
  return concluiu == true;
}
