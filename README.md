# Rente

> Sua barbearia rente à pele.

App de **agendamento multi-barbearia** em Flutter. O cliente agenda (serviço → barbeiro → horário → confirmação) e paga no local; o dono gerencia a barbearia e adiciona barbeiros, cada um com agenda própria; a barbearia paga mensalidade a partir de **R$ 39,90/mês**, subindo por barbeiro adicional. Assinatura inativa bloqueia o uso, sem apagar dados.

Web/PWA primeiro, lojas depois. Design system Material 3 em grafite + dourado, Clean Architecture por feature + Cubit, base no template `joaopteles/base-project-flutter`.

## Estado atual

**MVP em construção, com dados fake.** Não existem projetos Firebase nem chaves ainda: o app roda com **seed em memória** (barbearia de exemplo, serviços corte 30 min / barba 20 min / combo 50 min, barbeiros com jornada) atrás das interfaces de repositório. Firebase Auth/Firestore estão planejados — o passo a passo de criação dos projetos está em [docs/ambientes.md](docs/ambientes.md) e o modelo de dados em [docs/modelo-de-dados.md](docs/modelo-de-dados.md). Cobrança (lojas e/ou link web Pix/cartão) também é futura, sem gateway definido.

## Como rodar

Pré-requisito: Flutter instalado (`flutter doctor` sem erro bloqueante).

```bash
flutter pub get

# QA (padrão se ENVIRONMENT não for passado)
flutter run -d chrome --dart-define ENVIRONMENT=qa

# Produção
flutter run -d chrome --dart-define ENVIRONMENT=prod
```

Sem as defines do Firebase, o app usa o seed em memória — é o modo atual. Quando os projetos Firebase existirem, as chaves entram por `--dart-define` por ambiente (`FIREBASE_API_KEY`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_PROJECT_ID`, `FIREBASE_STORAGE_BUCKET`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_APP_ID`); detalhes e exemplo completo em [docs/ambientes.md](docs/ambientes.md). Nenhuma chave é commitada no repositório.

Build web:

```bash
flutter build web --release --dart-define ENVIRONMENT=qa
```

## Testes

```bash
flutter analyze
flutter test
```

Toda feature entra com teste do seu Cubit (repositórios fake). Feature sem teste não fecha.

## CI/CD

GitHub Actions a cada push/PR: análise + testes. Build web de QA publicado no **GitHub Pages** a partir da branch principal. Produção só por tag/release ou acionamento manual do workflow. As defines de cada ambiente vêm de secrets/variables do GitHub Actions.

## Documentação

| Documento | Conteúdo |
|---|---|
| [docs/arquitetura.md](docs/arquitetura.md) | Clean Architecture por feature, Cubit, multi-tenant, PWA |
| [docs/design-system.md](docs/design-system.md) | Material 3 grafite + dourado, componentes, fluxo visual |
| [docs/ambientes.md](docs/ambientes.md) | QA/prod, dart-defines, passo a passo Firebase |
| [docs/modelo-de-dados.md](docs/modelo-de-dados.md) | Coleções Firestore, papéis, regras de referência |
| [docs/benchmark.md](docs/benchmark.md) | Top Salão, AppBarber, Booksy, Trinks: preços, o que copiar/evitar |
| [docs/roadmap.md](docs/roadmap.md) | Features em ordem, uma por vez, com critério de aceite |
| [docs/monetizacao.md](docs/monetizacao.md) | R$ 39,90+, teste grátis, bloqueio, lojas vs link web |

## Próximos passos

Na ordem do [roadmap](docs/roadmap.md): fechar o MVP (fluxo de agendamento, agenda, PWA instalável), gestão da barbearia pelo dono, cancelamento/remarcação com antecedência configurável, agendamento manual, e então Firebase Auth/Firestore substituindo o seed. Fora de escopo de propósito: estoque, comanda, fiscal, clube de assinatura, marketplace e white-label nas lojas.


## Nome e identificadores legados

O app se chama **Rente** (antes, provisoriamente, Navalha). Por limitação técnica, alguns identificadores internos mantêm o nome antigo e **não** devem ser renomeados sem migração: projetos Firebase `navalha-qa` (QA) e `navalha-prod-485b0` (produção), O `applicationId` Android virou `br.com.joaopedroteles.rente` (instalações antigas do APK contam como app novo) e as chaves locais viraram `rente_*` com leitura de fallback das chaves `navalha_*`. O domínio `userente.com.br` foi verificado como disponível em 29/12/2026, mas **ainda não foi registrado**; os links públicos continuam os do GitHub Pages.
