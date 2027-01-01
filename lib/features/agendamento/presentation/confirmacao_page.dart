import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../auth/presentation/login_page.dart';
import '../../lembretes/data/notificacoes_locais.dart';
import '../../lembretes/domain/lembretes.dart';
import '../../lembretes/presentation/cartao_lembretes.dart';
import '../domain/agenda.dart';
import 'agendar_page.dart';
import 'meus_agendamentos_page.dart';

/// Confirmação do agendamento: resumo, pagamento no local,
/// adicionar ao calendário, remarcar/cancelar e lembrete.
class ConfirmacaoPage extends StatelessWidget {
  const ConfirmacaoPage({
    super.key,
    required this.barbeariaId,
    required this.agendamentoId,
  });

  final String barbeariaId;
  final String agendamentoId;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final barbearia = repo.barbearias().firstWhere((b) => b.id == barbeariaId);
    final agendamento = repo
        .agendamentos(barbeariaId)
        .where((a) => a.id == agendamentoId)
        .primeiroOuNulo;

    if (agendamento == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Agendamento'),
          actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
        ),
        body: const Center(child: Text('Agendamento não encontrado.')),
      );
    }

    final servico = repo
        .servicos(barbeariaId)
        .where((s) => s.id == agendamento.servicoId)
        .primeiroOuNulo;
    final barbeiro = repo
        .barbeiros(barbeariaId)
        .where((b) => b.id == agendamento.barbeiroId)
        .primeiroOuNulo;
    final cancelado = agendamento.status == StatusAgendamento.cancelado;
    final primeiroNome = agendamento.clienteNome.split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agendamento'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            const SizedBox(height: AppSpacing.lg),
            Icon(
              cancelado ? Icons.event_busy : Icons.check_circle,
              size: 76,
              color: cancelado ? AppColors.erro : AppColors.sucesso,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              cancelado
                  ? 'AGENDAMENTO CANCELADO'
                  : 'TÁ AGENDADO, ${primeiroNome.toUpperCase()}!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              cancelado ? '' : 'Chegue 5 min antes.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.cinza),
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  children: [
                    _Linha(
                      icone: Icons.content_cut,
                      rotulo: 'Serviço',
                      valor: servico?.nome ?? 'Serviço',
                    ),
                    _Linha(
                      icone: Icons.person,
                      rotulo: 'Barbeiro',
                      valor: barbeiro?.nome ?? '—',
                    ),
                    _Linha(
                      icone: Icons.calendar_month,
                      rotulo: 'Quando',
                      valor: '${formatarDataLonga(agendamento.inicio)} '
                          'às ${formatarHora(agendamento.inicio)}',
                    ),
                    _Linha(
                      icone: Icons.location_on,
                      rotulo: 'Onde',
                      valor: barbearia.endereco.isEmpty
                          ? '${barbearia.bairro} · ${barbearia.cidade}'
                          : barbearia.endereco,
                    ),
                    _Linha(
                      icone: Icons.payments,
                      rotulo: 'Pagamento',
                      valor: servico == null
                          ? 'No local'
                          : '${formatarPreco(servico.preco)} no local',
                    ),
                  ],
                ),
              ),
            ),
            if (!cancelado) ...[
              CartaoLembretes(
                agendamentos: [agendamento],
                papel: PapelDestinatario.cliente,
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_month),
                label: const Text('Adicionar ao calendário'),
                onPressed: () => _adicionarAoCalendario(
                  context,
                  barbearia,
                  servico,
                  barbeiro,
                  agendamento,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.schedule),
                      label: const Text('Remarcar'),
                      onPressed: podeCancelar(
                        agendamento: agendamento,
                        barbearia: barbearia,
                      )
                          ? () {
                              repo.cancelarAgendamento(agendamento.id);
                              cancelarNotificacoesLocais(agendamento.id);
                              cubit.recarregar();
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => AgendarPage(
                                    barbeariaId: barbeariaId,
                                    servicoInicialId: agendamento.servicoId,
                                  ),
                                ),
                              );
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancelar'),
                      onPressed: podeCancelar(
                        agendamento: agendamento,
                        barbearia: barbearia,
                      )
                          ? () {
                              repo.cancelarAgendamento(agendamento.id);
                              cancelarNotificacoesLocais(agendamento.id);
                              cubit.recarregar();
                            }
                          : null,
                    ),
                  ),
                ],
              ),
              if (!podeCancelar(
                agendamento: agendamento,
                barbearia: barbearia,
              ))
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Cancelamento até '
                    '${barbearia.antecedenciaCancelamentoHoras}h antes.',
                    style: const TextStyle(color: AppColors.cinza),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
            if (podeAvaliar(agendamento) &&
                repo.avaliacaoDoAgendamento(agendamento.id) == null) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                icon: const Icon(Icons.star_border),
                label: const Text('Avaliar atendimento'),
                onPressed: () => mostrarModalAvaliacao(
                  context,
                  barbearia: barbearia,
                  agendamento: agendamento,
                ),
              ),
            ],
            if (!cubit.state.logado) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                icon: const Icon(Icons.person),
                label: const Text('Salvar na minha conta'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const LoginPage(comoCliente: true),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(
                  builder: (_) => const MeusAgendamentosPage(),
                ),
                (rota) => rota.isFirst,
              ),
              child: const Text('Meus agendamentos'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _adicionarAoCalendario(
    BuildContext context,
    Barbearia barbearia,
    Servico? servico,
    Barbeiro? barbeiro,
    Agendamento agendamento,
  ) async {
    String fmt(DateTime d) {
      final u = d.toUtc();
      String p(int v) => v.toString().padLeft(2, '0');
      return '${u.year}${p(u.month)}${p(u.day)}T'
          '${p(u.hour)}${p(u.minute)}00Z';
    }

    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': '${servico?.nome ?? 'Corte'} · ${barbearia.nome}',
      'dates': '${fmt(agendamento.inicio)}/${fmt(agendamento.fim)}',
      'details': 'Barbeiro: ${barbeiro?.nome ?? ''}. '
          'Pagamento no local.',
      'location': barbearia.endereco,
    });
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não consegui abrir o calendário agora.'),
        ),
      );
    }
  }
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.icone,
    required this.rotulo,
    required this.valor,
  });

  final IconData icone;
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icone, size: 20, color: AppColors.ambar),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 96,
            child: Text(
              rotulo,
              style: const TextStyle(color: AppColors.cinza),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
