import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app_state.dart';
import '../../../core/design_system/tokens.dart';
import '../../../core/design_system/widgets.dart';
import '../../../data/models.dart';
import '../../horarios/data/feriados_api.dart';
import '../../horarios/domain/feriados.dart';

const _nomesDias = [
  'Segunda',
  'Terça',
  'Quarta',
  'Quinta',
  'Sexta',
  'Sábado',
  'Domingo',
];

const _nomesMeses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

String _hora(int minutos) => '${(minutos ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutos % 60).toString().padLeft(2, '0')}';

String resumoIntervalos(List<(int, int)> intervalos) {
  if (intervalos.isEmpty) return 'Fechado';
  return intervalos.map((i) => '${_hora(i.$1)}–${_hora(i.$2)}').join(' · ');
}

/// Seção "Horários" da gestão (feature 22): funcionamento por
/// dia da semana (abre/fecha, pausa de almoço, dia fechado) e
/// calendário do mês com exceções — feriado, folga ou horário
/// especial. Feriados nacionais vêm da BrasilAPI (cache local)
/// marcados no calendário; fechar ou abrir em cada um é decisão
/// do dono, nada fecha sozinho.
class SecaoHorarios extends StatefulWidget {
  const SecaoHorarios({
    super.key,
    required this.barbearia,
    this.buscadorFeriados,
  });

  final Barbearia barbearia;

  /// Injetável para teste; produção usa a BrasilAPI.
  final BuscadorFeriados? buscadorFeriados;

  @override
  State<SecaoHorarios> createState() => _SecaoHorariosState();
}

class _SecaoHorariosState extends State<SecaoHorarios> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  final Map<int, List<Feriado>> _feriadosPorAno = {};
  bool _carregandoFeriados = false;

  Barbearia get _barbearia => widget.barbearia;

  @override
  void initState() {
    super.initState();
    _garantirFeriados(_mes.year);
  }

  Future<void> _garantirFeriados(int ano) async {
    if (_feriadosPorAno.containsKey(ano)) return;
    setState(() => _carregandoFeriados = true);
    final feriados = await buscarFeriados(
      ano,
      buscador: widget.buscadorFeriados,
    );
    if (!mounted) return;
    setState(() {
      _feriadosPorAno[ano] = feriados;
      _carregandoFeriados = false;
    });
  }

  void _salvar(Barbearia atualizada, String mensagem) {
    final cubit = context.read<AppCubit>();
    cubit.repo.atualizarBarbearia(atualizada);
    cubit.recarregar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem)),
    );
  }

  int _agendamentosNoDia(DateTime dia) {
    final repo = context.read<AppCubit>().repo;
    return repo
        .agendamentos(_barbearia.id)
        .where((a) =>
            a.status == StatusAgendamento.confirmado &&
            a.inicio.year == dia.year &&
            a.inicio.month == dia.month &&
            a.inicio.day == dia.day)
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final feriadosAno = _feriadosPorAno[_mes.year] ?? const <Feriado>[];
    final hoje = DateTime.now();
    final pendentes = feriadosPendentes(_barbearia, feriadosAno)
        .where(
            (f) => !f.data.isBefore(DateTime(hoje.year, hoje.month, hoje.day)))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              children: [
                for (var dia = 1; dia <= 7; dia++) _linhaDiaSemana(dia),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (pendentes.isNotEmpty)
          Card(
            color: AppColors.dourado.withValues(alpha: 0.12),
            child: ListTile(
              leading: const Icon(Icons.celebration, color: AppColors.ambar),
              title: Text(
                '${pendentes.length} feriado(s) de ${_mes.year} '
                'sem decisão',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Fechar nos feriados ou decidir dia a dia no calendário.',
              ),
              trailing: FilledButton(
                onPressed: () => _confirmarFecharFeriados(pendentes),
                child: const Text('Fechar nos feriados'),
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      tooltip: 'Mês anterior',
                      onPressed: () => _mudarMes(-1),
                    ),
                    Expanded(
                      child: Text(
                        '${_nomesMeses[_mes.month - 1]} de ${_mes.year}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      tooltip: 'Próximo mês',
                      onPressed: () => _mudarMes(1),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _calendario(feriadosAno),
                const SizedBox(height: AppSpacing.sm),
                const Wrap(
                  spacing: AppSpacing.md,
                  children: [
                    _Legenda(cor: AppColors.ambar, texto: 'Feriado'),
                    _Legenda(cor: AppColors.erro, texto: 'Fechado'),
                    _Legenda(cor: AppColors.sucesso, texto: 'Horário especial'),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _carregandoFeriados
                      ? 'Carregando feriados...'
                      : feriadosAno.isEmpty
                          ? 'Feriados não carregados agora; o calendário '
                              'funciona sem eles. Toque num dia para fechar '
                              'ou mudar o horário.'
                          : 'Feriados nacionais automáticos. Estadual ou '
                              'municipal: toque no dia e feche manualmente.',
                  style: const TextStyle(color: AppColors.cinza, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _mudarMes(int delta) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + delta));
    _garantirFeriados(_mes.year);
  }

  Future<void> _confirmarFecharFeriados(List<Feriado> pendentes) async {
    final comAgendamento = pendentes.fold<int>(
      0,
      (soma, f) => soma + _agendamentosNoDia(f.data),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => ModalRente(
        titulo: 'Fechar nos feriados',
        rotuloPrincipal: 'Fechar nos feriados',
        onPrincipal: () => Navigator.of(context).pop(true),
        conteudo: Text(
          'Fechar em ${pendentes.length} feriado(s) de ${_mes.year}? '
          'Dá para reabrir um dia específico tocando nele no calendário.'
          '${comAgendamento > 0 ? '\n\nHá $comAgendamento agendamento(s) '
              'nesses dias. Eles não são cancelados automaticamente.' : ''}',
        ),
      ),
    );
    if (ok == true && mounted) {
      _salvar(
        fecharNosFeriados(_barbearia, pendentes),
        'Feriados marcados como fechado.',
      );
    }
  }

  Widget _linhaDiaSemana(int dia) {
    final intervalos = _barbearia.funcionamento[dia] ?? const <(int, int)>[];
    final aberto = intervalos.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(
              _nomesDias[dia - 1],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Switch(
            value: aberto,
            onChanged: (valor) {
              final funcionamento = {..._barbearia.funcionamento};
              if (valor) {
                funcionamento[dia] =
                    funcionamentoPadrao[dia] ?? const [(9 * 60, 19 * 60)];
              } else {
                funcionamento.remove(dia);
              }
              _salvar(
                _barbearia.copyWith(funcionamento: funcionamento),
                valor
                    ? '${_nomesDias[dia - 1]} aberto.'
                    : '${_nomesDias[dia - 1]} fechado.',
              );
            },
          ),
          Expanded(
            child: aberto
                ? _EditorIntervalos(
                    intervalos: intervalos,
                    onSalvar: (novos) {
                      final funcionamento = {..._barbearia.funcionamento};
                      funcionamento[dia] = novos;
                      _salvar(
                        _barbearia.copyWith(funcionamento: funcionamento),
                        'Horário de ${_nomesDias[dia - 1].toLowerCase()} salvo.',
                      );
                    },
                  )
                : const Text(
                    'Fechado',
                    style: TextStyle(color: AppColors.cinza),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _calendario(List<Feriado> feriadosAno) {
    final primeiro = DateTime(_mes.year, _mes.month);
    final diasNoMes = DateTime(_mes.year, _mes.month + 1, 0).day;
    final deslocamento = primeiro.weekday - 1; // segunda = 0
    final feriadoPorChave = {for (final f in feriadosAno) f.chave: f};
    final hoje = DateTime.now();

    return Column(
      children: [
        Row(
          children: [
            for (final nome in const ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'])
              Expanded(
                child: Text(
                  nome,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.cinza,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 0.9,
          ),
          itemCount: deslocamento + diasNoMes,
          itemBuilder: (context, i) {
            if (i < deslocamento) return const SizedBox.shrink();
            final dia = DateTime(_mes.year, _mes.month, i - deslocamento + 1);
            final excecao = _barbearia.excecoesHorario[chaveData(dia)];
            final feriado = feriadoPorChave[chaveData(dia)];
            final fechado = _barbearia.intervalosNoDia(dia).isEmpty;
            final especial = excecao?.tipo == TipoExcecaoHorario.especial;
            final ehHoje = dia.year == hoje.year &&
                dia.month == hoje.month &&
                dia.day == hoje.day;
            return InkWell(
              key: ValueKey('dia-calendario-${chaveData(dia)}'),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => _editarDia(dia, feriado),
              child: Container(
                decoration: BoxDecoration(
                  color: fechado
                      ? AppColors.erro.withValues(alpha: 0.14)
                      : especial
                          ? AppColors.sucesso.withValues(alpha: 0.16)
                          : null,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: ehHoje ? AppColors.dourado : AppColors.grafiteBorda,
                    width: ehHoje ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${dia.day}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: fechado ? AppColors.erro : null,
                        decoration: fechado ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    SizedBox(
                      height: 8,
                      child: feriado == null
                          ? null
                          : Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.ambar,
                                shape: BoxShape.circle,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _editarDia(DateTime dia, Feriado? feriado) async {
    final resultado = await showDialog<_ResultadoDia>(
      context: context,
      builder: (_) => _ModalDia(
        dia: dia,
        barbearia: _barbearia,
        feriado: feriado,
        agendamentosNoDia: _agendamentosNoDia(dia),
      ),
    );
    if (resultado == null || !mounted) return;
    final excecoes = {..._barbearia.excecoesHorario};
    if (resultado.remover) {
      excecoes.remove(chaveData(dia));
    } else {
      excecoes[chaveData(dia)] = resultado.excecao!;
    }
    _salvar(
      _barbearia.copyWith(excecoesHorario: excecoes),
      'Dia ${dia.day}/${dia.month} atualizado.',
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.cor, required this.texto});
  final Color cor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(texto,
            style: const TextStyle(color: AppColors.cinza, fontSize: 12)),
      ],
    );
  }
}

/// Editor de intervalos de um dia: abre, pausa de almoço
/// opcional e fecha. Salva ao escolher cada horário, se a
/// sequência fizer sentido.
class _EditorIntervalos extends StatelessWidget {
  const _EditorIntervalos({required this.intervalos, required this.onSalvar});

  final List<(int, int)> intervalos;
  final void Function(List<(int, int)>) onSalvar;

  int get _abre => intervalos.first.$1;
  int get _fecha => intervalos.last.$2;
  bool get _temPausa => intervalos.length > 1;
  int get _pausaInicio => intervalos.first.$2;
  int get _pausaFim => intervalos.last.$1;

  void _tentarSalvar(
    BuildContext context, {
    int? abre,
    int? pausaInicio,
    int? pausaFim,
    int? fecha,
    bool? comPausa,
  }) {
    final a = abre ?? _abre;
    final f = fecha ?? _fecha;
    final pausa = comPausa ?? _temPausa;
    final pi = pausaInicio ?? (_temPausa ? _pausaInicio : 12 * 60);
    final pf = pausaFim ?? (_temPausa ? _pausaFim : 13 * 60);
    final valido = pausa ? (a < pi && pi < pf && pf < f) : a < f;
    if (!valido) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Horários fora de ordem: abre, pausa e fecha '
              'precisam estar em sequência.'),
        ),
      );
      return;
    }
    onSalvar(pausa ? [(a, pi), (pf, f)] : [(a, f)]);
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _BotaoHora(
          rotulo: 'Abre',
          minutos: _abre,
          onEscolher: (m) => _tentarSalvar(context, abre: m),
        ),
        FilterChip(
          label: const Text('Pausa'),
          selected: _temPausa,
          onSelected: (valor) => _tentarSalvar(context, comPausa: valor),
        ),
        if (_temPausa) ...[
          _BotaoHora(
            rotulo: 'Pausa',
            minutos: _pausaInicio,
            onEscolher: (m) => _tentarSalvar(context, pausaInicio: m),
          ),
          _BotaoHora(
            rotulo: 'Volta',
            minutos: _pausaFim,
            onEscolher: (m) => _tentarSalvar(context, pausaFim: m),
          ),
        ],
        _BotaoHora(
          rotulo: 'Fecha',
          minutos: _fecha,
          onEscolher: (m) => _tentarSalvar(context, fecha: m),
        ),
      ],
    );
  }
}

class _BotaoHora extends StatelessWidget {
  const _BotaoHora({
    required this.rotulo,
    required this.minutos,
    required this.onEscolher,
  });

  final String rotulo;
  final int minutos;
  final void Function(int) onEscolher;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      onPressed: () async {
        final escolhido = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: minutos ~/ 60, minute: minutos % 60),
          helpText: rotulo,
        );
        if (escolhido != null) {
          onEscolher(escolhido.hour * 60 + escolhido.minute);
        }
      },
      child: Text('$rotulo ${_hora(minutos)}'),
    );
  }
}

class _ResultadoDia {
  const _ResultadoDia.excecao(this.excecao) : remover = false;
  const _ResultadoDia.remover()
      : excecao = null,
        remover = true;

  final ExcecaoHorario? excecao;
  final bool remover;
}

/// Edição de um dia do calendário: horário normal, fechado ou
/// horário especial, com motivo. Avisa quantos agendamentos já
/// existem no dia, sem cancelar nenhum automaticamente.
class _ModalDia extends StatefulWidget {
  const _ModalDia({
    required this.dia,
    required this.barbearia,
    required this.feriado,
    required this.agendamentosNoDia,
  });

  final DateTime dia;
  final Barbearia barbearia;
  final Feriado? feriado;
  final int agendamentosNoDia;

  @override
  State<_ModalDia> createState() => _ModalDiaState();
}

class _ModalDiaState extends State<_ModalDia> {
  late TipoExcecaoHorario _tipo;
  late List<(int, int)> _especial;
  late final TextEditingController _motivo;

  @override
  void initState() {
    super.initState();
    final excecao = widget.barbearia.excecoesHorario[chaveData(widget.dia)];
    // Feriado sem decisão abre sugerindo fechado; a decisão é do
    // dono ao salvar.
    _tipo = excecao?.tipo ??
        (widget.feriado != null
            ? TipoExcecaoHorario.fechado
            : TipoExcecaoHorario.aberto);
    final normal = widget.barbearia.funcionamento[widget.dia.weekday] ??
        const <(int, int)>[];
    _especial = (excecao?.tipo == TipoExcecaoHorario.especial &&
            excecao!.intervalos.isNotEmpty)
        ? excecao.intervalos
        : (normal.isNotEmpty ? normal : const [(9 * 60, 18 * 60)]);
    _motivo = TextEditingController(
      text: excecao?.motivo.isNotEmpty == true
          ? excecao!.motivo
          : (widget.feriado?.nome ?? ''),
    );
  }

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normal = widget.barbearia.funcionamento[widget.dia.weekday] ??
        const <(int, int)>[];
    return ModalRente(
      titulo: formatarDataLonga(widget.dia),
      rotuloPrincipal: 'Salvar dia',
      onPrincipal: () {
        Navigator.of(context).pop(
          _ResultadoDia.excecao(
            ExcecaoHorario(
              tipo: _tipo,
              intervalos:
                  _tipo == TipoExcecaoHorario.especial ? _especial : const [],
              motivo: _motivo.text.trim(),
            ),
          ),
        );
      },
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.feriado != null) ...[
            Row(
              children: [
                const Icon(Icons.celebration, color: AppColors.ambar),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Feriado: ${widget.feriado!.nome}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: Text('Aberto (${resumoIntervalos(normal)})'),
                selected: _tipo == TipoExcecaoHorario.aberto,
                onSelected: (_) =>
                    setState(() => _tipo = TipoExcecaoHorario.aberto),
              ),
              ChoiceChip(
                label: const Text('Fechado'),
                selected: _tipo == TipoExcecaoHorario.fechado,
                onSelected: (_) =>
                    setState(() => _tipo = TipoExcecaoHorario.fechado),
              ),
              ChoiceChip(
                label: const Text('Horário especial'),
                selected: _tipo == TipoExcecaoHorario.especial,
                onSelected: (_) =>
                    setState(() => _tipo = TipoExcecaoHorario.especial),
              ),
            ],
          ),
          if (_tipo == TipoExcecaoHorario.especial) ...[
            const SizedBox(height: AppSpacing.md),
            _EditorIntervalos(
              intervalos: _especial,
              onSalvar: (novos) => setState(() => _especial = novos),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _motivo,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Motivo (opcional)',
              prefixIcon: Icon(Icons.label_outline),
            ),
          ),
          if (widget.agendamentosNoDia > 0 &&
              _tipo != TipoExcecaoHorario.aberto) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Há ${widget.agendamentosNoDia} agendamento(s) neste dia. '
              'Eles não são cancelados automaticamente.',
              style: const TextStyle(color: AppColors.ambar),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _ResultadoDia.remover()),
            child: const Text('Voltar ao horário normal da semana'),
          ),
        ],
      ),
    );
  }
}
