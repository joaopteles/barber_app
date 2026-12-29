import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../core/pwa_install.dart';
import '../../../data/models.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';
import '../../auth/presentation/login_page.dart';
import '../../gestao/presentation/gestao_page.dart';
import 'barbearia_page.dart';

/// Entrada do app. O cliente normalmente chega pelo LINK da
/// barbearia (/b/<slug>); a home apresenta o Navalha, leva para a
/// barbearia demo e para a área do dono — não é uma lista genérica.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final demo = state.barbearias.first;
        return Scaffold(
          body: ConteudoCentral(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 320,
                  pinned: true,
                  backgroundColor: AppColors.grafite,
                  title: const Text(
                    'NAVALHA',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                    ),
                  ),
                  actions: [
                    if (!Env.isProd)
                      Chip(
                        label: Text(Env.label),
                        visualDensity: VisualDensity.compact,
                      ),
                    IconButton(
                      icon: Icon(
                        state.logado ? Icons.person : Icons.login,
                      ),
                      tooltip: state.logado ? state.usuarioNome : 'Entrar',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const LoginPage(),
                        ),
                      ),
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        FotoNavalha(url: demo.capaUrl),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                AppColors.grafite,
                              ],
                              stops: [0.35, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: margemPagina(context),
                          right: margemPagina(context),
                          bottom: AppSpacing.md,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SEU PRÓXIMO CORTE,\nSEM FILA E SEM LIGAÇÃO.',
                                style:
                                    Theme.of(context).textTheme.displayMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const Text(
                                'A barbearia divulga o link dela, você '
                                'escolhe serviço, barbeiro e horário. '
                                'Paga no local.',
                                style: TextStyle(color: AppColors.cinza),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SeloAmbiente(isProd: Env.isProd, label: Env.label),
                ),
                SliverPadding(
                  padding: paddingPagina(context),
                  sliver: SliverList.list(
                    children: [
                      if (state.aviso != null)
                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.cloud_off,
                              color: AppColors.ambar,
                            ),
                            title: const Text('Modo demonstração'),
                            subtitle: Text(state.aviso!),
                          ),
                        ),
                      const _BotaoInstalar(),
                      const SecaoTitulo('Como você quer entrar?'),
                      GradeResponsiva(filhos: [
                        _CartaoPerfil(
                          icone: Icons.person,
                          titulo: 'Sou cliente',
                          subtitulo: 'Quero agendar um horário. Você cai na '
                              'página da barbearia, escolhe serviço, '
                              'barbeiro e horário, e paga no local.',
                          rotuloBotao: 'Agendar na ${demo.nome}',
                          destaque: false,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BarbeariaPage(slug: demo.slug),
                            ),
                          ),
                        ),
                        _CartaoPerfil(
                          icone: Icons.storefront,
                          titulo: 'Sou barbearia',
                          subtitulo: 'Quero gerenciar minha agenda, meu link, '
                              'minha equipe e meus serviços. '
                              'Plano a partir de R\$ 39,90/mês.',
                          rotuloBotao: state.logado
                              ? 'Abrir painel da minha barbearia'
                              : 'Entrar ou criar conta da barbearia',
                          destaque: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => state.logado
                                  ? const GestaoPage()
                                  : const LoginPage(),
                            ),
                          ),
                        ),
                      ]),
                      const SecaoTitulo('Experimente pelo link'),
                      _CartaoBarbearia(barbearia: demo),
                      const SecaoTitulo('Acesso rápido'),
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.event_note,
                            color: AppColors.ambar,
                          ),
                          title: const Text('Meus agendamentos'),
                          subtitle: const Text(
                            'Ver, cancelar ou remarcar',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MeusAgendamentosPage(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Cada barbearia tem sua página e seu link '
                        'próprio para divulgar no WhatsApp e no '
                        'Instagram. O cliente agenda em menos de um '
                        'minuto, sem baixar nada.',
                        style: TextStyle(color: AppColors.cinza),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CartaoBarbearia extends StatelessWidget {
  const _CartaoBarbearia({required this.barbearia});
  final Barbearia barbearia;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppCubit>().repo;
    final aberto = barbeariaAberta(repo.barbeiros(barbearia.id));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BarbeariaPage(slug: barbearia.slug),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                FotoNavalha(
                    url: barbearia.capaUrl,
                    altura: 170,
                    largura: double.infinity),
                Positioned(
                  left: AppSpacing.md,
                  top: AppSpacing.md,
                  child: SeloAberto(aberto: aberto),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  AvatarNavalha(
                    nome: barbearia.nome,
                    fotoUrl: barbearia.fotoUrl,
                    tamanho: 56,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          barbearia.nome,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        NotaEstrela(
                          nota: barbearia.nota,
                          avaliacoes: barbearia.avaliacoes,
                        ),
                        Text(
                          barbearia.linkPublico,
                          style: const TextStyle(
                            color: AppColors.ambar,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotaoInstalar extends StatelessWidget {
  const _BotaoInstalar();

  @override
  Widget build(BuildContext context) {
    if (pwaInstalavel()) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: OutlinedButton.icon(
          icon: const Icon(Icons.install_mobile),
          label: const Text('Instalar app'),
          onPressed: () async {
            final ok = await pwaInstalar();
            if (!ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Instalação cancelada. Sem problema!'),
                ),
              );
            }
          },
        ),
      );
    }
    if (pwaEhIos()) {
      return const Padding(
        padding: EdgeInsets.only(bottom: AppSpacing.md),
        child: Card(
          child: ListTile(
            leading: Icon(Icons.ios_share),
            title: Text('Instalar no iPhone'),
            subtitle: Text(
              'Toque em Compartilhar e depois em '
              '"Adicionar à Tela de Início".',
            ),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Cartão de escolha de perfil na entrada: cliente x barbearia,
/// visualmente bem distintos para ninguém se perder de área.
class _CartaoPerfil extends StatelessWidget {
  const _CartaoPerfil({
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    required this.rotuloBotao,
    required this.destaque,
    required this.onTap,
  });

  final IconData icone;
  final String titulo;
  final String subtitulo;
  final String rotuloBotao;
  final bool destaque;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: destaque ? AppColors.dourado : AppColors.grafiteBorda,
          width: destaque ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: destaque
                        ? AppColors.dourado
                        : AppColors.dourado.withValues(alpha: 0.18),
                    child: Icon(
                      icone,
                      size: 28,
                      color: destaque ? Colors.black : AppColors.ambar,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      titulo.toUpperCase(),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                subtitulo,
                style: const TextStyle(color: AppColors.cinza),
              ),
              const SizedBox(height: AppSpacing.md),
              if (destaque)
                FilledButton.icon(
                  icon: const Icon(Icons.storefront),
                  label: Text(rotuloBotao),
                  onPressed: onTap,
                )
              else
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month),
                  label: Text(rotuloBotao),
                  onPressed: onTap,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
