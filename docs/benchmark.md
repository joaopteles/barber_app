# Benchmark — Concorrentes

Levantamento de referência para posicionar o Navalha. Preços pesquisados em dezembro de 2026; conferir antes de usar em qualquer material comercial, porque plano muda sem avisar.

## Preços

| Produto | Preço | Teste grátis | Observação |
|---|---|---|---|
| **Top Salão** | R$ 19,90/mês + R$ 10/funcionário | 10 dias | O mais barato; preço por funcionário deixa a conta previsível |
| **AppBarber** | R$ 79,90 (1 profissional); R$ 109,90 (2–5 profissionais) | 30 dias | Foco em barbearia, faixas por tamanho da equipe |
| **Booksy** | R$ 99,99 + R$ 20/agenda | — | Marketplace + agenda; cobra por agenda extra |
| **Trinks** | Preço escondido (falar com vendas) | — | 3+ profissionais no plano de entrada; preço oculto gera atrito |
| **Navalha (planejado)** | A partir de **R$ 39,90/mês**, subindo por barbeiro adicional | A definir (ver [monetizacao.md](monetizacao.md)) | Entre Top Salão e AppBarber: barato para começar, sem esconder preço |

Leitura rápida:

- Quem cobra por profissional/agenda (Top Salão, Booksy) escala o preço com a barbearia — modelo que o Navalha segue.
- AppBarber prova que barbearia paga R$ 80–110 sem reclamar quando o produto é focado no nicho.
- Trinks esconder preço é o anti-exemplo: barbearia pequena quer ver o número e assinar sozinha.
- Teste grátis é padrão do mercado (10–30 dias). Sem teste, a conversão cai.

## O que copiar

Funcionalidades validadas pelos concorrentes que entram no Navalha:

1. **Fluxo de agendamento direto**: serviço → barbeiro → horários → confirmação. Sem cadastro longo antes de ver horário.
2. **Jornada por barbeiro/dia**: cada profissional com seus dias e horários (incluindo pausa).
3. **Agendamento manual**: dono/barbeiro lança cliente que chegou pelo balcão ou WhatsApp.
4. **Link compartilhável da barbearia**: um link para bio do Instagram/WhatsApp que cai direto no agendamento.
5. **Lembrete push** 1 dia e 2 horas antes (futuro, via FCM) — reduz falta, que é a dor nº 1.
6. **Cancelamento/remarcação com antecedência configurável** pelo dono.
7. **Lista de espera** para dia cheio: vagou, avisa quem esperava.
8. **Comissão % por barbeiro** e **resumo do dia** (agendamentos, faturamento previsto, comissão) — o dono abre o app de manhã e entende o dia.

## O que evitar

Escopo que os grandes têm e o Navalha **não** vai ter — é assim que se mantém simples e barato:

- Controle de estoque
- Comanda / PDV
- Emissão fiscal (nota)
- Clube de assinatura para o cliente final
- Marketplace (descoberta de barbearias dentro do app)
- White-label nas lojas (app próprio por barbearia)

Cada item desses é um produto inteiro. Quem precisa disso já tem Booksy/Trinks; o Navalha ganha sendo o agendamento bem feito pelo preço certo.
