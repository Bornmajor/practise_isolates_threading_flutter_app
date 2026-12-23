import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/material.dart';

const _smallCount = 10;
const _largeCount = 300000; // About 20 MB of text

/// Creates JSON text like an API would return.
String makeJson(int count) {
  return jsonEncode([
    for (var i = 0; i < count; i++)
      {'id': i, 'name': 'User $i', 'email': 'user$i@example.com'},
  ]);
}

/// Blocks the current isolate until all the text is parsed.
List<dynamic> parseDirect(String text) => jsonDecode(text) as List<dynamic>;

/// Parses in another isolate, so this one stays free to draw frames.
Future<List<dynamic>> parseInIsolate(String text) {
  return Isolate.run(() => parseDirect(text));
}

/// Creating the large text is heavy too, so it also happens in an isolate.
Future<String> makeJsonInIsolate(int count) {
  return Isolate.run(() => makeJson(count));
}

class JsonParsingScreen extends StatefulWidget {
  const JsonParsingScreen({super.key});

  @override
  State<JsonParsingScreen> createState() => _JsonParsingScreenState();
}

class _JsonParsingScreenState extends State<JsonParsingScreen> {
  final String _smallJson = makeJson(_smallCount);
  String _largeJson = '';

  String _status = 'Preparing the JSON...';
  bool _isBusy = true;

  @override
  void initState() {
    super.initState();
    _prepareLargeJson();
  }

  Future<void> _prepareLargeJson() async {
    String status;
    try {
      _largeJson = await makeJsonInIsolate(_largeCount);
      status = 'Press a button';
    } catch (error) {
      status = 'Could not prepare the JSON: $error';
    }

    if (!mounted) return;
    setState(() {
      _isBusy = _largeJson.isEmpty;
      _status = status;
    });
  }

  Future<void> _run(
    String name,
    FutureOr<List<dynamic>> Function() parse,
  ) async {
    setState(() {
      _isBusy = true;
      _status = '$name: running...';
    });
    // Let "running..." appear before the direct version blocks the UI.
    await WidgetsBinding.instance.endOfFrame;

    // The timer should fire every few milliseconds. The longest gap between
    // two ticks shows how long the main isolate was blocked.
    final stopwatch = Stopwatch()..start();
    var lastTick = 0;
    var longestGap = 0;
    void tick() {
      final now = stopwatch.elapsedMilliseconds;
      longestGap = max(longestGap, now - lastTick);
      lastTick = now;
    }

    final timer = Timer.periodic(
      const Duration(milliseconds: 4),
      (_) => tick(),
    );

    String result;
    try {
      final items = await parse();
      tick();
      result =
          '$name: ${items.length} items\n'
          'Total time: ${stopwatch.elapsedMilliseconds} ms\n'
          'UI blocked: $longestGap ms';
    } catch (error) {
      result = '$name failed: $error';
    } finally {
      timer.cancel();
    }

    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _status = result;
    });
  }

  Widget _parseButton(String name, FutureOr<List<dynamic>> Function() parse) {
    return ElevatedButton(
      onPressed: _isBusy ? null : () => _run(name, parse),
      child: Text(name),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('JSON parsing')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            spacing: 24,
            children: [
              const CircularProgressIndicator(),
              _parseButton('Small direct', () => parseDirect(_smallJson)),
              _parseButton('Small isolate', () => parseInIsolate(_smallJson)),
              _parseButton('Large direct', () => parseDirect(_largeJson)),
              _parseButton('Large isolate', () => parseInIsolate(_largeJson)),
              Text(_status, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
