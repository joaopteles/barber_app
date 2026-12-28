import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../core/pwa_install.dart';
import '../../../data/models.dart';
import '../../agendamento/presentation/agendar_page.dart';
import '../../agendamento/presentation/meus_agendamentos_page.dart';
import '../../auth/presentation/login_page.dart';
import '../../gestao/presentation/gestao_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'NAVALHA',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
            actions: [
              if (!Env.isProd)
                Chip(
                  label: Text(Env.label),
                  visualDensity: VisualDensity.compact,
                ),
              IconButton(
                icon: Icon(state.logado ? Icons.person : Icons.login),
                tooltip: state.logado ? state.usuarioNome : 'Entrar',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(
                'Seu próximo corte,\nsem fila e sem ligação.',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Escolha a barbearia, o serviço e o horário. '
                'Você paga no local.',
                style: TextStyle(color: AppColors.cinza),
              ),
              const _BotaoInstalar(),
              const SecaoTitulo('Barbearias'),
              for (final b in state.barbearias)
                Card(
                  child: ListTile(
                    leading: AvatarIniciais(nome: b.nome),
                    title: Text(b.nome),
                    subtitle: Text('${b.bairro} · ${b.cidade}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => BarbeariaPage(barbeariaId: b.id),
                      ),
                    ),
                  ),
                ),
              const SecaoTitulo('Acesso rápido'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.event_note),
                  title: const Text('Meus agendamentos'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MeusAgendamentosPage(),
                    ),
                  ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.storefront),
                  title: const Text('Sou dono de barbearia'),
                  subtitle: const Text('Agenda, equipe, serviços e plano'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const GestaoPage()),
                  ),
                ),
              ),
            ],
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
        padding: const EdgeInsets.only(top: AppSpacing.md),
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
        padding: EdgeInsets.only(top: AppSpacing.md),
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

class BarbeariaPage extends StatelessWidget {
  const BarbeariaPage({super.key, required this.barbeariaId});
  final String barbeariaId;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final barbearia =
        repo.barbearias().firstWhere((b) => b.id == barbeariaId);
    final servicos = repo.servicos(barbeariaId);
    final barbeiros = repo.barbeiros(barbeariaId);

    return Scaffold(
      appBar: AppBar(title: Text(barbearia.nome)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Row(
            children: [
              AvatarIniciais(nome: barbearia.nome, tamanho: 64),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  '${barbearia.bairro} · ${barbearia.cidade}\n'
                  'Cancelamento até '
                  '${barbearia.antecedenciaCancelamentoHoras}h antes',
                  style: const TextStyle(color: AppColors.cinza),
                ),
              ),
            ],
          ),
          if (!barbearia.assinaturaLiberada)
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock, color: AppColors.erro),
                title: Text('Agendamento indisponível no momento'),
              ),
            ),
          const SecaoTitulo('Serviços'),
          for (final s in servicos)
            Card(
              child: ListTile(
                title: Text(s.nome),
                subtitle: Text('${s.duracaoMinutos} min'),
                trailing: Text(
                  formatarPreco(s.preco),
                  style: const TextStyle(
                    color: AppColors.ambar,
                    fontWeight: FontWeight.w700,
                  ),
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
                  b.papel == Papel.dono ? 'Dono e barbeiro' : 'Barbeiro',
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            icon: const Icon(Icons.calendar_month),
            label: const Text('Agendar horário'),
            onPressed: barbearia.assinaturaLiberada
                ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            AgendarPage(barbeariaId: barbeariaId),
                      ),
                    )
                : null,
          ),
        ],
      ),
    );
  }
}
