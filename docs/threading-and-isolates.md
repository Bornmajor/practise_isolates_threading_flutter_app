# Threading and isolates in Dart and Flutter

Dart does not assign your code to threads based on the task. There is no
equivalent of Kotlin's `Dispatchers.IO` or `Dispatchers.Default`. All your code
runs on one thread, inside one *isolate*, unless you explicitly start another.

| Your work is... | Use |
|---|---|
| Waiting (network, database, files, timers) | `async`/`await` |
| Computing for longer than a frame | `Isolate.run` |
| Computing repeatedly | A long-lived worker isolate |

## Contents

1. [The event loop](#1-the-event-loop)
2. [`async` does not mean another thread](#2-async-does-not-mean-another-thread)
3. [What an isolate is](#3-what-an-isolate-is)
4. [When to use an isolate](#4-when-to-use-an-isolate)
5. [Three ways to use isolates](#5-three-ways-to-use-isolates)
6. [Flutter's own threads](#6-flutters-own-threads)
7. [Limitations of isolates](#7-limitations-of-isolates)
8. [Stopping work](#8-stopping-work)
9. [Common gotchas](#9-common-gotchas)
10. [Check your understanding](#10-check-your-understanding)
11. [Further reading](#11-further-reading)

## 1. The event loop

Each isolate has its own memory, runs one piece of Dart code at a time, and has
an event loop with two queues:

1. **Microtask queue**: high priority, and fully drained first. For example,
   `await` continuations on completed futures.
2. **Event queue**: taps, timers, I/O results and drawing frames.

```dart
void main() {
  print('1');
  Future(() => print('4: event queue'));
  Future.microtask(() => print('3: microtask'));
  print('2');
}
// Prints 1, 2, 3, 4
```

Synchronous code always finishes first. Nothing else in the isolate can
interrupt it, so a long loop on the main isolate freezes the app.

## 2. `async` does not mean another thread

`await` means "pause this function and let the event loop do other work until
the result is ready". It does not move your code to another thread.

This does not block, because the operating system and the Dart runtime do the
waiting (`http` here is the `http` package):

```dart
final response = await http.get(url);
```

This freezes the UI, even though it is marked `async`:

```dart
Future<int> sum() async {
  var total = 0;
  for (var i = 0; i < 2000000000; i++) {
    total += i;
  }
  return total;
}
```

The distinction that matters is between two kinds of work:

| Work | Examples | Use |
|---|---|---|
| **Waiting** (I/O-bound) | HTTP, database, files, timers | `async`/`await` |
| **Computing** (CPU-bound) | Huge JSON, image processing, encryption | An isolate |

## 3. What an isolate is

An isolate is an independent worker with its own memory and event loop. Isolates
can run in parallel on different CPU cores. Your app starts in the *main
isolate*, which is where all Flutter UI code runs.

Unlike typical threads, isolates do not share mutable state. They communicate by
passing messages. That avoids data races on ordinary Dart objects, so you do not
need locks.

```dart
import 'dart:isolate';

int counter = 0;

Future<void> main() async {
  await Isolate.run(() => counter++);
  print(counter); // 0: the other isolate changed its own copy
}
```

Messages are usually copied, so sending large mutable data has a cost. Two
exceptions help: immutable objects such as strings can be shared, and the result
of `Isolate.run` is handed over rather than copied.

## 4. When to use an isolate

A frame has about 16 ms at 60 Hz, or 8 ms at 120 Hz. If synchronous work exceeds
that, the app drops frames and stutters ("jank").

- **Use one for** parsing large JSON, processing images, encryption, or heavy
  sorting and filtering.
- **Avoid one for** ordinary API calls or tiny tasks, where startup and copying
  can cost more than the work itself.

Measure first with the DevTools Performance view, in profile mode on a real
device:

```sh
flutter run --profile
```

## 5. Three ways to use isolates

| API | Best for | Web |
|---|---|---|
| `Isolate.run` | One-off work. The default choice | Not supported |
| `compute` | One-off work in apps that also target web | Runs on the main thread |
| `Isolate.spawn` | Repeated jobs or streams of results | Not supported |

### `Isolate.run`

Starts an isolate, returns the result, forwards errors and shuts down.

```dart
import 'dart:convert';
import 'dart:isolate';

Future<List<dynamic>> parseItems(String body) {
  return Isolate.run(() => jsonDecode(body) as List<dynamic>);
}
```

### `compute`

Flutter's equivalent. It compiles for web, but there it runs on the main thread,
so heavy work still blocks the UI.

```dart
import 'dart:convert';

import 'package:flutter/foundation.dart';

List<dynamic> parse(String body) => jsonDecode(body) as List<dynamic>;

Future<List<dynamic>> parseItems(String body) => compute(parse, body);
```

### `Isolate.spawn` with ports

A long-lived worker avoids paying the startup cost for every job. A
`ReceivePort` is an inbox, and a `SendPort` is the address used to post to it.

```dart
import 'dart:isolate';

void worker(SendPort toMain) {
  final inbox = ReceivePort();
  toMain.send(inbox.sendPort); // Tell main how to reach us

  inbox.listen((message) {
    final (int n, SendPort reply) = message as (int, SendPort);
    reply.send(n * n);
  });
}

Future<void> main() async {
  final fromWorker = ReceivePort();
  final isolate = await Isolate.spawn(worker, fromWorker.sendPort);
  final toWorker = await fromWorker.first as SendPort;

  final reply = ReceivePort();
  toWorker.send((12, reply.sendPort));
  print(await reply.first); // 144

  isolate.kill();
}
```

This is the minimum needed to show the idea. A real worker also needs error
handling, otherwise a failed job can leave the caller waiting forever.

## 6. Flutter's own threads

The Flutter engine uses several threads, but you do not schedule work on them:

- **UI**: runs your Dart code (build, layout, paint).
- **Raster**: turns the result into pixels, usually via the GPU.
- **Platform**: runs native code and plugins.
- **I/O**: handles engine work such as image loading.

Since Flutter 3.29, the UI and platform threads are merged by default on Android
and iOS. Slow native code on the platform thread can therefore also stall your
Dart UI.

## 7. Limitations of isolates

### No shared memory

Each isolate has its own copy of variables. Changing one inside an isolate does
not change the original:

```dart
var total = 0;
await Isolate.run(() {
  total = heavyWork(1000); // Changes the isolate's copy
});
print(total); // Still 0
```

Return the result instead:

```dart
final total = await Isolate.run(() => heavyWork(1000));
```

### Starting and sending data has a cost

Starting an isolate takes time, and most data you send in is copied. For a tiny
job, that can cost more than the job itself. Copying a very large list or map can
also briefly block the UI, because the sending isolate does the copying.

- Use isolates only for work long enough to drop frames.
- Send only what is needed. For example, send a file path and let the isolate
  read the file.
- For repeated jobs, keep one worker alive instead of starting a new isolate each
  time.

One job does not finish sooner in an isolate. The benefit is that the UI stays
smooth. To finish sooner, split the work across several isolates.

### CPU cores limit how many run at once

You can start more isolates than you have cores, but only about as many as you
have cores can run at the same moment. The rest take turns, and each one uses
memory. For heavy work, a sensible starting point is one fewer than the number of
cores, which leaves room for the UI:

```dart
import 'dart:io';
import 'dart:math';

final workers = max(1, Platform.numberOfProcessors - 1);
```

On phones, 2 to 4 is often plenty. Share many jobs between a few long-lived
workers rather than starting one isolate per job.

### No access to the UI

Widgets, `BuildContext` and `setState` belong to the main isolate. Calculate in
the background, then update the UI after `await`:

```dart
final total = await Isolate.run(() => heavyWork(1000)); // Background
if (!mounted) return;
setState(() => _total = total); // Main isolate
```

### Some things cannot be sent

Numbers, strings, lists, maps and most simple objects are fine. Objects tied to a
live resource, such as an open socket or a `ReceivePort`, are not, and sending one
throws an error.

This often happens by accident. Using a field inside `Isolate.run` in a `State`
class captures `this`, including anything unsendable it holds. Pass the value to
a top-level or static function that builds the closure:

```dart
// Risky inside a State class: captures `this` through the field `_body`
final items = await Isolate.run(() => jsonDecode(_body));

// Safe: parseItems is top-level, so its closure only captures its argument
final items = await parseItems(_body);
```

### Not available on the web

`dart:isolate` does not work in web apps, and `compute` runs on the main thread
there. `async`/`await` works normally, so waiting is not a problem. For heavy
computing, choose one of these:

| Option | Best for |
|---|---|
| Do the work on a server | Very heavy work, or work you can move off the device |
| Split it into chunks | Loops you control. The simplest option in Dart |
| A web worker | Real background work in the browser. Needs a separately compiled script and message passing |

Splitting into chunks keeps everything on one thread, but gives the event loop a
turn between chunks so the UI can draw:

```dart
Future<int?> heavyWorkInChunks(
  int iterations, {
  required bool Function() isCancelled,
}) async {
  const chunkSize = 2000000; // Each chunk should take well under one frame
  var total = 0;
  for (var start = 0; start < iterations; start += chunkSize) {
    if (isCancelled()) return null;
    final end = min(start + chunkSize, iterations); // From dart:math
    for (var i = start; i < end; i++) {
      total += i;
    }
    await Future<void>.delayed(Duration.zero); // Let the UI draw a frame
  }
  return total;
}
```

## 8. Stopping work

A `Future` has no cancel method. What you can stop depends on the work:

| Work | How to stop it |
|---|---|
| `Timer` | `timer.cancel()` |
| Stream | `subscription.cancel()` |
| Your own loop | Check a flag between chunks, as in `heavyWorkInChunks` above |
| `Isolate.spawn` | `isolate.kill(priority: Isolate.immediate)` |
| `Isolate.run` or `compute` | Not possible: they do not give you the isolate |

`future.timeout(...)` only stops *waiting*. The work itself carries on.

To make heavy work stoppable, start it with `Isolate.spawn` and keep the
`Isolate`:

```dart
import 'dart:async';
import 'dart:isolate';

void worker((int, SendPort) message) {
  final (iterations, reply) = message;
  reply.send(heavyWork(iterations));
}

Future<void> main() async {
  final port = ReceivePort();
  final isolate = await Isolate.spawn(
    worker,
    (3000000000, port.sendPort),
    onExit: port.sendPort, // Sends null when the isolate stops
  );

  // Stand-in for a Cancel button
  Timer(const Duration(milliseconds: 200), () {
    isolate.kill(priority: Isolate.immediate);
  });

  final result = await port.first;
  print(result ?? 'Cancelled');
}
```

- **Use `Isolate.immediate`.** The default priority waits for the isolate to
  return to its event loop, so a running loop finishes first.
- **Set `onExit`.** Otherwise, the caller waits forever for a result that never
  comes. `null` here means the worker stopped without a result, which also
  happens if it crashes.
- **Killing is abrupt.** `finally` blocks may not run, so a half-written file can
  be left behind. For work that needs cleaning up, send the worker a "stop"
  message and have it check between chunks.

## 9. Common gotchas

### Plugins need setup

Call `BackgroundIsolateBinaryMessenger.ensureInitialized(token)` in the
background isolate before using a plugin. Get the token on the main isolate from
`RootIsolateToken.instance`. Not every plugin supports this.

### `Future.wait` is concurrent, not parallel

It overlaps waiting, but does not spread Dart computation across cores.

### Isolates are not background services

They stop when the OS kills your app. Use something like the `workmanager`
package for scheduled work.

## 10. Check your understanding

You download a 20 MB JSON file, then parse it. Which part needs an isolate, and
why?

<details>
<summary>Answer</summary>

The parsing. Downloading is waiting, so `await` is enough and the UI stays
responsive. `jsonDecode` is synchronous computation, and on 20 MB it takes far
longer than one frame, so it should run in `Isolate.run`.

</details>

## 11. Further reading

- [Concurrency in Dart](https://dart.dev/language/concurrency)
- [Isolates](https://dart.dev/language/isolates)
- [Concurrency and isolates in Flutter](https://docs.flutter.dev/perf/isolates)
- [Flutter performance profiling](https://docs.flutter.dev/perf/ui-performance)
