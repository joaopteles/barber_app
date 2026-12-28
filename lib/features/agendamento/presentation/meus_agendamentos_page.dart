import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';
import '../domain/agenda.dart';

class MeusAgendamentosPage extends StatelessWidget {
  const MeusAgendamentosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final nome = cubit.state.usuarioNome ?? 'Você (demo)';

    final itens = <(Barbearia, Agendamento)>[];
    for (final b in repo.barbearias()) {
      for (final a in repo.agendamentos(b.id)) {
        if (a.clienteNome == nome) itens.add((b, a));
      }
    }
    itens.sort((x, y) => x.$2.inicio.compareTo(y.$2.inicio));

    return Scaffold(
      appBar: AppBar(title: const Text('Meus agendamentos')),
      body: itens.isEmpty
          ? const Center(
              child: Text(
                'Nenhum agendamento ainda.\nEscolha uma barbearia e agende.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.cinza),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final (barbearia, ag) in itens)
                  Card(
                    child: ListTile(
                      leading: AvatarIniciais(nome: barbearia.nome),
                      title: Text(
                        '${repo.servicos(barbearia.id).where((s) => s.id == ag.servicoId).primeiroOuNulo?.nome ?? 'Serviço'}'
                        ' · ${barbearia.nome}',
                      ),
                      subtitle: Text(
                        '${formatarData(ag.inicio)} às '
                        '${formatarHora(ag.inicio)}'
                        '${ag.status == StatusAgendamento.cancelado ? ' · cancelado' : ''}',
                      ),
                      trailing: ag.status == StatusAgendamento.confirmado
                          ? TextButton(
                              onPressed: podeCancelar(
                                agendamento: ag,
                                barbearia: barbearia,
                              )
                                  ? () {
                                      repo.cancelarAgendamento(ag.id);
                                      cubit.recarregar();
                                    }
                                  : null,
                              child: const Text('Cancelar'),
                            )
                          : null,
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.md),
                  child: Text(
                    'O cancelamento respeita a antecedência definida '
                    'por cada barbearia. Para remarcar, cancele e '
                    'agende um novo horário.',
                    style: TextStyle(color: AppColors.cinza),
                  ),
                ),
              ],
            ),
    );
  }
}
