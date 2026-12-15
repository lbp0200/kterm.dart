// Real widget tests for the TerminalActions widget: they pump the widget
// tree and dispatch the intents through the framework's Actions mechanism.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/ui/shortcut/actions.dart';
import 'package:kterm/src/terminal.dart';
import 'package:kterm/src/ui/controller.dart';
import 'package:kterm/src/ui/selection_mode.dart';

void main() {
  const actionTargetKey = Key('actionTarget');

  late List<String> capturedClipboard;

  setUp(() {
    capturedClipboard = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': 'pasted clipboard text'};
      }
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments;
        if (args is Map && args['text'] is String) {
          capturedClipboard.add(args['text'] as String);
        }
        return null;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget buildApp({
    required Terminal terminal,
    required TerminalController controller,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: TerminalActions(
          terminal: terminal,
          controller: controller,
          child: Container(
            key: actionTargetKey,
            width: 10,
            height: 10,
            color: Colors.black,
          ),
        ),
      ),
    );
  }

  testWidgets('renders the child', (tester) async {
    final terminal = Terminal();
    final controller = TerminalController();
    await tester
        .pumpWidget(buildApp(terminal: terminal, controller: controller));
    expect(find.byKey(actionTargetKey), findsOneWidget);
  });

  testWidgets('select all intent selects the written buffer', (tester) async {
    final terminal = Terminal();
    final controller = TerminalController();
    terminal.resize(80, 24);
    terminal.write('Line 1\nLine 2\nLine 3');

    await tester
        .pumpWidget(buildApp(terminal: terminal, controller: controller));

    final context = tester.element(find.byKey(actionTargetKey));
    Actions.invoke(
        context, const SelectAllTextIntent(SelectionChangedCause.keyboard));
    await tester.pumpAndSettle();

    final selection = controller.selection;
    expect(selection, isNotNull);
    expect(selection!.begin.y, equals(0));
    expect(selection.end.y, equals(23));
  });

  testWidgets('copy intent copies the selected text to the clipboard',
      (tester) async {
    final terminal = Terminal();
    final controller = TerminalController();
    terminal.resize(80, 24);
    terminal.write('Test content');

    final anchor = terminal.buffer.createAnchor(0, 0);
    final extent = terminal.buffer.createAnchor(4, 0);
    controller.setSelection(anchor, extent, mode: SelectionMode.line);

    await tester
        .pumpWidget(buildApp(terminal: terminal, controller: controller));

    final context = tester.element(find.byKey(actionTargetKey));
    Actions.invoke(context, CopySelectionTextIntent.copy);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    expect(capturedClipboard, isNotEmpty);
    expect(capturedClipboard.first, equals('Test'));
  });

  testWidgets('paste intent sends the clipboard text through onOutput',
      (tester) async {
    final terminal = Terminal();
    final controller = TerminalController();
    terminal.resize(80, 24);
    terminal.write('abc');

    final outputs = <String>[];
    terminal.onOutput = outputs.add;

    await tester
        .pumpWidget(buildApp(terminal: terminal, controller: controller));

    final context = tester.element(find.byKey(actionTargetKey));
    Actions.invoke(
        context, const PasteTextIntent(SelectionChangedCause.keyboard));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    expect(outputs, contains('pasted clipboard text'));
  });

  testWidgets('copy intent without selection does not write clipboard',
      (tester) async {
    final terminal = Terminal();
    final controller = TerminalController();
    terminal.resize(80, 24);
    terminal.write('nothing selected');

    await tester
        .pumpWidget(buildApp(terminal: terminal, controller: controller));

    final context = tester.element(find.byKey(actionTargetKey));
    Actions.invoke(context, CopySelectionTextIntent.copy);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    expect(capturedClipboard, isEmpty);
  });

  testWidgets('paste intent clears the current selection', (tester) async {
    final terminal = Terminal();
    final controller = TerminalController();
    terminal.resize(80, 24);
    terminal.write('Test content');

    final anchor = terminal.buffer.createAnchor(0, 0);
    final extent = terminal.buffer.createAnchor(4, 0);
    controller.setSelection(anchor, extent, mode: SelectionMode.line);
    expect(controller.selection, isNotNull);

    await tester
        .pumpWidget(buildApp(terminal: terminal, controller: controller));

    final context = tester.element(find.byKey(actionTargetKey));
    Actions.invoke(
        context, const PasteTextIntent(SelectionChangedCause.keyboard));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    expect(controller.selection, isNull);
  });
}
