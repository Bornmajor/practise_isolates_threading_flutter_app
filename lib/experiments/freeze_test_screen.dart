import 'dart:async';
import 'dart:isolate';

import 'package:flutter/material.dart';

/// Adjust this until "Direct" takes about 2 seconds on your device.
const _iterations = 1000000000;

// These are top-level functions so that the isolate closure captures only
// [iterations], and never the widget or its state.

/// CPU-heavy work: nothing else in the same isolate can run until it returns.
int heavyWork(int iterations) {
  var total = 0;
  for (var i = 0; i < iterations; i++) {
    total += i;
  }
  return total;
}

/// Still freezes the UI: `async` does not move the work to another thread.
Future<int> runAsync(int iterations) async => heavyWork(iterations);

/// Keeps the UI smooth: the work happens in another isolate, which sends the
/// result back.
Future<int> runIsolate(int iterations) {
  return Isolate.run(() => heavyWork(iterations));
}

/// Keeps the UI smooth: this only waits, so the event loop stays free.
Future<void> runWait() => Future.delayed(const Duration(seconds: 2));

class FreezeTestScreen extends StatefulWidget {
  const FreezeTestScreen({super.key});

  @override
  State<FreezeTestScreen> createState() => _FreezeTestScreenState();
}

class _FreezeTestScreenState extends State<FreezeTestScreen> {
  String _status = 'Press a button';
  bool _isRunning = false;

  Future<void> _run(String name, FutureOr<void> Function() task) async {
    setState(() {
      _isRunning = true;
      _status = '$name: running...';
    });

    final stopwatch = Stopwatch()..start();
    String result;
    try {
      await task();
      result = '$name: ${stopwatch.elapsedMilliseconds} ms';
    } catch (error) {
      result = '$name failed: $error';
    }

    // The screen may have been closed while the task was running.
    if (!mounted) return;
    setState(() {
      _isRunning = false;
      _status = result;
    });
  }

  Widget _taskButton(String name, FutureOr<void> Function() task) {
    return ElevatedButton(
      onPressed: _isRunning ? null : () => _run(name, task),
      child: Text(name),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Freeze test')),
      body: Center(
        child: Column(
          spacing: 32,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            _taskButton('Direct', () => heavyWork(_iterations)),
            _taskButton('Async', () => runAsync(_iterations)),
            _taskButton('Isolate', () => runIsolate(_iterations)),
            _taskButton('Wait', runWait),
            Text(_status),
          ],
        ),
      ),
    );
  }
}
