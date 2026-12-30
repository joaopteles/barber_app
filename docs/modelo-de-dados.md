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

### `barbearias/{barbeariaId}`

| Campo | Tipo | Notas |
|---|---|---|
| `nome` | string | |
| `descricao` | string? | |
| `fotoUrl` | string? | Foto de perfil da barbearia (única personalização visual por enquanto) |
| `endereco` | string | Texto livre no MVP |
| `telefone` | string | |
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
| `comissaoPercentual` | number? | % de comissão do barbeiro (ex.: `40`). Só para barbeiro |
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
| `inicioMin` | int | Minutos desde 00:00. Ex.: 540 = 09:00 |
| `fimMin` | int | Ex.: 1080 = 18:00 |
| `pausaInicioMin` | int? | Almoço, opcional |
| `pausaFimMin` | int? | |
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
| `servicoId` | string | |
| `servicoNome` | string | Cópia no ato (serviço pode mudar de nome/preço depois) |
| `duracaoMin` | int | Cópia no ato |
| `precoCentavos` | int | Cópia no ato; pagamento é no local |
| `inicio` | Timestamp | |
| `fim` | Timestamp | `inicio + duracaoMin`, gravado para facilitar consulta de conflito |
| `status` | string | `confirmado`, `cancelado`, `concluido`, `faltou` |
| `origem` | string | `cliente` (app/link) ou `manual` (dono/barbeiro lançou) |
| `criadoEm` / `atualizadoEm` | Timestamp | |

Conflito de horário: antes de gravar, consultar agendamentos do barbeiro com `status == confirmado` e intervalo sobreposto. No Firestore isso é feito em transação na camada de dados (e, se um dia houver backend próprio/Cloud Functions, a validação definitiva mora lá).

### `ocupacoes/{agendamentoId}`

Espelho público do agendamento para calcular horários livres sem expor o cliente (feature 19, implementada). Mesmo id do agendamento; gravado na mesma escrita em lote ao agendar/cancelar e por backfill ao abrir o app logado. As regras conferem cada campo contra o agendamento real (`getAfter`), então ninguém inventa ocupação para bloquear horário alheio.

| Campo | Tipo | Notas |
|---|---|---|
| `barbeariaId` | string | |
| `barbeiroId` | string | |
| `servicoId` | string | |
| `inicio` / `fim` | Timestamp | Iguais aos do agendamento |
| `status` | string | Igual ao do agendamento; cancelado libera o horário |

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

### Futuras (não criar agora)

- `listaEspera` — cliente esperando vaga quando o dia está cheio.
- Tokens de push por usuário (para lembrete FCM 1 dia + 2h antes).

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
