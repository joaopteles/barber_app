# Monetização — Rente

## Modelo

- Quem paga é a **barbearia**, não o cliente. Cliente agenda de graça e paga o serviço **no local**, como já faz hoje.
- **Sem fidelidade** (decisão do João, 31/12/2026): pagou usa, não pagou não usa. Cancelar no app em dois toques, sem multa; acesso vale até o fim do período pago e nada renova depois do cancelamento.
- Mensalidade **R$ 39,90/mês com 1 barbeiro + R$ 14,90 por barbeiro adicional** (placeholder configurável num lugar só: `AssinaturaConfig` em `lib/data/models.dart`). Preço exibido é o preço final, sem taxa escondida nem "+ impostos".
- Referência de mercado em [benchmark.md](benchmark.md): Top Salão R$ 19,90 + R$ 10/funcionário; AppBarber R$ 79,90–109,90; Booksy R$ 99,99 + R$ 20/agenda. R$ 39,90 de entrada fica no meio: acima do mais barato, bem abaixo dos focados em nicho.

## Teste grátis

**3 dias** grátis ao criar a barbearia (decisão do João, 31/12/2026; `AssinaturaConfig.diasTeste`), sem pedir cartão na entrada. Durante o teste, tudo liberado (status `teste`, prazo em `assinaturaAte` no documento da barbearia). A tela Plano Rente (Gestão → Ajustes) mostra o estado e a data; sem surpresa, sem cobrança escondida.

## Inadimplência e bloqueio

- Vencida, entra em **carência de 5 dias** (`AssinaturaConfig.diasCarencia`) com aviso no painel e na tela do plano, ainda liberada.
- Passada a carência (ou cancelada vencida) ⇒ **bloqueio brando**: para de receber agendamento novo (página pública avisa indisponível, sem expor inadimplência), mas o dono continua **vendo a agenda em modo leitura e exportando os dados**. Lançamento manual de atendimento passado continua permitido. Pagou, destrava na hora da confirmação.
- **Nada é apagado.** Barbearia, barbeiros, serviços, jornada e histórico de agendamentos ficam guardados. Regularizou o pagamento, destrava e está tudo como estava.
- Cliente com agendamento futuro numa barbearia que bloqueou: o agendamento continua existindo no histórico; a comunicação com o cliente é da barbearia (o app não promete o que não controla).
- Tela de bloqueio clara: o que aconteceu, quanto é, botão para regularizar. Sem tela de erro genérica.

## Canais de cobrança

Estado da assinatura, tela Plano Rente, cancelar no app, carência e bloqueio brando estão implementados (31/12/2026). **Cobrança real ainda não**: o botão assinar/pagar está preparado para o link externo do provedor (`linkPagamentoAssinatura` em `lib/features/assinatura/domain/assinatura.dart`, hoje null — a tela avisa honestamente, sem pedir cartão). Para cobrar de verdade falta: (1) conta num provedor (Mercado Pago ou similar) com assinatura recorrente no cartão — cobrança automática, nada de Pix nesta etapa (decisão do João, 31/12/2026); (2) preencher a URL; (3) webhook do provedor numa Cloud Function (Blaze) que, ao confirmar o pagamento, prorroga `assinaturaAte` e marca `ativa` com Admin SDK — confirmou, libera o acesso; recusa/cancelamento no provedor também vem pelo webhook. As regras do Firestore protegem status/prazo: o dono não se dá plano ativo editando o documento — só cancela. Simular estados em QA editando `statusAssinatura`/`assinaturaAte`/`assinaturaCancelada` no console Firebase (admin).

Dois canais previstos:

### 1. Assinatura das lojas (Apple / Google Play)
- Cobrança dentro do app publicado nas lojas, com renovação automática gerenciada pela loja.
- **Fatia da loja:** Apple e Google ficam com **15%** da assinatura em programas para pequenos desenvolvedores/receita abaixo do limite anual (Apple Small Business Program; Google Play com taxa reduzida nos primeiros US$ 1 milhão/ano) e **30%** fora dessas condições — em assinaturas, a taxa da Apple cai para 15% também após 12 meses do mesmo assinante. Conferir as regras vigentes na hora de publicar, porque elas mudam.
- Vantagem: confiança e renovação automática. Desvantagem: a fatia e as regras das lojas (não pode empurrar o usuário para pagar fora dentro do app iOS, por exemplo).

### 2. Link web de pagamento (cartão, automático)
- Checkout fora das lojas com assinatura recorrente no cartão (Mercado Pago ou similar, pesquisa em andamento). Nada de Pix nesta etapa.
- Vantagem: taxa bem menor que a das lojas e renovação automática sem o dono lembrar de pagar. Desvantagem: precisa de página de checkout, webhook e suporte de cobrança por nossa conta.
- É o canal natural do PWA, que não passa por loja nenhuma.

Estratégia provável: começar pelo **link web** (PWA primeiro, sem depender de aprovação de loja) e adicionar assinatura das lojas quando os apps forem publicados, deixando a barbearia escolher. Preço igual nos dois canais para não criar atrito — a diferença de taxa é margem nossa, não problema do cliente.

## O que não fazer

- Não cobrar do cliente final pelo agendamento (mata a adoção; concorrente nenhum faz isso no nicho).
- Não esconder preço atrás de "fale com vendas" (anti-exemplo do Trinks).
- Não apagar dados por inadimplência.
- Não prometer integração de pagamento pronta antes de ela existir.
