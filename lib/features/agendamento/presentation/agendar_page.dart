import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../core/env.dart';
import '../../../data/models.dart';
import '../../auth/domain/auth_repository.dart';
import '../domain/agenda.dart';
import 'confirmacao_page.dart';

/// Fluxo do cliente: serviço → barbeiro (ou qualquer um) →
/// dia/horário → identificação (nome + WhatsApp) → confirmação.
class AgendarPage extends StatefulWidget {
  const AgendarPage({
    super.key,
    required this.barbeariaId,
    this.servicoInicialId,
  });

  final String barbeariaId;
  final String? servicoInicialId;

  @override
  State<AgendarPage> createState() => _AgendarPageState();
}

class _AgendarPageState extends State<AgendarPage> {
  Servico? _servico;

  /// null = "qualquer um" (primeiro barbeiro livre no horário).
  Barbeiro? _barbeiro;
  bool _qualquerUm = true;
  DateTime _dia = DateTime.now();
  DateTime? _horario;
  final _nome = TextEditingController();
  final _telefone = TextEditingController();
  String? _erro;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppCubit>().state;
    _nome.text = state.clienteNome ?? state.usuario?.nome ?? '';
    _telefone.text = state.clienteTelefone ?? '';
  }

  @override
  void dispose() {
    _nome.dispose();
    _telefone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<AppCubit>();
    final repo = cubit.repo;
    final barbearia =
        repo.barbearias().firstWhere((b) => b.id == widget.barbeariaId);
    final servicos = repo.servicos(widget.barbeariaId);
    final equipe = repo.barbeiros(widget.barbeariaId);
    _servico ??=
        servicos.where((s) => s.id == widget.servicoInicialId).primeiroOuNulo ??
            servicos.primeiroOuNulo;

    final agendamentos = repo.agendamentos(widget.barbeariaId);
    final avaliacoes = repo.avaliacoes(widget.barbeariaId);
    final livres = _servico == null
        ? <DateTime>[]
        : _qualquerUm
            ? _horariosQualquerUm(equipe, _servico!, agendamentos, barbearia)
            : horariosLivres(
                barbeiro: _barbeiro!,
                servico: _servico!,
                dia: _dia,
                agendamentos: agendamentos,
                barbearia: barbearia,
              );

    return Scaffold(
      appBar: AppBar(
        title: Text(barbearia.nome),
        actions: [SeloAmbiente(isProd: Env.isProd, label: Env.label)],
      ),
      body: ConteudoCentral(
        child: ListView(
          padding: paddingPagina(context),
          children: [
            const SecaoTitulo('Serviço'),
            GradeResponsiva(filhos: [
              for (final s in servicos)
                Card(
                  color: _servico?.id == s.id
                      ? AppColors.dourado.withValues(alpha: 0.14)
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    side: BorderSide(
                      color: _servico?.id == s.id
                          ? AppColors.dourado
                          : AppColors.grafiteBorda,
                      width: _servico?.id == s.id ? 1.6 : 1,
                    ),
                  ),
                  child: ListTile(
                    leading: _servico?.id == s.id
                        ? const Icon(
                            Icons.check_circle,
                            color: AppColors.ambar,
                          )
                        : FotoRente(
                            url: s.fotoUrl,
                            altura: 48,
                            largura: 48,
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
                      ),
                    ),
                    onTap: () => setState(() {
                      _servico = s;
                      _horario = null;
                    }),
                  ),
                ),
            ]),
            const SecaoTitulo('Barbeiro'),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: equipe.length + 1,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return _CartaoBarbeiro(
                      nome: 'Qualquer um',
                      detalhe: '',
                      selecionado: _qualquerUm,
                      onTap: () => setState(() {
                        _qualquerUm = true;
                        _barbeiro = null;
                        _horario = null;
                      }),
                    );
                  }
                  final b = equipe[i - 1];
                  return _CartaoBarbeiro(
                    nome: b.nome,
                    detalhe: resumoBarbeiro(avaliacoes, b.id).temAvaliacoes
                        ? '★ ${formatarNota(resumoBarbeiro(avaliacoes, b.id).media)}'
                            ' (${resumoBarbeiro(avaliacoes, b.id).quantidade})'
                        : 'Sem avaliações',
                    fotoUrl: b.fotoUrl,
                    selecionado: !_qualquerUm && _barbeiro?.id == b.id,
                    onTap: () => setState(() {
                      _qualquerUm = false;
                      _barbeiro = b;
                      _horario = null;
                    }),
                  );
                },
              ),
            ),
            const SecaoTitulo('Horário'),
            SizedBox(
              height: 72,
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
                      label: Text(
                        i == 0
                            ? 'Hoje\n${dia.day}/${dia.month}'
                            : '${formatarData(dia)}\n${dia.day}/${dia.month}',
                        textAlign: TextAlign.center,
                      ),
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
            const SizedBox(height: AppSpacing.md),
            if (livres.isEmpty)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.event_busy, color: AppColors.cinza),
                  title: Text(
                    barbearia.intervalosNoDia(_dia).isEmpty
                        ? 'Fechado neste dia'
                        : 'Sem horários neste dia',
                  ),
                ),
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
            const SecaoTitulo('Seus dados'),
            TextField(
              controller: _nome,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Seu nome',
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _telefone,
              keyboardType: TextInputType.phone,
              inputFormatters: [_MascaraTelefone()],
              decoration: const InputDecoration(
                labelText: 'WhatsApp com DDD',
                hintText: '(31) 99999-9999',
                prefixIcon: Icon(Icons.phone),
              ),
            ),
            if (_erro != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_erro!, style: const TextStyle(color: AppColors.erro)),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (_servico != null && _horario != null)
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.receipt_long,
                    color: AppColors.ambar,
                  ),
                  title: Text(
                    '${_servico!.nome} · ${formatarPreco(_servico!.preco)}',
                  ),
                  subtitle: Text(
                    '${formatarDataLonga(_horario!)} às '
                    '${formatarHora(_horario!)} · '
                    '${_qualquerUm ? 'qualquer barbeiro' : _barbeiro!.nome}',
                  ),
                ),
              ),
            FilledButton.icon(
              icon: const Icon(Icons.check_circle),
              label: const Text('Confirmar'),
              onPressed: (_servico == null || _horario == null)
                  ? null
                  : () => _confirmar(context, barbearia, equipe),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  List<DateTime> _horariosQualquerUm(
    List<Barbeiro> equipe,
    Servico servico,
    List<Agendamento> agendamentos,
    Barbearia barbearia,
  ) {
    final todos = <DateTime>{};
    for (final b in equipe) {
      todos.addAll(horariosLivres(
        barbeiro: b,
        servico: servico,
        dia: _dia,
        agendamentos: agendamentos,
        barbearia: barbearia,
      ));
    }
    return todos.toList()..sort();
  }

  Future<void> _confirmar(
    BuildContext context,
    Barbearia barbearia,
    List<Barbeiro> equipe,
  ) async {
    final erro = validarIdentificacao(
      nome: _nome.text,
      telefone: _telefone.text,
    );
    if (erro != null) {
      setState(() => _erro = erro);
      return;
    }
    final cubit = context.read<AppCubit>();
    final repo = cubit.repo;
    final servico = _servico!;
    final horario = _horario!;

    // "Qualquer um": primeiro barbeiro livre naquele horário.
    Barbeiro? escolhido = _qualquerUm ? null : _barbeiro;
    if (escolhido == null) {
      for (final b in equipe) {
        final livres = horariosLivres(
          barbeiro: b,
          servico: servico,
          dia: horario,
          agendamentos: repo.agendamentos(widget.barbeariaId),
          barbearia: barbearia,
        );
        if (livres.contains(horario)) {
          escolhido = b;
          break;
        }
      }
    }
    if (escolhido == null) {
      setState(
          () => _erro = 'Esse horário acabou de ser ocupado. Escolha outro.');
      return;
    }

    final agendamento = repo.criarAgendamento(
      barbeariaId: widget.barbeariaId,
      barbeiroId: escolhido.id,
      servicoId: servico.id,
      clienteNome: _nome.text.trim(),
      clienteTelefone: _telefone.text.trim(),
      // Logado (cliente ou dono agendando para si): amarra à
      // conta. Sem conta: null, como sempre foi.
      clienteUid: cubit.state.usuario?.id,
      inicio: horario,
      duracaoMinutos: servico.duracaoMinutos,
    );
    await cubit.registrarAgendamentoLocal(agendamento.id);
    await cubit.identificarCliente(
      _nome.text.trim(),
      _telefone.text.trim(),
    );
    cubit.recarregar();
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ConfirmacaoPage(
          barbeariaId: barbearia.id,
          agendamentoId: agendamento.id,
        ),
      ),
    );
  }
}

class _CartaoBarbeiro extends StatelessWidget {
  const _CartaoBarbeiro({
    required this.nome,
    required this.detalhe,
    required this.selecionado,
    required this.onTap,
    this.fotoUrl,
  });

  final String nome;
  final String detalhe;
  final bool selecionado;
  final VoidCallback onTap;
  final String? fotoUrl;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: Card(
        color: selecionado ? AppColors.dourado.withValues(alpha: 0.14) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: selecionado ? AppColors.dourado : AppColors.grafiteBorda,
            width: selecionado ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (fotoUrl != null)
                  AvatarRente(nome: nome, fotoUrl: fotoUrl, tamanho: 48)
                else
                  const CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.grafiteBorda,
                    child: Icon(Icons.groups, color: AppColors.ambar),
                  ),
                const SizedBox(height: 6),
                Text(
                  nome,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  detalhe,
                  style: const TextStyle(
                    color: AppColors.cinza,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MascaraTelefone extends TextInputFormatter {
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
