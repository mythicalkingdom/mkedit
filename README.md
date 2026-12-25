# mkedit and mkeditg (Free Pascal)

A Linux terminal editor that follows **QEdit 2.x** (the DOS "quick editor"; its manual is not part of this repository): the same key assignments (Alt/Ctrl/function keys and the `^K ^Q ^O ^B`
two-key commands), the same pull-down menus on Esc, the same status line, block types, kill buffer,
scrap and scratch buffers, macros, windows and file ring. Like its sibling `mklist` it only ever
keeps a **sliding 64K window** of a file in memory, so files of any size can be edited.

    git clone --recursive https://github.com/mythicalkingdom/mkedit   # the base units (mkrtl) are a git submodule
    make                              # needs fpc 3.2+; produces build/mkedit (the terminal editor)
    make gui                          # mkeditg, the GUI editor (needs Lazarus, see gui/README.md)
    make installer                    # mkeditg.exe for 64 bit Windows, cross-compiled, and its Inno Setup installer (under wine; see installer/README.md)
    make install PREFIX=$HOME/.local  # ~/.local/bin/mkedit
    make doctest                      # stress test of the sliding buffer (no terminal needed)
    make test                         # behavioural tests on a pty (python3 + `pip install pyte`)
    build/mkedit [+LINE] [file | wildcard | directory]...

`mkedit file 125` (or `file 125` at the prompt) starts at line 125. With no file name it asks for one (`File(s) to edit:`); wildcards and directories bring up a pick
list. **F1** shows the key list (laid out like QEdit's help screen on wide terminals, followed by a scrollable list of every command with all its current keys and menu path), **Esc** the menus.

## mkeditg, the GUI editor

![mkeditg, light theme, with a selection made by the mouse](docs/mkeditg.png)

`mkeditg` is the same editor in a window, drawn with BGRABitmap / BGRAControls on Lazarus in the style of mkbible:
menu bar, tabs, line numbers, scroll bars that work on huge files, mouse selection, the system clipboard, find and
replace dialogs, build log, light and dark themes. It runs on the same editing core, so everything below (keys, blocks,
macros, undo, tools, the sliding buffer) applies to both. QEdit's keys are the default; `gui.keymap = cua` adds the
usual desktop shortcuts (Ctrl+C, V, X, Z, S ...). See [gui/README.md](gui/README.md). Source layout: the core
(`src/uApp.pas` and `app_*.inc`, `uDoc`, `uText`, `uDefs` ...) knows nothing about screens; `src/uTermApp.pas` is the
terminal front end, `gui/` the GUI front end.

## How big files work

`src/uDoc.pas` holds a file as a window of about 64 KB of lines (`First` = absolute number of the first
line in memory). Lines before the window are parked in a *head* temp file, in 16 KB chunks; lines after
it are either parked in a *tail* temp file (text that was pushed back out, edits included) or still
unread in the original file. `Seek(line)` slides the window, reading a chunk at one end and parking
one at the other; whole chunks are moved between the two stacks without parsing them for long jumps.
Edits only touch lines in the window; cursors and block marks are absolute line numbers ("anchors")
that the document adjusts on every insert/delete. A second window on the same file far from the first
makes the window grow (up to 16 MB) so that both views stay in memory.

Saving streams head, window, tail and the *unread rest of the original, byte for byte* to
`NAME.mkedit-PID.tmp`, then renames it over the file (symlinks are followed, permissions kept,
`NAME.bak` made first if backups are on). Lines that were never visited are therefore never touched.
The saved file then becomes the source, so you can go on editing.

Measured on a 200 MB / 3 million line file: 1.3 MB resident on opening, 2 MB after reading the whole
file, ~1 s to scan to the end, ~25 ms for a random jump, <1 s to save.
Temp files go to `$MKEDIT_TMP`, `$TMPDIR`, `/var/tmp` or `/tmp` (first usable one); they are removed on exit.

## Keys

The QEdit help screen's keys are all there (`@` = Alt, `^` = Ctrl, `#` = Shift):

| | |
|---|---|
| cursor | arrows, Home/End, PgUp/PgDn, `^PgUp/^PgDn` file begin/end, `^Home/^End` screen top/bottom, `^Left/^Right` or `^A/^F` words, `^J` goto line, `^QP` previous position, `^W/^Z` scroll, `F5`/`#F5` line to top/centre, `@F5/@F6` screen left/right, `^E ^X ^S ^D ^R ^C` WordStar diamond |
| block | `@L` line, `@A` anchor (stream), `@K` column, `F7/F8` or `^KB/^KK` begin/end, `@U` or `^KH` unmark, `@C` copy, `@M` move, `@G` delete, `@Z` copy over (column), `#F7/#F8` shift, `@R/@W` read/write file, `^BS ^BA ^BL` scratch buffers |
| scrap | `^Ins` copy, `#Del` cut, `#Ins` paste (no keypad +, -, * on a terminal); Cut/Copy act on the cursor line when no block is marked |
| edit | `F2` add line, `@F2` insert line, `F4` duplicate, `@D`/`^Y` delete line, `F6`/`^QY` to end of line, `^T` word, `@J` join, `@S`/`^N` split, `^U` unkill, `^QL` undo cursor line, `^P` literal, `^_` (Ctrl-minus) copy char from above, `@B` wrap paragraph |
| files | `@E`/`^KE` edit, `@N`/`^KN` next, `^KP` previous, `^KS` save, `^KD` exit, `^KX` file, `^KQ` pquit, `@X` global exit, `@Y` save all, `F3` global pquit, `@O` change name, `^KZ` kill file, `F9` shell, `@F9` run a command |
| windows | `^OH` split, `^ON/^OP` next/previous, `^OG/^OS` grow/shrink (arrow keys, any other key ends), `^OZ` zoom, `^OC` close, `^OO` one |
| search | `^QF` find, `^QA` find and replace (`Y/N/O/G/Q`), `^L` repeat, `@F3` match bracket; options `I` ignore case, `W` words, `B` backward, `N` no ask |
| modes | `Ins`, `^QI` auto indent, `^OW` word wrap, `^OR` right margin, `#F1` box drawing, `^QT` smart tabs, `@V` tab expansion, `@I` tabs out; `Esc O E` enter matching |
| screen | the menu bar is always on the top row (`hidemenu = on` in `mkedit.cfg` hides it until `Esc`); the status line is the bottom row: `INS`/`OVR`, line:column, the modes on (A auto indent, W word wrap, R recording, B box), the file name (`*` when changed), then messages and short help (after marking a block it lists copy / move / delete) |
| menus | `Esc`, then the letter of the menu and of the item (`Esc F S` saves): File, Edit, Select (`L`), Search, Go, Tools, Window, Options, Help. `@F` opens File, `@P` and `@Q` the Print and Quit menus of QEdit (not in the bar). The old QEdit letters still work in the new menus. `F1` is help; typing there (or Help, Find a command) lists every command: type words to narrow it, `Enter` runs it |

Keys borrowed from the Unix editor **JOE** where mkedit had none: `^K L` goto line, `^K U` beginning of
file, `^K -` previous position, `^K M` move block, `^K O/G/T/I` split/grow/shrink/zoom window, `^K A` center
line, `^K J` format paragraph, `^K , / ^K .` shift block, `^K /` filter the block through a shell command
(`sort`...), `^K [ / ^K ]` macro record, `^K !` run a command, `^K '` shell, `^K < / ^K >` pan, `^]` split line,
`Ctrl-Space` start marking, `Ctrl-Del` delete block, `Esc ~` mark file unmodified. JOE keys that clash with
QEdit's (`^K Z`, `^U`, `^V`, `^W`, `^A`, `^E` ...) keep their QEdit meaning.

**Undo / redo**: `Alt-/` or `^Q U` undoes, `Ctrl-^` or `Alt-?` redoes (Edit menu: `Esc E Z`, `Esc E R`). Every command is
one step; typing on one line merges into a single step; Replace-all, block moves and the like undo in one go.
The log is kept per file in memory (64 MB, oldest steps dropped), works anywhere in a huge file, and undoing back to
the saved state clears the `*` marker. (`Ctrl-_` keeps QEdit's GetPrev, which is why JOE's undo key is not used.)

**Programmer tools** (from JOE; menu `Esc T`): `F10` Compile runs a build command (default `make`, asks to save modified
files) into a `* Build Log *` window and jumps to the first error; `Shift-F10` greps the tree (`grep -rn`, sorted) into
`* Grep Log *`; `Alt-=` / `Alt--` go to the next / previous error or match, in the window above the log. Error lines
are recognised in gcc/clang/go/rustc/grep (`file:line:col:`), Free Pascal (`file(line,col)`) and Python
(`File "x", line N`) form. `^K ;` looks a name up in the nearest `tags` file (ctags). Not done from JOE: the
in-editor shell window and incremental search.

Standard desktop keys that were free are bound in both editors (a terminal can only send some of them): `Ctrl+Tab` /
`Ctrl+Shift+Tab` or `Ctrl+F6` / `Ctrl+Shift+F6` next / previous file, `Ctrl+F4` close the file, `Alt+F4` and `Alt+X` quit,
`Ctrl+Enter` play the scrap macro, `Ctrl+Up` / `Ctrl+Down` scroll a line, `Ctrl+Backspace` delete the word to the left,
`Alt+Left` back to the previous position, `F1` help; File menu: new file `Esc F T`, open/edit `Esc F L`, exit `Esc F X` (it also holds what QEdit had in Quit; Copy and Paste head the Edit menu). mkeditg adds `Alt+Enter`
full screen, `Ctrl+0` normal text size, and the grey keypad `+ - *` as keys of their own (`key KP+ = Copy` etc.).

**Markdown preview** (mkeditg): View > Markdown preview, or `Ctrl+Shift+M`, shows the file as formatted text in a pane beside the editor (headings, emphasis, lists, quotes, code, tables, pictures, links that open in the browser). It follows your edits a moment after you stop typing and your cursor position as you move; a very long file (over 2 MB) shows only its start. The conversion is mkdoc's (a submodule: `git clone --recursive`).

Things a terminal cannot do, and what replaces them: **Ctrl-M is Enter**, so macro recording is
`F12` (or `^OM`); *ExecuteScrap* (Ctrl-Enter) is `F11`. Alt+key is Esc+key, so some terminals need
"Alt sends Escape" turned on. Shift/Ctrl/Alt with F-keys and arrows use xterm sequences.

Macros are keystrokes: `F12`, press the key to assign (an unassigned key; Enter = scrap), type the
keys, `F12` again. Macro files (plain text) are saved and loaded with the command finder: `F1`, type `macrowrite` or `macroread`, `Enter`.

## Configuration

`mkedit.cfg` in this repository is the default configuration with every setting documented; copy it to
`~/.config/mkedit/mkedit.cfg`. Its last section lists the JOE keys that clash with mkedit's, each as a commented-out
`key` line with an explanation, so you can switch on just the ones you want.

Colours can be edited live: `Esc O L` (Options, Colors) lets you pick an item, change foreground (Left/Right) and
background (PgUp/PgDn) with the result showing at once, `S` to save them into the config file, Esc to cancel.

`~/.config/mkedit/mkedit.cfg` (or `$XDG_CONFIG_HOME`), `#` comments:

    insert = on             autoindent = on          wordwrap = off
    backup = on             entermatching = off      smarttabs = off
    expandtabs = auto       # auto | on | off, see below
    tabsout = off           cutcopyline = on         lineblockbefore = on
    trimblanks = on         eofmarker = on           lastfileprompt = off
    delchjoin = on          returnsplit = on         delrtwordblanks = on
    findoptions = I         replaceoptions = I       killbuffer = 30
    extensions = .c .h      # tried in turn for a name that does not exist and has no dot
    rmargin = 76            tabwidth = 8             ctabwidth = 4        screenstep = 8
    color_text = 7,1        # fg 0-15, bg 0-7; also _block _status _statusoff _menu _menuselect _box _message
    key F9 = DupLine        # rebind; two-key sequences too: key C-k a = DropAnchor
    key A-d = none          # unbind
    key A-t = MacroBegin EditFile 'notes.txt' Return    # QCONFIG style key macro: commands and 'text'

## Differences from QEdit

* **Tabs.** QEdit expands tabs when loading. Doing that to every file would rewrite tab-indented
  sources on save, so by default (`expandtabs = auto`) a file that already contains tabs (and
  makefiles, `.tsv`, and anything with a NUL byte) keeps its tabs byte for byte and the Tab key inserts
  a tab character; any other file behaves like QEdit (tabs become blanks, Tab inserts blanks).
* **Text encoding.** UTF-8 is understood: a multi-byte character is one column and one cursor step.
  Anything that is not valid UTF-8 is shown as a CP437 character, so binary files round-trip.
  The screen layer (FPC `Video`) is CP437, so characters that CP437 lacks (CJK, emoji) show as `?`.
* **Macros** are recorded as key presses (as in QEdit) but there is no `QCONFIG` program; use the
  config file for keys and colours.
* Line blocks go *after* the cursor line, as in QEdit (`lineblockbefore = on` for above).
* Closing the last file (`^KD`, `^KX`, `^KQ`, the Quit menu) ends the editor. QEdit asks for another file instead; `lastfileprompt = on` gives that. In mkeditg an empty window stays. The menu's Quit asks before discarding changes.
* **KillFile** (`^KZ`) deletes the file from disk but leaves it loaded and marked changed.
* Trailing blanks are removed from lines you edited when the cursor leaves them (`trimblanks = off`).
* **DeleteBlock** puts the whole block in the kill buffer as one entry; the kill buffer holds 30 entries per file.
* Scrap and scratch buffers, and blocks read with `@R`, live in memory (a block of hundreds of MB
  should be written with `@W` rather than copied).
* A terminal hang-up (or SIGHUP/SIGTERM) keeps unsaved work as `NAME.mkedit-save`.
* Not implemented from QEdit's QCONFIG options: status line at the bottom / fill character / boxed display, cursor-line colour, per-extension tab widths, custom help screen file, formfeed after printing, prompt-for-file on new window, close-window-on-quit, Ctrl-Z terminator, Alt-numeric-keypad codes, EGA/VGA mode switching, entry screen, `WSKEY.DAT`/`BRIEF.DAT` style key files, pasting multi-megabyte scraps from outside (bracketed paste works).

## Tests

`tests/doctest.pas` is a randomized model test of the sliding buffer (jumps, inserts, deletes, saves
and continued editing against an in-memory reference; LF, CRLF, no final newline, tiny and big files).
`tests/gui_tests.py` does the same for mkeditg on a nested X server (see gui/README.md).
`tests/run_tests.py` drives the real terminal program on a pseudo-terminal and checks what ends up on disk and
on the screen (`-k NAME` selects tests, `-v` prints the screen on failure).

## Source map

| file | |
|---|---|
| `src/mkedit.pas` | start-up of the terminal editor |
| `src/uApp.pas` + `app_*.inc` | the editor core, no screen code: windows, keys, all commands; `app_edit` typing/line commands, `app_block` blocks and buffers, `app_files` files/windows/macros/print, `app_search`, `app_tools` undo/build/grep/tags, `app_select` selections and clipboard, `app_exec` the command dispatcher. The front end supplies prompts, menus, help, drawing as virtual methods |
| `src/uTermApp.pas` + `term_ui.inc` | the terminal front end (Video unit cell buffer, prompts, menus, help, colours) |
| `src/uHelpData.pas`, `uSys.pas`, `uKeyDefs.pas` | shared: help data, the few OS calls, key names |
| `gui/` | mkeditg: `uMain` (window, drawing, mouse), `uGuiApp` (the GUI front end of the core), `uDialogs`, `uEditTheme`, `uKeyMap` |
| `src/uDoc.pas` | sliding-buffer document, temp-file chunk stacks, saving |
| `src/uDefs.pas` | command list, default key bindings, menus, help text |
| `src/uKeys.pas` | key decoder (modifiers, UTF-8, bracketed paste, hang-up) |
| `src/uText.pas` | UTF-8/tab aware column ↔ index helpers |
| `src/uScreen.pas`, `uCP437.pas` | cell buffer over FPC `Video` (from mklist) |

## License

GPL-3.0-or-later, see `LICENSE`.
