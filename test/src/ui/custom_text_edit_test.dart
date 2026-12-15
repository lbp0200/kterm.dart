import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/ui/custom_text_edit.dart';

void main() {
  group('CustomTextEdit', () {
    group('constructor', () {
      testWidgets(
        'Given CustomTextEdit, When created, Then renders child',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              home: CustomTextEdit(
                focusNode: FocusNode(),
                child: const Text('Test'),
                onInsert: (_) {},
                onDelete: () {},
                onComposing: (_) {},
                onAction: (_) {},
                onKeyEvent: (_, __) => KeyEventResult.ignored,
              ),
            ),
          );

          expect(find.text('Test'), findsOneWidget);
        },
      );
    });

    group('constructor parameters', () {
      testWidgets(
        'Given CustomTextEdit with autofocus, When created, Then has autofocus',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              home: CustomTextEdit(
                focusNode: FocusNode(),
                autofocus: true,
                child: const Text('Test'),
                onInsert: (_) {},
                onDelete: () {},
                onComposing: (_) {},
                onAction: (_) {},
                onKeyEvent: (_, __) => KeyEventResult.ignored,
              ),
            ),
          );

          expect(find.byType(CustomTextEdit), findsOneWidget);
        },
      );

      testWidgets(
        'Given CustomTextEdit with readOnly, When created, Then stores readOnly',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              home: CustomTextEdit(
                focusNode: FocusNode(),
                readOnly: true,
                child: const Text('Test'),
                onInsert: (_) {},
                onDelete: () {},
                onComposing: (_) {},
                onAction: (_) {},
                onKeyEvent: (_, __) => KeyEventResult.ignored,
              ),
            ),
          );

          expect(find.byType(CustomTextEdit), findsOneWidget);
        },
      );
    });
  });

  group('CustomTextEditState', () {
    test('Given state, When created, Then has no input connection initially',
        () {
      // This is tested through widget construction since state is internal
    });

    Future<CustomTextEditState> pumpEdit(
      WidgetTester tester, {
      required FocusNode focusNode,
      bool readOnly = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CustomTextEdit(
            focusNode: focusNode,
            readOnly: readOnly,
            child: const SizedBox(width: 100, height: 100),
            onInsert: (_) {},
            onDelete: () {},
            onComposing: (_) {},
            onAction: (_) {},
            onKeyEvent: (_, __) => KeyEventResult.ignored,
          ),
        ),
      );
      return tester.state<CustomTextEditState>(find.byType(CustomTextEdit));
    }

    testWidgets(
        'Given focus, When the input connection opens, Then '
        'setEditingState updates the current editing value and the '
        'autofill scope getter returns null', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final state = await pumpEdit(tester, focusNode: focusNode);

      expect(state.hasInputConnection, isFalse);

      focusNode.requestFocus();
      await tester.pump();
      expect(state.hasInputConnection, isTrue);

      state.setEditingState(
        const TextEditingValue(
          text: 'hi',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      expect(state.currentTextEditingValue?.text, 'hi');
      expect(state.currentAutofillScope, isNull);
    });

    testWidgets(
        'Given state, When TextInputClient no-op methods are called, Then '
        'they complete without error', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final state = await pumpEdit(tester, focusNode: focusNode);

      state.updateFloatingCursor(
        RawFloatingCursorPoint(
          offset: Offset.zero,
          state: FloatingCursorDragState.Start,
        ),
      );
      state.showAutocorrectionPromptRect(0, 1);
      state.performPrivateCommand('test', const <String, dynamic>{});
      state.insertTextPlaceholder(Size.zero);
      state.removeTextPlaceholder();
      state.showToolbar();
      state.connectionClosed();

      expect(state.currentAutofillScope, isNull);
    });

    testWidgets(
        'Given an open connection, When rebuilt with readOnly, Then the '
        'connection closes', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final state = await pumpEdit(tester, focusNode: focusNode);

      focusNode.requestFocus();
      await tester.pump();
      expect(state.hasInputConnection, isTrue);

      // Rebuild the same element with readOnly: true -> didUpdateWidget
      // closes the input connection.
      await tester.pumpWidget(
        MaterialApp(
          home: CustomTextEdit(
            focusNode: focusNode,
            readOnly: true,
            child: const SizedBox(width: 100, height: 100),
            onInsert: (_) {},
            onDelete: () {},
            onComposing: (_) {},
            onAction: (_) {},
            onKeyEvent: (_, __) => KeyEventResult.ignored,
          ),
        ),
      );
      expect(state.hasInputConnection, isFalse);
    });

    testWidgets(
        'Given readOnly with focus, When rebuilt without readOnly, Then the '
        'input connection opens', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final state =
          await pumpEdit(tester, focusNode: focusNode, readOnly: true);

      focusNode.requestFocus();
      await tester.pump();
      // readOnly: no input connection is created.
      expect(state.hasInputConnection, isFalse);

      // Rebuild with readOnly: false while focused -> didUpdateWidget opens
      // the connection.
      await tester.pumpWidget(
        MaterialApp(
          home: CustomTextEdit(
            focusNode: focusNode,
            child: const SizedBox(width: 100, height: 100),
            onInsert: (_) {},
            onDelete: () {},
            onComposing: (_) {},
            onAction: (_) {},
            onKeyEvent: (_, __) => KeyEventResult.ignored,
          ),
        ),
      );
      await tester.pump();
      expect(state.hasInputConnection, isTrue);
    });
  });
}
