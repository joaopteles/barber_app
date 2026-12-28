# Ambientes — QA e Produção

Dois ambientes: **QA** (teste, dados descartáveis) e **produção** (barbearias reais). A seleção é por `--dart-define`, sem arquivo de configuração commitado com chave.

> **Estado atual (28/12/2026): Firebase criado e plugado.** Projetos `navalha-qa` (QA) e `navalha-prod-485b0` (produção; `navalha-prod` já estava em uso), plano Spark, Auth e-mail/senha + Google e Firestore `southamerica-east1` ativados nos dois. Configs web ficam em `lib/core/env.dart` por ambiente (apiKey web identifica o projeto, não é segredo; dá para sobrescrever por `--dart-define`). `AuthRepositoryFirebase` e `RepositorioFirestore` são as implementações reais; fake/seed só entram se a inicialização falhar.
>
> **⚠️ Passo pendente: publicar `firestore.rules` nos dois projetos** (console → Firestore Database → Regras → colar o arquivo da raiz do repo → Publicar). O Firestore foi criado em modo produção, que nega tudo: sem publicar as regras, o Auth funciona, mas os dados caem para demonstração e a home mostra o aviso "Modo demonstração". Na primeira carga com regras publicadas e banco vazio, o app semeia a Dom Corte demo.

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

- GitHub Actions roda análise + testes a cada push/PR.
- Build web de **QA** publicado no GitHub Pages a partir da branch principal.
- Produção só com tag/release ou acionamento manual do workflow — nunca automático a cada push.
- As defines de cada ambiente vêm de **secrets/variables do GitHub Actions** (`QA_FIREBASE_API_KEY` etc.), injetadas no comando de build. Nada de chave em arquivo do repo.

## Regras práticas

- Dado de QA é descartável: pode apagar o banco inteiro sem cerimônia.
- Dado de produção nunca é copiado para QA sem anonimizar (nome/telefone de cliente real não vai para ambiente de teste).
- Se uma chave vazar ou um ambiente for comprometido, o outro não é afetado — é para isso que são projetos separados.
