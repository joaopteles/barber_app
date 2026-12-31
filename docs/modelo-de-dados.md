# Modelo de Dados — Firestore

> **Planejado, ainda não existe.** Não há projeto Firebase nem chaves; o MVP roda com seed em memória espelhando estas entidades. Este documento é o contrato para quando o Firestore entrar (ver [ambientes.md](ambientes.md)).

## Princípios

- **Multi-tenant por `barbeariaId`**: todo documento de negócio carrega `barbeariaId`. Nenhuma consulta sem filtro de tenant.
- Coleções no nível raiz (não subcoleções por barbearia), para facilitar consultas do cliente entre barbearias e as regras de segurança. O isolamento é garantido pelas regras, não pelo caminho.
- IDs gerados pelo Firestore (`doc()` sem ID), exceto `usuarios`, cujo ID é o `uid` do Firebase Auth.
- Datas/horas em `Timestamp` (UTC no banco, exibição no fuso local). Durações em minutos (`int`). Preços em centavos (`int`, ex.: `4500` = R$ 45,00) para não brigar com ponto flutuante.
- Todo documento tem `criadoEm` e `atualizadoEm` (`Timestamp`).

## Papéis

| Papel | Quem é | Pode |
|---|---|---|
| `dono` | Dono da barbearia | Tudo na própria barbearia: serviços, barbeiros, jornada, agenda de todos, assinatura |
| `barbeiro` | Profissional da barbearia | Ver/gerenciar a própria agenda e jornada; ver serviços |
| `cliente` | Cliente final | Agendar, cancelar/remarcar os próprios agendamentos dentro da antecedência configurada |

Uma pessoa pode ser `cliente` em várias barbearias e, em tese, `barbeiro` numa e `cliente` noutra. Por isso o papel **não** mora só no usuário: mora no vínculo com a barbearia (`membros`), e o cliente final nem precisa de vínculo prévio — ele se relaciona pelo agendamento.

## Coleções

### `users/{uid}`

Perfil de quem fez login (implementado; coleção `users`). Cliente tem conta opcional (feature 19): `papel: cliente` e `barbeariaId` nulo — não gerencia nada, só vê os próprios agendamentos. Dono/barbeiro têm `barbeariaId` da barbearia que gerenciam; as regras só deixam vincular a barbearia criada pelo próprio usuário (`barbearias/{id}.donoUid == uid`) ou manter vínculo já existente.

| Campo | Tipo | Notas |
|---|---|---|
| `id` | string | Igual ao `uid` |
| `nome` | string | |
| `email` | string | Do Auth |
| `papel` | string | `dono`, `barbeiro` ou `cliente` |
| `barbeariaId` | string? | Nulo para cliente e para dono ainda sem barbearia |
| `telefone` / `telefoneDigitos` | string? | WhatsApp informado pelo cliente (feature 35); os dígitos ligam à conta os agendamentos sem conta/manuais com o mesmo número |

### `barbearias/{barbeariaId}`

| Campo | Tipo | Notas |
|---|---|---|
| `nome` | string | |
| `descricao` | string? | |
| `fotoUrl` | string? | Foto de perfil da barbearia (única personalização visual por enquanto) |
| `endereco` | string | Texto livre; exibido na página e na lista pública (feature 21) |
| `bairro` / `cidade` | string | Exibidos na lista pública e usados na busca |
| `latitude` / `longitude` | number? | Coordenadas públicas informadas pelo dono na gestão (feature 21), para ordenar a lista por proximidade e abrir o mapa (OpenStreetMap). Nulas = sem localização: aparece depois das com distância. Regras validam faixa (-90..90 / -180..180) e exigem as duas juntas ou as duas nulas |
| `telefone` | string | |
| `funcionamento` | map? | Intervalos de atendimento por dia da semana (features 22/24, modelo do Google): chave `"1"`–`"7"` (segunda a domingo), valor lista de `{inicio, fim}` em minutos desde a meia-noite — um ou mais intervalos por dia, sem conceito de pausa (almoço = buraco entre intervalos); dia ausente/vazio = fechado. Ausente no documento = padrão seg a sex 9h–12h/13h–19h, sábado 8h–16h, domingo fechado. Documento antigo no formato abre/pausa/volta/fecha é convertido na leitura. Leitura pública, escrita só do dono |
| `excecoesHorario` | map? | Exceções por data `aaaa-mm-dd` (feature 22): `{tipo: fechado\|especial\|aberto, intervalos, motivo}`. Feriado fechado/aberto registra a decisão do dono; especial usa os intervalos daquele dia. Feriados nacionais vêm da BrasilAPI no app (cache local), não são gravados até o dono decidir; estadual/municipal é exceção manual |
| `statusAssinatura` | string | `teste`/`ativa` (+ legado `inadimplente`); estado efetivo (carência/bloqueada/cancelada) é derivado das datas no app. **Protegido nas regras**: dono não muda; só backend futuro (webhook) |
| `assinaturaAte` | timestamp? | Fim do teste (3 dias) ou do período pago. Protegido igual; nulo em legada/demo = liberada até o backend assumir |
| `assinaturaCancelada` | bool | Dono cancelou no app (sem fidelidade): único campo da assinatura que ele muda, só `false → true`; acesso até `assinaturaAte` |
| `donoUid` | string? | `uid` do dono que criou (feature 19); nulo nas demo/legadas. As regras usam para impedir vincular perfil à barbearia de outra pessoa |
| `slug` | string | Para o link compartilhável (ex.: `https://joaopteles.github.io/barber_app/#/b/barbearia-do-ze`; domínio próprio é placeholder futuro — `navalha.app` é de outra empresa, não usar). Único |
| `antecedenciaCancelamentoMin` | int | Antecedência mínima p/ cliente cancelar/remarcar, configurável pelo dono. Ex.: `120` = 2h |
| `ativa` | bool | Espelho rápido do status da assinatura para bloquear uso |
| `criadoEm` / `atualizadoEm` | Timestamp | |

### `membros/{membroId}`

Vínculo usuário ↔ barbearia com papel (dono/barbeiro). Cliente não precisa de membro.

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `usuarioId` | string | `uid` |
| `papel` | string | `dono` ou `barbeiro` |
| `comissaoPercentual` | number? | % de comissão do barbeiro (0–100, padrão 50), editável pelo dono na Gestão → Equipe (feature 23). Só o dono escreve; regras validam a faixa |
| `ativo` | bool | Desativar sem apagar histórico |
| `criadoEm` / `atualizadoEm` | Timestamp | |

### `servicos/{servicoId}`

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `nome` | string | Ex.: Corte, Barba, Combo |
| `descricao` | string? | |
| `duracaoMin` | int | Ex.: corte 30, barba 20, combo 50 |
| `precoCentavos` | int | Ex.: `4500` |
| `ativo` | bool | Serviço desativado some do agendamento, histórico fica |
| `criadoEm` / `atualizadoEm` | Timestamp | |

### `jornadas/{jornadaId}`

Horário de trabalho de um barbeiro num dia da semana. Um documento por barbeiro/dia; folga = sem documento ou `trabalha: false`. Exceções pontuais (feriado, férias) são evolução futura.

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `barbeiroId` | string | `uid` do barbeiro |
| `diaSemana` | int | 1 = segunda … 7 = domingo (padrão Dart `DateTime.weekday`) |
| `trabalha` | bool | |
| `intervalos` | lista | Intervalos de atendimento do dia `{inicio, fim}` em minutos desde 00:00 (ex.: 540 = 09:00), um ou mais por dia, sem pausa — almoço é o buraco entre intervalos. No app atual a jornada mora no documento do barbeiro (`jornada`, mapa dia → intervalos), editável na gestão; formato antigo abre/pausa/volta/fecha migra na leitura |
| `criadoEm` / `atualizadoEm` | Timestamp | |

Os horários livres são calculados: jornada do dia − agendamentos existentes − duração do serviço escolhido. Não existe coleção de "slots" gravada.

### `agendamentos/{agendamentoId}`

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `barbeiroId` | string | `uid` do barbeiro |
| `clienteUid` | string? | `uid` da conta do cliente se agendou logado (feature 19); nulo sem conta ou manual. Lista só do próprio cliente ou do dono da barbearia |
| `clienteNome` | string | Sempre gravado (manual ou não) |
| `clienteTelefone` | string | Para contato/lembrete |
| `clienteTelefoneDigitos` | string | Só dígitos do WhatsApp (feature 35): cliente logado com o mesmo número no perfil lista/vincula o agendamento sem conta/manual para ver o histórico e avaliar |
| `servicoId` | string | |
| `servicoNome` | string | Cópia no ato (serviço pode mudar de nome/preço depois) |
| `duracaoMin` | int | Cópia no ato |
| `precoCentavos` | int | Cópia no ato; pagamento é no local |
| `inicio` | Timestamp | |
| `fim` | Timestamp | `inicio + duracaoMin`, gravado para facilitar consulta de conflito |
| `status` | string | `confirmado`, `compareceu` (check-in), `concluido`, `falta`, `cancelado` (feature 17). Confirmado/compareceu ocupam o horário; falta/cancelado liberam. Só o dono marca compareceu/concluído/falta; cliente só cancela o próprio |
| `extras` | list | Serviços extras realizados na hora (feature 17): `{nome, preco, servicoId?}` — da lista de serviços ou avulso. Somam no valor do atendimento, na receita do dia e na comissão; falta/cancelado não geram valor. Nunca vão para `ocupacoes` |
| `origem` | string | `cliente` (app/link) ou `manual` (dono/barbeiro lançou) |
| `criadoEm` / `atualizadoEm` | Timestamp | |

Conflito de horário: antes de gravar, consultar agendamentos do barbeiro que ocupam o horário (`confirmado`/`compareceu`) com intervalo sobreposto. Histórico por cliente/barbeiro (feature 17) é calculado no app a partir dos agendamentos da barbearia — leitura só do dono (lista escopada nas regras); cliente só lista os próprios, nunca o histórico de outro. No Firestore isso é feito em transação na camada de dados (e, se um dia houver backend próprio/Cloud Functions, a validação definitiva mora lá).

### `ocupacoes/{agendamentoId}`

Espelho público do agendamento para calcular horários livres sem expor o cliente (feature 19, implementada). Mesmo id do agendamento; gravado na mesma escrita em lote ao agendar/cancelar e por backfill ao abrir o app logado. As regras conferem cada campo contra o agendamento real (`getAfter`), então ninguém inventa ocupação para bloquear horário alheio.

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `barbeiroId` | string | |
| `servicoId` | string | |
| `inicio` / `fim` | Timestamp | Iguais aos do agendamento |
| `status` | string | Igual ao do agendamento (inclusive `compareceu`/`concluido`/`falta`); falta/cancelado liberam o horário. Sem extras nem valores |

Sem `clienteNome`, `clienteTelefone` ou `clienteUid` — de propósito.

### `assinaturas/{assinaturaId}`

Assinatura da barbearia com o Rente. Uma ativa por barbearia; histórico fica.

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `plano` | string | Ex.: `basico` |
| `valorMensalCentavos` | int | A partir de `3990` (R$ 39,90), sobe por barbeiro adicional |
| `barbeirosInclusos` | int | Quantidade coberta pelo valor atual |
| `status` | string | `teste`, `ativa`, `inadimplente`, `cancelada` |
| `origemCobranca` | string | `loja` (Apple/Google) ou `link_web` (Pix/cartão). Gateway ainda não definido |
| `testeAte` | Timestamp? | Fim do período de teste grátis |
| `proximaCobrancaEm` | Timestamp? | |
| `criadoEm` / `atualizadoEm` | Timestamp | |

Regra de bloqueio: `status` fora de `teste`/`ativa` ⇒ barbearia bloqueada para novos agendamentos e gestão, **sem apagar dado nenhum**. Regularizou, volta tudo como estava (ver [monetizacao.md](monetizacao.md)).

### `avaliacoes/{agendamentoId}`

Avaliação pós-atendimento (feature 18, implementada). O id do documento é o `agendamentoId`: uma avaliação por agendamento, garantido também pelas regras (só `create`, sem `update`/`delete` — nem o dono edita/apaga avaliação de cliente). Leitura pública para as médias da página da barbearia; criação pelo cliente sem conta, validada contra o agendamento real (mesma barbearia/barbeiro/cliente, já terminado, não cancelado). Médias são calculadas no app a partir das avaliações; os campos legados `nota`/`avaliacoes` em `barbearias` e `nota` em `barbeiros` não são mais fonte de exibição.

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `barbeiroId` | string | Quem atendeu |
| `agendamentoId` | string | Igual ao id do documento |
| `clienteNome` | string | Cópia do agendamento |
| `notaBarbearia` | int | 1 a 5 |
| `notaBarbeiro` | int | 1 a 5 |
| `comentario` | string | Opcional, até 280 caracteres |
| `criadoEm` | Timestamp | |

### `lembretesPendentes/{agendamentoId}_{papel}_{tipo}`

Fila de lembretes (feature 13, implementada). Criada na mesma escrita do agendamento (cliente + dono, 1 dia e 2 horas antes, só momentos futuros) e marcada `cancelado` ao cancelar/remarcar. As regras validam cada documento contra o agendamento real (`getAfter`): horário de envio, destinatário e id determinístico conferem. Hoje quem dispara é a notificação local do aparelho (sem backend no Spark; navegador fechado na hora pode perder o lembrete, reagendado ao reabrir o app). A fila existe para a Cloud Function futura (Blaze) varrer `status == 'pendente' && enviarEm <= agora`, buscar o token em `tokensPush/{destinatarioUid}` e enviar via FCM marcando `enviado`.

| Campo | Tipo | Notas |
|---|---|---|
| `agendamentoId` | string | |
| `barbeariaId` / `barbeiroId` | string | |
| `papelDestinatario` | string | `cliente` ou `dono` |
| `destinatarioUid` | string? | Conta que recebe; nulo sem conta conhecida (cliente sem conta, barbearia demo sem dono) — servidor não tem para quem enviar, só o lembrete local cobre |
| `tipo` | string | `1d` ou `2h` |
| `enviarEm` | Timestamp | `inicio - 24h` ou `inicio - 2h`, conferido nas regras |
| `inicioAgendamento` | Timestamp | Cópia do início |
| `titulo` / `corpo` | string | Texto pronto da notificação, gravado na criação |
| `status` | string | `pendente`, `cancelado` ou `enviado` (este último, só a função futura) |

### `tokensPush/{uid}`

Token FCM do aparelho de um usuário logado (feature 13, implementada). Um documento por usuário, o token mais recente vence; só o próprio usuário lê/escreve (regras). Registrado ao ativar os lembretes com conta logada **e** chave VAPID configurada (`Env.fcmVapidKey`; gerar em console Firebase → Configurações do projeto → Cloud Messaging → Certificados push da Web, nos dois projetos). O service worker é `web/firebase-messaging-sw.js`, registrado com escopo próprio dentro da pasta do app (GitHub Pages é subpasta; o registro padrão do FCM na raiz do domínio não funciona aqui).

| Campo | Tipo | Notas |
|---|---|---|
| `uid` | string | Igual ao id do documento |
| `token` | string | Token FCM deste aparelho |
| `papel` | string | `cliente`, `dono` ou `barbeiro` |
| `barbeariaId` | string? | Barbearia do dono/barbeiro; nulo para cliente |
| `atualizadoEm` | Timestamp | |

### Futuras (não criar agora)

- `listaEspera` — cliente esperando vaga quando o dia está cheio.

## Regras do Firestore (referência)

Bloco de referência para o dia em que o projeto existir. **Revisar e testar no simulador de regras antes de publicar em produção** — isto é ponto de partida, não regra auditada.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function logado() {
      return request.auth != null;
    }

    function uid() {
      return request.auth.uid;
    }

    // Papel do usuário numa barbearia, via coleção membros.
    // membroId determinístico: "{barbeariaId}_{uid}".
    function membro(barbeariaId) {
      return get(/databases/$(database)/documents/membros/$(barbeariaId + '_' + uid())).data;
    }

    function ehMembro(barbeariaId) {
      return logado() &&
        exists(/databases/$(database)/documents/membros/$(barbeariaId + '_' + uid()));
    }

    function ehDono(barbeariaId) {
      return ehMembro(barbeariaId) && membro(barbeariaId).papel == 'dono';
    }

    // Perfil: cada um lê/edita o próprio.
    match /usuarios/{usuarioId} {
      allow read, write: if logado() && uid() == usuarioId;
    }

    // Barbearia: leitura pública (link compartilhável, vitrine),
    // escrita só do dono.
    match /barbearias/{barbeariaId} {
      allow read: if true;
      allow create: if logado() && request.resource.data.donoId == uid();
      allow update, delete: if ehDono(barbeariaId);
    }

    // Membros: dono gerencia; membro lê o próprio vínculo.
    match /membros/{membroId} {
      allow read: if logado() &&
        (resource.data.usuarioId == uid() || ehDono(resource.data.barbeariaId));
      allow write: if ehDono(request.resource.data.barbeariaId);
    }

    // Serviços e jornadas: leitura pública (cliente precisa ver
    // para agendar); escrita do dono. Barbeiro edita a própria jornada.
    match /servicos/{servicoId} {
      allow read: if true;
      allow write: if ehDono(request.resource.data.barbeariaId);
    }

    match /jornadas/{jornadaId} {
      allow read: if true;
      allow write: if ehDono(request.resource.data.barbeariaId) ||
        (logado() && request.resource.data.barbeiroId == uid() &&
         ehMembro(request.resource.data.barbeariaId));
    }

    // Agendamentos:
    // - cliente cria o próprio e lê/cancela os próprios;
    // - dono e barbeiro da barbearia leem a agenda e lançam manual;
    // - a antecedência de cancelamento é validada no app e,
    //   futuramente, em Cloud Function (regra sozinha fica frágil).
    match /agendamentos/{agendamentoId} {
      allow read: if logado() && (
        resource.data.clienteId == uid() ||
        ehMembro(resource.data.barbeariaId)
      );
      allow create: if logado() && (
        request.resource.data.clienteId == uid() ||
        ehMembro(request.resource.data.barbeariaId)
      );
      allow update: if logado() && (
        resource.data.clienteId == uid() ||
        ehMembro(resource.data.barbeariaId)
      );
      allow delete: if false; // cancela via status, nunca apaga
    }

    // Assinatura: dono lê; escrita só via backend/admin
    // (loja, gateway ou console). App nunca grava aqui direto.
    match /assinaturas/{assinaturaId} {
      allow read: if ehDono(resource.data.barbeariaId);
      allow write: if false;
    }
  }
}
```

Observações:

- Para a regra de `membros` funcionar com `get`/`exists`, o ID do documento de membro deve ser determinístico: `"{barbeariaId}_{uid}"`. Ajustar a coleção para isso na implementação.
- Leitura pública de `barbearias`/`servicos`/`jornadas` é o que permite o link compartilhável funcionar sem login. Não colocar dado sensível nessas coleções.
- `assinaturas` sem escrita pelo app é intencional: quem muda status é a cobrança (loja/gateway/backend), não o cliente do app.
