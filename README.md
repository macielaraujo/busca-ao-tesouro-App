# Caça ao Tesouro STR

Aplicativo Flutter para jogo com servidor Node.js e ESP32.

A API e o Socket.IO usam por padrão `https://busca-ao-tesouro-servidor.onrender.com`.
O celular precisa de acesso à internet; o servidor local e a rede Wi-Fi do computador não são necessários.
O radar continua usando o Bluetooth do celular para localizar os ESP32.

## Executar

Copie `config/app.example.json` para `config/app.local.json` e preencha `ADMIN_TOKEN`
com o mesmo valor configurado no backend do Render. O arquivo local é ignorado pelo Git.
Se ele já existir, basta executar:

```powershell
flutter pub get
flutter run --dart-define-from-file=config/app.local.json
```

No VS Code, use a configuração **App com backend Render** (F5).
Para gerar o APK com essa configuração:

```powershell
flutter build apk --release --dart-define-from-file=config/app.local.json
```

O token é enviado no cabeçalho `x-admin-token` apenas ao iniciar ou encerrar uma partida.
Ele não é necessário para consultar o estado ou receber eventos do Socket.IO.
O arquivo de configuração evita versionar o segredo, mas `--dart-define-from-file`
incorpora o valor ao aplicativo compilado. Distribua essa versão apenas a operadores
autorizados; uma versão pública precisa de autenticação de usuários no backend.

As conexões aguardam até 90 segundos pela resposta inicial. Se o servidor estiver
iniciando, o botão permanece carregando durante a espera. As requisições de início
e encerramento não são repetidas automaticamente.

## Outro servidor

`API_URL` pode ser alterada no arquivo de configuração; `SOCKET_URL` acompanha
`API_URL` automaticamente. Defina `SOCKET_URL` apenas se o Socket.IO usar outro endereço.
Depois de alterar a configuração, recompile o aplicativo.

O scanner BLE reconhece anúncios `treasure-cp-<id>`, `checkpoint-<id>` ou `pista-<id>`
(por exemplo, `checkpoint-3`), além do formato de manufacturer data implementado no app.

## Validação

```powershell
flutter analyze
flutter test
```
