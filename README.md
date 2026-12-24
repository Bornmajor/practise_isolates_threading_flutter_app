# Flutter Threading Lab

A hands-on Flutter app for learning how Dart handles threading: the event loop,
`async`/`await`, concurrency and isolates. Each experiment is a small screen that
lets you see what freezes the UI and what keeps it smooth.

## The main idea

`async` does not move work to another thread. It only helps with *waiting*. Heavy
*computing* still freezes the UI unless it runs in another isolate.

| Your work is... | Examples | Use |
|---|---|---|
| Waiting | API calls, database, files | `async`/`await` |
| Computing for longer than a frame | Large JSON, image processing | `Isolate.run` |
| Computing repeatedly | Many heavy jobs in a row | A long-lived worker isolate |

## Experiments

| Experiment | What it shows | Status |
|---|---|---|
| [Freeze test](lib/experiments/freeze_test_screen.dart) | Running heavy work directly or in an `async` function freezes the spinner. An isolate, or simply waiting, does not. | Done |
| [JSON parsing](lib/experiments/json_parsing_screen.dart) | Small JSON is faster to parse directly. For large JSON, an isolate keeps the UI responsive. | Done |
| Concurrent vs parallel | `Future.wait` compared with several isolates. | Planned |
| Long-lived worker | Ports, progress, errors and cancelling. | Planned |

### Example result

Parsing about 20 MB of JSON (300,000 items) on a Windows PC, outside the app:

| | Total time | Main isolate blocked |
|---|---|---|
| Direct | 294–375 ms | 294–376 ms |
| `Isolate.run` | 466–517 ms | 29–35 ms |

The isolate takes longer in total, but the user barely notices it. Results vary
by device.

## Run the app

You need Flutter with Dart 3.13.2 or later, and a connected phone or emulator.

```sh
git clone https://github.com/Bornmajor/practise_isolates_threading_flutter_app.git
cd practise_isolates_threading_flutter_app
flutter pub get
flutter run
```

For realistic timings, use profile mode on a real device:

```sh
flutter run --profile
```

The app does not work properly on the web, because `dart:isolate` is not
supported there.

## Run the tests

```sh
flutter test
```

## Project structure

```text
lib/
  main.dart                     App setup
  home_screen.dart              List of experiments
  experiments/
    freeze_test_screen.dart
    json_parsing_screen.dart
docs/
  threading-and-isolates.md     The full guide
test/                           Tests for the experiments
```

To add an experiment, create a screen in `lib/experiments/` and add a tile for it
in `lib/home_screen.dart`.

## Learn the theory

The [threading and isolates guide](docs/threading-and-isolates.md) explains the
concepts behind the experiments:

- [The event loop](docs/threading-and-isolates.md#1-the-event-loop)
- [When to use an isolate](docs/threading-and-isolates.md#4-when-to-use-an-isolate)
- [Three ways to use isolates](docs/threading-and-isolates.md#5-three-ways-to-use-isolates)
- [Limitations of isolates](docs/threading-and-isolates.md#7-limitations-of-isolates)
- [Stopping work](docs/threading-and-isolates.md#8-stopping-work)
- [Common gotchas](docs/threading-and-isolates.md#9-common-gotchas)
