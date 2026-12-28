# Design System — Navalha

Material 3, tema escuro como principal. Identidade única do produto (sem white-label por barbearia por enquanto; a barbearia aparece pela foto de perfil e pelo nome).

## Paleta

Grafite + dourado. Barba, navalha, couro: fundo escuro neutro, dourado só onde importa (ação principal, destaque, preço).

| Token | Hex | Uso |
|---|---|---|
| `background` | `#121212` | Fundo das telas |
| `surface` | `#1E1E1E` | Cards, sheets, app bar |
| `surfaceVariant` | `#2A2A2A` | Campos, chips, divisores fortes |
| `primary` (dourado) | `#C9A227` | Botão principal, seleção, ícones ativos |
| `onPrimary` | `#121212` | Texto/ícone sobre o dourado |
| `onBackground` / `onSurface` | `#F5F0E6` | Texto principal (branco quente) |
| `onSurfaceVariant` | `#A8A29A` | Texto secundário, legendas |
| `outline` | `#3A3A3A` | Bordas de card/campo |
| `error` | `#E5534B` | Erro, cancelamento |
| `success` | `#4CAF7D` | Confirmação, horário livre |

Regras:

- Dourado é acento, não fundo de tela. Se tudo é dourado, nada é.
- Nunca texto dourado sobre fundo claro nem branco sobre dourado (contraste). Sobre dourado, texto grafite.
- Tema claro não é prioridade no MVP; se entrar, deriva dos mesmos tokens.

## Tipografia

Redesign aprovado em 28/12/2026: **Bebas Neue** nos títulos (caixa alta, espaçada) e **Manrope** no corpo, via `google_fonts`, com fotos de barbearia (capa da página pública, avatar do barbeiro) e fallback em gradiente grafite/dourado. Escala:

| Estilo | Tamanho/peso | Uso |
|---|---|---|
| `headlineMedium` | 28 / 600 | Título de tela |
| `titleLarge` | 22 / 600 | Nome da barbearia, seção |
| `titleMedium` | 16 / 600 | Card, serviço, barbeiro |
| `bodyMedium` | 14 / 400 | Texto corrido |
| `bodySmall` | 12 / 400 | Legenda, duração, endereço |
| `labelLarge` | 14 / 600 | Botão |

Preço sempre em destaque: `titleMedium` dourado ou `bodyMedium` semibold, formato `R$ 45,00`.

## Forma e espaçamento

- Raio padrão: **16** (cards, botões, campos). Chips e avatar: círculo.
- Espaçamento em múltiplos de 4: 4, 8, 12, 16, 24, 32. Margem lateral da tela: 16 (mobile), 24 (web larga).
- Altura mínima de toque: 48.
- Elevação: preferir borda `outline` + `surface` a sombra pesada. Sombra só em sheet/modal.

## Componentes

Definidos uma vez em `lib/core/widgets/` e reusados. Tela não inventa botão próprio.

- **Botão primário**: fundo dourado, texto grafite, raio 16, altura 52. Um por tela, é a ação principal ("Confirmar agendamento").
- **Botão secundário**: contorno `outline`, texto `onSurface`, fundo transparente.
- **Card de serviço**: nome, duração (`30 min`), preço à direita. Selecionado: borda dourada.
- **Card de barbeiro**: avatar (foto ou iniciais), nome, próximo horário livre se houver.
- **Chip de horário**: grade de horários; livre = `surfaceVariant`, selecionado = dourado, ocupado/indisponível = desabilitado e riscado ou esmaecido, nunca clicável.
- **Campo de texto**: fundo `surfaceVariant`, borda `outline`, foco com borda dourada, erro com borda `error` + mensagem abaixo.
- **Banner instalar app (PWA)**: card `surface` com borda dourada fina, ícone do app, texto curto e botões "Instalar" / "Agora não". Estilo Santander: discreto, dispensável, não bloqueia o uso.
- **Estado vazio**: ícone grande `onSurfaceVariant`, título curto, texto de uma linha e, se fizer sentido, botão de ação. Nunca tela em branco.
- **Loading**: indicador dourado; em lista, skeleton se for simples. Nunca travar a tela sem feedback.

## Fluxo de agendamento (padrão visual)

Serviço → barbeiro → horários → confirmação. Indicador de passo simples no topo (ex.: "Passo 2 de 4" ou pontinhos), botão voltar sempre disponível, resumo do que já foi escolhido visível na confirmação (serviço, barbeiro, dia, hora, duração, preço, "pagamento no local").

## Acessibilidade

- Contraste mínimo AA para texto (a paleta acima já foi pensada pra isso no tema escuro).
- Área de toque ≥ 48, labels semânticos em ícones sem texto.
- Não depender só de cor: horário ocupado também aparece desabilitado/riscado; erro tem texto, não só borda vermelha.
