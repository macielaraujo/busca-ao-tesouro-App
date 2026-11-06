# Caça Ouro

Aplicativo Flutter de caça ao tesouro com pistas ESP32, radar Bluetooth e salas por código.
O mesmo APK permite criar um jogo como organizador ou entrar como participante.

## Executar

O backend deve estar atualizado com o sistema de salas. Veja [salas e atualização do servidor](docs/salas.md).

```powershell
flutter pub get
flutter run --dart-define-from-file=config/app.public.json
```

No VS Code, selecione **Caça Ouro com backend Render** e execute com F5.
A API e o Socket.IO usam por padrão `https://busca-ao-tesouro-servidor.onrender.com`.
O celular precisa de internet e Bluetooth para localizar os ESP32.

## Jogar

- **Criar jogo** inicia a partida e apresenta um código de 6 caracteres. Esse celular é o organizador.
- **Entrar no jogo** pede o código e abre a mesma partida como participante.
- O cartão da sala mostra o papel de cada pessoa e permite copiar o código.
- O organizador pode encerrar a sala para todos. O participante pode apenas sair.
- Sair e entrar novamente mantém o tempo da sala. Criar outra sala começa uma nova contagem.
- O acesso fica salvo no armazenamento seguro do celular para retomar a sala e o papel após reabrir o app.

Há uma sala ativa por conjunto de pistas físicas. Todos compartilham progresso e tempo.
O firmware continua usando o mesmo `GAME_ID` do MQTT; o código de sala pertence à API do app.

## Configuração

`config/app.public.json` contém apenas a URL do backend. `API_URL` pode ser alterada;
`SOCKET_URL` acompanha `API_URL` automaticamente e só precisa ser definido se usar outro endereço.
Depois de alterar a configuração, recompile o app: hot reload não atualiza os valores compilados.

O app não usa mais `ADMIN_TOKEN`, nem precisa de uma compilação especial para o organizador.
O arquivo `config/app.local.json` antigo continua ignorado pelo Git; não o distribua.
As credenciais de manutenção e MQTT ficam no servidor.

O scanner BLE reconhece `treasure-cp-<id>`, `checkpoint-<id>` e `pista-<id>`,
além do formato de manufacturer data implementado no app.
As requisições aguardam até 90 segundos pela inicialização do backend e não repetem criação automaticamente.

## APK e validação

```powershell
flutter analyze
flutter test
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-android-test.ps1
```

O resultado é `build/distribution/caca-ouro.apk`, acompanhado de `SHA256SUMS.txt`.
Consulte [o guia de distribuição Android pelo site](docs/distribuicao-android.md).
