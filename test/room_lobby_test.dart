import 'package:busca_ao_tesouro/room_lobby.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('mesma tela permite criar e valida o código para entrar', (
    tester,
  ) async {
    var creates = 0;
    String? joined;
    await tester.pumpWidget(
      MaterialApp(
        home: RoomLobby(
          loading: false,
          onCreate: () async {
            creates++;
          },
          onJoin: (code) async {
            joined = code;
          },
        ),
      ),
    );
    await tester.tap(find.text('Criar jogo'));
    expect(creates, 1);
    await tester.tap(find.text('Entrar no jogo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Informe os 6 caracteres do código.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'ab3k7p');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(joined, 'AB3K7P');
    expect(tester.takeException(), isNull);
  });
}
