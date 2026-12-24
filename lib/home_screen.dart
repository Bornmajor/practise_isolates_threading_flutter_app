import 'package:flutter/material.dart';
import 'package:practise_isolates_threading_flutter_app/experiments/freeze_test_screen.dart';
import 'package:practise_isolates_threading_flutter_app/experiments/json_parsing_screen.dart';

/// Lists the experiments. Add a tile here for each new one.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Flutter Threading Lab')),
      body: ListView(
        children: const [
          _ExperimentTile(
            title: 'Freeze test',
            subtitle: 'Direct, async, isolate and waiting',
            screen: FreezeTestScreen(),
          ),
          _ExperimentTile(
            title: 'JSON parsing',
            subtitle: 'When is an isolate worth its cost?',
            screen: JsonParsingScreen(),
          ),
        ],
      ),
    );
  }
}

class _ExperimentTile extends StatelessWidget {
  const _ExperimentTile({
    required this.title,
    required this.subtitle,
    required this.screen,
  });

  final String title;
  final String subtitle;
  final Widget screen;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => screen)),
    );
  }
}
