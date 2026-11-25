# OnlyFavs no OutSystems

## API REST `Profile`

No Service Studio, abre **Logic → Integrations → REST → Profile**. Mantém os nomes abaixo e publica o módulo depois de atualizar os métodos. A base da API é `https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/rest`.

| Método | Nome | URL |
| --- | --- | --- |
| GET | `Get` | `/Profile/Get?Id=7` |
| PUT | `Update` | `/Profile/Update` |
| PUT | `UpdateAccess` | `/Profile/UpdateAccess` |

### `Get` — consultar o perfil

Recebe `Id` como Integer ou User Identifier no URL. Mantém a resposta `ProfileInfo` e acrescenta dois atributos Decimal na base de dados e na Structure devolvida, `MonthlyPrice` e `DefaultPostPrice`.

```json
{
  "ProfileInfo": {
    "Id": 7,
    "Name": "Maria Pinto",
    "Username": "maria",
    "Biography": "Crio e partilho os meus pequenos momentos.",
    "IsPublic": false,
    "MonthlyPrice": 9.99,
    "DefaultPostPrice": 3.99,
    "PublicationCount": 32,
    "PhotoCount": 18,
    "VideoCount": 9,
    "Avatar": "<fotografia em Base64>",
    "Banner": "<banner em Base64>"
  },
  "APIResponse": {"Success": true, "Message": ""}
}
```

Devolve os preços guardados também quando o perfil é público. O formulário só os mostra ao selecionar **Perfil protegido**. Perfis antigos com preços ausentes ou a zero começam com os valores editáveis `9,99 €` e `3,99 €`.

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

Quando a pesquisa não tem resultados, a resposta de sucesso inclui uma lista vazia. Ao tocar num resultado, a app usa o `Id` para abrir o perfil através de `GET /Profile/Get?Id=…`.

## Página web que abre com o QR

1. Cria um ecrã **Reactive Web** chamado `SharedProfile`, com o parâmetro `Id` (Integer ou User Identifier). Dá-lhe permissão `Anonymous` para poder ser aberto pela câmara do telemóvel sem login.
2. Busca o perfil por `Id` e mostra os dados destinados a visitantes, como o nome, username, biografia e visibilidade. Aplica a regra de acesso no servidor. Para um perfil protegido mostra a apresentação do perfil e mantém as publicações protegidas. Mostra «Perfil indisponível» se o ID for inválido ou inexistente.
3. Publica e confirma no navegador, sem sessão iniciada, a rota `https://personal-ctmif2sq.outsystemscloud.com/OnlyFavs/SharedProfile?Id=7`. Usa o ID de uma conta existente. Se o ecrã ficar noutro módulo ou alias, ajusta `ProfileService.shareLink` para o URL publicado.

O Flutter gera o QR localmente com este URL HTTPS. O mesmo URL é usado no botão de copiar ligação. Os endpoints de conta continuam a ser `POST /Users/Register` e `POST /Users/Login`.

[Documentação REST do OutSystems](https://success.outsystems.com/documentation/11/integration_with_external_systems/rest/expose_rest_apis/expose_a_rest_api/) · [Permissões dos ecrãs](https://success.outsystems.com/documentation/11/user_management/user_roles/validate_end_user_permissions_in_the_application/)
