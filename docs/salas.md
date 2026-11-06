# Salas do Caça Ouro

## Como funciona

O mesmo app apresenta **Criar jogo** e **Entrar no jogo**. Não há token administrativo no APK.
Quem cria inicia imediatamente o cronômetro e recebe o papel de organizador, o código da sala
e uma credencial exclusiva que fica no armazenamento seguro do celular.
Os demais informam o código e recebem acesso como participantes.
O papel vem do servidor; mudar um botão ou um valor local não autoriza encerrar a sala.

O código tem 6 caracteres, aparece no cartão da sala e pode ser copiado.
Ele dá acesso de participante. Somente a credencial do criador autoriza encerrar o jogo.
Ao encerrar, todos os celulares conectados recebem o aviso e o código deixa de funcionar.
Uma nova sala tem novo acesso, progresso vazio e novo início do cronômetro.

O app restaura o acesso ao reabrir. O organizador deve manter os dados do app no celular;
desinstalar ou limpar os dados apaga sua credencial. Para recuperação administrativa,
o servidor ainda oferece `POST /api/game/end` com o `X-Admin-Token` de manutenção.
Esse segredo é configurado apenas no ambiente do servidor.

## Por que mudou o servidor

Antes havia uma única partida global e nenhuma identidade de organizador por sala.
Validar o código somente no app permitiria ignorar essa checagem e acessar os mesmos comandos.
Agora a API valida o código, protege consultas e Socket.IO e autoriza o encerramento.

Foi mantida uma sala ativa por conjunto de ESP32, pois todos os dispositivos recebem
os mesmos comandos e representam as mesmas pistas físicas. Múltiplas salas simultâneas
exigiriam separar conjuntos de dispositivos e suas rotas. O firmware não precisa mudar.
Todos os participantes continuam compartilhando progresso e tempo, sem pontuação individual.

## Atualizar o servidor antes de distribuir o APK

As alterações locais estão em `C:\programadev\hardware\servidorBuscaTesouro`.
Elas não são publicadas no Render apenas por salvar os arquivos no computador.

1. No repositório do servidor, execute `npm test` (Node.js 22 ou superior para os testes HTTP/Socket.IO).
2. Revise e envie ao Git os arquivos `src/app.js`, `src/index.js`, `src/game/game-manager.js`,
   `src/game/room-manager.js`, `test/rooms.test.js` e `README.md`. Não inclua `.env`.
3. Faça commit e push para a branch usada pelo serviço no Render.
4. Aguarde o deploy automático ou use **Manual Deploy > Deploy latest commit** no serviço.
5. Mantenha `MQTT_URL`, `MQTT_USERNAME`, `MQTT_PASSWORD` e `GAME_ID` atuais.
   `ADMIN_TOKEN` continua reservado à manutenção, sem participar da criação de salas no app.
6. Abra `/health` e confirme `roomsVersion: 1` e `mqttConnected: true`.
7. Instale o mesmo APK em dois celulares. No primeiro, crie uma sala e copie o código.
   No segundo, entre com esse código. Confira os papéis e a atualização das pistas.
8. Confira que o segundo celular só consegue sair. Encerre pelo primeiro, confirme o aviso
   no segundo e crie outra sala para conferir o contador zerado.

O novo APK precisa do servidor atualizado. Enquanto o servidor antigo estiver no Render,
o app informa que o sistema de salas ainda não está disponível.
Apps antigos deixam de controlar ou consultar partidas sem a autenticação de manutenção.

O estado do servidor continua em memória, como antes. Reiniciar, redeployar ou encerrar
a instância remove a sala; os usuários precisarão criar outra e usar o novo código.
No Render, evite reinícios durante o teste e use uma única instância para este conjunto de pistas.
Persistência de salas e distribuição entre múltiplas instâncias não fazem parte desta versão.

## Contrato da API

| Operação | Endpoint | Acesso |
| --- | --- | --- |
| Criar e iniciar | `POST /api/rooms` | Gera organizador e código; retorna 409 se as pistas estão ocupadas |
| Entrar | `POST /api/rooms/join`, corpo `{"code":"AB3K7P"}` | Código válido; retorna participante |
| Consultar | `GET /api/rooms/:code` | `Authorization: Bearer <accessToken>` |
| Encerrar | `POST /api/rooms/:code/end` | Credencial do organizador |
| Socket.IO | `auth: {code, token}` | Credencial da sala |

Criação e entrada retornam `{roomCode, role, accessToken, game}`.
O Socket.IO envia `game:state` com `{type:"GAME_STATE", game}` apenas à sala autenticada,
e `room:closed` quando ela é encerrada. Credenciais nunca aparecem no estado público do jogo.
O servidor inclui `finishedAt` para manter a duração final estável após a última pista,
inclusive quando chegam novos heartbeats das ESP32.

Referências: [deploys no Render](https://render.com/docs/deploys),
[autenticação Socket.IO](https://socket.io/docs/v4/middlewares/)
e [armazenamento seguro Flutter](https://pub.dev/packages/flutter_secure_storage).
