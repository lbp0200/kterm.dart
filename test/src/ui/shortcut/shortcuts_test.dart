import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:test/test.dart';
import 'package:kterm/src/ui/shortcut/shortcuts.dart';

void main() {
  group('defaultTerminalShortcuts', () {
    group('structure', () {
      test(
          'Given default terminal shortcuts, When accessed, Then returns non-empty map',
          () {
        // Act
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        expect(shortcuts.isNotEmpty, isTrue);
      });

      test(
          'Given default terminal shortcuts, When checked, Then contains copy intent',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        final hasCopy =
            shortcuts.values.any((v) => v is CopySelectionTextIntent);
        expect(hasCopy, isTrue);
      });

      test(
          'Given default terminal shortcuts, When checked, Then contains paste intent',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        final hasPaste = shortcuts.values.any((v) => v is PasteTextIntent);
        expect(hasPaste, isTrue);
      });

      test(
          'Given default terminal shortcuts, When checked, Then contains select all intent',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        final hasSelectAll =
            shortcuts.values.any((v) => v is SelectAllTextIntent);
        expect(hasSelectAll, isTrue);
      });

      test(
          'Given default terminal shortcuts, When checked, Then has at least 3 shortcuts',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        expect(shortcuts.length, greaterThanOrEqualTo(3));
      });

      test(
          'Given default terminal shortcuts, When checked, Then all values are non-null',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        for (final entry in shortcuts.entries) {
          expect(entry.value, isNotNull);
        }
      });

      test(
          'Given default terminal shortcuts, When checked, Then all keys are non-null',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        for (final key in shortcuts.keys) {
          expect(key, isNotNull);
        }
      });
    });

    group('intent mapping', () {
      test(
          'Given default terminal shortcuts, When checked, Then maps to valid intents',
          () {
        // Arrange
        final shortcuts = defaultTerminalShortcuts;

        // Assert
        for (final entry in shortcuts.entries) {
          expect(
            entry.value is CopySelectionTextIntent ||
                entry.value is PasteTextIntent ||
                entry.value is SelectAllTextIntent,
            isTrue,
            reason:
                'Each shortcut should map to Copy, Paste, or SelectAll intent',
          );
        }
      });
    });

    group('platform-specific shortcuts', () {
      test(
          'Given non-Apple platforms, When getting shortcuts, Then uses Ctrl-based shortcuts',
          () {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;

        final shortcuts = defaultTerminalShortcuts;

        debugDefaultTargetPlatformOverride = null;

        bool foundCtrlShiftC = false;
        bool foundCtrlV = false;
        bool foundCtrlA = false;
        for (final entry in shortcuts.entries) {
          final activator = entry.key;
          if (activator is SingleActivator) {
            if (activator.control == true &&
                activator.shift == true &&
                entry.value is CopySelectionTextIntent) {
              foundCtrlShiftC = true;
            }
            if (activator.control == true &&
                activator.shift != true &&
                entry.value is PasteTextIntent) {
              foundCtrlV = true;
            }
            if (activator.control == true &&
                entry.value is SelectAllTextIntent) {
              foundCtrlA = true;
            }
          }
        }

        expect(foundCtrlShiftC, isTrue, reason: 'Should have Ctrl+Shift+C for copy');
        expect(foundCtrlV, isTrue, reason: 'Should have Ctrl+V for paste');
        expect(foundCtrlA, isTrue, reason: 'Should have Ctrl+A for select all');
      });

      test(
          'Given Apple platforms, When getting shortcuts, Then uses Meta-based shortcuts',
          () {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;

        final shortcuts = defaultTerminalShortcuts;

        debugDefaultTargetPlatformOverride = null;

        bool foundMetaC = false;
        bool foundMetaV = false;
        bool foundMetaA = false;
        for (final entry in shortcuts.entries) {
          final activator = entry.key;
          if (activator is SingleActivator) {
            if (activator.meta == true &&
                entry.value is CopySelectionTextIntent) {
              foundMetaC = true;
            }
            if (activator.meta == true &&
                entry.value is PasteTextIntent) {
              foundMetaV = true;
            }
            if (activator.meta == true &&
                entry.value is SelectAllTextIntent) {
              foundMetaA = true;
            }
          }
        }

        expect(foundMetaC, isTrue, reason: 'Should have Meta+C for copy');
        expect(foundMetaV, isTrue, reason: 'Should have Meta+V for paste');
        expect(foundMetaA, isTrue, reason: 'Should have Meta+A for select all');
      });

      test(
          'Given iOS platform, When getting shortcuts, Then uses Meta-based shortcuts',
          () {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

        final shortcuts = defaultTerminalShortcuts;

        debugDefaultTargetPlatformOverride = null;

        bool foundMetaC = false;
        bool foundMetaV = false;
        for (final entry in shortcuts.entries) {
          final activator = entry.key;
          if (activator is SingleActivator) {
            if (activator.meta == true &&
                entry.value is CopySelectionTextIntent) {
              foundMetaC = true;
            }
            if (activator.meta == true &&
                entry.value is PasteTextIntent) {
              foundMetaV = true;
            }
          }
        }

        expect(foundMetaC, isTrue);
        expect(foundMetaV, isTrue);
      });

      test(
          'Given Windows platform, When getting shortcuts, Then uses Ctrl-based shortcuts',
          () {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;

        final shortcuts = defaultTerminalShortcuts;

        debugDefaultTargetPlatformOverride = null;

        bool foundCtrlShiftC = false;
        for (final entry in shortcuts.entries) {
          final activator = entry.key;
          if (activator is SingleActivator) {
            if (activator.control == true &&
                activator.shift == true &&
                entry.value is CopySelectionTextIntent) {
              foundCtrlShiftC = true;
            }
          }
        }

        expect(foundCtrlShiftC, isTrue);
      });

      test(
          'Given Android platform, When getting shortcuts, Then uses Ctrl-based shortcuts',
          () {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;

        final shortcuts = defaultTerminalShortcuts;

        debugDefaultTargetPlatformOverride = null;

        bool foundCtrlShiftC = false;
        for (final entry in shortcuts.entries) {
          final activator = entry.key;
          if (activator is SingleActivator) {
            if (activator.control == true &&
                activator.shift == true &&
                entry.value is CopySelectionTextIntent) {
              foundCtrlShiftC = true;
            }
          }
        }

        expect(foundCtrlShiftC, isTrue);
      });
    });
  });
}
