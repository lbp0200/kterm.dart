import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kterm/src/ui/controller.dart';

/// A search bar widget for terminal search functionality.
class TerminalSearchBar extends StatefulWidget {
  const TerminalSearchBar({
    super.key,
    required this.controller,
    this.onClose,
    this.autoFocus = true,
    this.searchBackgroundColor,
    this.searchBorderColor,
  });

  final TerminalController controller;
  final VoidCallback? onClose;
  final bool autoFocus;

  /// Custom background color for the search bar.
  /// If not provided, defaults to theme-dependent colors.
  final Color? searchBackgroundColor;

  /// Custom border color for the search bar.
  /// If not provided, defaults to theme-dependent colors.
  final Color? searchBorderColor;

  @override
  State<TerminalSearchBar> createState() => _TerminalSearchBarState();
}

class _TerminalSearchBarState extends State<TerminalSearchBar> {
  late final TextEditingController _textController;
  late final FocusNode _searchFocusNode;
  final _searchScopeNode = FocusScopeNode(debugLabel: 'TerminalSearchBarScope');
  final _keyboardListenerFocusNode =
      FocusNode(debugLabel: 'TerminalSearchBarKeyboardListener');

  @override
  void initState() {
    super.initState();
    _textController =
        TextEditingController(text: widget.controller.searchPattern ?? '');
    _searchFocusNode = FocusNode(debugLabel: 'TerminalSearchBar');

    _textController.addListener(_onTextChanged);

    widget.controller.addListener(_onControllerChanged);

    // Auto focus after build - guard against being disposed/unmounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.autoFocus && _searchFocusNode.canRequestFocus) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _searchFocusNode.dispose();
    _keyboardListenerFocusNode.dispose();
    _searchScopeNode.dispose();
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onTextChanged() {
    widget.controller.search(_textController.text);
  }

  void _onControllerChanged() {
    // Sync text if changed externally
    if (_textController.text != (widget.controller.searchPattern ?? '')) {
      _textController.text = widget.controller.searchPattern ?? '';
    }
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        widget.onClose?.call();
      } else if (event.logicalKey == LogicalKeyboardKey.enter) {
        // Enter - search next
        if (HardwareKeyboard.instance.isShiftPressed) {
          widget.controller.searchPrevious();
        } else {
          widget.controller.searchNext();
        }
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        widget.controller.searchPrevious();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        widget.controller.searchNext();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Use custom colors or fall back to theme-dependent defaults
    final backgroundColor = widget.searchBackgroundColor ??
        (isDark ? const Color(0xFF252526) : Colors.white);
    final borderColor = widget.searchBorderColor ??
        (isDark ? const Color(0xFF3C3C3C) : Colors.grey.shade300);
    final inputTextColor = isDark ? Colors.white : Colors.black;
    final iconColor = isDark ? Colors.white70 : Colors.black54;

    // Isolate search bar focus from TerminalView's focus tree and avoid
    // reusing the same FocusNode for both KeyboardListener and TextField,
    // which would trigger "child == parent" reparent assertion.
    return FocusScope(
      node: _searchScopeNode,
      child: KeyboardListener(
        focusNode: _keyboardListenerFocusNode,
        onKeyEvent: _handleKeyEvent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: backgroundColor,
            border: Border(
              bottom: BorderSide(color: borderColor),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Below 420px, stack the bar: input on top, buttons below, so
              // the touch targets stay on screen instead of overflowing.
              final isNarrow = constraints.maxWidth < 420;
              if (isNarrow) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildInput(isDark, inputTextColor, borderColor, theme),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildIconButton(
                          Icons.keyboard_arrow_up,
                          'Previous search result',
                          'Previous match (Shift+F3)',
                          widget.controller.searchPrevious,
                          iconColor,
                        ),
                        _buildIconButton(
                          Icons.keyboard_arrow_down,
                          'Next search result',
                          'Next match (F3)',
                          widget.controller.searchNext,
                          iconColor,
                        ),
                        _buildOptionsButton(iconColor),
                        _buildIconButton(
                          Icons.close,
                          'Close search',
                          'Close search (Escape)',
                          widget.onClose,
                          iconColor,
                        ),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  // Search input
                  Expanded(
                    child:
                        _buildInput(isDark, inputTextColor, borderColor, theme),
                  ),

                  const SizedBox(width: 12),

                  // Result count
                  ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) {
                      final hasResults = widget.controller.hasSearchResults;
                      final current = widget.controller.currentSearchIndex;
                      final total = widget.controller.searchResultCount;

                      if (!widget.controller.isSearching ||
                          _textController.text.isEmpty) {
                        return const SizedBox.shrink();
                      }

                      return SizedBox(
                        width: 70,
                        child: Text(
                          hasResults ? '${current + 1}/$total' : 'No results',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: hasResults
                                ? inputTextColor
                                : (isDark
                                    ? Colors.orange
                                    : Colors.orange.shade700),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      );
                    },
                  ),

                  const SizedBox(width: 8),

                  // Previous button - min 44x44 for touch targets
                  _buildIconButton(
                    Icons.keyboard_arrow_up,
                    'Previous search result',
                    'Previous match (Shift+F3)',
                    widget.controller.searchPrevious,
                    iconColor,
                  ),

                  // Next button - min 44x44 for touch targets
                  _buildIconButton(
                    Icons.keyboard_arrow_down,
                    'Next search result',
                    'Next match (F3)',
                    widget.controller.searchNext,
                    iconColor,
                  ),

                  const SizedBox(width: 4),

                  // Options menu
                  _buildOptionsButton(iconColor),

                  // Close button - min 44x44 for touch targets
                  _buildIconButton(
                    Icons.close,
                    'Close search',
                    'Close search (Escape)',
                    widget.onClose,
                    iconColor,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInput(
      bool isDark, Color inputTextColor, Color borderColor, ThemeData theme) {
    return SizedBox(
      height: 36,
      child: TextField(
        controller: _textController,
        focusNode: _searchFocusNode,
        style: TextStyle(
          fontSize: 14,
          color: inputTextColor,
        ),
        decoration: InputDecoration(
          hintText: 'Search...',
          hintStyle: TextStyle(
            fontSize: 14,
            color: isDark ? Colors.grey : Colors.grey.shade600,
          ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(
              color: theme.colorScheme.primary,
              width: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIconButton(
    IconData icon,
    String semanticsLabel,
    String tooltip,
    VoidCallback? onPressed,
    Color iconColor,
  ) {
    return Semantics(
      label: semanticsLabel,
      button: true,
      child: IconButton(
        icon: Icon(
          icon,
          size: 20,
          color: iconColor,
        ),
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        tooltip: tooltip,
      ),
    );
  }

  Widget _buildOptionsButton(Color iconColor) {
    return Semantics(
      label: 'Search options',
      button: true,
      child: PopupMenuButton<SearchOption>(
        icon: Icon(
          Icons.tune,
          size: 20,
          color: iconColor,
        ),
        tooltip: 'Search options',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onSelected: (option) {
          widget.controller.toggleSearchOption(option);
        },
        itemBuilder: (context) => [
          _buildOptionMenuItem(
            SearchOption.caseSensitive,
            'Match Case',
            'Aa',
            widget.controller,
          ),
          _buildOptionMenuItem(
            SearchOption.regex,
            'Use Regular Expression',
            '.*',
            widget.controller,
          ),
          _buildOptionMenuItem(
            SearchOption.wholeWord,
            'Match Whole Word',
            'word',
            widget.controller,
          ),
        ],
      ),
    );
  }

  PopupMenuItem<SearchOption> _buildOptionMenuItem(
    SearchOption option,
    String label,
    String shortcut,
    TerminalController controller,
  ) {
    final isSelected = controller.searchOptions.contains(option);

    return PopupMenuItem<SearchOption>(
      value: option,
      child: Row(
        children: [
          Icon(
            isSelected ? Icons.check_box : Icons.check_box_outline_blank,
            size: 20,
            color: isSelected ? Colors.blue : null,
          ),
          const SizedBox(width: 12),
          Text(label),
          const Spacer(),
          Text(
            shortcut,
            style: TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
