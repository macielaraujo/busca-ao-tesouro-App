import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'game_controller.dart';
import 'game_domain.dart';
import 'radar_controller.dart';
import 'room_lobby.dart';

const green = Color(0xff95C11F),
    dark = Color(0xff6F981A),
    muted = Color(0xff6E7468);
final repositoryProvider = Provider<GameRepository>(
  (ref) => ApiGameRepository(),
);
final gameProvider = ChangeNotifierProvider(
  (ref) => GameController(ref.read(repositoryProvider)),
);
final radarProvider = ChangeNotifierProvider((ref) => RadarController());

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: TreasureApp()));
}

class TreasureApp extends StatelessWidget {
  const TreasureApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Caça Ouro',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: ColorScheme.fromSeed(seedColor: green),
      textTheme: GoogleFonts.poppinsTextTheme(),
    ),
    routerConfig: GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const StartScreen()),
        GoRoute(
          path: '/game',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/game/radar',
          builder: (context, state) => const RadarScreen(),
        ),
      ],
    ),
  );
}

class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});
  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(gameProvider).restore();
      _openGame();
    });
  }

  void _openGame() {
    if (mounted && ref.read(gameProvider).session != null) context.go('/game');
  }

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(gameProvider);
    return RoomLobby(
      loading: game.loading,
      error: game.error,
      onCreate: () async {
        await game.create();
        _openGame();
      },
      onJoin: (code) async {
        await game.join(code);
        _openGame();
      },
      onRestore: () async {
        await game.restore();
        _openGame();
      },
    );
  }
}

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardState();
}

class _DashboardState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(gameProvider).restore(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(gameProvider);
    final s = game.session;
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: game.loading
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (game.error != null) Notice(game.error!),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.go('/'),
                        child: const Text('Voltar ao início'),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Caça Ouro'),
        actions: [
          Connection(game.socketStatus),
          IconButton(
            tooltip: !game.isOrganizer ? 'Sair da partida' : 'Encerrar jogo',
            icon: Icon(
              !game.isOrganizer ? Icons.logout : Icons.stop_circle_outlined,
            ),
            onPressed: game.loading
                ? null
                : () async {
                    final controller = ref.read(gameProvider);
                    if (!game.isOrganizer) {
                      await controller.clear();
                      if (context.mounted) context.go('/');
                      return;
                    }
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Encerrar sala?'),
                        content: const Text(
                          'A partida será encerrada para todos. Um novo jogo terá outro código e o tempo começará do zero.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Encerrar'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true) return;
                    final ended = await controller.end();
                    if (ended && context.mounted) context.go('/');
                  },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            s.status == GameStatus.finished
                ? 'Tesouro encontrado!'
                : 'Olá, explorador!',
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          RoomCard(code: game.roomCode!, isOrganizer: game.isOrganizer),
          const SizedBox(height: 16),
          ProgressCard(s),
          if (game.error != null) Notice(game.error!),
          if (!game.isOrganizer)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Notice(
                'Você participa desta sala. Sair mantém o jogo dos outros participantes.',
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Metric(
                'Encontradas',
                '${s.completedCheckpoints.length}',
                Icons.check_circle_outline,
              ),
              const SizedBox(width: 12),
              Metric('Restantes', '${s.remaining}', Icons.flag_outlined),
            ],
          ),
          const SizedBox(height: 16),
          if (s.status == GameStatus.finished)
            const CardBox(
              child: Text(
                'Parabéns! Você concluiu todas as pistas.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            )
          else
            HintCard(s, () => context.push('/game/radar')),
          const SizedBox(height: 24),
          const Text(
            'Pistas encontradas',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (game.history.isEmpty)
            const CardBox(
              child: Text(
                'As pistas concluídas aparecerão aqui.',
                style: TextStyle(color: muted),
              ),
            )
          else
            ...game.history.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardBox(child: Text('Pista ${item.id}: ${item.hint}')),
              ),
            ),
          if (game.socketStatus == SocketStatus.reconnecting)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Notice(
                'Reconectando ao servidor. O último estado continua visível.',
              ),
            ),
        ],
      ),
    );
  }
}

class RadarScreen extends ConsumerStatefulWidget {
  const RadarScreen({super.key});
  @override
  ConsumerState<RadarScreen> createState() => _RadarState();
}

class _RadarState extends ConsumerState<RadarScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(gameProvider).session;
      if (s != null) ref.read(radarProvider).start(s.currentCheckpoint);
    });
  }

  @override
  void dispose() {
    ref.read(radarProvider).stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gameProvider).session;
    final r = ref.watch(radarProvider);
    if (s == null) {
      return const Scaffold(
        body: Center(child: Text('Partida não encontrada.')),
      );
    }
    final color = radarColor(r.reading?.proximity);
    return Scaffold(
      appBar: AppBar(title: const Text('Radar')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              'PISTA ${s.currentCheckpoint}',
              style: const TextStyle(color: dark, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              s.currentHint,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            RadarVisual(color, r.status == BleStatus.targetFound),
            const SizedBox(height: 20),
            Text(
              radarLabel(r.reading?.proximity),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              r.reading == null
                  ? radarStatus(r.status)
                  : '${r.reading!.filteredRssi.toStringAsFixed(0)} dBm · sinal recebido',
              style: const TextStyle(color: muted),
            ),
            const SizedBox(height: 24),
            LinearProgressIndicator(
              value: signal(r.reading?.filteredRssi),
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
              color: color,
            ),
            const SizedBox(height: 24),
            if (r.status == BleStatus.permissionDenied ||
                r.status == BleStatus.error)
              FilledButton(
                onPressed: r.retry,
                child: const Text('Tentar novamente'),
              ),
            if (r.status == BleStatus.targetLost)
              const Notice(
                'Sinal perdido. Continue procurando; o radar permanece ativo.',
              ),
            const SizedBox(height: 12),
            const Text(
              'Ao encontrar a ESPpista, pressione o botão físico para validar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomCard extends StatelessWidget {
  const RoomCard({super.key, required this.code, required this.isOrganizer});
  final String code;
  final bool isOrganizer;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: green.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isOrganizer
                  ? Icons.manage_accounts_outlined
                  : Icons.group_outlined,
              color: dark,
            ),
            const SizedBox(width: 8),
            Text(
              isOrganizer ? 'Organizador' : 'Participante',
              style: const TextStyle(fontWeight: FontWeight.w600, color: dark),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text('Código da sala', style: TextStyle(color: muted)),
        Row(
          children: [
            Expanded(
              child: SelectableText(
                code,
                style: const TextStyle(
                  fontSize: 28,
                  letterSpacing: 4,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Copiar código',
              icon: const Icon(Icons.copy_outlined),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Código copiado')),
                  );
                }
              },
            ),
          ],
        ),
        Text(
          isOrganizer
              ? 'Compartilhe este código para sua turma entrar.'
              : 'O progresso e o tempo são compartilhados pela sala.',
          style: const TextStyle(fontSize: 12, color: muted),
        ),
      ],
    ),
  );
}

class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: child,
  );
}

class ProgressCard extends StatefulWidget {
  const ProgressCard(this.s, {super.key, this.now});
  final GameSession s;
  final DateTime Function()? now;

  @override
  State<ProgressCard> createState() => _ProgressCardState();
}

class _ProgressCardState extends State<ProgressCard>
    with WidgetsBindingObserver {
  Timer? _ticker;
  GameSession get s => widget.s;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant ProgressCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    _ticker?.cancel();
    if (s.status == GameStatus.running && s.startedAt != null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() {});
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _syncTicker();
    } else {
      _ticker?.cancel();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CardBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Progresso da jornada',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Text(
          '${s.completedCheckpoints.length} de ${s.totalCheckpoints} pistas',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        ),
        Text(
          s.startedAt == null && s.elapsedSeconds == 0
              ? 'Tempo da partida indisponível'
              : '${s.status == GameStatus.finished ? 'Tempo final' : 'Tempo de partida'}: ${time(s.elapsedAt(widget.now?.call() ?? DateTime.now()))}',
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 14),
        LinearProgressIndicator(
          value: s.progress,
          minHeight: 9,
          borderRadius: BorderRadius.circular(9),
          color: green,
        ),
      ],
    ),
  );
}

class Metric extends StatelessWidget {
  const Metric(this.label, this.value, this.icon, {super.key});
  final String label, value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Expanded(
    child: CardBox(
      child: Row(
        children: [
          Icon(icon, color: dark),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(label, style: const TextStyle(fontSize: 11, color: muted)),
            ],
          ),
        ],
      ),
    ),
  );
}

class HintCard extends StatelessWidget {
  const HintCard(this.s, this.open, {super.key});
  final GameSession s;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => CardBox(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PISTA ATIVA · ${s.currentCheckpoint}',
          style: const TextStyle(
            color: dark,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Text(s.currentHint, style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: open,
          icon: const Icon(Icons.radar),
          label: const Text('Abrir radar'),
        ),
      ],
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xffFFF4E9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: const TextStyle(fontSize: 13)),
  );
}

class Connection extends StatelessWidget {
  const Connection(this.status, {super.key});
  final SocketStatus status;
  @override
  Widget build(BuildContext context) {
    final online = status == SocketStatus.connected;
    return Chip(
      avatar: Icon(online ? Icons.wifi : Icons.wifi_off, size: 16),
      label: Text(
        online ? 'Online' : 'Reconectando',
        style: const TextStyle(fontSize: 11),
      ),
    );
  }
}

class RadarVisual extends StatelessWidget {
  const RadarVisual(this.color, this.active, {super.key});
  final Color color;
  final bool active;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 250,
    height: 250,
    child: Stack(
      alignment: Alignment.center,
      children: [
        ...List.generate(4, (i) {
          final size = 70.0 + 55 * i;
          return Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: .35)),
              color: color.withValues(alpha: active ? .05 : .02),
            ),
          );
        }),
        Icon(Icons.radar, size: 52, color: color),
      ],
    ),
  );
}

Color radarColor(ProximityLevel? l) => switch (l) {
  ProximityLevel.hot => const Color(0xffF2C84B),
  ProximityLevel.veryNear || ProximityLevel.near => green,
  ProximityLevel.approaching => const Color(0xff68AEEF),
  _ => muted,
};
String radarLabel(ProximityLevel? l) => switch (l) {
  ProximityLevel.hot => 'Quente!',
  ProximityLevel.veryNear => 'Muito próximo',
  ProximityLevel.near => 'Próximo',
  ProximityLevel.approaching => 'Aproximando',
  ProximityLevel.far => 'Distante',
  ProximityLevel.veryFar => 'Muito distante',
  null => 'Procurando sinal...',
};
String radarStatus(BleStatus s) => switch (s) {
  BleStatus.preparing => 'Verificando Bluetooth...',
  BleStatus.scanning => 'Procurando a ESPpista...',
  BleStatus.permissionDenied => 'Permissão Bluetooth necessária.',
  BleStatus.error => 'Não foi possível iniciar o radar.',
  BleStatus.targetLost => 'Aguardando sinal...',
  _ => 'Procurando sinal...',
};
double signal(double? rssi) =>
    rssi == null ? 0 : ((rssi + 100) / 55).clamp(0, 1);
String time(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
