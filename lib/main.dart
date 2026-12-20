import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dungeon_view.dart';
import 'exploration.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wireframe Dungeon',
      home: const ExplorationScreen(),
    );
  }
}

enum _ExplorationAction { forward, turnLeft, turnRight }

class ExplorationScreen extends StatefulWidget {
  const ExplorationScreen({super.key});

  @override
  State<ExplorationScreen> createState() => _ExplorationScreenState();
}

class _ExplorationScreenState extends State<ExplorationScreen> {
  final _map = DungeonMap.fixed;
  var _player = PlayerState.initial;

  void _perform(_ExplorationAction action) {
    setState(() {
      _player = switch (action) {
        _ExplorationAction.forward => _player.moveForward(_map),
        _ExplorationAction.turnLeft => _player.turnLeft(),
        _ExplorationAction.turnRight => _player.turnRight(),
      };
    });
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final action = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.keyW => _ExplorationAction.forward,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.keyA => _ExplorationAction.turnLeft,
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.keyD => _ExplorationAction.turnRight,
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _perform(action);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Focus(
          autofocus: true,
          onKeyEvent: _handleKey,
          child: Column(
            children: [
              Expanded(
                child: DungeonView(map: _map, player: _player),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 64,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _perform(_ExplorationAction.turnLeft),
                              child: const Text('左旋回'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 64,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _perform(_ExplorationAction.forward),
                              child: const Text('前進'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 64,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _perform(_ExplorationAction.turnRight),
                              child: const Text('右旋回'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
