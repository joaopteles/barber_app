import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';

/// Área do dono (demo na primeira barbearia seed):
/// agenda do dia, equipe, serviços, regra de cancelamento e plano.
class GestaoPage extends StatelessWidget {
  const GestaoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final barbearia = repo.barbearias().first;
    final barbeiros = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);
    final hoje = DateTime.now();
    final doDia = repo
        .agendamentos(barbearia.id)
        .where((a) =>
            a.inicio.year == hoje.year &&
            a.inicio.month == hoje.month &&
            a.inicio.day == hoje.day &&
            a.status == StatusAgendamento.confirmado)
        .toList();
    final faturamentoDia = doDia.fold<double>(0, (soma, a) {
      final s = servicos.where((x) => x.id == a.servicoId).primeiroOuNulo;
      return soma + (s?.preco ?? 0);
    });

    return Scaffold(
      appBar: AppBar(title: Text('Gestão · ${barbearia.nome}')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.payments, color: AppColors.ambar),
              title: Text(
                'Plano Navalha: '
                '${formatarPreco(precoAssinatura(totalBarbeiros: barbeiros.length))}/mês',
              ),
              subtitle: Text(
                'Status: ${barbearia.statusAssinatura.name} · '
                '${barbeiros.length} barbeiro(s). '
                'Assinatura inativa bloqueia o uso (sem apagar dados).',
              ),
            ),
          ),
          const SecaoTitulo('Agenda de hoje'),
          if (doDia.isEmpty)
            const Text(
              'Nenhum agendamento hoje.',
              style: TextStyle(color: AppColors.cinza),
            ),
          for (final a in doDia)
            Card(
              child: ListTile(
                leading: Text(
                  formatarHora(a.inicio),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                title: Text(a.clienteNome),
                subtitle: Text(
                  '${servicos.where((s) => s.id == a.servicoId).primeiroOuNulo?.nome ?? ''}'
                  ' com ${barbeiros.where((b) => b.id == a.barbeiroId).primeiroOuNulo?.nome ?? ''}'
                  '${a.manual ? ' · manual' : ''}',
                ),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.summarize),
              title: Text(
                'Resumo do dia: ${formatarPreco(faturamentoDia)} '
                'em ${doDia.length} atendimento(s)',
              ),
              subtitle: const Text(
                'Comissão por barbeiro entra no relatório completo.',
              ),
            ),
          ),
          const SecaoTitulo('Equipe'),
          for (final b in barbeiros)
            Card(
              child: ListTile(
                leading: AvatarIniciais(nome: b.nome),
                title: Text(b.nome),
                subtitle: Text(
                  '${b.papel == Papel.dono ? 'Dono' : 'Barbeiro'} · '
                  'comissão ${b.comissaoPercentual}%',
                ),
              ),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.person_add),
            label: const Text('Adicionar barbeiro'),
            onPressed: () async {
              final nome = await _pedirTexto(context, 'Nome do barbeiro');
              if (nome != null && nome.trim().isNotEmpty) {
                repo.adicionarBarbeiro(barbearia.id, nome.trim());
                cubit.recarregar();
              }
            },
          ),
          const SecaoTitulo('Serviços'),
          for (final s in servicos)
            Card(
              child: ListTile(
                title: Text(s.nome),
                subtitle: Text('${s.duracaoMinutos} min'),
                trailing: Text(formatarPreco(s.preco)),
                onTap: () async {
                  final preco = await _pedirTexto(
                    context,
                    'Novo preço de ${s.nome} (ex.: 40 ou 42,50)',
                  );
                  final valor = double.tryParse(
                    (preco ?? '').replaceAll(',', '.'),
                  );
                  if (valor != null && valor > 0) {
                    repo.salvarServico(s.copyWith(preco: valor));
                    cubit.recarregar();
                  }
                },
              ),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Adicionar serviço (30 min)'),
            onPressed: () async {
              final nome = await _pedirTexto(context, 'Nome do serviço');
              if (nome != null && nome.trim().isNotEmpty) {
                repo.salvarServico(
                  Servico(
                    id: 's${DateTime.now().microsecondsSinceEpoch}',
                    barbeariaId: barbearia.id,
                    nome: nome.trim(),
                    duracaoMinutos: 30,
                    preco: 35,
                  ),
                );
                cubit.recarregar();
              }
            },
          ),
          const SecaoTitulo('Regra de cancelamento'),
          Card(
            child: ListTile(
              title: Text(
                'Cliente pode cancelar até '
                '${barbearia.antecedenciaCancelamentoHoras}h antes',
              ),
              subtitle: const Text('Toque para alterar (0 a 72 horas).'),
              onTap: () async {
                final texto = await _pedirTexto(
                  context,
                  'Antecedência mínima em horas',
                );
                final horas = int.tryParse(texto ?? '');
                if (horas != null && horas >= 0 && horas <= 72) {
                  repo.atualizarBarbearia(
                    barbearia.copyWith(
                      antecedenciaCancelamentoHoras: horas,
                    ),
                  );
                  cubit.recarregar();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<String?> _pedirTexto(BuildContext context, String rotulo) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(rotulo),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }
}
