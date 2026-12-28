# Monetização — Navalha

## Modelo

- Quem paga é a **barbearia**, não o cliente. Cliente agenda de graça e paga o serviço **no local**, como já faz hoje.
- Mensalidade a partir de **R$ 39,90/mês**, subindo por barbeiro adicional. A tabela exata por quantidade de barbeiros ainda será fechada; o princípio é: barbearia de 1 barbeiro paga o mínimo, equipe maior paga mais, sem salto brusco.
- Referência de mercado em [benchmark.md](benchmark.md): Top Salão R$ 19,90 + R$ 10/funcionário; AppBarber R$ 79,90–109,90; Booksy R$ 99,99 + R$ 20/agenda. R$ 39,90 de entrada fica no meio: acima do mais barato, bem abaixo dos focados em nicho.

## Teste grátis

Sugerido: **14 dias** grátis, sem pedir cartão na entrada. É o meio-termo entre os 10 dias do Top Salão e os 30 do AppBarber: tempo de a barbearia rodar duas semanas de agenda real e sentir falta se tirar. Durante o teste, tudo liberado (status `teste` na assinatura — ver [modelo-de-dados.md](modelo-de-dados.md)).

Perto do fim do teste, avisar dentro do app (ex.: faltam 3 dias) com caminho direto para assinar. Sem surpresa, sem cobrança escondida.

## Inadimplência e bloqueio

- Assinatura inativa (teste vencido sem assinar, pagamento falhou, cancelada) ⇒ **bloqueio de uso**: não recebe agendamento novo e não gerencia agenda/serviços.
- **Nada é apagado.** Barbearia, barbeiros, serviços, jornada e histórico de agendamentos ficam guardados. Regularizou o pagamento, destrava e está tudo como estava.
- Cliente com agendamento futuro numa barbearia que bloqueou: o agendamento continua existindo no histórico; a comunicação com o cliente é da barbearia (o app não promete o que não controla).
- Tela de bloqueio clara: o que aconteceu, quanto é, botão para regularizar. Sem tela de erro genérica.

## Canais de cobrança

Dois canais previstos, **nenhum integrado ainda** e sem gateway escolhido:

### 1. Assinatura das lojas (Apple / Google Play)
- Cobrança dentro do app publicado nas lojas, com renovação automática gerenciada pela loja.
- **Fatia da loja:** Apple e Google ficam com **15%** da assinatura em programas para pequenos desenvolvedores/receita abaixo do limite anual (Apple Small Business Program; Google Play com taxa reduzida nos primeiros US$ 1 milhão/ano) e **30%** fora dessas condições — em assinaturas, a taxa da Apple cai para 15% também após 12 meses do mesmo assinante. Conferir as regras vigentes na hora de publicar, porque elas mudam.
- Vantagem: confiança e renovação automática. Desvantagem: a fatia e as regras das lojas (não pode empurrar o usuário para pagar fora dentro do app iOS, por exemplo).

### 2. Link web de pagamento (Pix / cartão)
- Link de pagamento fora das lojas (ex.: página web de checkout), Pix e cartão. Gateway ainda **não definido** — avaliar na hora (taxa por transação, suporte a recorrência, Pix automático).
- Vantagem: taxa bem menor que a das lojas e Pix é o meio que barbearia brasileira já usa. Desvantagem: precisa de página de checkout, controle de inadimplência e suporte de cobrança por nossa conta.
- É o canal natural do PWA, que não passa por loja nenhuma.

Estratégia provável: começar pelo **link web** (PWA primeiro, sem depender de aprovação de loja) e adicionar assinatura das lojas quando os apps forem publicados, deixando a barbearia escolher. Preço igual nos dois canais para não criar atrito — a diferença de taxa é margem nossa, não problema do cliente.

## O que não fazer

- Não cobrar do cliente final pelo agendamento (mata a adoção; concorrente nenhum faz isso no nicho).
- Não esconder preço atrás de "fale com vendas" (anti-exemplo do Trinks).
- Não apagar dados por inadimplência.
- Não prometer integração de pagamento pronta antes de ela existir.
