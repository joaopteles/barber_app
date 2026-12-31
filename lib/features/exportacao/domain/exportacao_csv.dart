import '../../../data/models.dart';
import '../../gestao/domain/historico.dart';

/// Exportação de dados em CSV (feature 28, obrigatória no MVP):
/// dono baixa clientes, agendamentos (futuros + histórico),
/// comissões por período e avaliações — mesmo inadimplente;
/// cliente baixa os próprios dados. Funções puras: geram o
/// texto, o download fica em `data/baixar_arquivo.dart`.

String _campo(Object? valor) {
  final texto = '${valor ?? ''}';
  if (texto.contains(';') || texto.contains('"') || texto.contains('\n')) {
    return '"${texto.replaceAll('"', '""')}"';
  }
  return texto;
}

String _csv(List<List<Object?>> linhas) =>
    linhas.map((l) => l.map(_campo).join(';')).join('\n');

String _dataHora(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')} '
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

String _valor(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

/// Clientes da barbearia (nome + WhatsApp), sem duplicar quem
/// agendou várias vezes.
String csvClientes(List<Agendamento> agendamentos) {
  final vistos = <String>{};
  final linhas = <List<Object?>>[
    ['nome', 'whatsapp', 'atendimentos', 'faltas', 'ultima_visita'],
  ];
  final porCliente = <String, List<Agendamento>>{};
  for (final a in agendamentos) {
    porCliente.putIfAbsent(chaveCliente(a), () => []).add(a);
  }
  final clientes = porCliente.values.toList()
    ..sort((a, b) => a.first.clienteNome.compareTo(b.first.clienteNome));
  for (final lista in clientes) {
    final referencia = lista.first;
    if (!vistos.add(chaveCliente(referencia))) continue;
    final concluidos = lista
        .where((a) => a.status == StatusAgendamento.concluido)
        .toList()
      ..sort((a, b) => b.inicio.compareTo(a.inicio));
    linhas.add([
      referencia.clienteNome,
      referencia.clienteTelefone,
      lista.where((a) => a.status != StatusAgendamento.cancelado).length,
      lista.where((a) => a.status == StatusAgendamento.falta).length,
      concluidos.isEmpty ? '' : _dataHora(concluidos.first.inicio),
    ]);
  }
  return _csv(linhas);
}

/// Todos os agendamentos: futuros e histórico, com valor
/// (serviço + extras) e status.
String csvAgendamentos({
  required List<Agendamento> agendamentos,
  required List<Barbeiro> equipe,
  required List<Servico> servicos,
}) {
  final ordenados = [...agendamentos]
    ..sort((a, b) => a.inicio.compareTo(b.inicio));
  return _csv([
    [
      'inicio',
      'fim',
      'cliente',
      'whatsapp',
      'barbeiro',
      'servico',
      'extras',
      'valor_total',
      'status',
      'origem',
    ],
    for (final a in ordenados)
      [
        _dataHora(a.inicio),
        _dataHora(a.fim),
        a.clienteNome,
        a.clienteTelefone,
        equipe.where((b) => b.id == a.barbeiroId).primeiroOuNulo?.nome ?? '',
        servicos.where((s) => s.id == a.servicoId).primeiroOuNulo?.nome ?? '',
        a.extras.map((e) => '${e.nome} ${_valor(e.preco)}').join(' + '),
        _valor(valorAtendimento(a, servicos)),
        rotuloStatus(a.status),
        a.manual ? 'manual' : 'online',
      ],
  ]);
}

/// Comissões por barbeiro no período [inicio, fim).
String csvComissoes({
  required List<Barbeiro> equipe,
  required List<Agendamento> agendamentos,
  required List<Servico> servicos,
  required DateTime inicio,
  required DateTime fim,
}) {
  final cargas = cargaEquipe(
    equipe: equipe,
    agendamentos: agendamentos,
    servicos: servicos,
    inicio: inicio,
    fim: fim,
  );
  return _csv([
    [
      'periodo_inicio',
      'periodo_fim',
      'barbeiro',
      'atendimentos',
      'receita',
      'comissao_percentual',
      'comissao',
      'faltas',
    ],
    for (final c in cargas)
      [
        _dataHora(inicio),
        _dataHora(fim),
        c.barbeiro.nome,
        c.atendimentos,
        _valor(c.receita),
        c.barbeiro.comissaoPercentual,
        _valor(c.comissao),
        c.faltas,
      ],
  ]);
}

String csvAvaliacoes(List<Avaliacao> avaliacoes, List<Barbeiro> equipe) {
  return _csv([
    [
      'data',
      'cliente',
      'barbeiro',
      'nota_barbearia',
      'nota_barbeiro',
      'comentario'
    ],
    for (final a in avaliacoes)
      [
        _dataHora(a.criadoEm),
        a.clienteNome,
        equipe.where((b) => b.id == a.barbeiroId).primeiroOuNulo?.nome ?? '',
        a.notaBarbearia,
        a.notaBarbeiro,
        a.comentario,
      ],
  ]);
}

/// Dados do próprio cliente: conta + agendamentos + avaliações
/// que ele deu (LGPD: portabilidade).
String csvDadosCliente({
  required String nome,
  required String email,
  String? telefone,
  required List<Agendamento> agendamentos,
  required Map<String, String> nomeBarbeariaPorId,
  required Map<String, String> nomeServicoPorId,
  List<Avaliacao> avaliacoes = const [],
}) {
  final ordenados = [...agendamentos]
    ..sort((a, b) => a.inicio.compareTo(b.inicio));
  return _csv([
    ['campo', 'valor'],
    ['nome', nome],
    ['email', email],
    ['whatsapp', telefone ?? ''],
    [],
    ['inicio', 'barbearia', 'servico', 'status'],
    for (final a in ordenados)
      [
        _dataHora(a.inicio),
        nomeBarbeariaPorId[a.barbeariaId] ?? '',
        nomeServicoPorId[a.servicoId] ?? '',
        rotuloStatus(a.status),
      ],
    [],
    ['avaliacao_data', 'nota_barbearia', 'nota_barbeiro', 'comentario'],
    for (final a in avaliacoes)
      [_dataHora(a.criadoEm), a.notaBarbearia, a.notaBarbeiro, a.comentario],
  ]);
}
