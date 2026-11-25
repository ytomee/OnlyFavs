OnlyFavs — implementação no Flutter e no OutSystems
Objetivo e ponto de partida
Trabalha no projeto OnlyFavs existente. A aplicação permite publicar fotografias e vídeos, ver o feed e interagir com posts. Cada conta tem um único perfil. Qualquer pessoa pode ser autora e compradora com a mesma conta. Um perfil público dá acesso gratuito às suas publicações. Um perfil protegido tem uma subscrição mensal que abre todas as suas publicações. O criador também pode vender uma publicação individual durante um mês ou reservá-la exclusivamente para subscritores. Todas as compras são simuladas e a renovação é manual.

O registo, o login e a sessão já existem. Usa a identidade e os serviços existentes. O trabalho começa no feed após o login. Respeita o visual dos mockups, as legendas em português de Portugal, a navegação Feed / Procurar / Publicar / Perfil e as convenções atuais do repositório. Usa inglês nos identificadores. Identifica primeiro os ecrãs, serviços, modelos, controllers e testes já ligados a dados reais. Completa cada fluxo no ponto onde já existe.

Implementa e testa o que estiver acessível no repositório. Se o módulo OutSystems só estiver disponível no Service Studio, entrega instruções executáveis por método e entidade, incluindo estruturas, filtros, transação, índices e respostas. Identifica expressamente o que requer publicação manual. Não apresentes um mock local como integração concluída.
Contratos já existentes
Base REST fornecida pelo proprietário: https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/rest. Os caminhos abaixo são relativos a essa base. Trata estas rotas e os nomes JSON como contratos de compatibilidade.
Contrato	Entrada e resultado a preservar
GET /Profile/Get?Id=7	Devolve {"ProfileInfo":{...},"Message":""}. Dentro de ProfileInfo usa Id, Name, Username, Biography, IsPublic, MonthlyPrice, DefaultPostPrice, PublicationCount, PhotoCount e VideoCount. Devolve ambos os preços guardados, mesmo num perfil público. Os três totais são calculados.
PUT /Profile/Update	Recebe SessionUserId, Id, Name, Username e Biography. Preservar Trim, os três campos obrigatórios, username único e biografia com até 500 caracteres. Profile.Bio do diagrama pode alimentar ProfileInfo.Biography.
PUT /Profile/UpdateAccess	No perfil público recebe {"SessionUserId":7,"Id":7,"IsPublic":true} e conserva os preços guardados. No protegido recebe também "MonthlyPrice":9.99 e "DefaultPostPrice":3.99. Validar ambos positivos e com até duas casas decimais e gravar preços e visibilidade juntos.
Resultado de UpdateAccess	200 com {"Success":true,"Message":""}, 400 para preços inválidos, 403 para tentativa de alterar outra conta e 404 para perfil inexistente. Os IDs do body são apenas dados do contrato. A identidade vem da credencial autenticada no servidor.
Partilha existente	ProfileService.shareLink constrói https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/SharedProfile?Id=7 com o ID real. O QR é gerado no Flutter. O botão de copiar usa o mesmo URL. A página Reactive Web SharedProfile admite visitantes anónimos.


Em perfis antigos, quando um preço estiver ausente ou a zero, o formulário sugere 9,99 € por mês ou 3,99 € por post, conforme o campo. São sugestões editáveis. Abrir o formulário ou guardar o modo público conserva os preços persistidos. Num perfil protegido antigo sem preço de venda válido, pede ao dono para guardar a configuração antes de iniciar compras dessa oferta.
Dicionário de dados
Um atributo por linha. PK significa chave primária, FK chave estrangeira e ? indica que o valor pode ficar por preencher. Usa o tipo de identificador efetivo da entidade de destino no OutSystems. Nos DTOs Flutter conserva os IDs compatíveis com a API atual. Montantes no servidor em Decimal com duas casas, datas em UTC e formato ISO 8601 na API. Os tamanhos de texto indicados, exceto o limite já definido para Biography, são propostas que podem ser adaptadas aos contratos existentes.
User — conta existente
Campos consumidos nesta entrega. A plataforma já gere a entidade e os seus restantes campos internos.
Id          PK
Name        Text
Username    Text
Email       Email ou Text
Is_Active   Boolean (usar o nome real do atributo de atividade da conta)
UserExtend — extensão existente da conta
Mantém o papel onde ele já está no diagrama. Profile e UserExtend partilham o ID de User. Cada uma tem no máximo uma linha por conta.
Id          PK + FK → User.Id, sem autonumeração
RoleId      FK → Roles.Id
CreatedOn   Date Time
UpdatedOn   Date Time
CreatedBy   FK → User.Id
UpdatedBy   FK → User.Id
IsActive    Boolean
Roles — entidade estática existente
Id          PK
Label       Text
Order       Integer
Is_Active   Boolean
Conservar os identificadores e registos do módulo. A possibilidade de publicar ou subscrever decorre das regras da aplicação e está disponível à conta comum.
Profile — perfil e preços do criador
Id                 PK + FK → User.Id, sem autonumeração
Bio                Text (500), exposto na API como Biography
AvatarContent      Binary Data ?
CoverContent       Binary Data ?
IsPublic           Boolean
IsVerified         Boolean
MonthlyPrice       Decimal (10,2), positivo para perfil protegido
DefaultPostPrice   Decimal (10,2), positivo para perfil protegido
CreatedOn          Date Time
UpdatedOn          Date Time
CreatedBy          FK → User.Id
UpdatedBy          FK → User.Id
IsActive           Boolean
Se a entidade física já usar Biography, conserva essa coluna. Usa uma única biografia. Nome e username vêm de User. O preço por defeito é copiado para o formulário ao criar um post. Alterá-lo não reescreve publicações anteriores. Reutiliza o armazenamento de imagem do projeto se já existir e conserva a distinção entre avatar e capa. Se o projeto ainda não suporta editar a capa, usa a imagem de capa existente ou o fallback do mockup.
Post — publicação e condições de venda
Id                        PK
UserId                    FK → User.Id, autor com Profile.Id igual a UserId
Title                     Text (150)
Description               Text (4000)
AllowIndividualPurchase   Boolean
IndividualPrice           Decimal (10,2) ?, positivo se vendido individualmente
CreatedOn                 Date Time
UpdatedOn                 Date Time
CreatedBy                 FK → User.Id
UpdatedBy                 FK → User.Id
IsActive                  Boolean
Publicações de perfis públicos são gratuitas. Num perfil protegido, AllowIndividualPurchase = False significa «Apenas subscritores». Com True pode comprar-se o post em separado pelo seu próprio IndividualPrice. Todos os posts ativos do criador estão incluídos na subscrição, também os publicados durante a validade.
PostMedia — fotografias e vídeos
Id               PK
PostId           FK → Post.Id
MediaTypeId      FK → MediaType.Id
Content          Binary Data, original
MimeType         Text (100)
PreviewContent   Binary Data ?, miniatura segura para conteúdo reservado
Position         Integer, 1 a 5
CreatedOn        Date Time
UpdatedOn        Date Time
CreatedBy        FK → User.Id
UpdatedBy        FK → User.Id
IsActive         Boolean
Até cinco anexos ativos por post. Garantir uma posição por anexo ativo e ordenar por Position. Se o motor não suportar um índice único filtrado por atividade, usar cinco posições únicas por post e reutilizar o registo da posição numa substituição. O cliente recebe a miniatura reservada ou um placeholder. O original só é enviado após validação do acesso.
MediaType — entidade estática
Id          PK
Label       Text
Order       Integer
Is_Active   Boolean
Dois valores funcionais: fotografia (Image) e vídeo (Video). Reutilizar os IDs já publicados.
PostLike — gostos nas publicações
Id          PK
PostId      FK → Post.Id
UserId      FK → User.Id
CreatedOn   Date Time
UpdatedOn   Date Time
CreatedBy   FK → User.Id
UpdatedBy   FK → User.Id
IsActive    Boolean
Índice único em (PostId, UserId). Colocar ou retirar um gosto define o estado desejado e cria, ativa ou desativa a mesma linha. Contar apenas linhas ativas.
PostComment — comentários e respostas
Id                PK
PostId            FK → Post.Id
UserId            FK → User.Id
ParentCommentId   FK → PostComment.Id ?, vazio no comentário principal
ClientKey         Text (36), UUID único
Content           Text (2000)
CreatedOn         Date Time
UpdatedOn         Date Time
CreatedBy         FK → User.Id
UpdatedBy         FK → User.Id
IsActive          Boolean
Validar que o pai pertence ao mesmo post e mantê-lo fixo nas edições. O ClientKey acompanha o comentário desde a criação no dispositivo até ao servidor. Reenviar a mesma criação devolve o resultado já gravado para o mesmo autor e post. O autor pode editar e remover o seu comentário. Ocultar o texto removido e preservar as respostas que continuam visíveis.
CommentLike — gosto junto de «Responder» no mockup
Id          PK
CommentId   FK → PostComment.Id
UserId      FK → User.Id
IsActive    Boolean
CreatedOn   Date Time
UpdatedOn   Date Time
Índice único em (CommentId, UserId). Aplica-se tanto a comentários como a respostas, que usam PostComment. Calcular o total a partir das linhas ativas.
Block — bloqueio entre contas
Id              PK
UserId          FK → User.Id, quem bloqueou
BlockedUserId   FK → User.Id, quem foi bloqueado
CreatedOn       Date Time
UpdatedOn       Date Time
CreatedBy       FK → User.Id
UpdatedBy       FK → User.Id
IsActive        Boolean
Índice único em (UserId, BlockedUserId). Impedir autobloqueio. Para verificar o acesso procurar um bloqueio ativo em qualquer dos sentidos. Desbloquear desativa apenas a linha criada por quem pediu o desbloqueio.
Purchase — subscrição ou compra de um post
Id                    PK
BuyerUserId           FK → User.Id
SubscribedProfileId   FK → Profile.Id ?, exclusivo de PurchasedPostId
PurchasedPostId       FK → Post.Id ?, exclusivo de SubscribedProfileId
PaymentStatusId       FK → PaymentStatus.Id
Amount                Decimal (10,2), em EUR, preço apresentado nesta tentativa
Reference             Text (36), UUID único por tentativa
CreatedOn             Date Time
ProcessedOn           Date Time ?, preenchido ao aprovar ou recusar
StartsAt              Date Time ?, preenchido se aprovado
EndsAt                Date Time ?, limite exclusivo, preenchido se aprovado
Preencher exatamente um destino. Ambos vazios ou ambos preenchidos são inválidos. Verificar na ação de escrita e, onde possível, por restrição da base de dados. Índices de consulta por (BuyerUserId, SubscribedProfileId, PaymentStatusId, EndsAt) e (BuyerUserId, PurchasedPostId, PaymentStatusId, EndsAt). Uma nova tentativa tem a sua própria referência. O reenvio técnico da mesma tentativa conserva a referência.
PaymentStatus — entidade estática
Id          PK
Label       Text
Order       Integer
Is_Active   Boolean
Registos necessários: Pending, Approved e Declined. «Ativo» e «Expirado» são calculados a partir da aprovação e das datas. Um pagamento aprovado continua a constar como aprovado depois de terminar o acesso.
CachedPost — SQLite do telemóvel
Id              PK local
OwnerUserId     ID remoto de User, dono desta cache
ServerPostId    ID remoto de Post
AuthorUserId    ID remoto de User
AuthorName      Text
Title           Text
Description     Text ?, texto autorizado na última sincronização
PublishedOn     Date Time
AccessKind      Text, Owner / Public / Subscribed / Purchased
AccessEndsAt    Date Time ?, obrigatório para direitos pagos
IsLikedByMe     Boolean
LikeCount       Integer
CommentCount    Integer
CachedOn        Date Time
Único em (OwnerUserId, ServerPostId). Manter até cinco publicações autorizadas por conta, com texto e informação básica. Carregar fotografias e vídeos quando houver ligação.
CachedComment — SQLite do telemóvel
Id                      PK local
CachedPostId            FK local → CachedPost.Id
ServerCommentId         ID remoto de PostComment
ParentServerCommentId   ID remoto de PostComment ?
ClientKey               Text (36), chave estável do comentário remoto
AuthorUserId            ID remoto de User
AuthorName              Text
Content                 Text
IsLikedByMe             Boolean
LikeCount               Integer
CreatedOn               Date Time
Único em (CachedPostId, ServerCommentId). Guardar os comentários recentes autorizados. Ao remover o CachedPost, remover os respetivos CachedComment. Comentários locais ainda por enviar vêm de PendingAction e aparecem como pendentes.
PendingAction — SQLite do telemóvel
Id                 PK local crescente, define a ordem de envio
OwnerUserId        ID remoto de User, autor da operação
ServerPostId       ID remoto de Post
ClientKey          Text (36), UUID único da operação
ActionKind         Text, SetPostLike / SetCommentLike / AddComment
DesiredLike        Boolean ?, requerido para colocar ou retirar um gosto
CommentText        Text ?, requerido para AddComment
ParentCommentKey   Text (36) ?, preenchido ao responder
TargetCommentKey   Text (36) ?, comentário alvo de SetCommentLike
SyncStatus         Text, Pending / Failed
CreatedOn          Date Time
Ao adicionar comentário ou resposta, o próprio ClientKey identifica também o novo comentário. O pai/objeto alvo pode ser um comentário pendente criado nesta conta. Enviar o pai primeiro. Guardar o ID remoto do post na fila permite concluir a sincronização mesmo se a publicação já saiu do limite de cinco.
Compra e acesso
1. GetPostAccess(PostId) obtém a identidade na sessão autenticada. Para SharedProfile anónimo, a identidade é a de visitante. Post, autor ou perfil inativo, ou bloqueio ativo em qualquer sentido, devolve Unavailable. Depois testar autoria (Owner), perfil público (Public), subscrição válida do autor (Subscribed) e compra válida deste post (Purchased). Em qualquer outro caso devolver Locked.
2. Um direito é válido com PaymentStatus = Approved e StartsAt ≤ agora < EndsAt. Usa o instante do servidor. Com dois direitos válidos, o fim efetivo do acesso pago é o mais distante. A expiração de um deles não interrompe o outro. Tornar um perfil público dá acesso imediato. Ao voltar a privado, reavaliar os direitos ativos.
3. Na lista do feed avalia direitos por lote. Partilha a regra de decisão com detalhe, perfil, downloads de anexos e interações. Para Locked entrega apenas nome do autor, título, miniatura reservada ou placeholder e ofertas permitidas. Para Unavailable oculta o cartão. AllowIndividualPurchase controla vendas futuras. Uma compra já aprovada mantém a validade mesmo se o criador desativar essa opção ou alterar o preço.
4. A compra começa no servidor. Obter o comprador pela sessão, verificar criador/conteúdo ativos, bloqueios, perfil protegido, oferta válida e comprador diferente do autor. Uma compra individual exige autorização de venda do post. Usar o preço atual do servidor e apresentar o montante confirmado ao utilizador. Se a oferta mudar antes da decisão, pedir nova confirmação quando o montante ou a disponibilidade mudar.
5. Ao concluir o simulador, revalidar elegibilidade. Persistir estado e datas numa única transação. Approved define ProcessedOn, StartsAt e EndsAt. Declined define ProcessedOn e conserva as datas de acesso vazias. Somar um mês civil, ajustando para o último dia do mês de destino se necessário. A 31 de janeiro, por exemplo, o prazo termina no último dia de fevereiro à mesma hora UTC.
6. Repetir a mesma referência para o mesmo comprador e alvo devolve o resultado existente. Um duplo toque, timeout ou decisão repetida não cria um segundo período. Serializar confirmações concorrentes do mesmo comprador/destino e verificar se já tem esse direito válido. Nova tentativa após recusa ou renovação manual após expirar usa referência nova. Pagamentos, renovação e abertura de novo acesso exigem ligação ao servidor.
7. Exemplo: Maria compra o post 45 da Leonor. Só o 45 fica disponível pela compra. Se também subscrever a Leonor, esse segundo registo dá acesso a todos os posts ativos dela durante a subscrição. Nenhum destes registos deve ser replicado por anexo ou por publicação futura.
Ecrãs e trabalho a completar
Boas-vindas, Iniciar sessão e Criar conta já estão tratados. A repetição da arte de boas-vindas na prancha é uma referência visual. «Requisitos organizados» e «Elementos de interface» são documentação do mockup.
Ecrã	Dados, interface e comportamento
O teu feed	Carregar posts ativos por ordem cronológica inversa, com autor, avatar, pré-visualização, gostos e comentários. Separadores geral e Subscrições. O segundo mostra publicações de criadores com subscrição válida. Uma compra individual aparece em «Os meus acessos». Resolver cada cartão como aberto, reservado ou indisponível. Abrir publicação, criador e definições.
Publicação	Para um post aberto, mostrar título, descrição, autor, galeria ordenada de fotos e vídeos, posição, gostos e comentários. O menu do autor permite editar e eliminar a sua publicação. Validar autoria no servidor.
Comentários	Listar principais e respostas, ordenar de forma estável, mostrar nome, data e contagem. Permitir criar, responder, editar e remover os próprios e colocar/retirar o gosto de um comentário. Distinguir a resposta do autor do post quando aplicável. Ao escrever uma resposta mostrar o comentário de destino e permitir cancelar.
O meu perfil	Usar Profile.Get e consultar posts do utilizador. Mostrar avatar, capa, nome, username, bio, visibilidade e totais de publicações, fotografias e vídeos. Mostrar as ações Editar perfil, Partilhar e Configurar acesso e preços. Uma compra não altera estes totais.
Perfil do criador	Mostrar a apresentação, os totais e a grelha. Num perfil protegido mostrar preço mensal e ação Subscrever, ou validade se já houver subscrição. Um post comprado individualmente aparece aberto, mesmo com o restante perfil reservado. Aplicar a relação de bloqueio; expor bloquear/desbloquear na ação de perfil existente quando aplicável.
Conteúdo reservado	Mostrar apenas apresentação permitida, título e miniatura reservada. Oferecer «Comprar post» com IndividualPrice se o autor autorizou a venda em separado e «Subscrever perfil» com MonthlyPrice. Nos exclusivos de subscrição mostrar somente essa opção. Indicar um mês de validade e renovação manual.
O teu conteúdo	Depois de aprovar ou abrir um acesso ativo, voltar a pedir o detalhe. Mostrar os originais, motivo de acesso, data de fim efetiva e dias restantes, comentários e ligação a «Os meus acessos». Ao expirar, voltar a avaliar possíveis outros direitos e escolher o estado correto.
Nova publicação / editar publicação	Usar o mesmo formulário para criar ou editar as próprias publicações. Título, descrição, seleção de até cinco fotos/vídeos, remoção e ordenação dos anexos. Em perfil público ocultar venda. Em privado escolher «Apenas subscritores» ou «Subscrição + compra individual». Inicializar o preço do post novo com DefaultPostPrice. Ao editar carregar o IndividualPrice já guardado. Gravar publicação, anexos e posições de forma consistente e atualizar feed e contagens.
Editar perfil	Preencher pelo Profile.Get. Guardar Name, Username, Biography e as imagens selecionadas num pedido a Profile.Update, com Avatar e Banner opcionais. Preservar o texto e as imagens selecionadas se o pedido falhar. Atualizar avatar e cabeçalho após sucesso.
Acesso e preços	Abre o formulário a partir de «Configurar acesso e preços» no próprio perfil. Usa Profile.UpdateAccess. Público oculta os preços. Protegido mostra os dois valores editáveis e exige ambos válidos. Aceitar vírgula na interface portuguesa e serializar números JSON. Mostrar erros do servidor por campo quando possível.
Pagamento simulado — post	Mostrar post, preço confirmado e acesso individual por um mês. Apresentar campos demonstrativos de nome, número de teste, validade e CVC e ações de aprovar/recusar. Apenas dados de demonstração em memória no Flutter. Enviar ao backend apenas referência, alvo e decisão do simulador, nunca dados de cartão.
Pagamento simulado — subscrição	Reutilizar o mesmo formulário. Apresentar o criador, MonthlyPrice, um mês de acesso às publicações e renovação manual. O destino é o perfil do criador.
Pagamento aprovado	Mostrar montante, data, validade e referência devolvidos pelo servidor. «Ver conteúdo» abre o alvo correto. «Consultar os meus acessos» reflete imediatamente a aprovação.
Pagamento recusado	Mostrar a recusa e as ações «Tentar novamente» e «Voltar ao conteúdo». Repetir de forma explícita cria nova tentativa. Ao falhar a rede antes de receber confirmação, recuperar a mesma referência antes de oferecer nova compra.
Os meus acessos	Dois separadores, Ativos e Histórico. Em Ativos, compras e subscrições aprovadas ainda válidas, com destino, montante, prazo e botão para perfil/post. No Histórico, tentativas concluídas com estado e validade, distinguindo recusada e expirada. Permitir renovação manual de um direito expirado se a oferta atual continuar à venda; apresentar o preço atual. O conteúdo removido aparece como indisponível, preservando o histórico.
Partilhar perfil	Mostrar nome, avatar e QR real do perfil apresentado. «Partilhar código QR» invoca a partilha do sistema com o QR. «Copiar ligação» copia o mesmo HTTPS criado pelo ProfileService.shareLink.
SharedProfile — web	Abrir diretamente a partir do QR, também sem sessão. Um perfil público mostra os dados públicos permitidos. Um perfil protegido mostra apresentação e mantém os originais e interações protegidos. ID inválido, inexistente ou perfil inativo mostra «Perfil indisponível».
Feed offline	Mostrar ligação indisponível, até cinco posts da conta e operações pendentes. Guardar só texto e dados básicos autorizados; fotografias e vídeos precisam de rede. Se o acesso pago expirou, ocultar texto privado, comentários e ações. Disponibilizar retorno ao feed online e revalidar na reconexão.
Definições	Mostrar conta, Editar perfil, email, campo para nova palavra-passe, Guardar dados da conta, estado da ligação/sincronização, acesso ao feed offline, compras e subscrições, e terminar sessão. Para alterar email/credencial, usar os mecanismos de conta e validações existentes, com confirmação de identidade quando o serviço o exigir. Não preencher o campo de nova palavra-passe com credenciais guardadas. Ao sair, isolar/limpar dados da conta e impedir que trabalho pendente seja enviado pela conta seguinte.


Estados transversais: carregamento inicial, listas vazias, erro com repetição, sem ligação, conteúdo reservado, acesso expirado e ações em curso. Uma falha de rede no pagamento fica com estado por confirmar até consultar a referência. Mostrar mensagens em PT-PT, reutilizar os componentes e as cores dos ecrãs existentes.
Operações para completar a API e o Flutter
Os nomes abaixo são propostas para funcionalidades ainda em falta. Procura primeiro operações equivalentes no módulo e nos serviços do cliente. Liga os fluxos aos nomes já publicados quando coincidirem. Usa a política de paginação existente ou uma ordenação estável por data e Id. Métodos de escrita usam o utilizador autenticado e preservam o contrato de sessão atual.
Área	Métodos propostos	Entrada e saída relevantes
Feed e perfil	GET /Posts/Feed e GET /Posts/ByProfile	Modo geral/subscrições, ou ProfileId, e paginação. Resumo com PostId, autor, título, preview permitida, AccessKind, AccessEndsAt opcional, CanBuyPost, CanSubscribe, preços elegíveis, contagens e IsLikedByMe. Obter acesso em lote.
Detalhe e media	GET /Posts/Detail e GET /Posts/Media	Por PostId ou MediaId. Resolver o post pai antes de servir um anexo. Detalhe bloqueado devolve representação reservada; o pedido do original requer acesso. Distinguir preview e original nas respostas.
Gravar publicação	POST /Posts/Create, PUT /Posts/Update, DELETE /Posts/Delete	Título, descrição, política de compra, preço quando aplicável e coleção ordenada de anexos. Validar máximo cinco no servidor. Carregar e validar anexos antes da publicação final; nenhuma publicação parcial visível se a gravação falhar.
Imagens de perfil	GET /Profile/Get, PUT /Profile/Update	Ler Avatar e Banner de ProfileInfo pelas permissões do perfil. Aceitar Avatar e Banner no mesmo pedido que os campos de texto e guardar numa só transação. Reutilizar o armazenamento de imagens existente e permitir edição apenas pelo titular.
Interações	PUT /Posts/SetLike, GET /Comments/List, POST /Comments/Create, PUT /Comments/Update, DELETE /Comments/Delete, PUT /Comments/SetLike	Para gostos enviar o booleano desejado. Criar comentário com PostId, Content, ClientKey e pai opcional. Devolver ID e ClientKey canónicos, autoria, data, contagens e estado do gosto. Para atualização/remoção confirmar o autor.
Bloqueios	PUT /Blocks/Set	Utilizador alvo e estado desejado. O autor da operação vem da sessão. Atualizar as vistas onde o alvo aparecia.
Checkout	POST /Purchases/Start, POST /Purchases/Confirm, GET /Purchases/ByReference	Começar com referência estável e exatamente um destino. Reutilizar a referência em reenvios. Devolver o destino da compra (perfil/post), Amount, Reference e PaymentStatus. Confirmar com referência e decisão simulada. Na aprovação incluir StartsAt e EndsAt. Consulta por referência restrita ao comprador.
Histórico	GET /Purchases/Mine	Separador e paginação. Obter comprador pela sessão. Devolver tipo de destino derivado das FKs, identificação do perfil/post, estado do pagamento, validade, preço histórico e elegibilidade para renovar ao preço atual.
Definições	Operação existente para editar conta, ou extensão de definições se faltar	Email e/ou nova palavra-passe por pedido autenticado, usando o fornecedor de conta. A resposta exclui a credencial; retirar dados sensíveis dos logs.


Sincronização e integridade
- Atualiza as cópias locais após uma leitura online bem-sucedida. Se o servidor indicar bloqueio, inatividade, eliminação ou perda de acesso, oculta e remove os dados privados e as cópias dos respetivos comentários. O modo offline só pode aplicar o último estado conhecido e o prazo já recebido do servidor.
- Mantém a fila por conta e envia por ordem. Sincroniza só operações cujo OwnerUserId corresponda à sessão atual. As respostas esperam pelo comentário-pai e os gostos em comentários locais esperam pela criação destes. Reconcilia dados locais e contagens com a resposta canónica sem duplicar a interação na interface.
- Se o acesso terminou, o comentário-pai deixou de aceitar respostas ou o alvo foi removido, marca a operação como falhada e mostra o motivo disponível. Falha transitória de rede mantém a operação pendente. O contador de pendentes resulta da fila.
- Faz migração incremental das entidades já existentes. Preserva IDs, anexos, autores, auditoria e atividade. Antes de aplicar índices únicos, concilia duplicados; antes de tornar obrigatórios campos novos, preenche comentários antigos com ClientKeys únicos e estabelece posições válidas para anexos existentes. Sinaliza dados que exigem decisão do proprietário.
- O destino funcional de SubscriptionPlan e Subscription é Purchase, com dados de preço do perfil/post. Uma subscrição antiga só pode ser ligada ao perfil quando o criador é conhecido. Preservar datas originais e montante histórico quando comprovado. Não inferir um criador pelo preço/CreatedBy nem inventar que uma cobrança foi aprovada. Preservar linhas ambíguas para revisão. Adaptar os consumidores da antiga Post.VisibilityId antes de descontinuar a entidade Visibility. Preservar qualquer regra antiga incompatível até decidir como migrá-la. Não apagar nem publicar alterações destrutivas sem autorização.
Critérios de aceitação
1. Abrir e editar o perfil continua compatível com Profile.Get e Profile.Update. Um perfil público guarda os últimos preços mas apresenta posts gratuitos. Ao regressar a protegido, os preços guardados reaparecem.
2. Com três contas (criador, comprador e terceiro), confirmar que o terceiro vê apenas o cartão reservado e que o URL do original, os comentários e as ações seguem a mesma regra de acesso.
3. Uma compra individual aprovada desbloqueia só o respetivo post. Uma subscrição aprovada desbloqueia todas as publicações ativas do autor, incluindo uma criada mais tarde. Um post exclusivo de subscritores não apresenta opção individual.
4. Testar os instantes imediatamente antes e no fim de EndsAt, incluindo um mês curto e direitos sobrepostos. Se outro direito ainda for válido, o post permanece aberto.
5. Alterar o preço do perfil ou do post e desativar a venda individual depois de uma compra. Validar o preço histórico, o prazo já comprado e o novo preço mostrado numa nova compra.
6. Recusa, duplo toque, reenvio após timeout e duas confirmações simultâneas dão resultados coerentes. Nenhuma recusa desbloqueia conteúdo. Renovar depois de expirar preserva o histórico.
7. Testar os cinco anexos, a rejeição do sexto, a ordem, o fallback de miniatura, os contadores e uma falha durante o envio. Um terceiro não consegue editar nem remover post/comentário alheio.
8. Testar comentário principal, resposta, edição/remoção, gosto no post e gosto no comentário. Testar a fila offline com resposta a um comentário pendente, reenvio sem duplicados, expiração durante o modo offline e troca de conta.
9. Verificar os dois filtros do feed, Ativos/Histórico, recibos, renovação, definições e retorno ao conteúdo a partir de cada fluxo. Testar QR e ligação copiada com um perfil público, um protegido e um ID inválido.
10. Executar a análise e os testes relevantes do projeto Flutter. Documentar quais os fluxos exercitados contra backend publicado, quais foram verificados localmente e o que requer Service Studio. Entregar as alterações e os passos de publicação estritamente necessários.
