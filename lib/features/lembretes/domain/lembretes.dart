import '../../../data/models.dart';

/// Lembretes de agendamento (feature 13): 1 dia e 2 horas antes,
/// para o cliente e para o dono/barbeiro.
///
/// Sem backend (Firebase Spark, sem Cloud Functions), quem dispara
/// hoje é o aparelho: notificação local agendada no navegador
/// (ver `data/notificacoes_locais*.dart` e o script em
/// `web/index.html`). Se o navegador estiver fechado na hora, o
/// lembrete local pode não disparar — ao reabrir o app antes do
/// horário, ele é reagendado (ou mostrado na hora, se o momento
/// já passou e o atendimento ainda não).
///
/// Para o envio servidor futuro (Blaze + Cloud Functions), cada
/// lembrete também vira um documento `lembretesPendentes` no
/// Firestore: uma função agendada só precisa varrer
/// `status == 'pendente' && enviarEm <= agora`, buscar o token em
/// `tokensPush/{destinatarioUid}` e enviar via FCM, marcando
/// `enviado`. Nada disso roda hoje; a fila já nasce pronta.

enum TipoLembrete {
  dia1('1d', Duration(days: 1)),
  horas2('2h', Duration(hours: 2));

  const TipoLembrete(this.codigo, this.antecedencia);

  /// Código gravado no Firestore e usado no id do documento.
  final String codigo;
  final Duration antecedencia;

  static TipoLembrete deCodigo(String? codigo) => values
      .firstWhere((t) => t.codigo == codigo, orElse: () => TipoLembrete.dia1);
}

enum PapelDestinatario { cliente, dono }

enum StatusLembrete { pendente, cancelado, enviado }

/// Momentos de lembrete ainda futuros para um atendimento que
/// começa em [inicio]: 1 dia e 2 horas antes, só os que ainda
/// não passaram. Agendou em cima da hora, pode não sobrar nenhum.
List<(TipoLembrete, DateTime)> momentosLembrete(
  DateTime inicio, {
  DateTime? agora,
}) {
  final limite = agora ?? DateTime.now();
  return [
    for (final tipo in TipoLembrete.values)
      if (inicio.subtract(tipo.antecedencia).isAfter(limite))
        (tipo, inicio.subtract(tipo.antecedencia)),
  ];
}

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Um lembrete pendente de envio (fila para o servidor futuro e
/// espelho do agendamento local no aparelho).
///
/// Id determinístico: `<agendamentoId>_<papel>_<tipo>` — criar de
/// novo sobrescreve o mesmo documento, cancelar sabe o id sem
/// precisar consultar.
class LembretePendente {
  const LembretePendente({
    required this.id,
    required this.agendamentoId,
    required this.barbeariaId,
    required this.barbeiroId,
    required this.papelDestinatario,
    required this.tipo,
    required this.enviarEm,
    required this.inicioAgendamento,
    required this.titulo,
    required this.corpo,
    this.destinatarioUid,
    this.status = StatusLembrete.pendente,
  });

  final String id;
  final String agendamentoId;
  final String barbeariaId;
  final String barbeiroId;
  final PapelDestinatario papelDestinatario;

  /// Conta que deve receber (cliente logado ou dono da
  /// barbearia). Nulo quando não há conta conhecida — cliente
  /// sem conta ou barbearia demo sem dono: nesse caso só o
  /// lembrete local do aparelho cobre, o servidor não tem para
  /// quem enviar.
  final String? destinatarioUid;
  final TipoLembrete tipo;

  /// Quando enviar (1 dia ou 2 horas antes do atendimento).
  final DateTime enviarEm;
  final DateTime inicioAgendamento;

  /// Texto pronto da notificação, gravado na criação para a
  /// função futura não precisar reconstruir nomes.
  final String titulo;
  final String corpo;
  final StatusLembrete status;

  static String idDe(
    String agendamentoId,
    PapelDestinatario papel,
    TipoLembrete tipo,
  ) =>
      '${agendamentoId}_${papel.name}_${tipo.codigo}';

  LembretePendente copyWith({StatusLembrete? status}) => LembretePendente(
        id: id,
        agendamentoId: agendamentoId,
        barbeariaId: barbeariaId,
        barbeiroId: barbeiroId,
        papelDestinatario: papelDestinatario,
        destinatarioUid: destinatarioUid,
        tipo: tipo,
        enviarEm: enviarEm,
        inicioAgendamento: inicioAgendamento,
        titulo: titulo,
        corpo: corpo,
        status: status ?? this.status,
      );
}

/// Token FCM de um usuário logado (um aparelho por vez: o mais
/// recente vence). Gravado em `tokensPush/{uid}`; só o próprio
/// usuário lê/escreve (regras do Firestore).
class TokenPush {
  const TokenPush({
    required this.uid,
    required this.token,
    required this.papel,
    this.barbeariaId,
    required this.atualizadoEm,
  });

  final String uid;
  final String token;

  /// `cliente`, `dono` ou `barbeiro` (Papel.name).
  final String papel;
  final String? barbeariaId;
  final DateTime atualizadoEm;
}

/// Lembretes (cliente + dono) de um agendamento confirmado, só
/// nos momentos ainda futuros. Cancelado ou já passado (registro
/// manual de atendimento feito) não gera lembrete.
List<LembretePendente> lembretesDoAgendamento({
  required Agendamento agendamento,
  required String nomeBarbearia,
  required String nomeServico,
  required String nomeBarbeiro,
  String? donoUid,
  DateTime? agora,
}) {
  if (agendamento.status != StatusAgendamento.confirmado) return const [];
  final momentos = momentosLembrete(agendamento.inicio, agora: agora);
  if (momentos.isEmpty) return const [];

  LembretePendente montar(
    PapelDestinatario papel,
    TipoLembrete tipo,
    DateTime enviarEm,
    String titulo,
    String corpo,
    String? destinatarioUid,
  ) =>
      LembretePendente(
        id: LembretePendente.idDe(agendamento.id, papel, tipo),
        agendamentoId: agendamento.id,
        barbeariaId: agendamento.barbeariaId,
        barbeiroId: agendamento.barbeiroId,
        papelDestinatario: papel,
        destinatarioUid: destinatarioUid,
        tipo: tipo,
        enviarEm: enviarEm,
        inicioAgendamento: agendamento.inicio,
        titulo: titulo,
        corpo: corpo,
      );

  return [
    for (final (tipo, enviarEm) in momentos) ...[
      montar(
        PapelDestinatario.cliente,
        tipo,
        enviarEm,
        tipo == TipoLembrete.dia1
            ? 'Amanhã: $nomeServico'
            : 'Em 2 horas: $nomeServico',
        '$nomeBarbearia · ${_hora(agendamento.inicio)}'
        '${nomeBarbeiro.isEmpty ? '' : ' com $nomeBarbeiro'}',
        agendamento.clienteUid,
      ),
      montar(
        PapelDestinatario.dono,
        tipo,
        enviarEm,
        tipo == TipoLembrete.dia1
            ? 'Amanhã: ${agendamento.clienteNome}'
            : 'Em 2 horas: ${agendamento.clienteNome}',
        '$nomeServico às ${_hora(agendamento.inicio)}'
        '${nomeBarbeiro.isEmpty ? '' : ' com $nomeBarbeiro'}',
        donoUid,
      ),
    ],
  ];
}
