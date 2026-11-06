# Distribuir Caça Ouro por download

O APK funciona em Android 7.0 ou superior (API 24), com internet e Bluetooth para o radar.
O mesmo arquivo atende organizador e participantes. Atualize primeiro o backend conforme
[o guia das salas](salas.md). O APK 1.1.0 depende dessa atualização do servidor.

## 1. Gerar o APK

Na raiz do projeto:

```powershell
flutter pub get
flutter analyze
flutter test
powershell -NoProfile -ExecutionPolicy Bypass -File tools/build-android-test.ps1
```

Arquivos gerados:

- `build/distribution/caca-ouro.apk`
- `build/distribution/SHA256SUMS.txt`

O script usa `config/app.public.json`, sem `ADMIN_TOKEN`, e assina o APK com a chave local.
O APK universal inclui ARM de 32 bits, ARM64 e x86-64.
Para outro servidor, altere a URL HTTPS no arquivo público antes de compilar.

Se faltarem componentes Android, instale **Android SDK Command-line Tools (latest)**
no SDK Manager do Android Studio e execute `flutter doctor --android-licenses`.

## 2. Preservar a assinatura

Guarde backup seguro de `android/treasure-release.jks` e `android/key.properties`.
O segundo contém as senhas. Nunca envie esses arquivos ao site nem ao Git.
Use sempre a mesma chave e o mesmo identificador (`com.example.busca_ao_tesouro`).
O nome curto mudou, mas a identidade Android foi mantida para permitir atualização.
Uma instalação antiga com assinatura de depuração deve ser desinstalada antes da
primeira instalação release, o que remove os dados locais. Atualizações release com
a mesma assinatura podem ser instaladas por cima.

## 3. Hospedar

1. Crie uma pasta pública `downloads` na sua hospedagem HTTPS.
2. Envie somente o APK novo `caca-ouro.apk` e `SHA256SUMS.txt`.
3. Coloque na página um botão com o link direto:

```html
<a href="/downloads/caca-ouro.apk" download>Baixar Caça Ouro para Android</a>
<p>Versão de testes. Android 7.0 ou superior, internet e Bluetooth.</p>
<p>Crie um jogo para organizar ou entre com o código recebido.</p>
<a href="/downloads/SHA256SUMS.txt">Verificar SHA-256</a>
```

4. Teste o link no celular sem estar conectado ao painel da hospedagem.
5. Abra o APK e autorize a instalação pelo navegador ou gerenciador de arquivos,
   caso o Android solicite. Siga os avisos de segurança do aparelho.

Se o editor do site não aceitar APK, use o armazenamento de arquivos da hospedagem
e insira o link HTTPS direto. Ajuste os links para o endereço real e, se possível, configure:

```text
Content-Type: application/vnd.android.package-archive
Content-Disposition: attachment; filename="caca-ouro.apk"
Cache-Control: no-cache
```

Se a sua página já apontava para `busca-ao-tesouro.apk`, atualize o link para `caca-ouro.apk`.
Não publique o arquivo antigo por engano.

## 4. Validar e atualizar

1. Abra o app em dois celulares com o mesmo APK.
2. No primeiro, use **Criar jogo**, confira o papel **Organizador** e copie o código.
3. No segundo, use **Entrar no jogo**, digite o código e confira **Participante**.
4. Confira o contador sem concluir pistas; bloqueie a tela e volte depois de um minuto.
5. Teste o radar junto às ESP32, suas permissões e a atualização de uma pista.
6. Encerre pelo organizador, confirme o aviso nos participantes e crie outro jogo.

Para atualizar, aumente a versão e o número após `+` em `pubspec.yaml`, gere o APK,
substitua os arquivos na hospedagem e teste a instalação por cima da versão anterior.
Cada usuário precisa baixar e abrir o novo APK; esta versão não atualiza automaticamente.

Fontes: [distribuição alternativa Android](https://developer.android.com/distribute/marketing-tools/alternative-distribution),
[build Flutter](https://docs.flutter.dev/deployment/android),
[assinatura Android](https://developer.android.com/studio/publish/app-signing).
Consulte também o [escopo atual da verificação de desenvolvedores](https://developer.android.com/developer-verification)
se o aparelho solicitar verificação; registrar para distribuição externa é distinto de publicar na Google Play.
