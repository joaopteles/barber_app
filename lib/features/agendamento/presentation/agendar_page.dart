import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';
import '../domain/agenda.dart';

/// Fluxo: serviço → barbeiro → dia/horário → confirmação.
class AgendarPage extends StatefulWidget {
  const AgendarPage({super.key, required this.barbeariaId});
  final String barbeariaId;

  @override
  State<AgendarPage> createState() => _AgendarPageState();
}

class _AgendarPageState extends State<AgendarPage> {
  Servico? _servico;
  Barbeiro? _barbeiro;
  DateTime _dia = DateTime.now();
  DateTime? _horario;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final barbearia =
        repo.barbearias().firstWhere((b) => b.id == widget.barbeariaId);
    final servicos = repo.servicos(widget.barbeariaId);
    final barbeiros = repo.barbeiros(widget.barbeariaId);
    _servico ??= servicos.isEmpty ? null : servicos.first;
    _barbeiro ??= barbeiros.isEmpty ? null : barbeiros.first;

    final livres = (_servico != null && _barbeiro != null)
        ? horariosLivres(
            barbeiro: _barbeiro!,
            servico: _servico!,
            dia: _dia,
            agendamentos: repo.agendamentos(widget.barbeariaId),
          )
        : <DateTime>[];

    return Scaffold(
      appBar: AppBar(title: Text('Agendar · ${barbearia.nome}')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const SecaoTitulo('1. Serviço'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final s in servicos)
                ChoiceChip(
                  label: Text(
                    '${s.nome} · ${s.duracaoMinutos}min · '
                    '${formatarPreco(s.preco)}',
                  ),
                  selected: _servico?.id == s.id,
                  onSelected: (_) => setState(() {
                    _servico = s;
                    _horario = null;
                  }),
                ),
            ],
          ),
          const SecaoTitulo('2. Barbeiro'),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final b in barbeiros)
                ChoiceChip(
                  avatar: AvatarIniciais(nome: b.nome, tamanho: 24),
                  label: Text(b.nome),
                  selected: _barbeiro?.id == b.id,
                  onSelected: (_) => setState(() {
                    _barbeiro = b;
                    _horario = null;
                  }),
                ),
            ],
          ),
          const SecaoTitulo('3. Dia'),
          SizedBox(
            height: 64,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 14,
              itemBuilder: (context, i) {
                final dia = DateTime.now().add(Duration(days: i));
                final selecionado = dia.year == _dia.year &&
                    dia.month == _dia.month &&
                    dia.day == _dia.day;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(formatarData(dia)),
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
          const SecaoTitulo('4. Horário'),
          if (livres.isEmpty)
            const Text(
              'Sem horários livres neste dia. Tente outro dia '
              '(domingo a barbearia fecha).',
              style: TextStyle(color: AppColors.cinza),
            )
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final h in livres)
                  ChoiceChip(
                    label: Text(formatarHora(h)),
                    selected: _horario == h,
                    onSelected: (_) => setState(() => _horario = h),
                  ),
              ],
            ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            icon: const Icon(Icons.check_circle),
            label: const Text('Confirmar agendamento'),
            onPressed: (_servico == null ||
                    _barbeiro == null ||
                    _horario == null)
                ? null
                : () {
                    final nome =
                        cubit.state.usuarioNome ?? 'Você (demo)';
                    repo.criarAgendamento(
                      barbeariaId: widget.barbeariaId,
                      barbeiroId: _barbeiro!.id,
                      servicoId: _servico!.id,
                      clienteNome: nome,
                      inicio: _horario!,
                      duracaoMinutos: _servico!.duracaoMinutos,
                    );
                    cubit.recarregar();
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Agendado: ${_servico!.nome} com '
                          '${_barbeiro!.nome}, ${formatarData(_horario!)} '
                          'às ${formatarHora(_horario!)}. '
                          'Pagamento no local.',
                        ),
                      ),
                    );
                  },
          ),
        ],
      ),
    );
  }
}
