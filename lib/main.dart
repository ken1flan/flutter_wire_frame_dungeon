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
      home: Scaffold(
        body: SafeArea(
          child: DungeonView(
            map: DungeonMap.fixed,
            player: PlayerState.initial,
          ),
        ),
      ),
    );
  }
}
