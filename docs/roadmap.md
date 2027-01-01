# Roadmap — Rente

Features em ordem, **uma por vez**, cada uma fechando com critério de aceite e teste. Não começar a próxima com a anterior pela metade.

Legenda: ✅ feito · 🔨 MVP atual (em construção) · ⏳ próximo · 💤 futuro

## MVP atual 🔨

Fundação + fluxo principal rodando com seed em memória (sem Firebase ainda).

> **Redesign aprovado em 28/12/2026** (protótipo clicável validado pelo João:
> "bem melhor") e portado para o app real: identidade grafite+dourado com
> Bebas Neue/Manrope e fotos; cliente entra pelo **link da barbearia**
> (`/b/<slug>`, ex. `/b/domcorte`) direto na página dela (capa, nota,
> endereço, aberto/fechado) → serviço → barbeiro ou "qualquer um" →
> horários livres → nome+WhatsApp sem cadastro pesado → confirmação
> (pagamento no local, adicionar ao calendário, remarcar/cancelar,
> lembrete 1d+2h). Dono: painel do dia (faturamento previsto, próximo
> cliente, agenda por barbeiro), aba Meu link (copiar/QR/estatísticas) e
> Gestão. Cadastro/login do dono funcionando com autenticação fake
> persistida no aparelho, atrás de `AuthRepository`, pronta para trocar
> pelo Firebase Auth quando as configs chegarem.

### 1. Fundação do projeto ✅
Base do template `joaopteles/base-project-flutter`, Clean Architecture por feature + Cubit, design system grafite+dourado, ambientes QA/prod via `--dart-define`, CI/CD GitHub Actions → GitHub Pages.

**Aceite:** app web abre em QA, `flutter analyze` e testes passam no CI, deploy no Pages funciona.

### 2. Seed e repositórios fake ✅
Barbearia de exemplo com serviços (corte 30 min, barba 20 min, combo 50 min), barbeiros com jornada e agendamentos de exemplo, atrás das interfaces de repositório.

**Aceite:** telas consomem só interfaces; trocar fake por Firestore depois não muda presentation/domain.

### 3. Fluxo de agendamento do cliente ✅
Serviço → barbeiro → horários livres (jornada − agendamentos − duração) → confirmação com resumo e "pagamento no local".

**Aceite:** não é possível escolher horário ocupado nem horário que estoura o fim da jornada/pausa; confirmação grava o agendamento (em memória) e ele some dos horários livres.

### 4. Agenda do dono/barbeiro ✅
Visão do dia por barbeiro, com agendamentos em ordem, serviço, cliente e status.

**Aceite:** agendamento feito no fluxo do cliente aparece na agenda; cancelar libera o horário.

### 5. PWA instalável ✅
Manifest, ícones e botão "Instalar app" estilo Santander (banner dispensável via `beforeinstallprompt`; instrução manual no iOS).

**Aceite:** Chrome oferece instalação; banner some após instalar/dispensar e não volta a cada visita.

## Próximas ⏳

### 6. Gestão da barbearia (dono) ✅
CRUD de serviços (nome, duração, preço), cadastro de barbeiros, jornada por barbeiro/dia, antecedência de cancelamento configurável.

**Aceite:** dono cria serviço e barbeiro novos e eles aparecem no fluxo do cliente sem reiniciar o app.

### 7. Cancelamento e remarcação pelo cliente ✅
Dentro da antecedência configurada pelo dono; fora dela, só falando com a barbearia.

**Aceite:** cancelar dentro do prazo libera o horário; fora do prazo, a ação é bloqueada com mensagem clara do motivo.

### 8. Agendamento manual ✅
Dono/barbeiro lança agendamento de cliente sem conta (nome + telefone). Aceita dia/horário passado (últimos 30 dias) para registrar atendimento já feito, para registro e contabilidade; conflito, jornada e pausa continuam valendo, e registro passado de hoje entra no faturamento/comissão do dia. Fluxo do cliente segue só com horários futuros.

**Aceite:** agendamento manual ocupa o horário igual ao do cliente e aparece na agenda com origem identificada.

### 9. Firebase Auth + Firestore ✅
Criar projetos QA/prod (passo a passo em [ambientes.md](ambientes.md)), login, repositórios Firestore substituindo os fake, regras de segurança publicadas e testadas.

**Aceite:** dois dispositivos veem a mesma agenda; usuário de uma barbearia não acessa dados de outra (teste de regra); QA e prod não se misturam.

### 10. Link compartilhável ✅
`slug` da barbearia gerando link direto para o agendamento, com botão de compartilhar/copiar.

**Aceite:** abrir o link sem login cai no fluxo daquela barbearia; link de barbearia inexistente mostra erro amigável.

### 11. Assinatura e bloqueio ✅ (cobrança real pendente de provedor)
**Entregue em 31/12/2026**, junto das features 26+27 e de exportação/exclusão (MVP): assinatura **sem fidelidade** — R$ 39,90/mês com 1 barbeiro + R$ 14,90/adicional (configurável em `AssinaturaConfig`), preço final na tela, **teste grátis de 3 dias** ao criar a barbearia, tela Plano Rente em Gestão → Ajustes com estado/datas, cancelar no app em dois toques sem multa, carência de 5 dias com aviso e **bloqueio brando** depois (sem agendamento novo; agenda em modo leitura e exportação liberadas; página pública só diz indisponível). Estado derivado das datas (`statusEfetivo`); campos protegidos nas regras — dono só cancela, prorrogar/ativar é do backend futuro.

**Pendente para cobrar de verdade:** provedor de pagamento com cobrança automática no cartão (Mercado Pago ou similar; nada de Pix nesta etapa) + webhook em Cloud Function (Blaze) que, ao confirmar o pagamento, prorroga `assinaturaAte` e libera o acesso. Botão assinar/pagar já preparado para o link externo; sem provedor, a tela avisa honestamente e nada é cobrado. Simular estados em QA pelo console Firebase (admin). Ver [monetizacao.md](monetizacao.md).

### 12. Resumo do dia e comissão ✅
Tela do dono: agendamentos do dia, faturamento previsto, comissão % por barbeiro.

**Aceite:** números batem com os agendamentos concluídos do dia; comissão usa o % cadastrado de cada barbeiro.

## Futuro 💤

### 13. Lembrete push (FCM) ✅ (com limitação sem backend)
Push 1 dia e 2 horas antes do horário, para cliente e barbeiro.

**Entregue em 30/12/2026:** cartão curto **Lembretes → Ativar** na confirmação do agendamento, em Meus agendamentos e no painel do dono (só quando há atendimento futuro). Ativar pede a permissão do navegador e agenda notificações locais no aparelho (1 dia e 2 horas antes, canceladas ao cancelar/remarcar; guardadas no navegador e reagendadas ao reabrir o app — se o momento já passou e o atendimento ainda não, o lembrete aparece ao abrir). Com conta logada e chave VAPID configurada, registra o token FCM em `tokensPush/{uid}` (service worker `web/firebase-messaging-sw.js` em escopo próprio dentro da pasta do app, para funcionar no GitHub Pages e não brigar com o SW do Flutter; mensagem em segundo plano e em primeiro plano já mostram notificação). Ao agendar, a fila `lembretesPendentes` é criada na mesma escrita (cliente + dono, id determinístico, validada nas regras contra o agendamento) e marcada `cancelado` ao cancelar/remarcar.

**Limitação honesta:** sem backend (Spark, sem Cloud Functions), quem dispara é o aparelho. Se o navegador estiver fechado na hora do lembrete, ele pode não disparar. Envio garantido com app fechado exige Blaze + Cloud Function agendada varrendo `lembretesPendentes` (`status == 'pendente' && enviarEm <= agora`), buscando o token em `tokensPush/{destinatarioUid}` e enviando via FCM — a fila e os tokens já nascem prontos para isso, e o aceite completo ("lembrete chega nos dois momentos") só fecha nessa etapa.

**Configuração concluída em 30/12/2026:** `firestore.rules` publicado nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`) e chaves VAPID geradas nos dois projetos e preenchidas em `Env._vapidQa`/`_vapidProd` (`lib/core/env.dart`), então o token FCM já é registrado para usuário logado que ativar os lembretes. Resta só a limitação acima: envio garantido com o app fechado exige Blaze + Cloud Function. No iPhone, notificação web exige o PWA instalado na tela de início (iOS 16.4+).

### 14. Sugestão de barbearias próximas com horários disponíveis (pós-MVP) 💤
Decisão do João em 31/12/2026: a **lista de espera saiu do roadmap** e entra no lugar esta sugestão, para depois do lançamento do MVP. Justificativa: lista de espera tem efeito pequeno sem push garantido (o aviso precisa chegar na hora em que vaga, e hoje o envio garantido com app fechado depende de Blaze + Cloud Function, feature 13); quem está com pressa para cortar não espera fila, procura outro lugar. Sugerir barbearias próximas **com horário livre** ataca a pressa de verdade e vira aquisição: cliente que não achou vaga numa barbearia descobre outra pelo app, e a barbearia nova ganha cliente sem pagar marketplace.

Reaproveita a lista por proximidade da feature 21 ("Perto de mim", distância no card): quando o dia/barbeiro escolhido está cheio — ou direto na lista, com filtro "com horário hoje/amanhã" — mostrar as barbearias próximas que têm horário disponível no período, com o próximo horário livre no card e caminho direto para agendar.

**Aceite:** cliente com pressa vê, a partir da lista por proximidade, quais barbearias perto dele têm horário livre hoje/amanhã e agenda sem sair do fluxo; barbearia sem horário no período não é sugerida como disponível.

### 15. Lojas (Android/iOS)
Builds assinados, assinatura via loja, publicação. White-label continua fora.

**Aceite:** app aprovado nas duas lojas com a mesma base de código do PWA.

### 16. Integração com Muse (assistente conversacional)
Cada pessoa usa o **próprio Muse** conectado ao Rente — ninguém entra no Muse de outra pessoa. O Rente expõe uma API/conector com autenticação por usuário e permissão por papel sobre o mesmo backend Firebase:

- **Cliente**, pelo Muse dele: "agenda um corte sábado de manhã na barbearia X", consultar/cancelar/remarcar os próprios agendamentos.
- **Dono/barbeiro**, pelo Muse dele: "como está minha agenda hoje?", "quanto entrou essa semana?", resumo do dia e comissão, sem abrir o app.

**Aceite:** Muse do cliente só enxerga os agendamentos dele; Muse do dono só enxerga a barbearia dele; agendamento feito por conversa ocupa o horário igual ao do app (mesma regra de conflito e de cancelamento). Depende da feature 9 (Firebase Auth + Firestore) e vira diferencial de venda da assinatura.

### 17. Check-in, serviço extra e histórico (balanceamento) ✅
Registrado a pedido do João em 28/12/2026 e implementado em 30/12/2026:

- **Check-in/conclusão/falta**: menu no card da agenda do dono marca
  **Compareceu**, **Concluir + extras** ou **Faltou**, com selo no card.
  Atendimento passado sem marcação aparece em **Sem marcação** (últimos
  30 dias) e pode ser marcado depois; corrigir uma marcação vale.
  Compareceu continua ocupando o horário; falta libera e não gera
  receita. Quem faltou não avalia o atendimento.
- **Serviço extra na hora**: ao concluir, extras da lista de serviços
  da barbearia ou valor avulso (nome + valor), somando no valor do
  atendimento, no faturamento do dia e na comissão do barbeiro
  (cabeçalho de cada barbeiro na agenda mostra receita e comissão).
- **Histórico por cliente**: tocar no cliente na agenda abre o
  histórico dele na barbearia — atendimentos passados/futuros,
  serviços e extras, concluídos, faltas, total gasto e última visita.
  Mesmo cliente por conta ou pelo mesmo WhatsApp cai no mesmo
  histórico (manual + com conta se juntam).
- **Histórico por barbeiro e balanceamento**: seção **Equipe na
  semana** na aba Hoje com atendimentos, receita, comissão e faltas
  por barbeiro (barra de carga relativa); tocar abre o histórico do
  barbeiro (semana, avaliações e atendimentos recentes). Também pelo
  ícone de histórico na Equipe da Gestão.
- **Privacidade**: histórico só na área do dono; nas regras, lista de
  agendamentos continua escopada (dono da barbearia ou o próprio
  cliente), status/extras só o dono altera e extras nunca vão para a
  coleção pública `ocupacoes`.

**Aceite:** marcar compareceu/faltou/concluído muda o status e o selo;
extra soma em receita/comissão; histórico do cliente lista passados e
faltas; cliente não acessa histórico alheio. As regras novas do
`firestore.rules` (status válido, extras limitados, avaliação barrada
para falta) precisam ser publicadas nos consoles QA (`navalha-qa`) e
produção (`navalha-prod-485b0`); até lá as regras atuais já permitem a
marcação pelo dono, porque ele já podia atualizar o agendamento.

## Fora do roadmap

Estoque, comanda/PDV, fiscal, clube de assinatura do cliente, marketplace e white-label nas lojas — ver [benchmark.md](benchmark.md).

### 18. Avaliação da barbearia e dos profissionais ✅
Pedido do João em 29/12/2026. Cliente avalia após o atendimento (botão **Avaliar** em Meus agendamentos/confirmação de agendamento passado): nota de 1 a 5 estrelas para a barbearia e para o barbeiro que atendeu, comentário opcional de até 280 caracteres. Uma avaliação por agendamento — depois de avaliar, a tela mostra a nota dada e não deixa duplicar (no Firestore, o id do documento é o `agendamentoId` e as regras só permitem criar, nunca editar/apagar, nem pelo dono). Página pública mostra a média da barbearia com a quantidade, a média de cada barbeiro na equipe e as avaliações recentes; sem avaliações, mostra "Sem avaliações ainda" em vez de nota inventada (as notas fixas do seed saíram; o demo tem avaliações de exemplo). Dono vê na Gestão a média geral, as médias por barbeiro e a lista recebida (nota, comentário, cliente, barbeiro, data).

**Aceite:** avaliar um atendimento passado grava uma única avaliação; médias da página pública e por barbeiro batem com as notas dadas; duplicar é bloqueado no app e nas regras. Regras publicadas nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`) em 30/12/2026.

### 19. Conta opcional do cliente ✅
Pedido do João em 30/12/2026: "acho melhor o cliente conseguir fazer login tb. Pode não fazer, mas acho interessante se ele quiser autenticar, pode também". Login do cliente é **opcional** — agendar sem conta (nome + WhatsApp) continua igual. Entrada em **Meus agendamentos** (cartão Entrar), na confirmação ("Salvar na minha conta") e no login do cliente: e-mail/senha ou Google, reusando o Firebase Auth. Perfil de cliente é separado (`users/{uid}` com `papel: cliente`, sem `barbeariaId`): não cai na gestão nem cria barbearia. Agendamento feito logado grava `clienteUid`; Meus agendamentos logado mostra os da conta (qualquer aparelho) unidos aos guardados no aparelho, sem duplicar. Ao logar num aparelho com agendamentos sem conta, os ids locais com o mesmo WhatsApp informado são vinculados à conta. Cancelar/remarcar/avaliar funcionam igual nos dois modos. No demo/fake há conta de cliente (`cliente@demo.com.br` / `rente123`) com os agendamentos "Você (demo)" vinculados.

Privacidade: agendamentos deixaram de ser listáveis por terceiros. Horários livres vêm da coleção pública `ocupacoes` (espelho sem nome/telefone/uid, validado nas regras contra o agendamento real); lista de agendamentos só do cliente dono (`clienteUid == uid`) ou do dono da barbearia; agendamento sem conta só é lido um a um pelo id guardado no aparelho (ids novos aleatórios). Com as regras novas publicadas (30/12/2026), o app roda em modo escopado; o fallback legado (lista pública) só existe para não liberar horário ocupado se as regras voltarem a negar a coleção `ocupacoes`, e o backfill das ocupações antigas acontece ao abrir o app logado (dono/cliente) ou com agendamentos locais.

**Aceite:** agendar sem conta continua; cliente logado agenda e vê em Meus agendamentos em outro aparelho; agendamento de outro cliente não aparece nem é listável; cliente não acessa gestão. Regras publicadas nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`) em 30/12/2026; o backfill das ocupações dos agendamentos antigos acontece ao abrir o app logado (dono/cliente) ou com agendamentos locais.

### 20. Esqueci a senha + ver senha digitada ✅
Pedido do João em 30/12/2026: "Adiciona no roadmap pra ter o fluxo de esqueci a senha. Um botão pra ver a senha digitada". Implementado no mesmo dia: campo de senha (login e cadastro, dono e cliente) ganhou o olho de mostrar/ocultar, padrão oculto. Na tela de login, o link **Esqueci a senha** abre um diálogo pedindo o e-mail (já preenchido com o que estiver no campo) e envia o e-mail de redefinição do Firebase Auth (`sendPasswordResetEmail`); a confirmação é curta e não revela se a conta existe ("Se houver conta com esse e-mail, enviamos o link de redefinição."). No modo demo/fake, avisa que a recuperação só funciona com o Firebase conectado.

**Aceite:** olho alterna a visibilidade da senha no login e no cadastro; esqueci a senha com e-mail válido chama o repositório e mostra a confirmação; e-mail inválido é barrado antes de enviar.

### 21. Lista de barbearias com busca e proximidade ✅
Pedido do João em 30/12/2026: na tela inicial, "Sou cliente" caía numa barbearia específica; ele quer listar todas as barbearias disponíveis, selecionar por proximidade e, se possível, um mapinha (notando que mapa pode exigir Google Cloud). Implementado no mesmo dia:

- **"Sou cliente" → lista de barbearias**: busca por nome/bairro/cidade/endereço (sem acento), card com capa/foto ou iniciais, nome, nota média com quantidade de avaliações e endereço/cidade. Tocar (ou **Agendar**) abre a página da barbearia; o fluxo pelo link `/b/<slug>` continua igual.
- **"Perto de mim"**: pede a localização ao navegador (Geolocation API, sem chave de API) e ordena pela distância aproximada em linha reta (haversine), mostrando `850 m`/`3,2 km` no card. Barbearia sem coordenadas continua na lista, depois das com distância. Permissão negada/sem suporte mostra aviso curto e mantém a lista.
- **Localização na gestão**: dono informa endereço, bairro, cidade e latitude/longitude na aba Gestão, com botão **Usar minha localização atual** para preencher as coordenadas pelo navegador sem digitar. Validação: as duas coordenadas juntas e dentro do mapa, ou as duas vazias.
- **Mapa sem Google Cloud/billing**: botão **Mapa** no card abre o OpenStreetMap no ponto da barbearia (ou busca pelo endereço), sem chave nem conta paga.
- **Privacidade**: a lista usa só dados públicos da barbearia (nome, foto, endereço, coordenadas, nota das avaliações públicas); nenhuma informação de cliente. Regras do Firestore validam endereço/coordenadas na criação/edição da barbearia — **publicar o `firestore.rules` atualizado nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`)**; até lá a validação nova não vale, mas lista e salvar localização já funcionam pelas regras atuais (`barbearias` sempre foi leitura pública e edição do dono).
- **Demo**: seed com 4 barbearias (Dom Corte e Studio Ouro em Juatuba, Barbearia Central em Mateus Leme, Corte Fino em Divinópolis sem coordenadas de propósito). Documentos demo antigos no Firestore sem coordenadas ganham as de exemplo no app (`_coordenadasDemo`), para a ordenação funcionar em QA/produção sem resemear; barbearia real usa só o que o dono cadastrar.

**Mapa embutido (decisão)**: não entrou agora. Embutir OpenStreetMap/Leaflet no Flutter web exigiria platform view + biblioteca/tiles de CDN dentro do app, com atribuição obrigatória e política de uso dos tiles públicos do OSM (não é CDN livre para app em produção); Google Maps embutido exige projeto no Google Cloud com billing/chave e restrições. O botão que abre o OSM entrega o mapa sem custo nem fragilidade. Reavaliar mapa embutido quando houver domínio próprio e volume: alternativas são Leaflet + provedor de tiles com plano (ex.: MapTiler/Stadia, chave com cota grátis), Google Maps com billing, ou mapa nativo nas lojas (feature 15).

**Aceite:** "Sou cliente" lista todas as barbearias; busca filtra; "Perto de mim" ordena por distância com km no card e sem-coordenadas por último; tocar abre a barbearia; dono salva endereço/coordenadas na gestão (inclusive pela localização atual) e a lista passa a ordenar por ela.

### 22. Horários de funcionamento, calendário e feriados ✅
Pedido do João em 30/12/2026: na gestão faltava controlar horário de abertura/fechamento, fechamento em feriado e afins, com um calendário já vindo com os feriados. Implementado: seção **Horários** na gestão (recolhível, com o resumo de hoje) com funcionamento por dia da semana — abre/fecha, pausa de almoço opcional e dia fechado — e calendário do mês navegável marcando feriado, dia fechado e horário especial; tocar num dia edita aquele dia (aberto no horário normal, fechado ou horário especial, com motivo). A grade do cliente e do agendamento manual é a interseção da jornada do barbeiro com o funcionamento da barbearia naquele dia: fora do horário, em dia fechado ou feriado fechado não há horário para escolher, e em dia de horário especial só dentro dele. Fechar um dia com agendamentos avisa quantos existem, sem cancelar nenhum automaticamente.

Feriados nacionais vêm da BrasilAPI (`https://brasilapi.com.br/api/feriados/v1/{ano}`, pública, sem chave), com cache local de 30 dias no aparelho; se a API falhar, o calendário continua funcionando sem as marcações. Nada fecha sozinho: feriado sem decisão aparece marcado e a gestão oferece **Fechar nos feriados** de uma vez (confirmando antes) ou decidir dia a dia, inclusive abrir num feriado. A BrasilAPI cobre só feriados nacionais; estadual/municipal o dono adiciona manualmente tocando no dia. Funcionamento e exceções moram no documento da barbearia (leitura pública, escrita só do dono); barbearia antiga sem os campos usa o funcionamento padrão (seg a sex 9h–12h e 13h–19h, sábado 8h–16h, domingo fechado), igual à jornada padrão.

**Aceite:** horário fora do funcionamento não é oferecido; dia fechado e feriado fechado sem horários; horário especial respeitado; feriado marcado a partir da API e decisão do dono preservada; falha da API não quebra o calendário. As regras novas do `firestore.rules` (validação de tamanho dos mapas de horários) precisam ser publicadas nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`); até lá as regras atuais já permitem a escrita pelo dono, porque funcionamento/exceções ficam no documento da barbearia.

### 23. Gestão de comissão + gestão em sub-abas ✅
Pedido do João em 30/12/2026: "Vi que vc definiu uma comissão para cada barbeiro. Seria bom fazer a gestão disso. E outra coisa, seria bom se a tela de gestão fosse mais otimizada. Está ficando cheia. Talvez dividir em outra aba".

- **Comissão editável por barbeiro**: campo **Comissão (%)** no modal de editar/adicionar barbeiro, validado de 0 a 100 (padrão 50% para barbeiro novo e para documento antigo sem o campo). Todos os cálculos usam o percentual cadastrado: resumo do dia e cabeçalho de cada barbeiro na agenda, **Equipe na semana** e histórico do barbeiro.
- **Comissões acumuladas**: cartão **Comissões** na sub-aba Equipe com alternância **Semana/Mês**, linha por barbeiro (receita · % · comissão) e total do período, para fechar o pagamento. O histórico do barbeiro ganhou também o resumo **Este mês** ao lado de **Esta semana**.
- **Gestão em sub-abas**: a aba Gestão deixou de ser uma tela cheia e virou chips **Equipe · Serviços · Horários · Avaliações · Ajustes**, uma seção por vez. Equipe traz barbeiros + comissões; Ajustes reúne Plano Rente, Localização, Cancelamento e Sair. Hoje e Meu link continuam iguais, e nenhuma funcionalidade foi perdida na reorganização.
- **Regras**: comissão só o dono escreve (criar/editar barbeiro já era só do dono) e as regras do Firestore agora validam `comissaoPercentual` entre 0 e 100 — **publicar o `firestore.rules` atualizado nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`)**; até lá a edição já funciona pelas regras atuais.

**Aceite:** editar a comissão muda resumo do dia, Equipe na semana, acumulados e histórico; percentual fora de 0–100 é barrado no modal; cada sub-aba mostra só a sua seção.

### 24. Horários em intervalos, como no Google ✅
Pedido do João em 30/12/2026: "Os horários de agendamento da barbearia ainda estão meio confusos. Não entendi a proposta de pausa e tudo mais. Poderia se inspirar no agendamento do Google por exemplo". Redesenhado no modelo do horário de funcionamento do Google: cada dia da semana tem um ou mais **intervalos** de atendimento (ex.: 09:00–12:00 e 13:00–19:00) ou está **fechado** (interruptor Fechado). Acabou o conceito de pausa — o almoço é o buraco entre dois intervalos. Botão **+ Adicionar intervalo**, **x** para remover e **Aplicar a outros dias** para copiar os intervalos de um dia para os escolhidos.

- **Jornada do barbeiro no mesmo padrão**: editar/adicionar barbeiro ganhou a seção **Jornada** com o mesmo editor de intervalos por dia da semana (antes a jornada era só o padrão, sem edição).
- **Calendário de exceções** continua, com a mesma linguagem: dia fechado ou intervalos especiais naquele dia (também com +/x), feriados marcados.
- **Migração**: documento gravado no formato antigo abre/pausa/volta/fecha é convertido para intervalos na leitura, sem perder nada; ao salvar, já grava como lista de `{inicio, fim}`. O formato gravado atual não mudou, então **não precisa republicar o `firestore.rules`**.
- Grade do cliente e agendamento manual respeitam os intervalos (interseção jornada × funcionamento, normalizada).

**Aceite:** dois intervalos geram grade com buraco no almoço; adicionar/remover intervalo, aplicar a outros dias e interruptor Fechado funcionam na tela; formato antigo migra sem perder horário; exceção com intervalos limita a grade àquele dia.

### 25. Horários da barbearia x horários do barbeiro ✅
Pedido do João em 30/12/2026: "eu ainda não gostei dos horários é porque eu não sei se aqueles horários são os horários que a pessoa vai estar trabalhando ou se é de abertura ou da barbearia ou do funcionário entendeu? Então acho que poderia ter os horários da barbearia e ter os horários específicos por barbeiro". Os dois conceitos já existiam (funcionamento e jornada); o problema era a tela não deixar óbvio. Correção de comunicação e navegação, sem mudar o modelo de intervalos:

- **Horários da barbearia**: a sub-aba da gestão virou **Horários da barbearia**, com "Barbearia hoje: ..." e o subtítulo "Quando a barbearia abre · feriados e dias fechados. Os horários de cada barbeiro ficam na Equipe."
- **Horários do barbeiro**: na Equipe, cada barbeiro mostra "Hoje: ..." e tem atalho de relógio que abre direto na seção **Horários de <nome>** ("Quando ele atende") do modal dele.
- **Relação entre os dois**: jornada com trecho fora do horário da barbearia mostra aviso na Equipe e no modal — esse trecho não aparece pra agendar, porque a grade do cliente continua sendo a interseção dos dois.

**Aceite:** dono distingue de relance onde edita a abertura da barbearia e onde edita quando cada barbeiro atende; jornada fora do funcionamento é avisada; grade do cliente inalterada.

## Melhorias vindas das reclamações dos concorrentes (31/12/2026)

Levantamento de reclamações reais de AppBarber, Top Salão, Trinks e
Booksy (Reclame Aqui e avaliações 1–2 estrelas nas lojas; detalhe e
fontes em [benchmark.md](benchmark.md)). O padrão que mais se repete
não é falta de feature: é **cobrança/cancelamento confuso, bloqueio
duro por atraso, suporte que não resolve, login que trava o cliente e
medo de perder a agenda/dados**. Os itens abaixo entram como
compromissos de produto, em ordem de prioridade. Esforço estimado:
P = dias, M = 1–2 semanas, L = mais que isso (inclui backend/pagamento).

### 26. Assinatura sem armadilha (junto da feature 11) ✅
A reclamação nº 1 dos quatro concorrentes é cobrança: renovação sem
aviso, reajuste silencioso, multa de fidelidade, cobrança após
cancelar, remover o cartão sem cancelar a assinatura e cancelamento
só por e-mail/suporte com prazo de dias. Regras do Rente ao lançar a
assinatura (feature 11):

- Preço final na tela, com imposto incluído e o valor por barbeiro
  explícito — nada de "+ impostos" sem alíquota nem preço escondido.
- Cancelar dentro do app, em poucos toques, sem falar com suporte,
  sem multa e sem fidelidade; acesso vale até o fim do período pago
  e a tela confirma a data em que para de cobrar.
- Aviso antes de renovar e antes de qualquer reajuste, com o valor
  novo; reajuste nunca silencioso.
- Remover cartão e cancelar assinatura são ações separadas e a tela
  diz isso em texto curto; cancelar encerra a recorrência de verdade
  (nada de token cobrando depois).
- Estorno simples nos primeiros 7 dias e recibo de cada cobrança no
  app/e-mail.

**Entregue em 31/12/2026** (com a feature 11): preço final com valor
por barbeiro na tela, cancelar no app sem multa/fidelidade com acesso
até o fim do período e confirmação com a data. Aviso de renovação/
reajuste, estorno e recibo dependem do provedor de pagamento futuro.

### 27. Bloqueio brando por inadimplência (junto da feature 11) ✅
Booksy/Top Salão têm reclamação de conta bloqueada integralmente com
1 dia de atraso — inclusive sem ver a própria agenda do dia. No Rente,
atraso nunca apaga nem sequestra a agenda:

- Carência de alguns dias após o vencimento, com aviso no app antes
  de qualquer restrição.
- Mesmo inadimplente, o dono continua **vendo** a agenda (modo
  leitura), exportando os dados e o cliente já marcado consegue ver/
  cancelar o próprio horário; só agendamento novo e gestão ficam
  restritos.
- Pagou (cartão automático confirmado pelo webhook), destrava na
  hora, sem esperar compensação de boleto para liberar a agenda.

**Entregue em 31/12/2026** (com a feature 11): carência de 5 dias com
aviso, depois só agendamento novo pausa — agenda em modo leitura,
exportação liberada e cliente já marcado vê/cancela o próprio horário.
Bloqueio total de leitura nunca acontece.

### 28. Exportar e importar os dados da barbearia — exportar ✅, importar pendente
Medo de perder base de clientes/histórico ao trocar de sistema é o
que prende barbearia em app ruim, e exportação costuma ser parcial
(só nome/telefone, sem histórico/comissão). Diferencial de confiança:

- Exportar em CSV/planilha, a qualquer momento e mesmo
  inadimplente: clientes (nome, WhatsApp), agendamentos futuros,
  histórico de atendimentos, comissões por período e avaliações.
- Importar clientes por CSV na implantação (migração de outro app ou
  da planilha), com prévia e deduplicação por WhatsApp.

**Exportação entregue em 31/12/2026** (obrigatória no MVP, decisão do
João): dono baixa CSV de clientes, agendamentos/histórico, comissões
do mês e avaliações em Gestão → Ajustes, mesmo inadimplente; cliente
baixa os próprios dados em Meus agendamentos. **Exclusão de conta**
também entregue: cliente exclui conta/dados (histórico anonimizado,
avaliações perdem o nome sem quebrar médias) e dono exclui barbearia
+ conta com confirmação forte (digitar EXCLUIR). Importar clientes
por CSV continua pendente.

### 29. Agenda do dia sempre acessível (queda/offline) — esforço M
Top Salão concentra reclamação de app fora do ar em dia cheio, sem
acesso à agenda nem cliente conseguindo agendar, e suporte sem
resposta. Mitigações no Rente:

- Cache local da agenda do dia/semana no aparelho do dono: sem
  internet ou com o backend fora, ele continua vendo quem vem hoje.
- Botão de imprimir/exportar a agenda do dia (plano B no papel).
- Mensagem de erro honesta quando algo falha (o que aconteceu e o
  que fazer), nunca tela em branco nem erro genérico.

**Aceite:** com a rede desligada, dono abre o painel e vê os
atendimentos de hoje já carregados; exportar o dia gera arquivo
legível.

### 30. Cliente agenda sem fricção de login — esforço P
Avaliações 1 estrela do AppBarber repetem: código SMS que nunca
chega, login em loop, e-mail de confirmação travando o agendamento,
cliente desistindo e voltando ao WhatsApp. O Rente já agenda sem
conta e sem baixar app (link/PWA); manter e reforçar:

- Nunca exigir conta, SMS ou confirmação de e-mail para agendar,
  cancelar ou remarcar pelo link.
- Sessão do cliente logado não desloga sozinha; recuperação de senha
  continua simples (feature 20).
- Agendar mais de um serviço no mesmo atendimento sem confusão
  (combo como serviço próprio já resolve o caso comum; avaliar
  seleção múltipla somando duração/preço se aparecer demanda).

**Aceite:** cliente novo agenda do link em menos de 1 minuto sem
criar conta; cliente logado não é deslogado entre visitas.

### 31. Lembrete que confirma, sem spam — esforço M/L
Reclamações dos dois lados: lembrete que não chega (falta) e
notificação duplicada/de marketing que não dá para desligar
(AppBarber). Evolução da feature 13:

- Envio garantido com app fechado (Blaze + Cloud Function, já
  desenhado na feature 13) e, no lembrete, ações de 1 toque:
  **Confirmar**, **Cancelar**, **Remarcar** — confirmação ativa reduz
  falta mais que aviso passivo.
- Preferências claras por pessoa: só lembrete do meu horário, sem
  marketing; nada de notificação duplicada do mesmo evento.
- Canal WhatsApp como opção do dono no futuro, com custo transparente
  por mensagem (concorrente cobra lembrete como adicional pago sem
  deixar claro) — nunca embutido escondido no plano.

**Aceite:** cliente confirma/cancela pelo lembrete e a agenda reflete
na hora; quem desligou marketing continua recebendo só o lembrete do
próprio horário, uma vez por momento (1 dia e 2 horas).

### 32. Suporte dentro do app — esforço P
"Suporte horrível/não resolve há meses" aparece em AppBarber, Trinks
e Top Salão; assistente automático que não entende o problema também
(Trinks). Sem prometer o que não dá:

- Ajuda contextual curta nas telas de gestão e botão **Falar com
  suporte** (WhatsApp/e-mail) dentro do app, já levando o contexto
  (barbearia, tela, erro) para não repetir a história.
- Status do serviço visível quando houver incidente, em vez de o
  dono descobrir pela reclamação do cliente.

**Aceite:** dono chega ao suporte humano em 2 toques de qualquer tela
da gestão, sem procurar contato fora do app.

### 33. Comissão e relatórios auditáveis — esforço M
Instabilidade que impede ver relatório de comissão e cobrança de
recorrência errada aparecem no Trinks; comissão é dinheiro do
barbeiro e precisa fechar sem discussão. O Rente já tem % editável e
acumulado semana/mês (feature 23); completar:

- Exportar fechamento de comissão por período (CSV/PDF) por barbeiro,
  com os atendimentos que compõem o valor.
- Histórico de alteração do percentual (quem mudou, quando, de
  quanto para quanto), para fechamento antigo não mudar de valor
  retroativamente sem registro.

**Aceite:** dono exporta o fechamento do mês e cada barbeiro confere
atendimento a atendimento; mudar o % hoje não altera fechamento já
exportado.

### 34. Proteção contra falta recorrente — esforço M/L
Falta é a dor nº 1 e concorrente vende "proteção contra faltas" e
bloqueio de cliente faltoso; cliente do Top Salão pediu sinal de
50% para não desmarcar. Avaliar, sem virar comanda/PDV:

- Sinal opcional configurável pelo dono (Pix) para agendar, abatido
  no atendimento, com regra de devolução clara em cancelamento no
  prazo — só se houver demanda real das primeiras barbearias, porque
  mexe com pagamento do cliente final.
- Aviso ao dono quando um WhatsApp já faltou X vezes, com opção de
  exigir confirmação manual daquele cliente (sem bloquear ninguém
  automaticamente).

**Aceite:** dono vê o histórico de faltas antes de confirmar cliente
recorrente faltoso; nenhum cliente é bloqueado sem decisão do dono.

### 35. Sem ExpansionTile + histórico do cliente pelo WhatsApp ✅
Pedido do João em 31/12/2026: "Só ajustaria pra não precisar de ter expansiontile. Não precisa na aba de horários. E outra coisa: o cliente não consegue ver os agendamentos passados, como ele vai avaliar a barbearia e o barbeiro?"

- **Sem ExpansionTile**: aba **Horários da barbearia** mostra o conteúdo direto (a seção já é uma aba própria) e os **Horários do barbeiro** no modal dele também vêm abertos. Não restou nenhum ExpansionTile no app.
- **Causa dos passados invisíveis**: agendamento manual do dono ou feito sem conta em outro aparelho não tem `clienteUid` nem id guardado no aparelho do cliente, então nunca entrava no cache escopado dele — não aparecia em **Anteriores** e não dava para avaliar. Passado feito neste aparelho (id local) ou logado já aparecia.
- **Buscar pelo WhatsApp**: em Meus agendamentos, cliente logado informa o WhatsApp usado ao agendar e os agendamentos sem conta com esse número são vinculados à conta (`clienteTelefoneDigitos` no agendamento x `telefoneDigitos` no perfil, conferido nas regras), aparecendo em **Anteriores** com **Avaliar atendimento** em destaque e aviso de quantos faltam avaliar. Ao logar com WhatsApp já informado neste aparelho, o vínculo é automático. Sem conta, a tela explica que entrar guarda o histórico para avaliar em qualquer aparelho.
- **Regras**: `firestore.rules` atualizado (listagem/vínculo pelo WhatsApp do perfil) — **publicar nos consoles QA (`navalha-qa`) e produção (`navalha-prod-485b0`)**. Agendamento antigo sem `clienteTelefoneDigitos` ganha o campo quando o dono abre o painel uma vez (backfill); até lá, o vínculo pelo WhatsApp não o encontra.

**Aceite:** aba de horários sem ExpansionTile; passado manual/sem conta aparece em Anteriores após buscar pelo WhatsApp logado e pode ser avaliado; sem conta neste aparelho e logado em outro aparelho o passado continua visível com Avaliar.

### 36. Analytics e Crashlytics (MVP)
Item de MVP aprovado pelo João em 31/12/2026; só registrado neste
pacote, sem implementar ainda.

- **Analytics no PWA**: funil de cadastro da barbearia e de
  agendamento do cliente (começou, escolheu serviço/barbeiro/
  horário, confirmou, abandonou onde), para saber onde as pessoas
  desistem. Sem dado pessoal nos eventos (nada de nome/WhatsApp).
- **Crashlytics**: completo nos apps das lojas (feature 15); na
  web é limitado — avaliar captura de erros JS/Flutter web
  equivalente enquanto o PWA for o canal principal.

**Aceite:** funil cadastro/agendamento visível com abandono por
etapa; crash de loja chega com stack trace; nenhum evento carrega
dado pessoal.

### 37. Home limpa + cadastro guiado + avaliação óbvia ✅
Feedback do João em 01/01/2027.

- **Home**: foto de fundo poluída saiu — cabeçalho fixo em
  gradiente grafite com a frase legível, e só o conteúdo abaixo
  rola (nada sobe por cima da frase). "Sou barbearia" virou
  **Sou barbeiro**, com subtítulo "Cadastrar minha barbearia"
  ("Gerenciar sua agenda" para quem já é dono).
- **Cadastro guiado (onboarding)** ao criar conta/barbearia, em
  4 passos: nome e **foto da barbearia** (a que o cliente vê na
  lista/página), **equipe** com os horários de cada barbeiro,
  **serviços** com nome, preço, duração e **foto do serviço**
  (`Servico.fotoUrl`, mostrada na página da barbearia e na
  escolha do serviço), resumo. Dá para pular; tudo editável
  depois em **Ajustes** (novo item **Nome e foto**, com refazer
  o cadastro guiado; equipe e serviços já tinham edição, serviço
  ganhou foto no modal). Foto do aparelho vira data URL
  redimensionada, igual à do barbeiro; URL também aceita.
  Sem mudança nas regras do Firestore (dono já escreve
  barbearia/serviço).
- **Avaliação óbvia**: atendimento terminado sem nota vai para o
  **topo de Meus agendamentos** ("Avalie seu atendimento" +
  **Avaliar agora**), fora de Anteriores; a **home** avisa no
  cartão Meus agendamentos quantos faltam avaliar; a **página da
  barbearia** mostra banner para avaliar quando o cliente tem
  atendimento pendente ali; confirmação de atendimento passado
  tem **Avaliar atendimento** em destaque. Depois de avaliar, o
  atendimento desce para Anteriores com a nota.

**Aceite:** frase da home fixa e legível rolando a tela; conta
nova de dono cai no cadastro guiado e sai com foto, equipe com
horários e serviços com foto; cliente com atendimento passado
vê onde avaliar sem caçar, na home, na barbearia e em Meus
agendamentos.
