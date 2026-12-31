# Benchmark — Concorrentes

Levantamento de referência para posicionar o Rente. Preços pesquisados em dezembro de 2026; conferir antes de usar em qualquer material comercial, porque plano muda sem avisar.

## Preços

| Produto | Preço | Teste grátis | Observação |
|---|---|---|---|
| **Top Salão** | R$ 19,90/mês + R$ 10/funcionário | 10 dias | O mais barato; preço por funcionário deixa a conta previsível |
| **AppBarber** | R$ 79,90 (1 profissional); R$ 109,90 (2–5 profissionais) | 30 dias | Foco em barbearia, faixas por tamanho da equipe |
| **Booksy** | R$ 99,99 + R$ 20/agenda | — | Marketplace + agenda; cobra por agenda extra |
| **Trinks** | Preço escondido (falar com vendas) | — | 3+ profissionais no plano de entrada; preço oculto gera atrito |
| **Rente (planejado)** | A partir de **R$ 39,90/mês**, subindo por barbeiro adicional | A definir (ver [monetizacao.md](monetizacao.md)) | Entre Top Salão e AppBarber: barato para começar, sem esconder preço |

Leitura rápida:

- Quem cobra por profissional/agenda (Top Salão, Booksy) escala o preço com a barbearia — modelo que o Rente segue.
- AppBarber prova que barbearia paga R$ 80–110 sem reclamar quando o produto é focado no nicho.
- Trinks esconder preço é o anti-exemplo: barbearia pequena quer ver o número e assinar sozinha.
- Teste grátis é padrão do mercado (10–30 dias). Sem teste, a conversão cai.

## O que copiar

Funcionalidades validadas pelos concorrentes que entram no Rente:

1. **Fluxo de agendamento direto**: serviço → barbeiro → horários → confirmação. Sem cadastro longo antes de ver horário.
2. **Jornada por barbeiro/dia**: cada profissional com seus dias e horários (incluindo pausa).
3. **Agendamento manual**: dono/barbeiro lança cliente que chegou pelo balcão ou WhatsApp.
4. **Link compartilhável da barbearia**: um link para bio do Instagram/WhatsApp que cai direto no agendamento.
5. **Lembrete push** 1 dia e 2 horas antes (futuro, via FCM) — reduz falta, que é a dor nº 1.
6. **Cancelamento/remarcação com antecedência configurável** pelo dono.
7. **Lista de espera** para dia cheio: vagou, avisa quem esperava.
8. **Comissão % por barbeiro** e **resumo do dia** (agendamentos, faturamento previsto, comissão) — o dono abre o app de manhã e entende o dia.

## O que evitar

Escopo que os grandes têm e o Rente **não** vai ter — é assim que se mantém simples e barato:

- Controle de estoque
- Comanda / PDV
- Emissão fiscal (nota)
- Clube de assinatura para o cliente final
- Marketplace (descoberta de barbearias dentro do app)
- White-label nas lojas (app próprio por barbearia)

Cada item desses é um produto inteiro. Quem precisa disso já tem Booksy/Trinks; o Rente ganha sendo o agendamento bem feito pelo preço certo.

## Reclamações dos concorrentes (31/12/2026)

Levantamento no Reclame Aqui e em avaliações 1–2 estrelas (Play
Store/App Store). Frequência aparente pelo volume e repetição dos
relatos, não estatística de mercado. As melhorias que isso gerou
estão nos itens 26–34 do [roadmap.md](roadmap.md).

### AppBarber
Reputação Regular no Reclame Aqui (6,1/10; 35 reclamações no período
consultado, 57,1% resolvidas). Padrões:

- **Cancelamento/cobrança** (o mais repetido): cancelar só por e-mail
  ao pós-vendas com prazo de até 7 dias úteis e sem retorno;
  renovação automática mesmo após excluir o cartão (remover cartão ≠
  cancelar, sem isso ficar claro); cobrança após cancelar; plano
  semestral/anual pré-pago sem reembolso proporcional ao fechar a
  barbearia. Fontes: [cancelamento sem retorno](https://www.reclameaqui.com.br/app-barber/solicitei-o-cancelamento-do-plano-e-nao-tive-retorno_dBhB37PrszTTetVN),
  [cobrança automática](https://www.reclameaqui.com.br/app-barber/cobranca-automatica_8RmoXtvBR9tb4xJL),
  [cobrança após cancelamento](https://www.reclameaqui.com.br/app-barber/cobranca-indevida-apos-cancelamento-e-falta-de-retorno-da-ouvidoria_oR9QXwnFPTGY6E7B/),
  [dificuldade para cancelar](https://www.reclameaqui.com.br/app-barber/cobranca-indevida-e-dificuldade-para-cancelar-plano-do-app-barber-apos-fechamento-da-barbearia_QSP7EH_v2-QYNU4k/).
- **Suporte**: "suporte horrível", problema sem solução há meses,
  notificações duplicadas sem correção; cartão de assinatura que não
  cadastra por semanas. Fontes: [lista de reclamações](https://www.reclameaqui.com.br/empresa/app-barber/lista-reclamacoes/?produto=0000000000001409),
  [cartão não cadastra](https://www.reclameaqui.com.br/app-barber/nao-consigo-cadastrar-meu-cartao-para-plano-de-assinatura_vXgL8hhevKJV4QzF).
- **Cliente travado no login** (Play Store, app do cliente, nota geral
  alta mas 1 estrelas recorrentes): código SMS que nunca chega,
  recuperação de senha confusa, login em loop, e-mail de confirmação
  impedindo agendar — cliente desiste e volta ao WhatsApp. Também
  notificação de marketing duplicada e sem como desligar no app, e
  preço considerado caro para autônomo (~R$ 100/mês). Fonte:
  [AppBarber: Cliente no Google Play](https://play.google.com/store/apps/details?id=br.com.starapp.appbarbercli&hl=pt_BR).

### Top Salão
Poucas reclamações no Reclame Aqui (sem reputação definida), mas
concentradas num padrão grave:

- **App fora do ar em dia cheio**: erro de conexão com banco de
  dados, nenhum colaborador acessa a agenda, cliente não consegue
  agendar e liga para o salão; relato de perda de agendamentos em
  manutenção. Interrupção reconhecida pela empresa em 21/01/2026.
  Fontes: [fora do ar](https://www.reclameaqui.com.br/top-salao-agenda-online-para-cabeleireiros/top-salao-fora-do-ar-e-suporte-na_4VnbbC3dDbOEwtm3/),
  [lista de reclamações](https://www.reclameaqui.com.br/empresa/top-salao-agenda-online-para-cabeleireiros/lista-reclamacoes/).
- **Cobrança duplicada** com estorno demorado aparece pontualmente.
- Na App Store (4,8), pedido de cliente/dono por **sinal antecipado**
  (50%) para reduzir desmarcação/falta. Fonte:
  [App Top Salão na App Store](https://apps.apple.com/br/app/top-sal%C3%A3o/id1442283363).

### Trinks
Reputação Boa no Reclame Aqui (7,9/10; 83 reclamações em 6 meses,
86,1% resolvidas, resposta em ~3 dias), mas com padrão claro:

- **Cobrança indevida é o problema nº 1** (~19% das reclamações):
  plano renovado sem aviso com valor maior, multa de 50% dos meses
  restantes no cancelamento antecipado de semestral/anual, cobrança
  continuando após cancelar, mensalidade cobrada três vezes seguidas,
  adicionais pagos (lembrete WhatsApp, nota fiscal) encarecendo o
  plano. Fontes: [página da empresa](https://www.reclameaqui.com.br/empresa/trinks/),
  [cobrança tripla](https://www.reclameaqui.com.br/trinks/cobranca-indevida-tripla-da-mensalidade-no-aplicativo-trinks_0tNabYRrfWqtmDYa/).
- **Suporte/confusão**: sistema "muito confuso e pouco prático",
  assistente automático que não entende o problema, instabilidade
  impedindo acessar relatório de comissões/pagamentos, cliente sem
  conseguir agendar/pagar pelo app de rede parceira e antifraude
  recusando cadastro. Fonte:
  [lista de reclamações](https://www.reclameaqui.com.br/empresa/trinks/lista-reclamacoes/).

### Booksy
Poucas reclamações no Brasil (sem reputação definida; 7 em 6 meses),
mas as que há são exatamente sobre o modelo de cobrança:

- **Bloqueio total com 1 dia de atraso** (pré-pago): nem novos
  agendamentos nem ver a própria agenda já marcada, mesmo com anos
  de pagamento em dia; liberação esperando compensação de boleto.
  Também relato de bloqueio mesmo pagando na manhã do vencimento.
  Fonte: [conta bloqueada após 1 dia](https://www.reclameaqui.com.br/booksy/minha-conta-booksy-foi-bloqueada-indevidamente-apos-um-dia-de-atraso-no-pagamento_5qiVJuYOSLN8oJG7).
- **Cobrança por agenda ativa no faturamento**: remover agenda depois
  do fechamento não abate a fatura; preço "+ impostos" sem alíquota
  na página; histórico de taxa de 40% sobre cliente novo via
  marketplace (hoje isenta no Brasil, segundo a empresa). Fonte:
  [cobrança indevida na plataforma](https://www.reclameaqui.com.br/booksy/cobranca-indevida-na-plataforma-e-falta-de-confianca_iEiJOYNHYW4XU4PI/).
- **Cancelar difícil**: sem opção de cancelamento no app em relato
  antigo; "não consigo cancelar" é o problema mais citado nas
  categorias do Reclame Aqui. Fonte:
  [cancelamento](https://www.reclameaqui.com.br/booksy/cancelamento_7lmc-NMYubolCjKc/).

### Leitura para o Rente

O que o Rente **já resolve** contra essas reclamações: agendar pelo
link sem baixar app e sem conta (sem SMS/login travando), preço
planejado visível e abaixo dos dois grandes, comissão editável com
acumulado, histórico/check-in/falta, horários da barbearia x do
barbeiro separados, avaliação e proximidade sem marketplace pago.

O que **ainda não resolve** e virou roadmap (itens 26–34): assinatura
sem armadilha e bloqueio brando (junto da feature 11, ainda não
implementada), exportar/importar dados, agenda acessível offline,
lembrete com confirmação e sem spam (push garantido depende de
backend), suporte dentro do app, fechamento de comissão auditável e
proteção contra falta recorrente. Migração é dor transversal: medo de
perder clientes/histórico prende a barbearia no concorrente mesmo
insatisfeita — exportação completa e importação por CSV são
argumento de venda, não só feature.
