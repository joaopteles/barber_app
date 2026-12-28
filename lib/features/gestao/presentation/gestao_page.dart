import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../barbearias/presentation/barbearia_page.dart';

/// Área do dono: painel do dia, link da barbearia e gestão.
class GestaoPage extends StatefulWidget {
  const GestaoPage({super.key});

  @override
  State<GestaoPage> createState() => _GestaoPageState();
}

class _GestaoPageState extends State<GestaoPage> {
  int _aba = 0;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final usuario = cubit.state.usuario;
    final barbearia = repo.barbearias().firstWhere(
          (b) => b.id == (usuario?.barbeariaId ?? 'b1'),
          orElse: () => repo.barbearias().first,
        );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SeloArea.barbearia(),
            Text(
              barbearia.nome.toUpperCase(),
              style: const TextStyle(fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            tooltip: 'Ver como cliente (área do cliente)',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BarbeariaPage(slug: barbearia.slug),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.visibility),
            tooltip: 'Ver página pública',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BarbeariaPage(slug: barbearia.slug),
              ),
            ),
          ),
        ],
      ),
      body: ConteudoCentral(
        child: Column(
          children: [
            SeloAmbiente(isProd: Env.isProd, label: Env.label),
            Expanded(
              child: switch (_aba) {
                0 => _PainelDia(barbearia: barbearia),
                1 => _MeuLink(barbearia: barbearia),
                _ => _Gestao(barbearia: barbearia),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today),
            label: 'Hoje',
          ),
          NavigationDestination(
            icon: Icon(Icons.link),
            label: 'Meu link',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings),
            label: 'Gestão',
          ),
        ],
      ),
    );
  }
}

class _PainelDia extends StatelessWidget {
  const _PainelDia({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);
    final agora = DateTime.now();
    final doDia = repo
        .agendamentos(barbearia.id)
        .where((a) =>
            a.inicio.year == agora.year &&
            a.inicio.month == agora.month &&
            a.inicio.day == agora.day &&
            a.status == StatusAgendamento.confirmado)
        .toList();
    final faturamento = doDia.fold<double>(0, (soma, a) {
      final s = servicos.where((x) => x.id == a.servicoId).primeiroOuNulo;
      return soma + (s?.preco ?? 0);
    });
    final proximo = doDia.where((a) => a.inicio.isAfter(agora)).primeiroOuNulo;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'PAINEL DO DIA',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(
          formatarDataLonga(agora),
          style: const TextStyle(color: AppColors.cinza),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Faturamento previsto',
                valor: formatarPreco(faturamento),
                icone: Icons.payments,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Atendimentos hoje',
                valor: '${doDia.length}',
                icone: Icons.event_note,
              ),
            ),
          ],
        ),
        if (proximo != null) ...[
          const SecaoTitulo('Próximo cliente'),
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.dourado.withValues(alpha: 0.18),
                child: Text(
                  formatarHora(proximo.inicio),
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(
                proximo.clienteNome,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${servicos.where((s) => s.id == proximo.servicoId).primeiroOuNulo?.nome ?? ''}'
                ' com ${equipe.where((b) => b.id == proximo.barbeiroId).primeiroOuNulo?.nome ?? ''}'
                '${proximo.clienteTelefone.isEmpty ? '' : ' · ${proximo.clienteTelefone}'}',
              ),
            ),
          ),
        ],
        const SecaoTitulo('Agenda por barbeiro'),
        if (doDia.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.event_busy, color: AppColors.cinza),
              title: Text('Nenhum agendamento hoje'),
              subtitle: Text('Compartilhe seu link para encher a agenda.'),
            ),
          ),
        for (final barbeiro in equipe) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 6),
            child: Row(
              children: [
                AvatarNavalha(
                  nome: barbeiro.nome,
                  fotoUrl: barbeiro.fotoUrl,
                  tamanho: 36,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  barbeiro.nome,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  formatarPreco(doDia
                      .where((a) => a.barbeiroId == barbeiro.id)
                      .fold<double>(0, (soma, a) {
                    final s = servicos
                        .where((x) => x.id == a.servicoId)
                        .primeiroOuNulo;
                    return soma + (s?.preco ?? 0);
                  })),
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (doDia.where((a) => a.barbeiroId == barbeiro.id).isEmpty)
            const Text(
              'Sem atendimentos hoje.',
              style: TextStyle(color: AppColors.cinza),
            ),
          for (final a in doDia.where((a) => a.barbeiroId == barbeiro.id))
            Card(
              child: ListTile(
                leading: Text(
                  formatarHora(a.inicio),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                title: Text(a.clienteNome),
                subtitle: Text(
                  '${servicos.where((s) => s.id == a.servicoId).primeiroOuNulo?.nome ?? ''}'
                  '${a.manual ? ' · manual' : ''}',
                ),
                trailing: Text(
                  formatarPreco(servicos
                          .where((s) => s.id == a.servicoId)
                          .primeiroOuNulo
                          ?.preco ??
                      0),
                  style: const TextStyle(color: AppColors.ambar),
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _CartaoNumero extends StatelessWidget {
  const _CartaoNumero({
    required this.rotulo,
    required this.valor,
    required this.icone,
  });

  final String rotulo;
  final String valor;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: AppColors.ambar),
            const SizedBox(height: AppSpacing.sm),
            Text(
              valor,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(rotulo, style: const TextStyle(color: AppColors.cinza)),
          ],
        ),
      ),
    );
  }
}

class _MeuLink extends StatelessWidget {
  const _MeuLink({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final total = repo
        .agendamentos(barbearia.id)
        .where((a) => a.status == StatusAgendamento.confirmado)
        .length;
    final link = barbearia.linkPublico;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'MEU LINK',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const Text(
          'Divulgue no WhatsApp, no Instagram e na porta da '
          'barbearia. O cliente cai direto na sua página e agenda '
          'sem baixar nada.',
          style: TextStyle(color: AppColors.cinza),
        ),
        const SizedBox(height: AppSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: QrImageView(
                    data: link,
                    size: 200,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  barbearia.linkPublico,
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar link'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Link copiado! É só colar e divulgar.'),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.visibility),
                  label: const Text('Ver como o cliente vê'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BarbeariaPage(slug: barbearia.slug),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SecaoTitulo('Resultado do link'),
        Row(
          children: [
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Agendamentos confirmados',
                valor: '$total',
                icone: Icons.event_available,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Nota da barbearia',
                valor: barbearia.nota > 0
                    ? '★ ${formatarNota(barbearia.nota)}'
                    : '—',
                icone: Icons.star,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _Gestao extends StatelessWidget {
  const _Gestao({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'GESTÃO',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: ListTile(
            leading:
                const Icon(Icons.workspace_premium, color: AppColors.ambar),
            title: Text(
              'Plano Navalha: '
              '${formatarPreco(precoAssinatura(totalBarbeiros: equipe.length))}/mês',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'Status: ${barbearia.statusAssinatura.name} · '
              '${equipe.length} barbeiro(s). Base R\$ 39,90 + '
              'R\$ 14,90 por barbeiro adicional. Assinatura inativa '
              'bloqueia o uso, sem apagar os dados.',
            ),
          ),
        ),
        const SecaoTitulo('Equipe'),
        for (final b in equipe)
          Card(
            child: ListTile(
              leading: AvatarNavalha(nome: b.nome, fotoUrl: b.fotoUrl),
              title: Text(b.nome),
              subtitle: Text(
                '${b.papel == Papel.dono ? 'Dono' : 'Barbeiro'} · '
                'comissão ${b.comissaoPercentual}%'
                '${b.nota > 0 ? ' · ★ ${formatarNota(b.nota)}' : ''}',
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
              leading: const Icon(Icons.content_cut, color: AppColors.ambar),
              title: Text(s.nome),
              subtitle:
                  Text('${s.duracaoMinutos} min · toque para editar o preço'),
              trailing: Text(
                formatarPreco(s.preco),
                style: const TextStyle(
                  color: AppColors.ambar,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onTap: () async {
                final preco = await _pedirTexto(
                  context,
                  'Novo preço de ${s.nome} (ex.: 40 ou 42,50)',
                );
                final valor =
                    double.tryParse((preco ?? '').replaceAll(',', '.'));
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
            leading: const Icon(Icons.timer, color: AppColors.ambar),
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
                  barbearia.copyWith(antecedenciaCancelamentoHoras: horas),
                );
                cubit.recarregar();
              }
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Sair da conta'),
          onPressed: () async {
            await cubit.sair();
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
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
