// main.dart: a small Flutter application: one screen, one button, and two ways to leave Dart.
//
// The platform channel sends messages to Java through the engine, from thread to thread.
// dart:ffi calls a C function directly, as JNI does for Java. The program measures both.
import 'dart:ffi';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const CrossApp());

// [snippet:channel]
/// The same name is given to a MethodChannel in MainActivity.java.
const channel = MethodChannel('org.example.cross/device');

/// A function of the C library, which is already loaded in the process.
final int Function() getpid =
    DynamicLibrary.process().lookupFunction<Int32 Function(), int Function()>('getpid');

/// Runs both calls many times and returns the two averages.
Future<String> measure() async {
  const channelCalls = 2000, ffiCalls = 2000000;
  final watch = Stopwatch()..start();
  for (var i = 0; i < channelCalls; i++) {
    await channel.invokeMethod<String>('describe');
  }
  final perMessage = watch.elapsedMicroseconds / channelCalls;
  watch.reset();
  for (var i = 0; i < ffiCalls; i++) {
    getpid();
  }
  final perCall = watch.elapsedMicroseconds * 1000 / ffiCalls;
  return 'channel ${perMessage.toStringAsFixed(1)} us, ffi ${perCall.toStringAsFixed(1)} ns';
}
// [/snippet]

/// The root of the tree of widgets: theme and first page.
class CrossApp extends StatelessWidget {
  const CrossApp({super.key});

  /// Describes the widgets; Flutter calls it when they must be built.
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Cross',
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: const HomePage(),
      );
}

/// The only page. Its state is in a separate object, which survives the rebuilds.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

// [snippet:state]
class _HomePageState extends State<HomePage> {
  String device = '...', timing = '...';
  int count = 0;

  /// Called once: asks the Java side for the name of the device, then measures.
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final name = await channel.invokeMethod<String>('describe');
    setState(() => device = name ?? 'unknown');    // marks the widget dirty: next frame
    final result = await measure();
    debugPrint('cross: $result');                  // goes to logcat with the tag "flutter"
    setState(() => timing = result);
  }

  /// Describes the screen for the present state. No view of Android is created.
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Flutter on Android')),
        body: Center(child: Text('$device\n$timing\ncount: $count')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => setState(() => count++),
          label: const Text('Add'),
        ),
      );
}
// [/snippet]
