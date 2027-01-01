import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../../data/repositorio.dart';
import '../../agendamento/domain/agenda.dart';
import '../../assinatura/presentation/plano_section.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';
import '../../auth/domain/auth_repository.dart';
import '../../barbearias/data/localizacao.dart';
import '../../barbearias/domain/proximidade.dart';
import '../../barbearias/presentation/barbearia_page.dart';
import '../../lembretes/data/notificacoes_locais.dart';
import '../../lembretes/domain/lembretes.dart';
import '../../horarios/domain/intervalos.dart';
import '../../lembretes/presentation/cartao_lembretes.dart';
import '../domain/historico.dart';
import 'historico_page.dart';
import 'horarios_section.dart';
import 'onboarding_page.dart';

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
    // Sem fallback para barbearia demo: conta sem vínculo não pode
    // gerenciar (nem tentar excluir itens de) outra barbearia —
    // as regras do Firestore negam e parecia bug de exclusão.
    final barbearia = repo
        .barbearias()
        .where((b) => b.id == usuario?.barbeariaId)
        .primeiroOuNulo;
    if (barbearia == null) {
      return const _SemBarbeariaPage();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(barbearia.nome.toUpperCase()),
        actions: [
          SeloAmbiente(isProd: Env.isProd, label: Env.label),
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
        child: switch (_aba) {
          0 => _PainelDia(barbearia: barbearia),
          1 => _MeuLink(barbearia: barbearia),
          _ => _Gestao(barbearia: barbearia),
        },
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
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}

class _PainelDia extends StatelessWidget {
  const _PainelDia({required this.barbearia});
  final Barbearia barbearia;

  Future<void> _confirmarCancelar(
    BuildContext context,
    Agendamento agendamento,
  ) async {
    final cubit = context.read<AppCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ModalRente(
        titulo: 'Cancelar agendamento',
        rotuloPrincipal: 'Cancelar agendamento',
        principalPerigoso: true,
        onPrincipal: () => Navigator.of(context).pop(true),
        conteudo: Text(
          '${agendamento.clienteNome} · '
          '${formatarDataLonga(agendamento.inicio)} às '
          '${formatarHora(agendamento.inicio)}',
        ),
      ),
    );
    if (ok == true) {
      cubit.repo.cancelarAgendamento(agendamento.id);
      cancelarNotificacoesLocais(agendamento.id);
      cubit.recarregar();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Agendamento cancelado.')),
        );
      }
    }
  }

  /// Check-in/falta/conclusão (feature 17) pelo menu do card.
  Future<void> _marcar(
    BuildContext context,
    Agendamento agendamento,
    StatusAgendamento status,
  ) async {
    final cubit = context.read<AppCubit>();
    try {
      await cubit.repo.marcarAtendimento(agendamento.id, status: status);
      if (status == StatusAgendamento.falta) {
        cancelarNotificacoesLocais(agendamento.id);
      }
      cubit.recarregar();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${agendamento.clienteNome}: ${rotuloStatus(status).toLowerCase()}.',
            ),
          ),
        );
      }
    } on StateError catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Widget _menuAtendimento(BuildContext context, Agendamento a) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      tooltip: 'Marcar atendimento de ${a.clienteNome}',
      onSelected: (acao) async {
        switch (acao) {
          case 'compareceu':
            await _marcar(context, a, StatusAgendamento.compareceu);
          case 'concluir':
            final ok = await mostrarConcluirAtendimento(
              context,
              barbearia: barbearia,
              agendamento: a,
            );
            if (ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Atendimento de ${a.clienteNome} concluído.'),
                ),
              );
            }
          case 'falta':
            await _marcar(context, a, StatusAgendamento.falta);
          case 'historico':
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => HistoricoClientePage(
                  barbearia: barbearia,
                  referencia: a,
                ),
              ),
            );
          case 'cancelar':
            await _confirmarCancelar(context, a);
        }
      },
      itemBuilder: (context) => [
        if (a.status != StatusAgendamento.compareceu &&
            a.status != StatusAgendamento.concluido)
          const PopupMenuItem(
            value: 'compareceu',
            child: ListTile(
              leading: Icon(Icons.how_to_reg),
              title: Text('Compareceu'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        PopupMenuItem(
          value: 'concluir',
          child: ListTile(
            leading: const Icon(Icons.check_circle),
            title: Text(
              a.status == StatusAgendamento.concluido
                  ? 'Editar extras'
                  : 'Concluir + extras',
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        if (a.status != StatusAgendamento.falta)
          const PopupMenuItem(
            value: 'falta',
            child: ListTile(
              leading: Icon(Icons.person_off),
              title: Text('Faltou'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        const PopupMenuItem(
          value: 'historico',
          child: ListTile(
            leading: Icon(Icons.history),
            title: Text('Histórico do cliente'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        if (a.ocupaHorario)
          const PopupMenuItem(
            value: 'cancelar',
            child: ListTile(
              leading: Icon(Icons.event_busy, color: AppColors.erro),
              title: Text('Cancelar agendamento'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }

  Widget _cartaoAtendimento(
    BuildContext context,
    Agendamento a,
    List<Servico> servicos, {
    bool mostrarData = false,
  }) {
    final servico = servicos.where((s) => s.id == a.servicoId).primeiroOuNulo;
    return Card(
      child: ListTile(
        leading: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              formatarHora(a.inicio),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            if (mostrarData)
              Text(
                formatarData(a.inicio),
                style: const TextStyle(color: AppColors.cinza, fontSize: 11),
              ),
          ],
        ),
        title: Row(
          children: [
            Flexible(child: Text(a.clienteNome)),
            if (a.manual) ...[
              const SizedBox(width: AppSpacing.sm),
              const Chip(
                label: Text('Manual'),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
            const SizedBox(width: AppSpacing.sm),
            SeloStatus(status: a.status),
          ],
        ),
        subtitle: Text(
          [
            servico?.nome ?? '',
            for (final e in a.extras) '+ ${e.nome} ${formatarPreco(e.preco)}',
            if (a.clienteTelefone.isNotEmpty) a.clienteTelefone,
          ].where((t) => t.isNotEmpty).join(' · '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatarPreco(valorAtendimento(a, servicos)),
              style: const TextStyle(
                color: AppColors.ambar,
                fontWeight: FontWeight.w700,
              ),
            ),
            _menuAtendimento(context, a),
          ],
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => HistoricoClientePage(
              barbearia: barbearia,
              referencia: a,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<AppCubit>().repo;
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);
    final agora = DateTime.now();
    final todos = repo.agendamentos(barbearia.id);
    // Agenda do dia com os estados da feature 17 (compareceu,
    // concluído e faltou continuam visíveis; cancelado sai).
    final doDia = todos
        .where((a) =>
            a.inicio.year == agora.year &&
            a.inicio.month == agora.month &&
            a.inicio.day == agora.day &&
            a.status != StatusAgendamento.cancelado)
        .toList()
      // Registro manual de horário já passado entra na posição
      // certa da agenda e no faturamento/comissão do dia.
      ..sort((a, b) => a.inicio.compareTo(b.inicio));
    // Faturamento = serviço + extras; falta não gera valor.
    final faturamento = doDia.fold<double>(
        0, (soma, a) => soma + valorAtendimento(a, servicos));
    final atendimentosDia = doDia.where((a) => contaReceita(a.status)).length;
    final proximo = doDia
        .where((a) => a.ocupaHorario && a.inicio.isAfter(agora))
        .primeiroOuNulo;
    // Lembretes do dono cobrem a agenda futura inteira, não só hoje.
    final futuros = todos
        .where((a) =>
            a.status == StatusAgendamento.confirmado &&
            a.clienteNome.isNotEmpty &&
            a.inicio.isAfter(agora))
        .toList();
    // Passados sem marcação (últimos 30 dias): dá para marcar
    // compareceu/concluído/faltou depois (feature 17).
    final inicioHoje = DateTime(agora.year, agora.month, agora.day);
    final semMarcacao = todos
        .where((a) =>
            a.status == StatusAgendamento.confirmado &&
            a.inicio.isBefore(inicioHoje) &&
            a.inicio.isAfter(inicioHoje.subtract(const Duration(days: 30))))
        .toList()
      ..sort((a, b) => b.inicio.compareTo(a.inicio));
    // Balanceamento: carga da equipe na semana (segunda a domingo).
    final inicioSemana = inicioHoje.subtract(Duration(days: agora.weekday - 1));
    final cargaSemana = cargaEquipe(
      equipe: equipe,
      agendamentos: todos,
      servicos: servicos,
      inicio: inicioSemana,
      fim: inicioSemana.add(const Duration(days: 7)),
    );
    final maiorCarga = cargaSemana.fold<int>(
        0, (m, c) => c.atendimentos > m ? c.atendimentos : m);

    return ListView(
      padding: paddingPagina(context),
      children: [
        Text(
          formatarDataLonga(agora),
          style: const TextStyle(color: AppColors.cinza),
        ),
        const SizedBox(height: AppSpacing.md),
        if (futuros.isNotEmpty) ...[
          CartaoLembretes(
            agendamentos: futuros,
            papel: PapelDestinatario.dono,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Faturamento',
                valor: formatarPreco(faturamento),
                icone: Icons.payments,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Atendimentos',
                valor: '$atendimentosDia',
                icone: Icons.event_note,
              ),
            ),
          ],
        ),
        if (barbearia.bloqueada || barbearia.emCarencia) ...[
          const SizedBox(height: AppSpacing.md),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock, color: AppColors.erro),
              title: Text(
                barbearia.bloqueada
                    ? 'Assinatura pausada: agenda em modo leitura'
                    : 'Assinatura vencida, em carência',
              ),
              subtitle: const Text(
                'Veja o Plano Rente em Ajustes → Plano e dados. '
                'Exportar dados continua liberado.',
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          icon: const Icon(Icons.event_available),
          label: const Text('Novo agendamento'),
          onPressed: barbearia.bloqueada
              ? null
              : () async {
                  final criado = await showDialog<bool>(
                    context: context,
                    builder: (_) =>
                        _ModalAgendamentoManual(barbearia: barbearia),
                  );
                  if (criado == true && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Agendamento criado.')),
                    );
                  }
                },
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
        const SecaoTitulo('Agenda'),
        if (doDia.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.event_busy, color: AppColors.cinza),
              title: Text('Nenhum agendamento hoje'),
            ),
          ),
        for (final barbeiro in equipe) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 6),
            child: Row(
              children: [
                AvatarRente(
                  nome: barbeiro.nome,
                  fotoUrl: barbeiro.fotoUrl,
                  tamanho: 36,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    barbeiro.nome,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                // Receita do dia do barbeiro (serviço + extras) e
                // a comissão dele: balanceamento de relance.
                Builder(builder: (context) {
                  final receita = doDia
                      .where((a) => a.barbeiroId == barbeiro.id)
                      .fold<double>(
                          0, (soma, a) => soma + valorAtendimento(a, servicos));
                  final comissao = receita * barbeiro.comissaoPercentual / 100;
                  return Text(
                    '${formatarPreco(receita)} · comissão '
                    '${formatarPreco(comissao)}',
                    style: const TextStyle(
                      color: AppColors.ambar,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }),
              ],
            ),
          ),
          if (doDia.where((a) => a.barbeiroId == barbeiro.id).isEmpty)
            const Text(
              'Nenhum.',
              style: TextStyle(color: AppColors.cinza),
            ),
          for (final a in doDia.where((a) => a.barbeiroId == barbeiro.id))
            _cartaoAtendimento(context, a, servicos),
        ],
        if (semMarcacao.isNotEmpty) ...[
          const SecaoTitulo('Sem marcação'),
          Text(
            '${semMarcacao.length} atendimento(s) passado(s) sem '
            'marcação. Toque no menu para marcar compareceu, '
            'concluído ou faltou.',
            style: const TextStyle(color: AppColors.cinza),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final a in semMarcacao.take(10))
            _cartaoAtendimento(context, a, servicos, mostrarData: true),
        ],
        const SecaoTitulo('Equipe na semana'),
        for (final carga in cargaSemana)
          Card(
            child: ListTile(
              leading: AvatarRente(
                nome: carga.barbeiro.nome,
                fotoUrl: carga.barbeiro.fotoUrl,
                tamanho: 36,
              ),
              title: Text(carga.barbeiro.nome),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${carga.atendimentos} atendimento(s) · '
                    '${formatarPreco(carga.receita)} · comissão '
                    '${formatarPreco(carga.comissao)}'
                    '${carga.faltas > 0 ? ' · ${carga.faltas} falta(s)' : ''}',
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value:
                        maiorCarga == 0 ? 0 : carga.atendimentos / maiorCarga,
                    color: AppColors.dourado,
                    backgroundColor: AppColors.grafiteBorda,
                  ),
                ],
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => HistoricoBarbeiroPage(
                    barbearia: barbearia,
                    barbeiro: carga.barbeiro,
                  ),
                ),
              ),
            ),
          ),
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
    final resumo = resumoBarbearia(repo.avaliacoes(barbearia.id));
    final total = repo
        .agendamentos(barbearia.id)
        .where((a) => a.status == StatusAgendamento.confirmado)
        .length;
    final link = barbearia.linkPublico;

    return ListView(
      padding: paddingPagina(context),
      children: [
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
                          content: Text('Link copiado.'),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.visibility),
                  label: const Text('Ver página'),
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
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Agendamentos',
                valor: '$total',
                icone: Icons.event_available,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _CartaoNumero(
                rotulo: 'Nota',
                valor: resumo.temAvaliacoes
                    ? '★ ${formatarNota(resumo.media)} (${resumo.quantidade})'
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

/// Ajustes do dono: menu agrupado e curto — abre, bate o olho
/// e acha. Cada item abre sua página; nada de sub-abas cheias.
/// Seções: 0 Equipe, 1 Serviços, 2 Horários, 3 Avaliações,
/// 4 Plano e dados, 5 Barbearia (endereço/cancelamento).
class _Gestao extends StatelessWidget {
  const _Gestao({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    Widget item(
      IconData icone,
      String titulo,
      String subtitulo,
      int secao,
    ) {
      return Card(
        child: ListTile(
          leading: Icon(icone, color: AppColors.ambar),
          title: Text(
            titulo,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(subtitulo),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  _SecaoGestaoPage(barbearia: barbearia, secao: secao),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: paddingPagina(context),
      children: [
        const SecaoTitulo('Minha barbearia'),
        item(Icons.storefront, 'Nome e foto', 'Como o cliente vê sua barbearia',
            6),
        item(Icons.groups, 'Equipe e comissões',
            'Barbeiros, horários de cada um e comissão', 0),
        item(Icons.content_cut, 'Serviços', 'Preço, duração e foto', 1),
        item(Icons.schedule, 'Horários', 'Quando a barbearia abre · feriados',
            2),
        item(Icons.star, 'Avaliações', 'Notas dos clientes', 3),
        const SecaoTitulo('Conta'),
        item(Icons.workspace_premium, 'Plano e dados',
            'Assinatura, exportar e excluir conta', 4),
        item(Icons.storefront, 'Endereço e cancelamento',
            'Onde fica e antecedência para cancelar', 5),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Sair'),
          onPressed: () async {
            await cubit.sair();
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

/// Página de uma seção dos Ajustes, com voltar claro.
class _SecaoGestaoPage extends StatelessWidget {
  const _SecaoGestaoPage({required this.barbearia, required this.secao});

  final Barbearia barbearia;
  final int secao;

  static const _titulos = [
    'Equipe e comissões',
    'Serviços',
    'Horários',
    'Avaliações',
    'Plano e dados',
    'Endereço e cancelamento',
    'Nome e foto',
  ];

  @override
  Widget build(BuildContext context) {
    // Barbearia atualizada do repositório (plano/horários mudam
    // dentro da própria seção).
    final cubit = context.watch<AppCubit>();
    final atual = cubit.repo
            .barbearias()
            .where((b) => b.id == barbearia.id)
            .primeiroOuNulo ??
        barbearia;
    return Scaffold(
      appBar: AppBar(title: Text(_titulos[secao])),
      body: ConteudoCentral(
        child: _ConteudoGestao(barbearia: atual, secao: secao),
      ),
    );
  }
}

class _ConteudoGestao extends StatefulWidget {
  const _ConteudoGestao({required this.barbearia, required this.secao});
  final Barbearia barbearia;
  final int secao;

  @override
  State<_ConteudoGestao> createState() => _ConteudoGestaoState();
}

class _ConteudoGestaoState extends State<_ConteudoGestao> {
  int get _secao => widget.secao;

  /// 0 = semana, 1 = mês (comissões acumuladas da Equipe).
  int _periodoComissao = 0;

  Barbearia get barbearia => widget.barbearia;

  int _futuros(BuildContext context, {String? barbeiroId, String? servicoId}) {
    final repo = context.read<AppCubit>().repo;
    final agora = DateTime.now();
    return repo
        .agendamentos(barbearia.id)
        .where((a) =>
            a.status == StatusAgendamento.confirmado &&
            a.inicio.isAfter(agora) &&
            (barbeiroId == null || a.barbeiroId == barbeiroId) &&
            (servicoId == null || a.servicoId == servicoId))
        .length;
  }

  Future<void> _confirmarExcluir(
    BuildContext context, {
    required String titulo,
    required String nome,
    required int futuros,
    required Future<void> Function() excluir,
  }) async {
    final cubit = context.read<AppCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ModalRente(
        titulo: titulo,
        rotuloPrincipal: 'Excluir',
        principalPerigoso: true,
        onPrincipal: () => Navigator.of(context).pop(true),
        conteudo: Text(
          futuros > 0
              ? 'Excluir "$nome"? Há $futuros agendamento(s) futuro(s) ligado(s).'
              : 'Excluir "$nome"?',
        ),
      ),
    );
    if (ok == true) {
      try {
        await excluir();
        cubit.recarregar();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('"$nome" excluído.')),
          );
        }
      } catch (e) {
        cubit.recarregar();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e is StateError
                  ? e.message
                  : 'Não foi possível excluir "$nome". Tente de novo.'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final equipe = repo.barbeiros(barbearia.id);
    final servicos = repo.servicos(barbearia.id);
    final avaliacoes = repo.avaliacoes(barbearia.id);
    final resumo = resumoBarbearia(avaliacoes);
    final agora = DateTime.now();
    final inicioSemana =
        DateTime(agora.year, agora.month, agora.day - (agora.weekday - 1));
    final cargasComissao = cargaEquipe(
      equipe: equipe,
      agendamentos: repo.agendamentos(barbearia.id),
      servicos: servicos,
      inicio: _periodoComissao == 0
          ? inicioSemana
          : DateTime(agora.year, agora.month),
      fim: _periodoComissao == 0
          ? inicioSemana.add(const Duration(days: 7))
          : DateTime(agora.year, agora.month + 1),
    );
    final totalComissoes =
        cargasComissao.fold<double>(0, (soma, c) => soma + c.comissao);

    return ListView(
      padding: paddingPagina(context),
      children: [
        if (_secao == 6) ...[
          const SecaoTitulo('Nome e foto da barbearia'),
          _NomeFotoBarbearia(barbearia: barbearia),
        ],
        if (_secao == 4) ...[
          const SecaoTitulo('Plano Rente'),
          PlanoRenteSection(barbearia: barbearia),
          const SecaoTitulo('Exportar dados'),
          ExportarDadosSection(barbearia: barbearia),
          const SecaoTitulo('Excluir conta'),
          ExcluirBarbeariaSection(barbearia: barbearia),
        ],
        if (_secao == 5) ...[
          const SecaoTitulo('Localização'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.location_on, color: AppColors.ambar),
              title: Text(
                barbearia.endereco.isEmpty
                    ? 'Endereço não informado'
                    : barbearia.endereco,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                [
                  if (barbearia.bairro.isNotEmpty ||
                      barbearia.cidade.isNotEmpty)
                    '${barbearia.bairro} · ${barbearia.cidade}',
                  coordenadasDaBarbearia(barbearia) != null
                      ? 'Aparece na busca por proximidade'
                      : 'Sem coordenadas: aparece depois das próximas',
                ].join('\n'),
              ),
              trailing: const Icon(Icons.edit),
              onTap: () async {
                final editada = await showDialog<Barbearia>(
                  context: context,
                  builder: (_) => _ModalLocalizacao(barbearia: barbearia),
                );
                if (editada != null) {
                  repo.atualizarBarbearia(editada);
                  cubit.recarregar();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Localização salva.')),
                    );
                  }
                }
              },
            ),
          ),
        ],
        if (_secao == 2) ...[
          const SecaoTitulo('Horários da barbearia'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.schedule, color: AppColors.ambar),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Barbearia hoje: ${resumoIntervalos(barbearia.intervalosNoDia(DateTime.now()))}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Quando a barbearia abre · feriados e dias fechados. '
                    'Os horários de cada barbeiro ficam na Equipe.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SecaoHorarios(barbearia: barbearia),
                ],
              ),
            ),
          ),
        ],
        if (_secao == 0) ...[
          const SecaoTitulo('Equipe'),
          GradeResponsiva(filhos: [
            for (final b in equipe)
              Card(
                child: ListTile(
                  leading: AvatarRente(nome: b.nome, fotoUrl: b.fotoUrl),
                  title: Text(b.nome),
                  subtitle: Text(
                    '${b.papel == Papel.dono ? 'Dono' : 'Barbeiro'} · '
                    'comissão ${b.comissaoPercentual}%'
                    '${resumoBarbeiro(avaliacoes, b.id).temAvaliacoes ? ' · ★ ${formatarNota(resumoBarbeiro(avaliacoes, b.id).media)} (${resumoBarbeiro(avaliacoes, b.id).quantidade})' : ' · sem avaliações'}'
                    '\nHoje: ${resumoIntervalos(b.jornada[DateTime.now().weekday] ?? const [])}'
                    '${jornadaForaDoFuncionamento(b.jornada, barbearia.funcionamento) ? '\nFora do horário da barbearia: esse trecho não aparece pra agendar' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.schedule),
                        tooltip: 'Horários de ${b.nome}',
                        onPressed: () async {
                          final editado = await showDialog<Barbeiro>(
                            context: context,
                            builder: (_) => _ModalBarbeiro(
                              barbeiro: b,
                              barbearia: barbearia,
                            ),
                          );
                          if (editado != null) {
                            repo.salvarBarbeiro(editado);
                            cubit.recarregar();
                          }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.history),
                        tooltip: 'Histórico de ${b.nome}',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => HistoricoBarbeiroPage(
                              barbearia: barbearia,
                              barbeiro: b,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: AppColors.erro),
                        tooltip: 'Excluir ${b.nome}',
                        onPressed: () => _confirmarExcluir(
                          context,
                          titulo: 'Excluir barbeiro',
                          nome: b.nome,
                          futuros: _futuros(context, barbeiroId: b.id),
                          excluir: () => repo.excluirBarbeiro(b.id),
                        ),
                      ),
                    ],
                  ),
                  onTap: () async {
                    final editado = await showDialog<Barbeiro>(
                      context: context,
                      builder: (_) =>
                          _ModalBarbeiro(barbeiro: b, barbearia: barbearia),
                    );
                    if (editado != null) {
                      repo.salvarBarbeiro(editado);
                      cubit.recarregar();
                    }
                  },
                ),
              ),
          ]),
          OutlinedButton.icon(
            icon: const Icon(Icons.person_add),
            label: const Text('Adicionar barbeiro'),
            onPressed: () async {
              final novo = await showDialog<Barbeiro>(
                context: context,
                builder: (_) => _ModalBarbeiro(
                  barbeiro: Barbeiro(
                    id: '',
                    barbeariaId: barbearia.id,
                    nome: '',
                    jornada: jornadaPadrao(),
                  ),
                  novo: true,
                  barbearia: barbearia,
                ),
              );
              if (novo != null && novo.nome.trim().isNotEmpty) {
                repo.adicionarBarbeiro(
                  barbearia.id,
                  novo.nome.trim(),
                  fotoUrl: novo.fotoUrl,
                  comissaoPercentual: novo.comissaoPercentual,
                  jornada: novo.jornada,
                );
                cubit.recarregar();
              }
            },
          ),
          const SecaoTitulo('Comissões'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Semana'),
                        selected: _periodoComissao == 0,
                        onSelected: (_) => setState(() => _periodoComissao = 0),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ChoiceChip(
                        label: const Text('Mês'),
                        selected: _periodoComissao == 1,
                        onSelected: (_) => setState(() => _periodoComissao = 1),
                      ),
                      const Spacer(),
                      Text(
                        'Total ${formatarPreco(totalComissoes)}',
                        style: const TextStyle(
                          color: AppColors.ambar,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final carga in cargasComissao)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(carga.barbeiro.nome)),
                          Text(
                            '${formatarPreco(carga.receita)} · '
                            '${carga.barbeiro.comissaoPercentual}% · ',
                            style: const TextStyle(color: AppColors.cinza),
                          ),
                          Text(
                            formatarPreco(carga.comissao),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        if (_secao == 1) ...[
          const SecaoTitulo('Serviços'),
          GradeResponsiva(filhos: [
            for (final s in servicos)
              Card(
                child: ListTile(
                  leading: FotoRente(
                    url: s.fotoUrl,
                    altura: 48,
                    largura: 48,
                    raio: AppRadius.sm,
                  ),
                  title: Text(s.nome),
                  subtitle: Text(
                    '${s.duracaoMinutos} min · ${formatarPreco(s.preco)}',
                  ),
                  trailing: IconButton(
                    icon:
                        const Icon(Icons.delete_outline, color: AppColors.erro),
                    tooltip: 'Excluir ${s.nome}',
                    onPressed: () => _confirmarExcluir(
                      context,
                      titulo: 'Excluir serviço',
                      nome: s.nome,
                      futuros: _futuros(context, servicoId: s.id),
                      excluir: () => repo.excluirServico(s.id),
                    ),
                  ),
                  onTap: () async {
                    final editado = await showDialog<Servico>(
                      context: context,
                      builder: (_) => _ModalServico(servico: s),
                    );
                    if (editado != null) {
                      repo.salvarServico(editado);
                      cubit.recarregar();
                    }
                  },
                ),
              ),
          ]),
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Adicionar serviço'),
            onPressed: () async {
              final novo = await showDialog<Servico>(
                context: context,
                builder: (_) => _ModalServico(
                  servico: Servico(
                    id: 's${DateTime.now().microsecondsSinceEpoch}',
                    barbeariaId: barbearia.id,
                    nome: '',
                    duracaoMinutos: 30,
                    preco: 35,
                  ),
                  novo: true,
                ),
              );
              if (novo != null) {
                repo.salvarServico(novo);
                cubit.recarregar();
              }
            },
          ),
        ],
        if (_secao == 3) ...[
          const SecaoTitulo('Avaliações'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.star, color: AppColors.ambar),
              title: Text(
                resumo.temAvaliacoes
                    ? '★ ${formatarNota(resumo.media)} · '
                        '${resumo.quantidade} avaliação(ões)'
                    : 'Nenhuma avaliação ainda',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                [
                  for (final b in equipe)
                    '${b.nome}: '
                        '${resumoBarbeiro(avaliacoes, b.id).temAvaliacoes ? '★ ${formatarNota(resumoBarbeiro(avaliacoes, b.id).media)} (${resumoBarbeiro(avaliacoes, b.id).quantidade})' : 'sem avaliações'}',
                ].join('\n'),
              ),
            ),
          ),
          for (final a in avaliacoes)
            Card(
              child: ListTile(
                leading: const Icon(Icons.rate_review, color: AppColors.ambar),
                title: Text(
                  '★ ${a.notaBarbearia} barbearia · ★ ${a.notaBarbeiro} '
                  '${equipe.where((b) => b.id == a.barbeiroId).primeiroOuNulo?.nome ?? 'barbeiro'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    '${a.clienteNome} · ${formatarDataLonga(a.criadoEm)}',
                    if (a.comentario.isNotEmpty) a.comentario,
                  ].join('\n'),
                ),
              ),
            ),
        ],
        if (_secao == 5) ...[
          const SecaoTitulo('Cancelamento'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.timer, color: AppColors.ambar),
              title: Text(
                'Cliente pode cancelar até '
                '${barbearia.antecedenciaCancelamentoHoras}h antes',
              ),
              onTap: () async {
                final horas = await showDialog<int>(
                  context: context,
                  builder: (_) => _ModalCancelamento(
                    atual: barbearia.antecedenciaCancelamentoHoras,
                  ),
                );
                if (horas != null) {
                  repo.atualizarBarbearia(
                    barbearia.copyWith(antecedenciaCancelamentoHoras: horas),
                  );
                  cubit.recarregar();
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ],
    );
  }
}

/// Nome e foto da barbearia em Ajustes: é o que o cliente vê
/// na lista e na página. Também reabre o cadastro guiado.
class _NomeFotoBarbearia extends StatefulWidget {
  const _NomeFotoBarbearia({required this.barbearia});
  final Barbearia barbearia;

  @override
  State<_NomeFotoBarbearia> createState() => _NomeFotoBarbeariaState();
}

class _NomeFotoBarbeariaState extends State<_NomeFotoBarbearia> {
  late final _nome = TextEditingController(text: widget.barbearia.nome);
  late String? _foto = widget.barbearia.capaUrl ?? widget.barbearia.fotoUrl;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _salvar() {
    final nome = _nome.text.trim();
    if (nome.length < 2) {
      setState(() => _erro = 'Informe o nome da barbearia.');
      return;
    }
    final cubit = context.read<AppCubit>();
    cubit.repo.atualizarBarbearia(
      widget.barbearia.copyWith(
        nome: nome,
        fotoUrl: _foto,
        capaUrl: _foto,
        limparFoto: _foto == null,
      ),
    );
    cubit.recarregar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Nome e foto salvos.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nome da barbearia',
            prefixIcon: Icon(Icons.storefront),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const Text(
          'Foto da barbearia',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        SeletorFoto(
          fotoAtual: _foto,
          rotulo: 'foto da barbearia',
          onMudou: (foto) => _foto = foto,
        ),
        if (_erro != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(_erro!, style: const TextStyle(color: AppColors.erro)),
        ],
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: _salvar,
          child: const Text('Salvar nome e foto'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          icon: const Icon(Icons.playlist_add_check),
          label: const Text('Refazer cadastro guiado'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OnboardingPage(barbeariaId: widget.barbearia.id),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

/// Endereço e coordenadas da barbearia (feature 21): o dono
/// informa para aparecer na lista pública e na busca por
/// proximidade. "Usar minha localização atual" preenche
/// latitude/longitude pelo navegador, sem digitar.
class _ModalLocalizacao extends StatefulWidget {
  const _ModalLocalizacao({required this.barbearia});
  final Barbearia barbearia;

  @override
  State<_ModalLocalizacao> createState() => _ModalLocalizacaoState();
}

class _ModalLocalizacaoState extends State<_ModalLocalizacao> {
  late final _endereco = TextEditingController(text: widget.barbearia.endereco);
  late final _bairro = TextEditingController(text: widget.barbearia.bairro);
  late final _cidade = TextEditingController(text: widget.barbearia.cidade);
  late final _latitude = TextEditingController(
    text: widget.barbearia.latitude?.toString().replaceAll('.', ',') ?? '',
  );
  late final _longitude = TextEditingController(
    text: widget.barbearia.longitude?.toString().replaceAll('.', ',') ?? '',
  );
  bool _localizando = false;
  String? _erro;

  @override
  void dispose() {
    _endereco.dispose();
    _bairro.dispose();
    _cidade.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  Future<void> _usarMinhaLocalizacao() async {
    setState(() {
      _localizando = true;
      _erro = null;
    });
    final coordenadas = await obterLocalizacaoAtual();
    if (!mounted) return;
    setState(() {
      _localizando = false;
      if (coordenadas == null) {
        _erro = 'Não foi possível obter sua localização. '
            'Confira a permissão do navegador.';
      } else {
        _latitude.text =
            coordenadas.latitude.toStringAsFixed(6).replaceAll('.', ',');
        _longitude.text =
            coordenadas.longitude.toStringAsFixed(6).replaceAll('.', ',');
      }
    });
  }

  double? _numero(String texto) =>
      double.tryParse(texto.trim().replaceAll(',', '.'));

  void _salvar() {
    final latTexto = _latitude.text.trim();
    final lngTexto = _longitude.text.trim();
    double? latitude;
    double? longitude;
    if (latTexto.isEmpty && lngTexto.isEmpty) {
      // Sem coordenadas: continua na lista, depois das próximas.
    } else {
      latitude = _numero(latTexto);
      longitude = _numero(lngTexto);
      if (latitude == null ||
          longitude == null ||
          !Coordenadas(latitude: latitude, longitude: longitude).valida) {
        setState(() => _erro =
            'Informe latitude (-90 a 90) e longitude (-180 a 180) válidas, '
                'ou deixe as duas vazias.');
        return;
      }
    }
    Navigator.of(context).pop(
      widget.barbearia.copyWith(
        endereco: _endereco.text.trim(),
        bairro: _bairro.text.trim(),
        cidade: _cidade.text.trim(),
        latitude: latitude,
        longitude: longitude,
        limparCoordenadas: latitude == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: 'Localização',
      rotuloPrincipal: 'Salvar localização',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _endereco,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Endereço',
              prefixIcon: Icon(Icons.location_on),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _bairro,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Bairro'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: _cidade,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Cidade'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: _localizando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              _localizando ? 'Localizando...' : 'Usar minha localização atual',
            ),
            onPressed: _localizando ? null : _usarMinhaLocalizacao,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _latitude,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Latitude'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: _longitude,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Longitude'),
                ),
              ),
            ],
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

/// Cadastro/edição de serviço: nome + preço + duração juntos,
/// num modal só, com validação.
class _ModalServico extends StatefulWidget {
  const _ModalServico({required this.servico, this.novo = false});
  final Servico servico;
  final bool novo;

  @override
  State<_ModalServico> createState() => _ModalServicoState();
}

class _ModalServicoState extends State<_ModalServico> {
  late final _nome = TextEditingController(text: widget.servico.nome);
  late final _preco = TextEditingController(
    text: widget.servico.preco.toStringAsFixed(2).replaceAll('.', ','),
  );
  late final _duracao =
      TextEditingController(text: '${widget.servico.duracaoMinutos}');
  late String? _foto = widget.servico.fotoUrl;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _preco.dispose();
    _duracao.dispose();
    super.dispose();
  }

  void _salvar() {
    final nome = _nome.text.trim();
    final preco = double.tryParse(
      _preco.text.trim().replaceAll('R\$', '').replaceAll(',', '.'),
    );
    final duracao = int.tryParse(_duracao.text.trim());
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome do serviço.');
      return;
    }
    if (preco == null || preco <= 0) {
      setState(() => _erro = 'Informe um preço válido, maior que zero.');
      return;
    }
    if (duracao == null || duracao < 5 || duracao > 480) {
      setState(
        () => _erro = 'Informe a duração em minutos (de 5 a 480).',
      );
      return;
    }
    Navigator.of(context).pop(
      widget.servico.copyWith(
        nome: nome,
        preco: preco,
        duracaoMinutos: duracao,
        fotoUrl: _foto,
        limparFoto: _foto == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: widget.novo ? 'Novo serviço' : 'Editar serviço',
      rotuloPrincipal: 'Salvar serviço',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nome,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do serviço',
              prefixIcon: Icon(Icons.content_cut),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _preco,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Preço (R\$)',
                    prefixIcon: Icon(Icons.payments),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: _duracao,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duração (min)',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Foto do serviço',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SeletorFoto(
            fotoAtual: _foto,
            rotulo: 'foto do serviço',
            altura: 140,
            larguraMaxima: 512,
            onMudou: (foto) => _foto = foto,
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

/// Cadastro/edição de barbeiro com foto: escolher imagem do
/// aparelho (redimensionada, guardada como data URL) ou colar URL.
/// Sem foto, o avatar mostra as iniciais.
class _ModalBarbeiro extends StatefulWidget {
  const _ModalBarbeiro({
    required this.barbeiro,
    this.novo = false,
    this.barbearia,
  });
  final Barbeiro barbeiro;
  final bool novo;

  /// Para avisar quando a jornada passa do horário da barbearia.
  final Barbearia? barbearia;

  @override
  State<_ModalBarbeiro> createState() => _ModalBarbeiroState();
}

class _ModalBarbeiroState extends State<_ModalBarbeiro> {
  late final _nome = TextEditingController(text: widget.barbeiro.nome);
  late final _url = TextEditingController(
    text: (widget.barbeiro.fotoUrl ?? '').startsWith('data:')
        ? ''
        : (widget.barbeiro.fotoUrl ?? ''),
  );
  late final _comissao = TextEditingController(
    text: '${widget.barbeiro.comissaoPercentual}',
  );
  String? _fotoDataUrl;
  bool _semFoto = false;
  String? _erro;

  /// Jornada editada no modal, no mesmo padrão de intervalos
  /// do funcionamento da barbearia. Só grava ao salvar.
  late Map<int, List<(int, int)>> _jornada = {
    for (final e in widget.barbeiro.jornada.entries) e.key: [...e.value],
  };

  String? get _fotoAtual {
    if (_semFoto) return null;
    if (_fotoDataUrl != null) return _fotoDataUrl;
    final url = _url.text.trim();
    if (url.isNotEmpty) return url;
    final atual = widget.barbeiro.fotoUrl;
    return (atual != null && atual.startsWith('data:')) ? atual : null;
  }

  @override
  void dispose() {
    _nome.dispose();
    _url.dispose();
    _comissao.dispose();
    super.dispose();
  }

  Future<void> _escolherFoto() async {
    final arquivo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 72,
    );
    if (arquivo == null) return;
    final bytes = await arquivo.readAsBytes();
    if (!mounted) return;
    setState(() {
      _fotoDataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      _semFoto = false;
      _url.clear();
    });
  }

  void _salvar() {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Informe o nome do barbeiro.');
      return;
    }
    final comissao = int.tryParse(_comissao.text.trim());
    if (comissao == null || comissao < 0 || comissao > 100) {
      setState(() => _erro = 'Comissão deve ser de 0 a 100%.');
      return;
    }
    final foto = _fotoAtual;
    Navigator.of(context).pop(
      widget.barbeiro.copyWith(
        nome: nome,
        fotoUrl: foto,
        limparFoto: foto == null,
        comissaoPercentual: comissao,
        jornada: _jornada,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: widget.novo ? 'Novo barbeiro' : 'Editar barbeiro',
      rotuloPrincipal: 'Salvar barbeiro',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AvatarRente(
            nome: _nome.text.trim().isEmpty ? '?' : _nome.text.trim(),
            fotoUrl: _fotoAtual,
            tamanho: 96,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.photo_library),
            label: const Text('Escolher foto'),
            onPressed: _escolherFoto,
          ),
          if (_fotoAtual != null)
            TextButton(
              onPressed: () => setState(() {
                _semFoto = true;
                _fotoDataUrl = null;
                _url.clear();
              }),
              child: const Text('Remover foto'),
            ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL da foto',
              prefixIcon: Icon(Icons.link),
            ),
            onChanged: (_) => setState(() => _semFoto = false),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _nome,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do barbeiro',
              prefixIcon: Icon(Icons.person),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _comissao,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Comissão (%)',
              prefixIcon: Icon(Icons.percent),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(Icons.schedule, color: AppColors.ambar),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _nome.text.trim().isEmpty
                      ? 'Horários do barbeiro'
                      : 'Horários de ${_nome.text.trim()}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Quando ele atende · '
            'Hoje: ${resumoIntervalos(_jornada[DateTime.now().weekday] ?? const [])}',
          ),
          const SizedBox(height: AppSpacing.sm),
          if (widget.barbearia != null &&
              jornadaForaDoFuncionamento(
                  _jornada, widget.barbearia!.funcionamento))
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  Icon(Icons.warning_amber, color: AppColors.ambar, size: 18),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Parte desses horários está fora do horário '
                      'da barbearia e não aparece pra agendar.',
                      style: TextStyle(color: AppColors.ambar),
                    ),
                  ),
                ],
              ),
            ),
          EditorHorariosSemana(
            horarios: _jornada,
            onSalvar: (novos) => setState(() => _jornada = novos),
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

class _ModalCancelamento extends StatefulWidget {
  const _ModalCancelamento({required this.atual});
  final int atual;

  @override
  State<_ModalCancelamento> createState() => _ModalCancelamentoState();
}

class _ModalCancelamentoState extends State<_ModalCancelamento> {
  late final _horas = TextEditingController(text: '${widget.atual}');
  String? _erro;

  @override
  void dispose() {
    _horas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ModalRente(
      titulo: 'Cancelamento',
      rotuloPrincipal: 'Salvar',
      onPrincipal: () {
        final horas = int.tryParse(_horas.text.trim());
        if (horas == null || horas < 0 || horas > 72) {
          setState(() => _erro = 'Informe um número de 0 a 72 horas.');
          return;
        }
        Navigator.of(context).pop(horas);
      },
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _horas,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Horas antes',
              prefixIcon: Icon(Icons.timer),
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

/// Agendamento manual (feature 8): dono/barbeiro lança cliente
/// sem conta — nome + WhatsApp, serviço, barbeiro, dia e horário
/// livre pela mesma regra do fluxo do cliente ([horariosLivres]),
/// mas aceitando dia/horário passado para registrar atendimento
/// já feito (registro e contabilidade). Ocupa o horário e aparece
/// na agenda com selo "Manual"; passado de hoje conta no
/// faturamento do dia.
class _ModalAgendamentoManual extends StatefulWidget {
  const _ModalAgendamentoManual({required this.barbearia});
  final Barbearia barbearia;

  @override
  State<_ModalAgendamentoManual> createState() =>
      _ModalAgendamentoManualState();
}

class _ModalAgendamentoManualState extends State<_ModalAgendamentoManual> {
  /// Dias oferecidos: 30 para trás (registro) e 13 para frente.
  static const _diasPassados = 30;
  static const _diasFuturos = 13;
  static const _larguraDia = 126.0;

  final _nome = TextEditingController();
  final _telefone = TextEditingController();
  // Abre mostrando Ontem/Hoje/Amanhã: rolar para trás registra passado.
  final _rolagemDias = ScrollController(
    initialScrollOffset: (_diasPassados - 1) * _larguraDia,
  );
  Servico? _servico;
  Barbeiro? _barbeiro;
  DateTime _dia = DateTime.now();
  DateTime? _horario;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _telefone.dispose();
    _rolagemDias.dispose();
    super.dispose();
  }

  void _salvar() {
    final erro = validarIdentificacao(
      nome: _nome.text,
      telefone: _telefone.text,
    );
    if (erro != null) {
      setState(() => _erro = erro.replaceAll('seu nome', 'o nome do cliente'));
      return;
    }
    if (_servico == null || _barbeiro == null) {
      setState(() => _erro = 'Escolha serviço e barbeiro.');
      return;
    }
    if (_horario == null) {
      setState(() => _erro = 'Escolha um horário livre.');
      return;
    }
    final cubit = context.read<AppCubit>();
    final repo = cubit.repo;
    // Reconfere na hora de salvar: horário ocupado ou fora da
    // jornada não entra, igual ao fluxo do cliente. Passado é
    // aceito aqui (registro de atendimento já feito).
    final livres = horariosLivres(
      barbeiro: _barbeiro!,
      servico: _servico!,
      dia: _horario!,
      agendamentos: repo.agendamentos(widget.barbearia.id),
      barbearia: widget.barbearia,
      permitirPassado: true,
    );
    if (!livres.contains(_horario)) {
      setState(() {
        _horario = null;
        _erro = 'Esse horário não está mais livre. Escolha outro.';
      });
      return;
    }
    repo.criarAgendamento(
      barbeariaId: widget.barbearia.id,
      barbeiroId: _barbeiro!.id,
      servicoId: _servico!.id,
      clienteNome: _nome.text.trim(),
      clienteTelefone: _telefone.text.trim(),
      inicio: _horario!,
      duracaoMinutos: _servico!.duracaoMinutos,
      manual: true,
    );
    cubit.recarregar();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppCubit>().repo;
    final servicos = repo.servicos(widget.barbearia.id);
    final equipe = repo.barbeiros(widget.barbearia.id);
    _servico ??= servicos.primeiroOuNulo;
    _barbeiro ??= equipe.primeiroOuNulo;
    final livres = (_servico == null || _barbeiro == null)
        ? <DateTime>[]
        : horariosLivres(
            barbeiro: _barbeiro!,
            servico: _servico!,
            dia: _dia,
            agendamentos: repo.agendamentos(widget.barbearia.id),
            barbearia: widget.barbearia,
            permitirPassado: true,
          );

    return ModalRente(
      titulo: 'Novo agendamento',
      rotuloPrincipal: 'Agendar',
      onPrincipal: _salvar,
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nome,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nome do cliente',
              prefixIcon: Icon(Icons.person),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _telefone,
            keyboardType: TextInputType.phone,
            inputFormatters: [_MascaraTelefoneGestao()],
            decoration: const InputDecoration(
              labelText: 'WhatsApp com DDD',
              hintText: '(31) 99999-9999',
              prefixIcon: Icon(Icons.phone),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<Servico>(
            initialValue: _servico,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Serviço',
              prefixIcon: Icon(Icons.content_cut),
            ),
            items: [
              for (final s in servicos)
                DropdownMenuItem(
                  value: s,
                  child: Text(
                    '${s.nome} · ${s.duracaoMinutos} min · '
                    '${formatarPreco(s.preco)}',
                  ),
                ),
            ],
            onChanged: (s) => setState(() {
              _servico = s;
              _horario = null;
            }),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<Barbeiro>(
            initialValue: _barbeiro,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Barbeiro',
              prefixIcon: Icon(Icons.groups),
            ),
            items: [
              for (final b in equipe)
                DropdownMenuItem(value: b, child: Text(b.nome)),
            ],
            onChanged: (b) => setState(() {
              _barbeiro = b;
              _horario = null;
            }),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 56,
            child: ListView.builder(
              controller: _rolagemDias,
              scrollDirection: Axis.horizontal,
              itemExtent: _larguraDia,
              itemCount: _diasPassados + 1 + _diasFuturos,
              itemBuilder: (context, i) {
                final deslocamento = i - _diasPassados;
                final dia = DateTime.now().add(Duration(days: deslocamento));
                final selecionado = dia.year == _dia.year &&
                    dia.month == _dia.month &&
                    dia.day == _dia.day;
                final rotulo = switch (deslocamento) {
                  -1 => 'Ontem',
                  0 => 'Hoje',
                  1 => 'Amanhã',
                  _ => formatarData(dia).split(',').first,
                };
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    key: ValueKey('dia-manual-$deslocamento'),
                    label: Text('$rotulo ${dia.day}/${dia.month}'),
                    selected: selecionado,
                    onSelected: (_) => setState(() {
                      _dia = dia;
                      _horario = null;
                    }),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (livres.isEmpty)
            const Text(
              'Sem horários neste dia.',
              style: TextStyle(color: AppColors.cinza),
            )
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final h in livres)
                  ChoiceChip(
                    key: ValueKey('hora-manual-${h.toIso8601String()}'),
                    label: Text(formatarHora(h)),
                    selected: _horario == h,
                    onSelected: (_) => setState(() => _horario = h),
                  ),
              ],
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

class _MascaraTelefoneGestao extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final texto = mascararTelefone(newValue.text);
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

/// Conta autenticada sem barbearia vinculada: cria a dela aqui,
/// em vez de cair na barbearia de demonstração.
class _SemBarbeariaPage extends StatefulWidget {
  const _SemBarbeariaPage();

  @override
  State<_SemBarbeariaPage> createState() => _SemBarbeariaPageState();
}

class _SemBarbeariaPageState extends State<_SemBarbeariaPage> {
  final _nome = TextEditingController();
  bool _salvando = false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) return;
    setState(() => _salvando = true);
    try {
      final usuario = await context.read<AppCubit>().criarMinhaBarbearia(nome);
      if (!mounted) return;
      // Cadastro guiado: foto, equipe e serviços.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingPage(barbeariaId: usuario.barbeariaId!),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Não foi possível criar sua barbearia.')),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AppCubit>().state.usuario;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Criar barbearia'),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            Text(
              'SUA BARBEARIA',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              usuario == null ? 'Faça login.' : usuario.email,
              style: const TextStyle(color: AppColors.cinza),
            ),
            if (usuario != null) ...[
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _nome,
                decoration: const InputDecoration(
                  labelText: 'Nome da barbearia',
                ),
                onSubmitted: (_) => _criar(),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _salvando ? null : _criar,
                child: Text(_salvando ? 'Criando...' : 'Criar'),
              ),
              if (usuario.ehCliente) ...[
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Esta é uma conta de cliente. Criar a barbearia '
                  'usa esta mesma conta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.cinza),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_note),
                  label: const Text('Meus agendamentos'),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => const MeusAgendamentosPage(),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: () async {
                    await context.read<AppCubit>().sair();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Trocar de conta'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
