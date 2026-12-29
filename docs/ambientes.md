# Ambientes — QA e Produção

Dois ambientes: **QA** (teste, dados descartáveis) e **produção** (barbearias reais). A seleção é por `--dart-define`, sem arquivo de configuração commitado com chave.

## URLs públicas (GitHub Pages)

| Ambiente | URL | Branch | Firebase |
|---|---|---|---|
| **Produção** | https://joaopteles.github.io/barber_app/ | `main` | `navalha-prod-485b0` |
| **QA** | https://joaopteles.github.io/barber_app/qa/ | `main` (publicado junto) | `navalha-qa` |

Os dois vivem no mesmo GitHub Pages: produção na raiz e QA na subpasta `/qa/` (build com `--base-href "/barber_app/qa/"` e `--dart-define=ENVIRONMENT=qa`). O deploy da `main` monta os dois builds e publica juntos, então o QA da URL reflete o código da `main`. Push na `develop` continua rodando testes e gerando o artifact `navalha-web-qa`, sem deploy, para nunca sobrescrever produção.

> **Estado atual (28/12/2026): Firebase criado e plugado.** Projetos `navalha-qa` (QA) e `navalha-prod-485b0` (produção; `navalha-prod` já estava em uso), plano Spark, Auth e-mail/senha + Google e Firestore `southamerica-east1` ativados nos dois. Configs web ficam em `lib/core/env.dart` por ambiente (apiKey web identifica o projeto, não é segredo; dá para sobrescrever por `--dart-define`). `AuthRepositoryFirebase` e `RepositorioFirestore` são as implementações reais; fake/seed só entram se a inicialização falhar.
>
> **Regras publicadas (28/12/2026):** `firestore.rules` já foi publicada nos dois projetos. Na primeira carga com banco vazio, o app semeia a Dom Corte demo. Se as regras forem alteradas no repo, republicar nos dois projetos pelo console.

## Como o app escolhe o ambiente

```bash
# QA
flutter run -d chrome --dart-define ENVIRONMENT=qa

# Produção
flutter run -d chrome --dart-define ENVIRONMENT=prod
```

- `ENVIRONMENT` aceita `qa` ou `prod`. Sem define, o padrão é `qa` (nunca produção por acidente).
- O ambiente aparece de forma discreta na tela de login/configurações em QA, para ninguém testar achando que é produção (e vice-versa).

## Variáveis via `--dart-define`

Todas as configurações do Firebase entram por define, por ambiente. Nenhuma chave é commitada no repositório.

| Variável | O que é |
|---|---|
| `ENVIRONMENT` | `qa` ou `prod` |
| `FIREBASE_API_KEY` | API key do app web no projeto Firebase do ambiente |
| `FIREBASE_AUTH_DOMAIN` | Domínio de autenticação (`<projeto>.firebaseapp.com`) |
| `FIREBASE_PROJECT_ID` | ID do projeto Firebase do ambiente |
| `FIREBASE_STORAGE_BUCKET` | Bucket do Storage (`<projeto>.appspot.com` ou `.firebasestorage.app`) |
| `FIREBASE_MESSAGING_SENDER_ID` | Sender ID (para FCM, futuro) |
| `FIREBASE_APP_ID` | App ID do app web registrado no projeto |

Exemplo completo (valores fictícios, só o formato):

```bash
flutter run -d chrome \
  --dart-define ENVIRONMENT=qa \
  --dart-define FIREBASE_API_KEY=<api-key-do-projeto-qa> \
  --dart-define FIREBASE_AUTH_DOMAIN=<projeto-qa>.firebaseapp.com \
  --dart-define FIREBASE_PROJECT_ID=<projeto-qa> \
  --dart-define FIREBASE_STORAGE_BUCKET=<projeto-qa>.appspot.com \
  --dart-define FIREBASE_MESSAGING_SENDER_ID=<sender-id-qa> \
  --dart-define FIREBASE_APP_ID=<app-id-qa>
```

Sem as defines do Firebase, o app usa os repositórios fake com seed em memória — é assim que o MVP roda hoje.

> Nota: a API key web do Firebase não é segredo no sentido clássico (ela identifica o projeto; quem protege os dados são as regras do Firestore e do Auth). Mesmo assim, ela não vai commitada: entra por define local e por secret do GitHub Actions, para cada ambiente apontar para o seu projeto sem editar código.

## Passo a passo: criar os projetos Firebase (quando for a hora)

Fazer **duas vezes**, uma para QA e uma para produção. Sugestão de nomes: `navalha-qa` e `navalha-prod` (o nome final do app pode mudar; o ID do projeto, uma vez criado, não muda).

1. Acessar [console.firebase.google.com](https://console.firebase.google.com) e criar o projeto (ex.: `navalha-qa`). Google Analytics é opcional; pode desligar.
2. Em **Authentication → Sign-in method**, ativar os provedores decididos (e-mail/senha no mínimo; Google é o próximo candidato). Decisão ainda não tomada — não ativar provedor "porque sim".
3. Em **Firestore Database**, criar o banco em **modo produção** (regras fechadas por padrão; as regras de referência estão em [modelo-de-dados.md](modelo-de-dados.md)). Escolher região `southamerica-east1` (São Paulo) para menor latência no Brasil.
4. Em **Configurações do projeto → Seus apps**, registrar um **app Web** (ícone `</>`), com apelido ex.: `navalha-web-qa`.
5. Copiar o objeto `firebaseConfig` que o console mostra e mapear para as defines da tabela acima:
   - `apiKey` → `FIREBASE_API_KEY`
   - `authDomain` → `FIREBASE_AUTH_DOMAIN`
   - `projectId` → `FIREBASE_PROJECT_ID`
   - `storageBucket` → `FIREBASE_STORAGE_BUCKET`
   - `messagingSenderId` → `FIREBASE_MESSAGING_SENDER_ID`
   - `appId` → `FIREBASE_APP_ID`
6. Publicar as regras do Firestore (bloco de referência em [modelo-de-dados.md](modelo-de-dados.md), revisado antes de ir para produção).
7. Repetir tudo para produção, com projeto separado. **Nunca** usar o projeto de produção para teste, nem o de QA para cliente real.

Quando formos para as lojas, cada projeto ganha também os apps Android/iOS registrados (com seus arquivos `google-services.json` / `GoogleService-Info.plist` por ambiente, fora do repositório ou via secret de CI). Isso é etapa futura; o MVP é web/PWA.

## CI/CD

Workflow `.github/workflows/deploy.yml` ("CI/CD Rente"), Flutter 3.38.5:

- Push em `main` ou `develop`: `flutter analyze --no-fatal-infos` + `flutter test` (job `testar`); se falhar, nada publica.
- Push na **`main`**: build de produção (`ENVIRONMENT=prod`, base-href `/barber_app/`) + build de QA (`ENVIRONMENT=qa`, base-href `/barber_app/qa/`), montados num site só (prod na raiz, QA em `qa/`) e publicados no GitHub Pages. URLs na tabela acima.
- Push na **`develop`**: testes + build QA como artifact `navalha-web-qa`, **sem deploy** — QA da URL só atualiza junto com o deploy da `main`, para um push de teste nunca derrubar produção.
- APK debug como artifact `navalha-apk-debug`, com o ambiente da branch.
- As configs web do Firebase de cada ambiente ficam em `lib/core/env.dart` (apiKey web não é segredo) e podem ser sobrescritas por `--dart-define`.

## Regras práticas

- Dado de QA é descartável: pode apagar o banco inteiro sem cerimônia.
- Dado de produção nunca é copiado para QA sem anonimizar (nome/telefone de cliente real não vai para ambiente de teste).
- Se uma chave vazar ou um ambiente for comprometido, o outro não é afetado — é para isso que são projetos separados.


## Nome Rente e identificadores legados

O app foi renomeado de Navalha para **Rente** em 29/12/2026. Os projetos Firebase mantêm os IDs antigos (`navalha-qa` e `navalha-prod-485b0`) — ID de projeto Firebase não pode ser renomeado. O domínio `userente.com.br` estava disponível na verificação de 29/12/2026, mas ainda não foi registrado nem configurado; os links públicos seguem no GitHub Pages.
