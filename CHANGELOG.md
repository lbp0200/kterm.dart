## [1.6.1] - 2026-12-19

### Bug Fixes

- **Search shortcuts were unreachable while the terminal had focus**: the documented Ctrl+F / Cmd+F (open search) and F3 / Cmd+G (page results) shortcuts never fired when the terminal itself had focus — `_handleKeyEvent` ran `keyInput()` before the event could reach the `CallbackShortcuts` bindings, and the keytab consumes Ctrl+F (sends `0x06` to the app), so search never opened. The search bindings are now a shared `_searchShortcuts` field used by both the search-field `CallbackShortcuts` and a new `_invokeSearchShortcut` check in `_handleKeyEvent`, so the two paths cannot drift; the check runs before Kitty encoding and `keyInput`. — `lib/src/terminal_view.dart`
- **Middle-button taps sent right-button mouse events**: `TerminalGestureHandler` wired the tertiary (middle) taps to the secondary handlers, so middle clicks emitted right-button events; the `onTertiaryTapDown/Up` methods that send `TerminalMouseButton.middle` were dead code. Wired to the correct slots. — `lib/src/ui/gesture/gesture_handler.dart`
- **`TerminalView.onTapUp` never fired**: `TerminalGestureDetector._handleTapUp` never invoked `widget.onTapUp`, so the public tap-up callback was unreachable. — `lib/src/ui/gesture/gesture_detector.dart`
- **Search bar overflowed on narrow viewports**: below 420px logical width the single-row layout (fixed 70px result count + four 44px buttons) overflowed the `Row`. The bar now stacks into two rows (input on top, buttons below) under the threshold, keeping 44×44 touch targets. — `lib/src/ui/search_bar.dart`
- **Debugger view kept the selection highlight after deselecting**: the deselect branch mutated `selectedCommand` without `setState`, so the `ListView` never rebuilt and the blue highlight stayed painted until an unrelated rebuild. Both branches now run inside one `setState`; `_CommandItem` became public `CommandItem` so the regression is testable. — `lib/src/utils/debugger_view.dart`
- **Malformed and unpadded base64 graphics payloads aborted the whole write stream**: `_base64Decode` let `FormatException` escape the parser and rejected unpadded chunk payloads. Payloads are now padded to a multiple of 4, impossible-remainder lengths are ignored, and decode failures are swallowed so `terminal.write` continues. — `lib/src/terminal.dart`
- **OSC 30001/30101 color-stack pop dropped the active hyperlink**: the color stack stores `CursorStyle` copies but pop restored every field except `hyperlinkId`. The hyperlink id is now restored too. — `lib/src/terminal.dart`
- **DECSC/DECRC restore dropped the active hyperlink**: `Buffer.restoreCursor` copied every `CursorStyle` field except `hyperlinkId`, so a saved hyperlink was lost on restore. Now restored. — `lib/src/core/buffer/buffer.dart`
- **OSC 8 hyperlink URIs containing `;` were truncated**: OSC parsing splits on `;`, so the hyperlink handler kept only the last non-empty argument and misread a URI starting with `id=` as the hyperlink id. `_osc[1]` is now treated as the colon-separated params field and the remaining parts are re-joined as the URI. — `lib/src/terminal.dart`
- **Kitty GIF images failed to decode and animated frame delays were 10× too long**: decoded GIF frames are RGB or palette-indexed, but `ImageDescriptor.raw` was fed them as `rgba8888`, so `storeGif` failed with "Codec failed to produce an image"; and `image` 4.x already exposes `frameDuration` in milliseconds, so an extra `×10` stretched every delay. Frames are now converted to uint8 4-channel RGBA and the delay is used directly (100ms fallback for zero). Per-image animation state is also cleared in `clear()`/`removeImage()`. — `lib/src/terminal.dart`, `lib/src/core/graphics_manager.dart`
- **Kitty image cell markers were placed at column 0**: `_placeImage` wrote image data to column `dx` instead of `x + dx`, marking every placement from column 0 regardless of its x position; rows/columns are now clamped against buffer bounds while iterating. — `lib/src/terminal.dart`
- **Reflow dropped anchors at wrapped-line chunk boundaries**: `_addPart` used an inclusive upper bound when reparenting anchors, so an anchor at the first cell of the next chunk was attached to the previous line out of range. A half-open range now reparents boundary anchors to the next chunk's line at column 0. — `lib/src/core/reflow.dart`
- **Editing operations crashed or misbehaved at the pending-wrap column**: after filling the last column the cursor sits at `viewWidth` (pending wrap); `deleteChars` passed that raw column to `BufferLine.removeCells` (asserting `start < length`, crashing in debug), and `eraseChars`/`insertBlankChars`/`eraseLineFromCursor` skipped the last column. They now use the clamped `cursorX`. — `lib/src/terminal.dart`, `lib/src/core/buffer/line.dart`
- **Colon-syntax extended colors in SGR were misparsed**: Kitty/modern terminals send `38`/`48`/`58` with `:` subparameters (including an optional colorspace id, e.g. `CSI 38:2::255:0:0 m`); the flattened parameter list read the colorspace as red and swallowed the following SGR codes. `38`/`48`/`58` parsing is now a helper handling semicolon, colon, and optional-colorspace forms. — `lib/src/core/escape/parser.dart`
- **Colon SGR subparameters were confused with semicolons**: the CSI parser flattened `;` and `:` into one params list, so `CSI 4;3 m` (underline + italic) parsed as the colon-style underline style `4:3` (double underline) and swallowed the next code. Per-parameter `paramIsColon` tracking now treats a value as an underline style only for real colon subparameters. — `lib/src/core/escape/parser.dart`
- **CSI sequences ignored ECMA-48 default parameters**: `CUP`/`HVP` now accept a single row parameter and treat 0 as 1 instead of always going home; `DECSTBM` 0/omitted top/bottom fall back to defaults (no longer collapsing the scroll region to row 0); `VPA`/`IL`/`DL`/`DCH`/`SU`/`SD`/`ECH`/`ICH` treat parameter 0 as 1. — `lib/src/core/escape/parser.dart`
- **`BufferLine` anchor mutation could skip anchors or throw**: `removeCells`/`insertCells` mutated `_anchors` via `dispose()` while looping by index (skipping following anchors), and `dispose()` iterated `_anchors` with `for-in` (throwing `ConcurrentModificationError`). All three now iterate a snapshot. — `lib/src/core/buffer/line.dart`
- **Paste leaked APC and generic ESC-intermediate sequences**: the escape sanitizer now also strips `APC` and generic `ESC`-intermediate sequences. — `lib/src/utils/escape_sanitizer.dart`

### Dependencies

- **`zmodem_lbp` 0.0.10 → 0.0.11**: picks up the upstream ZFIN fix — a `ZFIN` frame arriving while the session was in `receivedFileProposal` or `receivingContent` was previously swallowed by a state-specific wildcard case, so those sessions could not be ended. — `pubspec.yaml`

### Chores

- Enabled `strict-casts`, `strict-inference` and `strict-raw-types` analyzer lints; fixed all 25 unresolved doc references and enabled the `comment_references` lint; refreshed the lockfile (`image` 4.10.1 → 4.13.1); corrected the `writeString` docstring.

## [1.6.0] - 2026-10-22

### Features

- **`Terminal.ambiguousCharacterWidth` (default `false`)**: opt-in to count East Asian "Ambiguous" width characters (★ ① → ± box-drawing glyphs, private-use powerline glyphs, ...) as two cells instead of one, for remote programs that count them the same way (e.g. Vim with `set ambiwidth=double` in a CJK locale). Plumbed through both buffers into `wcwidth` via a new `BMP_AMBIGUOUS` range table merged from EastAsianWidth-11.0.0.txt. Only characters written after the value changes are affected; existing cells keep the width they were written with. — `lib/src/terminal.dart`, `lib/src/core/buffer/buffer.dart`, `lib/src/utils/unicode_v11.dart`

### Bug Fixes

- **CPR (DSR 6) answered 0-based, desyncing every application that asks where the cursor is**: `Terminal.sendCursorPosition` passed the 0-based `Buffer.cursorX` / `cursorY` straight into the reply, so a program that queried the cursor (vim, tmux, `less`, prompt init hooks such as powerlevel10k) got row 3 for row 4 and column 0 for column 1, then repositioned with `CUP` one row/column too high — which is what looks like "the cursor jumps around" during redraws. Replies are now 1-based and always name the column the cursor is actually drawn on, so a CPR → `CUP` round trip lands where it started. `Buffer` gained `reportedCursorX` / `reportedCursorY` for this, and a pending wrap reports the last column. — `lib/src/core/buffer/buffer.dart`, `lib/src/terminal.dart`, `lib/src/core/escape/emitter.dart`
- **`paste()` leaked escape sequences to the remote program — and half-terminated them**: the filter was a `\x1b\[[0-9;]*[a-zA-Z]` regex plus "keep `ESC` in case it is useful", so `\x1b[?25l` (hide cursor), `\x1b[?1049h` (alt screen), `\x1bOP` (read as F1), `\x1b(B` (charset), `\x1b[3~` and `DCS` all reached the shell. Worse, pasting an OSC 8 hyperlink dropped its `BEL` terminator but kept its header, opening an unterminated string that then swallowed the keystrokes typed afterwards. Paste now runs through a sequence-aware ECMA-48 scanner (`stripEscapeSequences`) that drops *whole* sequences — CSI (including private/colon parameters), OSC, `DCS`/`SOS`/`PM`/`APC`, SS2/SS3, single-shift charset selection, and lone `ESC`. An unterminated escape string stops at the next `ESC` or C0 control so the rest of the paste survives. Behavior change: nothing pasted can carry an escape byte to the remote any more. — `lib/src/utils/escape_sanitizer.dart`, `lib/src/terminal.dart`
- **IME composition commits were sent as bracketed paste**: every multi-character insert was routed through `paste()`, so a Chinese/Japanese IME commit reached the application marked as a clipboard paste. `TerminalView` now tracks composing state: a multi-character insert following a cleared composition is sent as plain text input (escape sequences still stripped), matching mainstream terminals; real clipboard pastes keep the `paste()` path with its normalization and paste markers. — `lib/src/terminal_view.dart`
- **Backspace (`BS`) clamped at column 0 and could rest on a wide character's filler cell**: editing a long, soft-wrapped command left the local cursor out of step with the shell's model. `Buffer.backspace()` already described the right semantics but was never called; `Terminal.backspaceReturn` used `moveCursorX(-1)`. Backspace now (xterm/VTE-like) clears a pending wrap without skipping a cell — so the `\b \b` erase pattern line editors emit deletes the right character — moves from column 0 of a soft-wrapped line to the end of the line it wrapped from, never lands on the filler cell of a wide character, and refuses to walk out of the viewport or above the scroll region. — `lib/src/core/buffer/buffer.dart`, `lib/src/terminal.dart`
- **`EL 1` / `ED 1` did not erase the cell under the cursor**: `Buffer.eraseLineToCursor` was documented as erasing "to the cursor, including the cursor" but passed an exclusive end to `eraseRange`, so `\x1b[1K` / `\x1b[1J` stopped one cell short and a redraw could strand the character the cursor was sitting on. The cursor cell is now part of the erased range (`+ 1`, matching how `EL 0` already includes it); `EL 1` after a pending wrap erases the whole line, as before. — `lib/src/core/buffer/buffer.dart`

### Chores

- **`make golden` now compares instead of silently regenerating**: `run_test.sh` used `${UPDATE_GOLDENS:+--update-goldens}` with `UPDATE_GOLDENS` defaulting to the non-empty string `false`, so the flag was *always* passed and golden tests rewrote their own expectations instead of checking them (CI never runs goldens, so this went unnoticed). A plain `if [ "$UPDATE_GOLDENS" = "true" ]` now selects the flag, and `make golden-update` is the explicit way to refresh goldens. — `run_test.sh`, `Makefile`

### Tests

- **Cursor/echo interaction coverage**: `test/src/core/buffer/backspace_test.dart` (9 cases: pending wrap, wrapped-line wrap-back incl. a wide character at the end of the previous line, filler cells, viewport top, scroll-region top) and six exact CPR assertions in `test/src/terminal_test.dart` (home, typed text, wrapped text, pending wrap, clamped `CUP`, alt buffer). `test/src/terminal_paste_test.dart` gained the leaked-sequence cases (`?25l`, `?1049h`, SS3, SCS, OSC 8 with `BEL`, unterminated OSC, `DCS`, `CSI u`, save-cursor, colon-style parameters) plus a bracketed-paste case; two tests that had documented the old leak (colon-style CSI, OSC) now assert the sequences are filtered. `test/src/terminal_test.dart` also gained an `erase through the cursor position` group (`EL 1` mid-line, at column 0, after a pending wrap, and `ED 1`).

---

## [1.5.10] - 2026-09-20

### Bug Fixes

- **Null-check `focusNode.context` before shortcut dispatch**: `TerminalViewState._handleKeyEvent` force-unwrapped `focusNode.context!` before calling `ShortcutManager.handleKeypress`; a detached node could crash key handling. Now mirrors the framework's own `Shortcuts` widget null-check, and documents why the protected-member call follows the framework pattern. — `lib/src/terminal_view.dart`
- **`eraseRange(0, 0)` no longer crashes at column 0**: When the cursor sat at column 0, `EL 1` / `ED 1` passed `end == 0` and the wide-char boundary check read `getWidth(-1)`, throwing a RangeError on a plain `ESC[1J`. Fix adds the missing `end > 0` guard at the choke point, mirroring the existing `start > 0` guard. Found by the new chunk-split fuzz. — `lib/src/core/buffer/line.dart`

### Chores

- **Dependencies**: `image 4.9.2 → 4.10.1` (minor). Verified with analyze + graphics/kitty tests + full suite. — `pubspec.lock`, `example/pubspec.lock`

### Tests

- **Chunk-split monkey testing extended to buffer/render stress**: `test/stress/buffer_stress_test.dart` and `test/stress/render_stress_test.dart` now feed escape-heavy payloads in random 1–7 char chunks (pty-style arbitrary boundaries), with split==one-shot equivalence and wide-char cases; wide-char payloads are built by code point (runes) so emoji surrogate pairs are never split. The stress suite now runs in CI (`flutter test test/stress/`), plus a `make stress` target. — `test/stress/*`, `.github/workflows/dart-ci.yml`, `Makefile`
- **Input handler coverage**: `CascadeInputHandler` ordering/decline/empty-chain, `CtrlInputHandler` range + modifier guards, `AltInputHandler` macOS guard, and all 8 `insertModifiers` SGR codes. — `test/src/core/input/handler_test.dart`
- **Charset/tab/reflow gaps**: `Charset.reset()`, `TabStops.setAt/clearAt/clearAll/reset` bounds safety, and reflow edge cases (no-op same-width, 1-column, multi-line merge, wide-char boundary, resize cycles). — `test/src/core/charset_test.dart`, `test/src/core/tabs_test.dart`, `test/src/core/reflow_test.dart`

---

## [1.5.9] - 2026-09-18

### Bug Fixes

- **`graphicsCommandEnd` signature corrected to `Future<void>`**: The `EscapeHandler.graphicsCommandEnd()` method was declared as `void` but both `Terminal` and `TerminalDebugger` implemented it as `Future<void> async` (image decoding is inherently asynchronous). The parser was calling it synchronously without `unawaited`, risking unhandled async exceptions. Updated the handler interface, parser call site, and regenerated mocks. — `lib/src/core/escape/handler.dart`, `lib/src/core/escape/parser.dart`

### Tests

- **Golden files updated for Flutter 3.44**: The `colors.png` golden was severely stale (6 colors vs 994 in current rendering). All four golden tests (`colors`, `htop_80x25_3s`, `text_scale_factor@1x`, `text_scale_factor@2x`) regenerated against current Flutter 3.44.4 rendering. — `test/src/_goldens/*`

---

## [1.5.8] - 2026-09-17

### Bug Fixes

- **`reset(1)` now actually resets the terminal**: `ESC c` (RIS) and `CSI ! p` (DECSTR) were silently swallowed, so running `reset` left the screen, modes and tab stops untouched and could leave the display in a broken state. The parser now decodes both into new `EscapeHandler.fullReset()` / `softReset()` hooks; `Terminal` implements them per xterm semantics (RIS = clear screen + home cursor + reset rendition/charset/tabs/margins/modes; DECSTR = same minus screen/cursor/tabs). — `lib/src/core/escape/parser.dart`, `lib/src/core/escape/handler.dart`, `lib/src/terminal.dart`, `lib/src/core/charset.dart`, `lib/src/utils/debugger.dart`
- **HTS (`ESC H`) was a no-op**: `setTapStop()` called the `TabStops.isSetAt()` query instead of `setAt()`, so after `reset`'s `TBC` cleared all stops, no stop was ever re-installed and Tab behaved erratically. Now it really sets the stop; `setAt`/`clearAt`/`isSetAt` are also bounds-safe so a stray HTS on ultra-wide (>1024 col) terminals can't crash. — `lib/src/terminal.dart`, `lib/src/core/tabs.dart`
- **Split escape sequences no longer leak as text**: `Terminal.write` fast-pathed any chunk without an ESC byte straight into the buffer, even while the parser held an incomplete sequence from the previous chunk (pty output splits at arbitrary boundaries). The continuation (`;5;244m`, `c[!p…`, `H`, …) printed as literal text and desynced the shell's cursor model, wrecking prompt redraws. The fast path is now skipped while `EscapeParser.hasPending` is true. — `lib/src/terminal.dart`, `lib/src/core/escape/parser.dart`
- **Tests**: new `test/src/core/escape/reset_test.dart` (9 cases, incl. a byte-exact capture of macOS `/usr/bin/reset` output for xterm-256color) and `test/src/terminal_write_split_test.dart` (7 cases: SGR/RIS/HTS/OSC/CSI split across chunks).

---

## [1.5.7] - 2026-08-24

### Bug Fixes

- **Search bar focus no longer crashes**: `TerminalSearchBar` used the same `FocusNode` for both its outer `KeyboardListener` and inner `TextField`, triggering `Tried to make a child into a parent of itself` when shown inside `TerminalView`'s `Focus/CallbackShortcuts` tree. It now uses a dedicated `FocusScopeNode` to isolate the search bar focus tree and separate `FocusNode`s for the listener vs the text field. `KeyboardVisibility.didChangeMetrics` and `RenderTerminal._onTerminalChange` also guard against detached/`View.maybeOf` lookup during `resetPhysicalSize` in tests. — `lib/src/ui/search_bar.dart`, `lib/src/ui/keyboard_visibility.dart`, `lib/src/ui/render.dart`
- **Kitty encoder keeps Enter fix across `withFlags`**: `_KittyKeyboardEncoderWrapper.withFlags` previously returned a bare `KittyKeyboardEncoder`, bypassing the `Enter 8/28 → 13` HID fix; now it stays wrapped. `_updateKittyKeyboardEncoder` also syncs `_kittyEncoder` to avoid stale flags on subsequent push/pop. — `lib/src/terminal.dart`
- **Dart format for stress tests**: Two test files had stale formatting. — `test/stress/*`

### Chores

- **Dependencies**: `image 4.9.1 → 4.9.2` (patch), drops `petitparser/xml` transitives. — `pubspec.lock`
- **Package hygiene**: `reasonix.toml`, `plans/`, `script/`, `tool/`, `run_test.sh` excluded from pub.dev package via `.pubignore` (previously leaked, inflating compressed size). `AGENTS.md` kitty_protocol version/doc typo fixes. — `.pubignore`, `AGENTS.md`

---

## [1.5.6] - 2026-08-12

### Bug Fixes

- **Kitty KeyUp encoding only when `reportAllKeysAsEscape` is enabled**: Previously, pressing a modifier (e.g. Cmd+V) and releasing it sent a Kitty KeyUp sequence even without `reportAllKeysAsEscape`, causing cursor jumping in the remote shell. The view layer now only encodes KeyUp when the application explicitly requested full key reporting. — `lib/src/terminal_view.dart`

### Tests

- **Kitty KeyUp encoding behavior tests**: Two cases verify that KeyUp with modifiers is NOT encoded in basic mode but IS encoded when `reportAllKeysAsEscape` is true. — `test/kitty_flags_test.dart`

### Docs

- **Kitty keyboard protocol modes documentation**: README now includes a table summarizing Basic vs Flags modes and their trigger sequences. Detailed protocol reference added at `doc/kitty_keyboard_protocol.md`. — `README.md`, `doc/kitty_keyboard_protocol.md`

---

## [1.5.5] - 2026-08-06

### Features

- **VT52 mode support**: DECANM (`CSI ? 2 h/l`) now switches the terminal between ANSI and VT52 modes, exposed as `TerminalState.ansiMode`. `Keytab.find()` accepts an `ansi` flag and matches `-Ansi` (VT52) records: VT52 arrow keys emit `ESC A`-`ESC D`, Shift+Tab falls back to plain tab — matching xterm behavior. ANSI mode remains the default, so existing keytab lookups are unchanged. — `lib/src/core/input/keytab/keytab.dart`, `lib/src/core/state.dart`, `lib/src/core/escape/parser.dart`, `lib/src/terminal.dart`

### Tests

- **Plain-text fast path semantic equivalence tests**: 8 cases verify `Terminal.write()`'s fast path matches the parser path for ASCII, CJK wide chars, surrogate pairs, zero-width chars, last-column wrapping, charset translation, and REP consistency after wide/astral chars. — `test/src/terminal_test.dart`
- **Example app widget smoke tests**: Two end-to-end tests pump the `mock.dart` app (pure-Dart MockRepl) verifying the welcome banner renders and Enter echoes back through the full input chain. — `example/test/widget_test.dart`
- **Kitty OSC query tests strengthened** from no-crash guards to value assertions. — `test/kitty_*_test.dart`

### Docs

- **`terminal.dart` refactor re-evaluation recorded**: Four minimal experiments confirm Dart classes cannot be split across `part` files, but show mixin-chained splitting is technically feasible; refactor remains deferred (zero functional gain, high regression risk). — `TODO-quality.md`

### Bug Fixes

- **Keytab parser no longer crashes on truncated input**: A keytab ending mid-record previously null-checked with `!` and threw `TypeError`; it now throws `ParseError` consistently. — `lib/src/core/input/keytab/keytab_parse.dart`
- **`Observable.notifyListeners` iterates a snapshot**: Adding/removing listeners from inside a notification callback no longer throws `ConcurrentModificationError` (mirrors `ChangeNotifier` semantics). — `lib/src/base/observable.dart`
- **`CellAnchor` detached access throws `StateError`**: The guards were `assert`s that vanish in release builds, leaving a raw null-check crash. — `lib/src/core/buffer/line.dart`
- **`IndexAwareCircularBuffer.swap` bounds-checked**: Out-of-range index now throws `RangeError` like `operator []`. — `lib/src/utils/circular_buffer.dart`
- **ZModem session race hardened**: `_session!` dereferences could crash when a timeout or user callback reset the session while an async chain was mid-flight; all paths now null-check or verify session identity. — `lib/zmodem.dart`
- **`TerminalController.search` no longer swallows real errors**: The catch now wraps only `RegExp` compilation; an invalid pattern still returns no results, but bugs in offset conversion surface instead of being silently ignored. — `lib/src/ui/controller.dart`

### API

- **Export `GraphicsManager` from `core.dart`**: `Terminal.graphicsManager`'s type was previously unnameable outside the package (dark API). — `lib/core.dart`

### Docs

- **Full dartdoc for `EscapeHandler`**: All 130+ interface methods now documented; stale `Terminal.resize` doc corrected (reflow has shipped). — `lib/src/core/escape/handler.dart`, `lib/src/terminal.dart`
- **dartdoc for `GraphicsManager` fields, `TerminalController` and `Buffer`**: Completes the public API documentation pass; `Buffer` class doc now clarifies screen-relative vs absolute coordinates. — `lib/src/core/graphics_manager.dart`, `lib/src/ui/controller.dart`, `lib/src/core/buffer/buffer.dart`

### Refactor

- **Merge `renderBelowImages`/`renderAboveImages`**: ~60 duplicated lines collapsed into one `_renderImages` with `overlay` + `filterQuality` parameters (behavior unchanged; below-text keeps `FilterQuality.none`, above-text keeps `medium`). — `lib/src/ui/painter.dart`
- **Extract `_requestKeyboardFocus`** in `TerminalView` to remove the duplicated `hardwareKeyboardOnly` branch in tap handling. — `lib/src/terminal_view.dart`

### Testing

- New direct tests for `Keytab.defaultKeytab` (the ~700-line default table previously had zero coverage) and 5 truncated-input parse cases. — `test/src/core/input/keytab/`
- New image-rendering tests for the merged painter path (overlay filtering, out-of-range placements, no-manager case). — `test/src/ui/painter_test.dart`
- Merged the duplicate `cell_flags` test files, keeping both files' unique assertions. — `test/src/core/buffer/cell_flags_test.dart`

### Publishing

- **`.pubignore` keeps `example/`** (lib + pubspec) so pub.dev scores the example, while excluding `build/` and platform directories to keep the package slim. — `.pubignore`

## [1.5.3] - 2026-07-10

### Performance

- **Plain-text fast path in `Terminal.write()`**: Bypass `EscapeParser` for data chunks without escape sequences (`\x1b`). Plain text throughput improved from ~5 MB/s to ~18 MB/s (3.5x), significantly reducing CPU usage during high-throughput output (e.g. `cat`, `tail -f`, log streaming). — `lib/src/terminal.dart`
- **Add `writeString()` to `EscapeHandler`**: New interface method with default fallback to per-character `writeChar()`, enabling batch text writing for future optimizations. — `lib/src/core/escape/handler.dart`

## [1.5.2] - 2026-07-10

### Bug Fixes

- **Fix reflow crash from CircularBuffer null pointer**: `IndexAwareCircularBuffer.insert()` silently returned no-op when `index == 0 && _length >= _array.length`, leaving null slots that caused `Null check operator used on a null value` in `reflow()` — `lib/src/utils/circular_buffer.dart`
- **Fix eraseDisplayAbove RangeError from negative cursorX**: `eraseLineToCursor()` and `eraseLineFromCursor()` used raw `_cursorX` without clamping, causing `Uint32List` negative-index crash when `cursorX` was negative — `lib/src/core/buffer/buffer.dart`
- **Fix restoreCursor without bounds check**: `Buffer.restoreCursor()` assigned saved cursor values directly without clamping, allowing out-of-range cursor after terminal resize — `lib/src/core/buffer/buffer.dart`
- **Defensive padding after reflow**: Ensure `Buffer.resize()` always produces at least `newHeight` lines after reflow — `lib/src/core/buffer/buffer.dart`

### Testing

- **Expand stress test coverage**: Add multi-seed random fuzz (8 seeds), data integrity checks (all lines recoverable), cursor-bounds assertion after resize, and buffer cycling correctness — `test/stress/`

## [1.5.1] - 2026-07-04

### Bug Fixes

- **Fix input lag on key press / delete**: `RenderTerminal._onTerminalChange` deferred `markNeedsPaint()` to a post-frame callback, adding a 1-frame delay (~16ms at 60Hz) on every visual update. Now `markNeedsPaint()` / `markNeedsLayout()` is called immediately, while the post-frame callback is only used to reset the coalescing guard — `lib/src/ui/render.dart`

## [1.5.0] - 2026-06-24

### Bug Fixes

- **Fix htop-style apps showing spurious underlines on letters**: `_flushRun` paragraph cache key was missing the `underline` flag, causing cache collisions between underlined and non-underlined runs with identical text/color/weight/italic — `lib/src/ui/painter.dart`
- **Remove dead code**: `paintCellUnderline` had an unreachable `CellAttr.underlineStyleSingle` switch case (single underline is handled by Flutter `TextStyle` via `_flushRun`) — `lib/src/ui/painter.dart`

## [1.4.2] - 2026-06-24

### Performance

- **Coalesce notifications**: `Terminal.write()` defers `notifyListeners()` via microtask, coalescing rapid data chunks (e.g. `tail -f`) into a single notification pass — `lib/src/terminal.dart`
- **Coalesce layout/paint**: `RenderTerminal._onTerminalChange` uses `addPostFrameCallback` to merge multiple content changes within one frame into a single layout/paint pass — `lib/src/ui/render.dart`
- **Batch drawParagraph calls**: `TerminalPainter.paintLine` now does two-pass rendering (background per-cell, foreground batched by style-run) so consecutive same-style characters produce one `drawParagraph` instead of one-per-cell — `lib/src/ui/painter.dart`
- **Skip unnecessary layout**: `_onTerminalChange` calls `markNeedsPaint()` instead of `markNeedsLayout()` when not scrolled to bottom; `_onControllerUpdate` uses `markNeedsPaint()` since selection/search changes are visual-only — `lib/src/ui/render.dart`

## [1.4.1] - 2026-06-23

### Bug Fixes
- Fix paste shortcut (Cmd+V/Ctrl+V) broken on Linux/Windows — `PasteTextIntent` handler now reads clipboard directly instead of depending on macOS-only IME path
- Fix macOS IME paste duplicate: skip IME text when shortcut already handled paste

## [1.4.0] - 2026-06-22

### Bug Fixes
- Fix Kitty Graphics Protocol chunked transmission: `m=1` (non-final) chunks now properly parse and accumulate payload data instead of leaving raw base64 in the parser queue
- Fix X10 mouse protocol row coordinate encoding: remove extra `+1` that caused CellOffset y to be reported as 2-based instead of 1-based
- Fix tertiary (middle) mouse button gesture: `onTertiaryTapUp` was using `TerminalMouseButton.right` instead of `.middle`, inconsistent with `onTertiaryTapDown`
- Fix `KeyboardVisibilty` class name typo: renamed to `KeyboardVisibility` (missing 'i')

### Code Quality
- Upgrade `kitty_protocol` dependency from `^1.2.3` to `^1.3.1`
- Fix unused local variable warnings in `keyboard_visibility_test.dart`

### Tests
- Add APC parser tests: `m=1` with payload verifies dataChunk without commandEnd (2 tests)

## [1.3.0] - 2026-06-22

### Bug Fixes
- Fix Ctrl+letter combinations (Ctrl+U/A/E/C, etc.) being silently dropped in Kitty Keyboard Protocol mode — sends raw ASCII control characters for shell backward compatibility
- Fix Kitty Keyboard Protocol push/pop flag stack: `CSI > + n u` and `CSI > - u` sequences now correctly parse intermediate bytes (`+`/`-`) instead of stripping them
- Fix `_KittyKeyboardEncoderWrapper.flags` returning default values (wrapper now delegates `flags` to the inner encoder via super constructor)
- Fix `_updateKittyKeyboardEncoder` lazy init skipping the first push/pop call
- Fix KeyUp events sending empty strings to `onOutput` when Kitty encoder cannot encode the key
- Fix modifier+letter keys (Alt+A, Meta+U, etc.) being dropped when Kitty encoder returns empty — fall back to standard keytab input
- Fix copy/paste/select-all shortcuts not working in Kitty mode (checked before Kitty dispatch now)
- Fix unknown CSI intermediate bytes in `>+` sequences accidentally triggering `setKittyMode`

### Code Quality
- Refactor `_handleKeyEvent` (180+ lines) into clean dispatcher: extract `_handleKittyKeyEvent` and `_tryKeyInput` helper, eliminating 3 duplicate keyInput patterns
- Add `.pubignore` to exclude test, example, media, docs from published package

### Documentation
- Update AGENTS.md with comprehensive Kitty Keyboard Protocol architecture, test commands, and known limitations
- Fix README: correct Flutter version requirement to `>=3.19.0`, fix screenshot URLs pointing to old `xterm.dart` repo, remove misleading "What's new in 3.0.0" section from fork
- Fix README: merge duplicated "Key Features" and "Features" sections

### Tests
- Add CSI parser tests: push/pop with `+`/`-` intermediate bytes (5 tests)
- Add Terminal integration tests: push/pop flag stack, Ctrl+letter control codes via keyInput (9 tests, all 26 Ctrl+A–Z verified)

## [1.2.0] - 2025-07-11

### Bug Fixes
- Fix `_evictIfNeeded` memory eviction loop: while condition now checks future memory state (`current + required > target`) instead of current memory, preventing leaked memory under 50% threshold
- Fix `OverlayPortal.targetsRootOverlay` deprecation: replace with `OverlayPortal` (Flutter 3.33+)
- Fix `handleTextSizeQuery` dead code: remove unreachable `command == 133` branch

### Code Quality
- Migrate lint config from `package:lints/recommended.yaml` to `package:flutter_lints/flutter.yaml` (+30 Flutter-specific rules)
- Fix 12 info-level lint issues: `unnecessary_library_name`, `unintended_html_in_doc_comment`, `avoid_print`, `sort_child_properties_last`, `prefer_const_constructors_in_immutables`, `sized_box_for_whitespace`, `avoid_unnecessary_containers`
- Add DCS (Kitty Remote Control), text size query, and shell integration test coverage (+19 tests)
- Add `_evictIfNeeded` LRU eviction edge-case tests: count limit, memory threshold, 50% target stop, LRU ordering (+4 tests)
- Add `pointer_input_test.dart` completing 100% test coverage for all 73 `lib/src/` source files (+14 tests)
- Fix `analysis_options.yaml`: remove stale `deprecated_member_use: ignore`
- Sync `AGENTS.md` CI command list with `.github/workflows/dart-ci.yml`

### Bug Fixes
- Fix SGR 38/48/58 malformed color recovery: incomplete color spec no longer causes subsequent params to be misparsed
- Add CSI params size limit (256) to prevent OOM from malformed sequences
- Remove dead code `case 10061000` in DECSET handler

## [1.1.10] - 2026-05-18

### Bug Fixes
- Fix `Future.delayed` zombie callback in graphics manager test: replace with `tester.pump`
- Fix `gesture_detector.dart` double-tap timer disposal on widget dispose

### Code Quality
- Fix test isolation: eliminate async callback leaks across test files
- Add `run_test.sh` unified test runner with smoke/full/golden/fuzz modes
- Add `Makefile` with convenient targets: `make test`, `make smoke`, `make golden`, `make fuzz`
- Add gesture detector timer cleanup verification (already had `dispose`, confirmed correct)

## [1.1.9] - 2026-05-15

### Bug Fixes
- Fix example imports: replace removed `xterm.dart` with `kterm.dart` across 6 files
- Fix `withOpacity` deprecation: migrate to `withValues(alpha:)` (Flutter 3.27+)

### Code Quality
- Add `publish_to: 'none'` to suppress invalid_dependency warning (zmodem_lbp git dep)
- Add ZModem protocol decoding tests: ZMPHDR frame type parsing, file info header (29 new assertions across 7 tests)
- Clean up `AGENTS.md` with accurate test commands

## [1.1.8] - 2026-05-13
