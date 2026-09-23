# Caça ao Tesouro STR

Aplicativo Flutter para jogo com servidor Node.js e ESP32.

```powershell
flutter pub get
flutter run --dart-define=API_URL=http://SEU_IP:3000 --dart-define=SOCKET_URL=http://SEU_IP:3000 --dart-define=ADMIN_TOKEN=SEU_TOKEN
```

Use o IP do computador na mesma rede Wi-Fi do telefone; `localhost` não funciona no aparelho físico. O scanner BLE filtra anúncios com `checkpoint-<id>` ou `pista-<id>` (por exemplo, `checkpoint-3`).

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
