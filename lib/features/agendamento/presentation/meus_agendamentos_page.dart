import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';
import '../domain/agenda.dart';
import 'agendar_page.dart';

/// Agendamentos do cliente, identificados pelo nome/WhatsApp
/// guardados no aparelho (sem cadastro pesado).
class MeusAgendamentosPage extends StatelessWidget {
  const MeusAgendamentosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final nome = cubit.state.clienteNome;
    final telefone = cubit.state.clienteTelefone;

    final itens = <(Barbearia, Agendamento)>[];
    for (final b in repo.barbearias()) {
      for (final a in repo.agendamentos(b.id)) {
        final ehMeu = (telefone != null &&
                telefone.isNotEmpty &&
                a.clienteTelefone == telefone) ||
            (nome != null && a.clienteNome == nome) ||
            (nome == null && a.clienteNome == 'Você (demo)');
        if (ehMeu) itens.add((b, a));
      }
    }
    itens.sort((x, y) => x.$2.inicio.compareTo(y.$2.inicio));

    return Scaffold(
      appBar: AppBar(title: const Text('Meus agendamentos'), actions: const [
        Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: SeloArea.cliente()))
      ]),
      body: ConteudoCentral(
        child: itens.isEmpty
            ? const Center(
                child: Padding(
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
                      SizedBox(height: 6),
                      Text(
                        'Abra o link da sua barbearia e escolha '
                        'um horário.',
                        style: TextStyle(color: AppColors.cinza),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  for (final (barbearia, ag) in itens)
                    Card(
                      child: ListTile(
                        leading: AvatarNavalha(
                          nome: barbearia.nome,
                          fotoUrl: barbearia.fotoUrl,
                        ),
                        title: Text(
                          '${repo.servicos(barbearia.id).where((s) => s.id == ag.servicoId).primeiroOuNulo?.nome ?? 'Serviço'}'
                          ' · ${barbearia.nome}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${formatarDataLonga(ag.inicio)} às '
                          '${formatarHora(ag.inicio)}'
                          '${ag.status == StatusAgendamento.cancelado ? ' · cancelado' : ''}',
                        ),
                        trailing: ag.status == StatusAgendamento.confirmado
                            ? PopupMenuButton<String>(
                                onSelected: (acao) {
                                  if (!podeCancelar(
                                    agendamento: ag,
                                    barbearia: barbearia,
                                  )) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Cancelamento pelo app até '
                                          '${barbearia.antecedenciaCancelamentoHoras}h '
                                          'antes. Fale com a barbearia.',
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
                    ),
                  const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      'O cancelamento respeita a antecedência definida '
                      'por cada barbearia. Lembrete 1 dia e 2 horas '
                      'antes do horário.',
                      style: TextStyle(color: AppColors.cinza),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
