import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../gestao/presentation/gestao_page.dart';
import '../../agendamento/presentation/agendar_page.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';

/// Página pública da barbearia — é para cá que o LINK dela aponta
/// (/b/<slug>). Identidade própria: capa, foto, nota, endereço,
/// aberto/fechado, serviços e equipe.
class BarbeariaPage extends StatelessWidget {
  const BarbeariaPage({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final barbearia = repo.barbeariaPorSlug(slug);

    if (barbearia == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('RENTE'),
          actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.content_cut, size: 56, color: AppColors.dourado),
                SizedBox(height: AppSpacing.md),
                Text(
                  'Barbearia não encontrada',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: AppSpacing.sm),
                Text(
                  'Confira o link que você recebeu e tente de novo.',
                  style: TextStyle(color: AppColors.cinza),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final servicos = repo.servicos(barbearia.id);
    final equipe = repo.barbeiros(barbearia.id);
    final avaliacoes = repo.avaliacoes(barbearia.id);
    final resumo = resumoBarbearia(avaliacoes);
    final aberto = barbeariaAberta(equipe, barbearia: barbearia);
    // Atalho de gestão só para o dono desta barbearia: visitante e
    // dono de outra não veem o botão na página pública.
    final ehDono = cubit.state.usuario?.barbeariaId == barbearia.id;
    // Cliente com atendimento terminado aqui e ainda sem nota:
    // o caminho para avaliar aparece na própria página, ao lado
    // da nota que ele está vendo.
    final pendentesAvaliar =
        pendentesDeAvaliacao(cubit, barbeariaId: barbearia.id);

    return Scaffold(
      body: ConteudoCentral(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 300,
              pinned: true,
              backgroundColor: AppColors.grafite,
              actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    FotoRente(url: barbearia.capaUrl),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, AppColors.grafite],
                          stops: [0.4, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: margemPagina(context),
                      top: 64,
                      child: SeloAberto(aberto: aberto),
                    ),
                    Positioned(
                      left: margemPagina(context),
                      right: margemPagina(context),
                      bottom: AppSpacing.md,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.dourado,
                                width: 2,
                              ),
                            ),
                            child: AvatarRente(
                              nome: barbearia.nome,
                              fotoUrl: barbearia.fotoUrl,
                              tamanho: 72,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  barbearia.nome.toUpperCase(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                ),
                                NotaEstrela(
                                  nota: resumo.media,
                                  quantidade: resumo.quantidade,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: paddingPagina(context),
              sliver: SliverList.list(
                children: [
                  if (pendentesAvaliar.isNotEmpty) ...[
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        side: const BorderSide(
                          color: AppColors.dourado,
                          width: 1.6,
                        ),
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.star, color: AppColors.ambar),
                        title: Text(
                          pendentesAvaliar.length == 1
                              ? 'Avalie seu atendimento aqui'
                              : 'Você tem ${pendentesAvaliar.length} '
                                  'atendimentos para avaliar aqui',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text(
                          'Toque para dar a nota da barbearia e do '
                          'barbeiro.',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MeusAgendamentosPage(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 18,
                        color: AppColors.ambar,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          barbearia.endereco.isEmpty
                              ? '${barbearia.bairro} · ${barbearia.cidade}'
                              : barbearia.endereco,
                          style: const TextStyle(color: AppColors.cinza),
                        ),
                      ),
                    ],
                  ),
                  if (barbearia.descricao.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(barbearia.descricao),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Seg–sex 9h–19h · Sáb 8h–16h',
                    style: const TextStyle(color: AppColors.cinza),
                  ),
                  if (!barbearia.assinaturaLiberada)
                    const Card(
                      child: ListTile(
                        leading: Icon(Icons.lock, color: AppColors.erro),
                        title: Text('Agendamento indisponível'),
                      ),
                    ),
                  const SecaoTitulo('Serviços'),
                  GradeResponsiva(filhos: [
                    for (final s in servicos)
                      Card(
                        child: ListTile(
                          leading: FotoRente(
                            url: s.fotoUrl,
                            altura: 52,
                            largura: 52,
                            raio: AppRadius.sm,
                          ),
                          title: Text(
                            s.nome,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text('${s.duracaoMinutos} min'),
                          trailing: Text(
                            formatarPreco(s.preco),
                            style: const TextStyle(
                              color: AppColors.ambar,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          onTap: barbearia.assinaturaLiberada
                              ? () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AgendarPage(
                                        barbeariaId: barbearia.id,
                                        servicoInicialId: s.id,
                                      ),
                                    ),
                                  )
                              : null,
                        ),
                      ),
                  ]),
                  const SecaoTitulo('Equipe'),
                  SizedBox(
                    height: 176,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: equipe.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(width: AppSpacing.sm),
                      itemBuilder: (context, i) {
                        final b = equipe[i];
                        return SizedBox(
                          width: 128,
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  AvatarRente(
                                    nome: b.nome,
                                    fotoUrl: b.fotoUrl,
                                    tamanho: 56,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    b.nome,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  NotaEstrela(
                                    nota:
                                        resumoBarbeiro(avaliacoes, b.id).media,
                                    quantidade: resumoBarbeiro(avaliacoes, b.id)
                                        .quantidade,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (avaliacoes.isNotEmpty) ...[
                    const SecaoTitulo('Avaliações'),
                    for (final a in avaliacoes.take(3))
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.star,
                            color: AppColors.ambar,
                          ),
                          title: Text(
                            '★ ${a.notaBarbearia} · ${a.clienteNome}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            [
                              if (a.comentario.isNotEmpty) a.comentario,
                              'com ${equipe.where((b) => b.id == a.barbeiroId).primeiroOuNulo?.nome ?? 'a equipe'}'
                                  ' · ★ ${a.notaBarbeiro}',
                            ].join('\n'),
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    icon: const Icon(Icons.calendar_month),
                    label: const Text('Agendar horário'),
                    onPressed: barbearia.assinaturaLiberada
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AgendarPage(barbeariaId: barbearia.id),
                              ),
                            )
                        : null,
                  ),
                  if (ehDono) ...[
                    const SizedBox(height: AppSpacing.md),
                    TextButton.icon(
                      icon: const Icon(Icons.storefront),
                      label: const Text(
                        'Painel da barbearia',
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const GestaoPage(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
