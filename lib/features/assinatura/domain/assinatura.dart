import '../../../data/models.dart';

/// Assinatura sem fidelidade (features 11+26+27): pagou usa,
/// não pagou não usa — com carência e bloqueio brando, nunca
/// sequestrando a agenda. Preço/datas em [AssinaturaConfig] e
/// estado efetivo em [Barbearia.statusEfetivo].

/// Link externo de pagamento: cobrança automática no cartão
/// (decisão do João, 31/12/2026; nada de Pix nesta etapa).
///
/// Ainda não há provedor nem backend: fica null e a tela mostra
/// o fluxo honesto ("pagamento online em breve") em vez de pedir
/// cartão no app. Para cobrar de verdade falta: (1) conta num
/// provedor (Mercado Pago ou similar, pesquisa em andamento) com
/// assinatura recorrente no cartão; (2) preencher esta constante (ou vir de config
/// remota) com a URL base; (3) webhook do provedor numa Cloud
/// Function (Blaze) que, ao confirmar pagamento, prorroga
/// `assinaturaAte` e marca `statusAssinatura: ativa` com Admin
/// SDK — confirmou o pagamento, libera o acesso. Pagamento
/// recusado/cancelamento no provedor também chega pelo webhook
/// (não prorroga / marca cancelada). As regras do Firestore
/// barram o dono de fazer qualquer uma dessas mudanças.
const String? linkPagamentoAssinatura = null;

/// URL de pagamento para a barbearia, com identificação e valor
/// para o provedor conciliar. Null enquanto não há provedor.
Uri? urlPagamentoAssinatura(Barbearia barbearia,
    {required int totalBarbeiros}) {
  final base = linkPagamentoAssinatura;
  if (base == null) return null;
  return Uri.parse(base).replace(queryParameters: {
    'barbeariaId': barbearia.id,
    'valor': precoAssinatura(totalBarbeiros: totalBarbeiros).toStringAsFixed(2),
  });
}

String rotuloAssinatura(StatusAssinatura status) => switch (status) {
      StatusAssinatura.teste => 'Teste grátis',
      StatusAssinatura.ativa => 'Ativa',
      StatusAssinatura.carencia => 'Vencida — em carência',
      StatusAssinatura.bloqueada => 'Pausada por falta de pagamento',
      StatusAssinatura.cancelada => 'Cancelada',
      StatusAssinatura.inadimplente => 'Pausada por falta de pagamento',
    };

String _data(DateTime d) => '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Linha curta de estado para a tela Plano Rente, com a data que
/// importa em cada estado. Sem texto de cobrança escondida.
String descricaoAssinatura(Barbearia barbearia, {DateTime? agora}) {
  final status = barbearia.statusEfetivo(agora: agora);
  final ate = barbearia.assinaturaAte;
  return switch (status) {
    StatusAssinatura.teste =>
      ate == null ? 'Teste grátis' : 'Teste grátis até ${_data(ate)}',
    StatusAssinatura.ativa =>
      ate == null ? 'Ativa' : 'Ativa até ${_data(ate)} · renova sem fidelidade',
    StatusAssinatura.carencia => 'Venceu em ${_data(ate!)} · '
        'carência até ${_data(ate.add(const Duration(days: AssinaturaConfig.diasCarencia)))}; '
        'depois pausa agendamento novo',
    StatusAssinatura.bloqueada => barbearia.assinaturaCancelada
        ? 'Cancelada · pague para voltar a receber agendamentos'
        : 'Pausada · você vê a agenda e exporta; pague para '
            'voltar a receber agendamentos',
    StatusAssinatura.cancelada => ate == null
        ? 'Cancelada · sem cobrança nova'
        : 'Cancelada · acesso até ${_data(ate)}, sem cobrança nova',
    StatusAssinatura.inadimplente => 'Pausada por falta de pagamento',
  };
}
