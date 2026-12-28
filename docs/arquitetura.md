# Arquitetura — Navalha

> Nome provisório. App de agendamento multi-barbearia (multi-tenant), em Flutter, baseado no template `joaopteles/base-project-flutter`.

## Visão geral

- **Cliente** agenda horário numa barbearia: escolhe serviço → barbeiro → horário → confirma.
- **Dono** gerencia a barbearia, cadastra serviços e adiciona barbeiros, cada um com agenda própria.
- **Barbeiro** vê e gerencia a própria agenda.
- Cliente paga **no local**. Quem paga o Navalha é a barbearia: mensalidade a partir de **R$ 39,90/mês**, subindo por barbeiro adicional (ver [monetizacao.md](monetizacao.md)). Assinatura inativa bloqueia o uso.
- Identidade visual única por enquanto (grafite + dourado, ver [design-system.md](design-system.md)). White-label por barbearia é futuro — no máximo, foto de perfil da barbearia.

## Stack

| Camada | Escolha | Estado |
|---|---|---|
| App | Flutter (web/PWA primeiro, lojas depois) | MVP |
| Estado | Cubit (`flutter_bloc`) | MVP |
| Backend | Firebase Auth + Cloud Firestore | **Planejado — sem projetos nem chaves ainda** |
| Dados no MVP | Seed em memória (fake) | MVP |
| Push | Firebase Cloud Messaging | Futuro |
| Cobrança | Assinatura das lojas e/ou link web (Pix/cartão) | Futuro, sem gateway definido |
| CI/CD | GitHub Actions → GitHub Pages | MVP |

Enquanto não houver projeto Firebase, o app roda com repositórios fake alimentados por seed em memória. As telas e os Cubits não sabem disso: eles dependem só das interfaces de repositório. Trocar fake por Firestore é trocar a implementação injetada, não reescrever feature.

## Clean Architecture por feature

Cada feature é uma pasta autossuficiente, com as três camadas dentro dela. Nada de pastas globais `domain/`, `data/`, `presentation/` misturando todas as features.

```
lib/
  main.dart
  app/
    app.dart                  # MaterialApp, tema, rotas
    di.dart                   # injeção de dependências (repositórios fake ou Firebase)
    environment.dart          # leitura dos --dart-define (qa/prod, chaves Firebase)
  core/
    theme/                    # design system (ver design-system.md)
    widgets/                  # componentes compartilhados
    utils/                    # formatadores, datas, validadores
    errors/                   # falhas e exceções comuns
  features/
    auth/
      domain/
        entities/
        repositories/         # interfaces
        usecases/
      data/
        models/               # DTOs (fromMap/toMap do Firestore)
        repositories/         # implementações (fake agora, Firestore depois)
        datasources/
      presentation/
        cubit/
        pages/
        widgets/
    barbearia/                # perfil, serviços, barbeiros, jornada
    agendamento/              # fluxo cliente + agenda do barbeiro/dono
    assinatura/               # plano, status, bloqueio por inadimplência
    pwa/                      # prompt de instalação
```

### Regras das camadas

- **domain**: entidades puras e interfaces de repositório. Não importa Flutter, não importa Firebase, não conhece JSON.
- **data**: implementa as interfaces do domain. Modelos com `fromMap`/`toMap`. É a única camada que fala com Firestore (quando existir) ou com o seed em memória (agora).
- **presentation**: Cubit + páginas + widgets. Cubit chama use case (ou repositório, em feature simples) e emite estados. Página não chama repositório direto.
- Dependência sempre de fora pra dentro: `presentation → domain ← data`. Domain não depende de ninguém.

### Cubit

- Um Cubit por tela/fluxo, estados imutáveis (`Equatable` ou sealed classes).
- Estado sempre cobre: inicial/carregando, sucesso com dados, erro com mensagem amigável.
- Sem lógica de negócio no widget; sem `BuildContext` dentro do Cubit.

## Multi-tenant

Toda barbearia é um tenant. Todo documento de negócio carrega `barbeariaId` (ver [modelo-de-dados.md](modelo-de-dados.md)) e toda consulta filtra por ele. As regras do Firestore (quando o backend existir) garantem o isolamento: usuário só lê/escreve dados da barbearia à qual pertence, conforme o papel (`dono`, `barbeiro`, `cliente`).

Cliente pode agendar em mais de uma barbearia; o vínculo cliente↔barbearia é por agendamento, não um cadastro fechado.

## Ambientes

QA e produção, separados por `--dart-define ENVIRONMENT=qa|prod` e, no futuro, por projetos Firebase distintos. Detalhes em [ambientes.md](ambientes.md).

## PWA

O app web é instalável (manifest + service worker do Flutter). Botão "Instalar app" no estilo Santander: banner/card discreto que aparece quando o navegador dispara `beforeinstallprompt`, some depois de instalado ou dispensado, e não volta a incomodar a cada visita. No iOS (sem `beforeinstallprompt`), mostrar instrução manual "Compartilhar → Adicionar à Tela de Início".

## O que NÃO entra

Fora de escopo, de propósito (ver [benchmark.md](benchmark.md)):

- Controle de estoque
- Comanda / PDV
- Emissão fiscal
- Clube de assinatura para o cliente final
- Marketplace de barbearias
- White-label nas lojas (um app por barbearia)

## Testes

- Unitários de Cubit e use cases (com repositórios fake).
- Widget tests das telas principais do fluxo de agendamento.
- Toda feature nova entra com teste do seu Cubit. Feature sem teste não fecha.
