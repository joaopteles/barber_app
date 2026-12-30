import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../core/pwa_install.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';
import '../../auth/presentation/login_page.dart';
import '../../gestao/presentation/gestao_page.dart';
import 'barbearias_page.dart';

/// Entrada do app. O cliente pode chegar pelo LINK da barbearia
/// (/b/<slug>) ou escolher na lista de barbearias (feature 21,
/// com busca e proximidade); a home apresenta o Rente e separa
/// cliente de barbearia.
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
                    'RENTE',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                    ),
                  ),
                  actions: [
                    SeloAmbiente(isProd: Env.isProd, label: Env.label),
                    IconButton(
                      icon: Icon(
                        state.logado ? Icons.person : Icons.login,
                      ),
                      tooltip: state.logado ? state.usuarioNome : 'Entrar',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              LoginPage(comoCliente: state.ehCliente),
                        ),
                      ),
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        FotoRente(url: demo.capaUrl),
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
                              const SizedBox(height: AppSpacing.xs),
                              const Text(
                                'Sua barbearia rente à pele.',
                                style: TextStyle(color: AppColors.ambar),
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
                      if (state.aviso != null)
                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.cloud_off,
                              color: AppColors.ambar,
                            ),
                            title: Text(state.aviso!),
                          ),
                        ),
                      const _BotaoInstalar(),
                      GradeResponsiva(filhos: [
                        _CartaoPerfil(
                          icone: Icons.person,
                          titulo: 'Sou cliente',
                          descricao: 'Agendar um horário',
                          rotuloBotao: 'Ver barbearias',
                          destaque: false,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const BarbeariasPage(),
                            ),
                          ),
                        ),
                        _CartaoPerfil(
                          icone: Icons.storefront,
                          titulo: 'Sou barbearia',
                          descricao: 'Gerenciar sua agenda',
                          rotuloBotao: state.ehDono
                              ? 'Abrir painel'
                              : state.ehCliente
                                  ? 'Criar minha barbearia'
                                  : 'Entrar',
                          destaque: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => state.ehDono
                                  ? const GestaoPage()
                                  : const LoginPage(),
                            ),
                          ),
                        ),
                      ]),
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.event_note,
                            color: AppColors.ambar,
                          ),
                          title: const Text('Meus agendamentos'),
                          subtitle: state.ehCliente
                              ? Text(state.usuarioNome ?? '')
                              : null,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MeusAgendamentosPage(),
                            ),
                          ),
                        ),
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
                  content: Text('Instalação cancelada.'),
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
              'Compartilhar → Adicionar à Tela de Início',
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
    required this.descricao,
    required this.rotuloBotao,
    required this.destaque,
    required this.onTap,
  });

  final IconData icone;
  final String titulo;
  final String descricao;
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
              const SizedBox(height: AppSpacing.xs),
              Text(
                descricao,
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
