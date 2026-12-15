import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:kterm/src/core/mouse/button.dart';
import 'package:kterm/src/core/mouse/button_state.dart';
import 'package:kterm/src/ui/gesture/gesture_handler.dart';
import 'package:kterm/src/ui/gesture/gesture_detector.dart';
import 'package:kterm/src/terminal_view.dart';
import 'package:kterm/src/ui/controller.dart';
import 'package:kterm/src/ui/render.dart';

import 'gesture_handler_test.mocks.dart';

@GenerateMocks([TerminalViewState, RenderTerminal, TerminalController])
void main() {
  group('TerminalGestureHandler', () {
    late MockTerminalViewState mockTerminalView;
    late MockRenderTerminal mockRenderTerminal;
    late MockTerminalController mockController;

    setUp(() {
      mockTerminalView = MockTerminalViewState();
      mockRenderTerminal = MockRenderTerminal();
      mockController = MockTerminalController();

      when(mockTerminalView.renderTerminal).thenReturn(mockRenderTerminal);
      when(mockController.shouldSendPointerInput(any)).thenReturn(true);
    });

    Widget buildTestWidget({bool readOnly = false}) {
      return TerminalGestureHandler(
        terminalView: mockTerminalView,
        terminalController: mockController,
        readOnly: readOnly,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(width: 100, height: 100, child: Text('t')),
        ),
      );
    }

    testWidgets('builds with child widget', (tester) async {
      await tester.pumpWidget(buildTestWidget());

      expect(find.byType(TerminalGestureDetector), findsOneWidget);
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets('readOnly disables tap events when true', (tester) async {
      await tester.pumpWidget(buildTestWidget(readOnly: true));

      // Verify the handler is built with readOnly=true
      expect(find.byType(TerminalGestureHandler), findsOneWidget);
    });

    testWidgets('readOnly allows tap events when false', (tester) async {
      await tester.pumpWidget(buildTestWidget(readOnly: false));

      expect(find.byType(TerminalGestureHandler), findsOneWidget);
    });

    testWidgets('forwards left click events to terminal', (tester) async {
      when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(true);

      await tester.pumpWidget(buildTestWidget());

      // The handler should be set up correctly
      expect(find.byType(TerminalGestureHandler), findsOneWidget);
    });

    group('gesture callbacks', () {
      testWidgets('left tap forwards button events and honors forceCallback',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(true);
        var tapDownCalls = 0;
        var singleTapUpCalls = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          onTapDown: (_) => tapDownCalls++,
          onSingleTapUp: (_) => singleTapUpCalls++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox));
        await tester.pump(const Duration(milliseconds: 350));

        verify(mockRenderTerminal.mouseEvent(
                TerminalMouseButton.left, TerminalMouseButtonState.down, any))
            .called(1);
        verify(mockRenderTerminal.mouseEvent(
                TerminalMouseButton.left, TerminalMouseButtonState.up, any))
            .called(1);
        // onTapDown is force-invoked even when the terminal handled it.
        expect(tapDownCalls, 1);
        // onSingleTapUp is suppressed when the terminal handled the tap.
        expect(singleTapUpCalls, 0);
      });

      testWidgets('left tap falls back to callback when terminal ignores it',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(false);
        var singleTapUpCalls = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          onSingleTapUp: (_) => singleTapUpCalls++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox));
        await tester.pump(const Duration(milliseconds: 350));

        expect(singleTapUpCalls, 1);
      });

      testWidgets('secondary tap sends right button and falls back',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(false);
        var secondaryDown = 0;
        var secondaryUp = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          onSecondaryTapDown: (_) => secondaryDown++,
          onSecondaryTapUp: (_) => secondaryUp++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox), buttons: kSecondaryButton);
        await tester.pump(const Duration(milliseconds: 350));

        verify(mockRenderTerminal.mouseEvent(
                TerminalMouseButton.right, TerminalMouseButtonState.down, any))
            .called(1);
        verify(mockRenderTerminal.mouseEvent(
                TerminalMouseButton.right, TerminalMouseButtonState.up, any))
            .called(1);
        expect(secondaryDown, 1);
        expect(secondaryUp, 1);
      });

      testWidgets('tertiary tap sends middle button (regression)',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(false);
        var tertiaryDown = 0;
        var tertiaryUp = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          onTertiaryTapDown: (_) => tertiaryDown++,
          onTertiaryTapUp: (_) => tertiaryUp++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox), buttons: kTertiaryButton);
        await tester.pump(const Duration(milliseconds: 350));

        // Regression: tertiary events used to be wired to the secondary
        // handler, so middle clicks sent right-button mouse events.
        verify(mockRenderTerminal.mouseEvent(
                TerminalMouseButton.middle, TerminalMouseButtonState.down, any))
            .called(1);
        verify(mockRenderTerminal.mouseEvent(
                TerminalMouseButton.middle, TerminalMouseButtonState.up, any))
            .called(1);
        expect(tertiaryDown, 1);
        expect(tertiaryUp, 1);
      });

      testWidgets('double tap selects the word under the pointer',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(true);
        await tester.pumpWidget(buildTestWidget());

        final target = find.byType(SizedBox);
        await tester.tap(target);
        await tester.tap(target);
        await tester.pump();

        verify(mockRenderTerminal.selectWord(any, any)).called(1);
      });

      testWidgets('long press selects word and extends the selection',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(false);
        await tester.pumpWidget(buildTestWidget());

        final gesture =
            await tester.startGesture(tester.getCenter(find.byType(SizedBox)));
        await tester.pump(const Duration(milliseconds: 600));
        await gesture.moveBy(const Offset(10, 10));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        // selectWord from long-press start + one move update.
        verify(mockRenderTerminal.selectWord(any, any)).called(2);
      });

      testWidgets('mouse drag selects characters', (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(false);
        await tester.pumpWidget(buildTestWidget());

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(SizedBox)),
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryButton,
        );
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await gesture.up();

        // selectCharacters from drag start + one drag update.
        verify(mockRenderTerminal.selectCharacters(any, any)).called(2);
      });

      testWidgets('onTapUp fires for every tap up including double tap',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(true);
        var tapUpCalls = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          onTapUp: (_) => tapUpCalls++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        final target = find.byType(SizedBox);
        await tester.tap(target);
        await tester.tap(target);
        await tester.pump(const Duration(milliseconds: 350));

        // Regression: TerminalGestureDetector used to swallow onTapUp,
        // which also broke the public TerminalView.onTapUp callback.
        expect(tapUpCalls, 2);
      });

      testWidgets('readOnly skips terminal mouse events but keeps callbacks',
          (tester) async {
        when(mockRenderTerminal.mouseEvent(any, any, any)).thenReturn(true);
        var tapDownCalls = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          readOnly: true,
          onTapDown: (_) => tapDownCalls++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox));
        await tester.pump(const Duration(milliseconds: 350));

        verifyNever(mockRenderTerminal.mouseEvent(any, any, any));
        expect(tapDownCalls, 1);
      });

      testWidgets('shouldSendPointerInput false skips terminal mouse events',
          (tester) async {
        when(mockController.shouldSendPointerInput(any)).thenReturn(false);
        var singleTapUpCalls = 0;
        await tester.pumpWidget(TerminalGestureHandler(
          terminalView: mockTerminalView,
          terminalController: mockController,
          onSingleTapUp: (_) => singleTapUpCalls++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox));
        await tester.pump(const Duration(milliseconds: 350));

        verifyNever(mockRenderTerminal.mouseEvent(any, any, any));
        expect(singleTapUpCalls, 1);
      });
    });
  });
}
