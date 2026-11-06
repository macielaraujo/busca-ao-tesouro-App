import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RoomLobby extends StatelessWidget {
  const RoomLobby({
    super.key,
    required this.loading,
    required this.onCreate,
    required this.onJoin,
    this.error,
    this.onRestore,
  });
  final bool loading;
  final String? error;
  final Future<void> Function() onCreate;
  final Future<void> Function(String) onJoin;
  final Future<void> Function()? onRestore;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.explore_outlined, color: Color(0xff6F981A)),
                    SizedBox(width: 8),
                    Text(
                      'CAÇA OURO',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xff6F981A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 42),
                const Text(
                  'Uma aventura.\nSua turma.',
                  style: TextStyle(
                    fontSize: 34,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xff6F981A),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Siga as pistas, encontre cada ponto e descubra o tesouro.',
                  style: TextStyle(fontSize: 16),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: Icon(
                    Icons.map_outlined,
                    color: Color(0xff95C11F),
                    size: 100,
                  ),
                ),
                if (error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xffFFF4E9),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(error!),
                  ),
                  if (onRestore != null)
                    TextButton(
                      onPressed: loading ? null : onRestore,
                      child: const Text('Tentar recuperar minha sala'),
                    ),
                  const SizedBox(height: 16),
                ],
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff6F981A),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: loading ? null : onCreate,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Criar jogo'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Organize a partida e compartilhe o código da sala.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xff6E7468)),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  onPressed: loading
                      ? null
                      : () async {
                          final code = await showDialog<String>(
                            context: context,
                            builder: (_) => const RoomCodeDialog(),
                          );
                          if (code != null) await onJoin(code);
                        },
                  icon: const Icon(Icons.login),
                  label: const Text('Entrar no jogo'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Use o código recebido do organizador.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Color(0xff6E7468)),
                ),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class RoomCodeDialog extends StatefulWidget {
  const RoomCodeDialog({super.key});
  @override
  State<RoomCodeDialog> createState() => _RoomCodeDialogState();
}

class _RoomCodeDialogState extends State<RoomCodeDialog> {
  final _controller = TextEditingController();
  final _form = GlobalKey<FormState>();
  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _controller.text.trim().toUpperCase());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Entrar no jogo'),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        maxLength: 6,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.go,
        autocorrect: false,
        enableSuggestions: false,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[a-zA-Z2-9]')),
        ],
        decoration: const InputDecoration(
          labelText: 'Código da sala',
          hintText: 'Ex.: AB3K7P',
        ),
        validator: (value) =>
            (value?.length == 6) ? null : 'Informe os 6 caracteres do código.',
        onFieldSubmitted: (_) => _submit(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Entrar')),
    ],
  );
}
