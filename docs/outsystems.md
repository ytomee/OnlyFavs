# OnlyFavs no OutSystems

## API REST `Profile`

No Service Studio, abre **Logic → Integrations → REST → Profile**. Mantém os nomes abaixo e publica o módulo depois de atualizar os métodos. A base da API é `https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/rest`.

| Método | Nome | URL |
| --- | --- | --- |
| GET | `Get` | `/Profile/Get?Id=7&SessionUserId=42` |
| PUT | `Update` | `/Profile/Update` |
| PUT | `UpdateAccess` | `/Profile/UpdateAccess` |

### `Get` — consultar o perfil

Recebe `Id` (perfil consultado) e `SessionUserId` (utilizador da sessão) como parâmetros Integer obrigatórios no URL. A resposta inclui `ProfileInfo`, `PostOutput` e `APIResponse`.

```json
{
  "ProfileInfo": {
    "Id": 7,
    "Name": "Maria Pinto",
    "Username": "maria",
    "Biography": "Crio e partilho os meus pequenos momentos.",
    "IsPublic": false,
    "PublicationCount": 32,
    "PhotoCount": 18,
    "VideoCount": 9,
    "Avatar": "<fotografia em Base64>",
    "Banner": "<banner em Base64>"
  },
  "PostOutput": [
    {
      "PostQuery": {
        "Id": 3,
        "Description": "Uma fotografia da viagem.",
        "ProfilePicture": "<fotografia em Base64>",
        "AccountName": "Maria Pinto",
        "CreatedOn": "2026-12-01T14:00:00Z",
        "IsAvailableToPurchase": false,
        "IsVisible": true
      },
      "Attachments": [
        {"PostId": 3, "Content": "<anexo em Base64>"}
      ],
      "Comments": [
        {
          "PostId": 3,
          "Name": "Ana Martins",
          "Content": "Que vista incrível!",
          "CreatedOn": "2026-12-01T14:15:00Z"
        }
      ]
    }
  ],
  "APIResponse": {"Success": true, "Message": ""}
}
```

`PostOutput` é uma lista de publicações. Quando `PostQuery.IsVisible` é verdadeiro, o Flutter mostra o autor e a descrição acima dos anexos. O ecrã de comentários mostra o nome, o texto e a data de cada item de `Comments` pela ordem recebida. Quando a publicação está protegida para a sessão, o Flutter mostra **Conteúdo reservado**.

Quando `ProfileInfo` inclui `MonthlyPrice` e `DefaultPostPrice`, o formulário usa esses valores ao selecionar **Perfil protegido**. Com preços ausentes ou a zero, propõe os valores editáveis `9,99 €` e `3,99 €`.

`ProfileInfo` devolve `Avatar` e `Banner` como Text em Base64. O servidor pode usar `BinaryData.BinaryToBase64` para converter os conteúdos guardados. Quando uma imagem está ausente ou a sua visualização é restrita, o respetivo atributo pode ficar vazio ou ser omitido. [Ações BinaryData do OutSystems](https://success.outsystems.com/documentation/11/reference/outsystems_apis/binarydata_api/)

### `Update` — editar texto e imagens numa só gravação

No Service Studio, abre **REST → Profile → Update** e acrescenta `Avatar` e `Banner` à Structure `EditProfileInput` recebida no **Body**. Ambos são **Text** em Base64 e opcionais. Mantém os atributos `SessionUserId`, `Id`, `Name`, `Username` e `Biography`, o método **PUT** e a saída `APIResponse`.

```json
{
  "SessionUserId": 7,
  "Id": 7,
  "Name": "Maria Pinto",
  "Username": "maria",
  "Biography": "Crio e partilho os meus pequenos momentos.",
  "Avatar": "<fotografia em Base64>",
  "Banner": "<banner em Base64>"
}
```

1. Valida o titular pela identidade autenticada no servidor. Aplica `Trim` ao nome, username e biografia, verifica que o username é único e mantém o limite de 500 caracteres para a biografia. Permite que um perfil antigo com biografia vazia a mantenha vazia quando só altera imagens.
2. Para cada imagem recebida, converte Base64 com `BinaryData.Base64ToBinary` e valida o formato e o tamanho antes de escrever. Quando `Avatar` ou `Banner` estiver ausente ou vazio, conserva a imagem correspondente. [Ações BinaryData do OutSystems](https://success.outsystems.com/documentation/11/reference/outsystems_apis/binarydata_api/)
3. Grava `Avatar` no armazenamento usado pela fotografia de `Search.GetUsers` e `Banner` no armazenamento da capa. Guarda os campos de texto e as imagens na mesma transação do `Update`. Mantém a transação aberta até ao fim do pedido e configura `Abort Transaction = Yes` no tratamento de exceções para reverter a gravação inteira se uma alteração falhar. [Transações e exceções](https://success.outsystems.com/documentation/11/reference/outsystems_language/logic/implementing_logic/logic_tools/exception_handler/)
4. Devolve HTTP `200` com `{"Success": true, "Message": ""}` após guardar. Em caso de erro, devolve `Success = False` com a mensagem. Publica o `Update` atualizado com os atributos de imagem de `Get` para a app conseguir reler a fotografia e o banner.

Ao tocar em **Guardar alterações**, o Flutter envia o texto e as imagens selecionadas num único `PUT /Profile/Update`. Se o pedido falhar, o formulário mantém os dados para nova tentativa. Depois de guardar, a app consulta `Profile.Get` para mostrar o perfil atualizado.

### `UpdateAccess` — editar privacidade e preços

Na API REST **Profile**, adiciona um método chamado `UpdateAccess` com **HTTP Method = PUT** e URL `/UpdateAccess`. Configura uma Structure de entrada recebida no **Body**, com `SessionUserId` e `Id` (Integer ou User Identifier), `IsPublic` (Boolean), `MonthlyPrice` e `DefaultPostPrice` (Decimal). Os preços só são obrigatórios para um perfil protegido.

O Flutter envia este pedido ao guardar um perfil protegido.

```json
{
  "SessionUserId": 7,
  "Id": 7,
  "IsPublic": false,
  "MonthlyPrice": 9.99,
  "DefaultPostPrice": 3.99
}
```

Ao guardar um perfil público, o Flutter envia só os IDs e a visibilidade.

```json
{
  "SessionUserId": 7,
  "Id": 7,
  "IsPublic": true
}
```

- Com `IsPublic = True`, atualiza só `IsPublic` e conserva os preços guardados. Com `IsPublic = False`, valida que os dois preços são positivos e têm até duas casas decimais. Guarda a visibilidade e os preços juntos.
- O cliente envia o ID da sessão guardada no dispositivo. Na API, valida o `Id` contra a identidade autenticada da chamada. Responde com `403` se pertencer a outra conta. Essa validação requer uma credencial do servidor, porque os IDs enviados no body são fornecidos pelo cliente.
- Define a saída como uma Structure com `Success` (Boolean) e `Message` (Text). Depois de guardar, devolve `{"Success": true, "Message": ""}` com HTTP 200. Para preços inválidos devolve `400` com a mensagem e, se o perfil não existir, devolve `404`.

## API REST `Search`

Em **Logic → Integrations → REST → Search**, o método `GetUsers` usa **HTTP Method = GET** e **URL Path = `/GetUsers`**. [Como expor uma API REST](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/expose_a_rest_api/)

| Quando a app chama | Exemplo de pedido | Resultado |
| --- | --- | --- |
| Ao abrir **Procurar** ou limpar o campo | `GET /Search/GetUsers?SessionUserId=7&Query=` | Lista de utilizadores elegíveis, até 15 registos. |
| Ao escrever no campo | `GET /Search/GetUsers?SessionUserId=7&Query=leonor` | Utilizadores que correspondem ao texto, até 15 registos. |

O pedido inclui os parâmetros obrigatórios `SessionUserId` (Integer) e `Query` (Text) no URL. Para o campo de pesquisa vazio, o Flutter envia `Query=`. A app apresenta até 15 utilizadores e omite o registo cujo `Id` corresponde ao `SessionUserId`. [Parâmetros no URL](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/customize_rest_urls/)

Para procurar por nome ou nome de utilizador, calcula `NormalizedQuery = ToLower(Trim(Query))` antes do Aggregate. Quando a pesquisa está vazia, o filtro deixa passar os utilizadores elegíveis. [Funções de texto](https://success.outsystems.com/documentation/11/reference/outsystems_language/logic/built_in_functions/text/)

```text
NormalizedQuery = "" or
Index(ToLower(User.Username), NormalizedQuery) >= 0 or
Index(ToLower(User.Name), NormalizedQuery) >= 0
```

### Resposta de `GetUsers`

O corpo da resposta contém `APIResponse` com `Success` (Boolean) e `Message` (Text) e uma lista `UsersList`. Cada registo inclui `Id`, `Name`, `Username` e `Content`. O `Id` corresponde ao identificador usado em `Profile.Get` e `Content` contém o avatar em Base64. Para contas sem fotografia, `Content` pode ficar vazio ou ser omitido. A app usa a imagem padrão nesses casos.

```json
{
  "APIResponse": {"Success": true, "Message": ""},
  "UsersList": [
    {"Id": 42, "Name": "Leonor Silva", "Username": "leonor.cria", "Content": ""}
  ]
}
```

Quando a pesquisa não tem resultados, a resposta de sucesso inclui uma lista vazia. Ao tocar num resultado, a app envia o `Id` do perfil e o `SessionUserId` da conta atual a `GET /Profile/Get`.

## Nova publicação no Service Studio

O ecrã **Nova publicação** envia a descrição, a visibilidade e até três fotografias ou vídeos através de `POST /Posts/Create`. O único identificador de utilizador enviado é `SessionUserId`. O Flutter envia os anexos em Base64 pela ordem escolhida e limpa o formulário quando recebe `Success: true`.

A versão publicada expõe `AccessMode` como inteiro e devolve `Success` e `Message`. Para compatibilidade, o Flutter envia o mesmo inteiro em `VisibilityId` e `AccessMode`. O novo pedido requer que `Posts.Create` aceite a omissão de `Id`, conforme as secções 2 e 3. O login publicado devolve `User` e `APIResponse`. A configuração de autenticação Bearer descrita na secção 3 requer a emissão de um token no servidor e a respetiva integração no Flutter. [Swagger de Posts](https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/rest/Posts/swagger.json) · [Swagger de Users](https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/rest/Users/swagger.json)

### 1. Entidades e relações

Em **Data → Entities → Database**, verifica as entidades existentes. Mantém os identificadores e acrescenta os atributos em falta. Define as chaves estrangeiras com o tipo `Identifier` da entidade de destino. [Tipos e chaves estrangeiras no Service Studio](https://success.outsystems.com/documentation/11/onboarding_developers/developer_cheat_sheet/)

| Entidade | Atributos usados na criação |
| --- | --- |
| `Profile` | `Id` (`User Identifier`, já existente), `IsPublic` (Boolean), `MonthlyPrice` e `DefaultPostPrice` (Decimal, 2 casas), `IsActive` (Boolean). Reutiliza o perfil associado ao autor. |
| `Post` | `Id` (`Post Identifier`, autonumérico), `UserId` (`User Identifier`), `Description` (Text 4000), `VisibilityId` (`Visibility Identifier`), `IndividualPrice` (Decimal, 2 casas), `IsActive` (Boolean). |
| `PostMedia` | `Id` (`PostMedia Identifier`, autonumérico), `PostId` (`Post Identifier`), `MediaTypeId` (`MediaType Identifier`), `Content` (Binary Data), `MimeType` (Text 100), `Position` (Integer de 1 a 3 para novos posts), `IsActive` (Boolean). |

Em `Post` e `PostMedia`, usa os campos de auditoria `CreatedOn`, `UpdatedOn` (Date Time) e `CreatedBy`, `UpdatedBy` (`User Identifier`). Um novo `Post` pode ter zero a três `PostMedia`, ordenados por `Position`. O original fica em `Content`. Usa a miniatura reservada existente ou um placeholder quando o leitor ainda não tem acesso.

Em `Visibility → Records`, confirma os três registos e os respetivos IDs da tabela abaixo. Se ainda não houver `Visibility`, cria-a como **Static Entity**. Em `MediaType → Records`, reutiliza `Image` e `Video` ou os equivalentes já existentes. Faz os mapeamentos com `Entities.Visibility.Public`, `Entities.MediaType.Image` e os restantes identificadores nomeados do módulo. [Entidades estáticas no OutSystems](https://success.outsystems.com/documentation/11/building_apps/data_management/data_modeling/static_entities/)

| Opção no Flutter | `VisibilityId` no JSON | Registo de `Visibility` | Regra de acesso |
| --- | --- | --- | --- |
| Público | `1` | `Public` | Acesso gratuito, incluindo visitantes quando o conteúdo estiver disponível. `IndividualPrice` fica a `0`. |
| Só subscrição | `2` | `OnlySubscription` | Subscrição ativa do autor. A oferta de compra individual fica desativada e `IndividualPrice` fica a `0`. |
| Subscrição + compra individual | `3` | `SubscriptionAndPurchase` | Subscrição ativa do autor ou compra válida desta publicação. Copia `Profile.DefaultPostPrice` para `Post.IndividualPrice` ao criar. |

Para posts novos, o guia assume que a escolha explícita do post determina o acesso. Assim, é possível publicar um post público num perfil protegido. Um post com acesso pago continua reservado mesmo que o perfil seja público. Para posts antigos, conserva a regra já aplicada, incluindo `Profile.IsPublic` e `AllowIndividualPurchase` quando existirem. Se já houver um `AllowIndividualPurchase` em `Post`, preenche-o com `True` apenas no modo `SubscriptionAndPurchase` para os consumidores antigos.

Em **Edit Entity → Indexes**, cria os índices abaixo. Se já existirem anexos, verifica as suas posições e resolve duplicados antes de aplicar o índice único. Mantém os IDs dos posts, anexos e valores antigos de `Visibility`. [Criar índices de entidade](https://success.outsystems.com/documentation/11/building_apps/data_management/data_modeling/create_an_entity_index/)

| Entidade | Atributos do índice | `Unique` |
| --- | --- | --- |
| `Post` | `UserId`, `IsActive`, `CreatedOn` | No |
| `PostMedia` | `PostId`, `Position` | Yes |

O índice de `PostMedia` reserva uma linha por posição, mesmo se o anexo estiver inativo. Ao implementar a substituição de anexos, reutiliza a linha dessa posição.

### 2. Contrato REST `POST /Posts/Create`

Em **Logic → Integrations → REST**, adiciona a API `Posts` e o método `Create`, com **HTTP Method = POST** e **URL Path = `/Create`**. Adiciona um input `Request` com **Receive In = Body** e um output `Response` com **Send In = Body**. [Expor uma API REST](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/expose_a_rest_api/)

Em **Data → Structures**, define as Structures usadas no método. Se o método já usa `PostInput`, remove o atributo `Id` dessa Structure e atualiza as referências a `Request.Id` na validação do autor.

| Structure | Atributos |
| --- | --- |
| `CreatePostInput` | `SessionUserId` (`User Identifier`, obrigatório), `Description` (Text), `VisibilityId` (Integer, obrigatório), `Attachments` (`PostAttachmentInput List`). |
| `PostAttachmentInput` | `MimeType` (Text), `ContentBase64` (Text). |
| `CreatePostOutput` | `Success` (Boolean), `Message` (Text), `PostId` (Integer ou Long Integer, de acordo com o identificador de `Post`). |

Usa `CreatePostInput` em `Request` e `CreatePostOutput` em `Response`. O corpo JSON tem os atributos da Structure na raiz. Em Postman, envia `Content-Type: application/json` e `Authorization: Bearer <AccessToken>` para **POST** `https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/rest/Posts/Create`.

```json
{
  "SessionUserId": 7,
  "Description": "Uma fotografia da viagem.",
  "VisibilityId": 1,
  "Attachments": [
    {
      "MimeType": "image/png",
      "ContentBase64": "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGN4yikCAALZAQOelIxcAAAAAElFTkSuQmCC"
    }
  ]
}
```

`SessionUserId` identifica a conta da sessão no Flutter. O servidor valida-o contra a conta autenticada e cria a publicação no perfil dessa conta. O `PostId` é gerado pelo OutSystems ao criar a publicação e devolvido na resposta. `Attachments` pode ser `[]` e a ordem da lista é a ordem de apresentação.

### 3. Autenticação e gravação

1. **Autentica antes de gravar.** Configura a API `Posts` com **HTTP Security = SSL/TLS** e **Authentication = Custom**. Em `OnAuthentication`, lê `Authorization` com `HTTPRequestHandler.GetRequestHeader` e valida o token com o emissor. Devolve HTTP `401` através de uma exceção se faltar uma credencial válida. Depois de localizar o utilizador ativo da credencial, chama `System.Login(UserId, False)` para usar `GetUserId()` no método. O `AuthService.token` atual é um identificador local em Base64. Na ligação ao Flutter, o login tem de fornecer uma credencial do servidor, mantendo o objeto `User` atual. Se o módulo ainda precisar de emitir um token, acrescenta `AccessToken` a `Users.Login` depois de validar a palavra-passe. Para um JWT, usa o componente de autenticação do servidor para assinar e validar a assinatura, emissor, audiência e validade. [Autenticação personalizada](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/add_custom_authentication_to_an_exposed_rest_api/) · [Ação `System.Login`](https://success.outsystems.com/documentation/11/reference/outsystems_apis/system_actions/#login) · [Autenticação por token no O11](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/token_based_authentication_for_exposed_rest_apis/)
2. **Confirma o autor.** Na ação que grava a publicação, atribui `AuthorId = GetUserId()`. Se `Request.SessionUserId = NullIdentifier()`, devolve `400`. Usa um `If` com esta condição.

   ```text
   Request.SessionUserId = AuthorId
   ```

   Se a condição for falsa, devolve `403`. Se for verdadeira, usa um Aggregate com `Profile.Id = AuthorId and Profile.IsActive`. Devolve `404` se o perfil não existir ou estiver inativo.

3. **Valida a descrição e o acesso.** Aplica `Trim` à descrição e aceita até 4000 caracteres, incluindo uma descrição vazia. Aceita apenas `Request.VisibilityId` igual a `1`, `2` ou `3` e usa o `Visibility Identifier` correspondente da tabela em `Post.VisibilityId`. Devolve `400` se `VisibilityId` faltar ou for inválido. Para `2` e `3`, confirma `MonthlyPrice > 0`. Para `3`, exige também `DefaultPostPrice > 0` e copia o valor guardado. Se faltar um preço, devolve `400` e indica ao autor que guarde os preços em **Configurar acesso e preços**.
4. **Valida os anexos antes do primeiro `CreatePost`.** Confirma `Attachments.Length <= 3` e devolve `400` se houver mais anexos. Para cada item do `For Each`, converte `ContentBase64` com `BinaryData.Base64ToBinary` e mede `BinaryDataSize`. Reutiliza ou cria uma Server Action para validar os bytes com um descodificador de imagens ou um leitor do contentor de vídeo. Compara o MIME detetado com o recebido, mapeia `image/*` para `Image` e `video/*` para `Video` e usa o MIME detetado na gravação. Devolve `400` para Base64 inválido, anexo vazio ou formato incompatível. Define em **Site Properties** os limites em bytes por ficheiro e por pedido e devolve `413` se a soma ou um ficheiro ultrapassar o respetivo limite. Confirma o limite HTTP com vídeo real, contando com cerca de 33% de acréscimo do Base64 e com o restante JSON. [Ações `BinaryData`](https://success.outsystems.com/documentation/11/reference/outsystems_apis/binarydata_api/)
5. **Grava numa só transação.** Chama `CreatePost` com `Post.UserId = AuthorId`, a descrição validada, `VisibilityId`, preço, `IsActive = True` e a auditoria gerada no servidor em UTC. Percorre a lista validada e chama `CreatePostMedia` para cada item. Usa `PostId = CreatePost.Id`, `Position = índice da lista + 1`, o tipo, o MIME, o binário e a auditoria. Deixa a transação terminar com o pedido. Configura o `Exception Handler` com **Abort Transaction = Yes** para reverter o post e todos os anexos se uma gravação falhar. [Transações e `Exception Handler`](https://success.outsystems.com/documentation/11/reference/outsystems_language/logic/implementing_logic/logic_tools/exception_handler/)
6. **Devolve o resultado.** Preenche `Response` e usa `HTTPRequestHandler.SetStatusCode` para o estado HTTP do método. Confirma os códigos no ambiente publicado. Mantém `Message` na raiz da resposta para o cliente Flutter a conseguir ler. [Códigos HTTP em APIs expostas](https://success.outsystems.com/documentation/11/reference/outsystems_language/integration_with_external_systems/rest_apis/exposed_rest_api/built_in_http_status_codes/)

| HTTP | Caso | Exemplo de corpo devolvido pelo método |
| --- | --- | --- |
| `201` | Publicação criada | `{"Success":true,"Message":"","PostId":45}` |
| `400` | `SessionUserId` em falta ou dados da publicação inválidos | `{"Success":false,"Message":"SessionUserId é obrigatório."}` |
| `401` | Credencial ausente, expirada ou inválida | Erro devolvido por `OnAuthentication`. |
| `403` | `SessionUserId` pertence a outra conta | `{"Success":false,"Message":"Só podes publicar no teu perfil."}` |
| `404` | Perfil do autor indisponível | `{"Success":false,"Message":"Perfil indisponível."}` |
| `413` | Anexos acima do limite | `{"Success":false,"Message":"Os anexos excedem o tamanho permitido."}` se o pedido chegar ao método. |
| `500` | Falha de gravação | `{"Success":false,"Message":"Não foi possível criar a publicação."}` |

### 4. Aplicar o acesso ao ler a publicação

Usa a mesma Server Action `GetPostAccess` no detalhe, na lista de publicações e no pedido do original de cada anexo. Ao pedir um anexo, resolve primeiro `PostMedia.PostId` e a respetiva publicação. Avalia a conta, o perfil, o post e os bloqueios antes de devolver conteúdo. O autor tem acesso aos próprios posts disponíveis. Para os restantes leitores, abre os posts com `Post.VisibilityId = Entities.Visibility.Public` e verifica, nos pagos, os registos de `Purchase` aprovados com `StartsAt <= agora < EndsAt`. Uma subscrição válida do perfil abre os dois modos pagos. Uma compra válida do post mantém o acesso até ao fim do prazo, mesmo que a oferta individual seja entretanto desativada.

Quando o leitor não tem acesso, devolve só a pré-visualização permitida, sem a descrição reservada nem os originais. Para os novos modos, oferece compra individual só quando `Post.VisibilityId = Entities.Visibility.SubscriptionAndPurchase`. Se o checkout já existir, usa a regra do post para decidir a oferta individual e o preço guardado no perfil para a subscrição. Em `Profile.Get`, calcula `PublicationCount` pelos posts ativos do autor e `PhotoCount` e `VideoCount` pelos anexos ativos desses posts, agrupados por `MediaTypeId`. Aplica os filtros de visibilidade previstos para o leitor antes de devolver dados de publicações.

### 5. Publicar e testar

1. Faz **1-Click Publish** no módulo `OnlyFavs`. Em **Logic → Integrations → REST → Posts**, usa **Open Documentation** para confirmar a rota, os campos na raiz do JSON e a autenticação. [Documentação gerada para APIs REST](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/document_an_exposed_rest_api/)
2. No Postman, testa o pedido de exemplo com `SessionUserId` igual ao da conta do token. Confirma que recebes `201` com o novo `PostId` e que a publicação e o anexo ficaram no perfil dessa conta.
3. Testa `VisibilityId` com `1`, `2` e `3`, uma lista com zero anexos e outra com três. Confirma a visibilidade e o preço gravados, assim como as posições e os tipos dos anexos. Confirma `400` sem `VisibilityId` e com `VisibilityId` igual a `4`. Envia quatro anexos ou um anexo inválido e confirma que o pedido falha sem guardar o post. Testa uma falha durante a gravação de um anexo no ambiente de desenvolvimento e confirma o rollback.
4. Confirma `401` sem token, `400` sem `SessionUserId` e `403` se `SessionUserId` pertencer a uma conta diferente da do token. Como visitante ou outra conta, verifica que um post público abre e que um post reservado só entrega o original a quem tem acesso válido.
5. Na app, confirma que **Publicar** fica indisponível durante o envio. Confirma que o formulário é limpo após `Success = true` e que a descrição, os anexos e a visibilidade se mantêm se houver um erro. Se houver um timeout, confirma se a publicação já foi criada antes de repetir o envio.

## Página web que abre com o QR

1. Cria um ecrã **Reactive Web** chamado `SharedProfile`, com o parâmetro `Id` (Integer ou User Identifier). Dá-lhe permissão `Anonymous` para poder ser aberto pela câmara do telemóvel sem login.
2. Busca o perfil por `Id` e mostra os dados destinados a visitantes, como o nome, username, biografia e visibilidade. Ao apresentar publicações, aplica `GetPostAccess` no servidor com a identidade de visitante. Mostra «Perfil indisponível» se o ID for inválido ou inexistente.
3. Publica e confirma no navegador, sem sessão iniciada, a rota `https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/SharedProfile?Id=7`. Usa o ID de uma conta existente. Se o ecrã ficar noutro módulo ou alias, ajusta `ProfileService.shareLink` para o URL publicado.

O Flutter gera o QR localmente com este URL HTTPS. O mesmo URL é usado no botão de copiar ligação. Os endpoints de conta continuam a ser `POST /Users/Register` e `POST /Users/Login`.

[Documentação REST do OutSystems](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/expose_a_rest_api/) · [Permissões dos ecrãs](https://success.outsystems.com/documentation/11/user_management/user_roles/validate_end_user_permissions_in_the_application/)

## Os meus acessos

`GET /Purchases/Mine?SessionUserId=42` devolve os acessos da conta autenticada. A app lê `AccessList` e usa `EndsAt` para separar **Ativos** e **Histórico**, mantendo a ordem da resposta.

```json
{
  "AccessList": [
    {
      "ProfileId": 7,
      "PostId": 0,
      "Title": "Subscrição",
      "AccountName": "Leonor Silva",
      "AvatarBinary": "",
      "Amount": 9.99,
      "EndsAt": "2027-01-09T12:00:00Z"
    },
    {
      "ProfileId": 7,
      "PostId": 45,
      "Title": "Bastidores da aventura",
      "AccountName": "Leonor Silva",
      "AvatarBinary": "",
      "Amount": 3.99,
      "EndsAt": "2026-12-01T12:00:00Z"
    }
  ],
  "APIResponse": {
    "Success": true,
    "Message": ""
  }
}
```

| Campo | Tipo e utilização |
| --- | --- |
| `ProfileId` | Identificador do perfil do criador. Para compras de publicações, usa a mesma relação entre o post e o autor que usas em `Profile.Get`. Um valor `0` deixa o botão desativado nesse cartão. |
| `PostId` | Identificador da publicação. Nas subscrições podes omitir o campo ou devolver `0`. |
| `Title` | Descrição da publicação. Nas subscrições, o cartão mostra «Subscrição». |
| `AccountName` | Nome da conta do criador, tanto em subscrições como em compras de publicações. O perfil usa o mesmo nome de `User.Name`. |
| `AvatarBinary` | Conteúdo de `ProfileAvatar.Content` em Base64, nos dois tipos de compra. Usa texto vazio quando o perfil não tiver imagem. |
| `Amount` | Montante original da compra em euros, como número JSON. |
| `EndsAt` | Data de fim obrigatória em UTC no formato ISO 8601. Se for posterior à hora atual, o acesso aparece em **Ativos**. A partir dessa data, aparece no **Histórico** como expirado. |

Para uma lista vazia, devolve `{"AccessList":[],"APIResponse":{"Success":true,"Message":""}}`. Em caso de erro, preenche `APIResponse` com `Success: false` e a mensagem para apresentar na app.

A app abre o perfil e encontra a publicação pelo `PostId` em `Profile.Get → PostOutput`. A publicação comprada deve constar dessa resposta com `IsVisible: true` durante a validade. Um acesso expirado pode apresentar a ação de renovação se a API incluir o preço atual em `RenewalAmount`. A renovação usa `POST /Purchases/Confirm` com esse preço, a sessão e o identificador do destino.

### Identificar os comentários do autor

Acrescenta o booleano `IsAuthor` a cada elemento de `Profile.Get → PostOutput[].Comments[]`. Calcula-o comparando o identificador do autor do comentário com o identificador do autor da publicação. Quando o valor é `true`, a app mostra a etiqueta **Autor** após o nome e a data relativa e aplica o fundo vermelho-claro.
