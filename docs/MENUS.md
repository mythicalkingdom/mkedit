# mkedit menus: proposal for the mktui front end (stage 2)

Status: **agreed 2026-12-11; terminal and GUI menus and the command finder implemented in 0.1.7.**  Differences from the proposal: Select's letter is `L` (not `B`); there is no Macro menu (its two file commands are in the finder only); the finder is drawn in the QEdit style (not with `TuiList`); the GUI has the new menus but not the finder.  Decisions: the wording below is right; `Alt+F` keeps its letters exactly as in 0.1.5; Go is a menu of its own;
the command finder needs a filter mode in mktui's `TuiList` (it has type-ahead only), which is written up in `mktui/PLAN.md`, roadmap item 8.

## Rules

1. **Menus change, keystrokes do not.**  Every command that is bound today stays bound, with the same keys (QEdit, TPE and JOE, and
   the JOE keys that can be switched on in `mkedit.cfg`).  A command that leaves the menus is still reachable by its keys and through the
   command finder (below).
2. **The menu is for newcomers, the keys are for old hands.**  Menus are short, grouped by what you are doing, and show the key of each item
   so that using the menu teaches the keys.
3. **The QEdit look stays** (blue editor, QEdit style frames and colours, `Esc` opens the menu bar).
4. Rectangular (column) blocks are **in the menu**, next to the other ways to mark a block.

## The bar (option B) and the command finder (option C)

```
 File  Edit  Select  Search  Go  Tools  Window  Options  Help
```

`Esc` or `F10` opens the bar, `Alt` + the first letter of a title opens that menu, the mouse works.  Toggles show a check mark.
Each item shows its main key at the right (the first of its keys, QEdit's by preference); the F1 screen shows all of them.

**The command finder** (C): `F1` becomes "Help and commands": the key overview as today, and a list of **every command** (about 180) with all
its keys in QEdit, TPE and JOE style and its menu path, where you can **type to filter** ("quit", "column", "tab") and press Enter to **run** it.
It is also in the Help menu as "Find a command...".  This is where the rarely used items live, so the menus stay short without anything being lost.

## The menus

Shortcuts are shown from the live key table, so they are not repeated here.  `[cm...]` is the command.

### File (10)
| item | command | note |
|---|---|---|
| New file | `cmNewFile` | |
| Open / Edit file... | `cmEditFile` | |
| Save | `cmSaveFile` | |
| Save as... | `cmChangeFilename` | was only a key before |
| Save all files | `cmGSave` | |
| ---- | | |
| Print file | `cmPrintAll` | Print moves here |
| Print block | `cmPrintBlock` | |
| ---- | | |
| Close file | `cmExit` | asks to save when changed; answering No discards, which covers PQuit |
| Save and close | `cmFile` | |
| Exit editor | `cmGExit` | asks about every changed file |

### Edit (14)
| item | command |
|---|---|
| Undo / Redo | `cmUndo`, `cmRedo` |
| ---- | |
| Cut / Copy / Paste | `cmCut`, `cmCopy`, `cmPaste` |
| Paste over | `cmPasteOver` |
| ---- | |
| Insert line / Delete line | `cmInsertLine`, `cmDelLine` |
| Delete to end of line | `cmDelToEol` |
| Duplicate line | `cmDupLine` |
| Join line / Split line | `cmJoinLine`, `cmSplitLine` |
| Restore deleted line (Unkill) | `cmUnKill` |
| ---- | |
| Wrap paragraph | `cmWrapPara` |

### Select (13)
Mark and work on a block of any kind.  All the block commands work on whichever kind is marked.
| item | command | note |
|---|---|---|
| Select all | `cmSelectAll` | |
| ---- | | |
| Mark block start / end | `cmMarkBlockBegin`, `cmMarkBlockEnd` | a stream of text |
| Mark lines | `cmMarkLine` | whole lines |
| **Mark rectangle (column block)** | `cmMarkColumn` | a rectangle of columns, in the menu on purpose |
| Unmark | `cmUnmarkBlock` | |
| ---- | | |
| Copy block | `cmCopyBlock` | |
| Move block | `cmMoveBlock` | |
| Delete block | `cmDeleteBlock` | |
| ---- | | |
| Read block from file... | `cmReadBlock` | |
| Write block to file... | `cmWriteBlock` | |

### Search (4)
Find `cmFind`, Find and replace `cmFindReplace`, Repeat find `cmRepeatFind`, Match bracket `cmMatch`.

### Go (new, 9)
| item | command |
|---|---|
| Go to line... | `cmGotoLine` |
| Top of file / End of file | `cmBegFile`, `cmEndFile` |
| Start / end of block | `cmGotoBlockBeg`, `cmGotoBlockEnd` |
| Back to the previous position | `cmPrevPosition` |
| Drop anchor | `cmDropAnchor` |
| ---- | |
| Next file / Previous file | `cmNextFile`, `cmPrevFile` |

### Tools (9)
| item | command |
|---|---|
| Compile / build | `cmCompile` |
| Grep in files... | `cmGrepFind` |
| Next error / Previous error | `cmNextError`, `cmPrevError` |
| Tag lookup | `cmTag` |
| ---- | |
| Filter block through a command... | `cmFilterBlock` |
| Run a command... | `cmDos` |
| Shell | `cmShell` |
| ---- | |
| Record macro | `cmMacroRecord` |
| Run the macro | `cmExecuteScrap` |

### Window (6)
Split `cmHorizontalWindow`, Next / Previous `cmNextWindow`, `cmPrevWindow`, Zoom `cmZoomWindow`, Close window `cmCloseWindow`, One window `cmOneWindow`.

### Options (10, with check marks)
Insert mode, Auto indent, Word wrap, Backup files, Smart tabs, Tab expansion (the toggles, each shows on or off), then
Right margin..., Tab widths..., Colors..., and "Keys and the configuration file" (shows where `mkedit.cfg` is).

### Help (3)
Keys and commands (F1), Find a command..., About.

**About 74 items** against about 94 now, and the largest menu has 14 instead of 19.

## What leaves the menus (finder and keys only)

Nothing is unbound.  These stay on their keys and in the finder:

| group | commands |
|---|---|
| closing and leaving | `cmPQuit` (^KQ), `cmQuit`, `cmGPQuit`, `cmGFile`, `cmNotModified`, `cmKillFile` |
| text extras | `cmAddLine`, `cmUndoCursorline`, `cmCenterLine`, `cmInsertDate`, `cmInsertTime`, `cmCurrentFilename` |
| scratch buffer and macro files | `cmStoreScrbuff`, `cmGetScrbuff`, `cmAppendScrbuff`, `cmMacroRead`, `cmMacroWrite` |
| print setup | `cmPrintEject`, `cmSetPrintLeftMargin`, `cmSetPrintPageSize` |
| window sizing | `cmGrowWindow`, `cmShrinkWindow` |
| options | `cmToggleEnterMatching`, `cmToggleBoxDraw`, `cmToggleTabsOut`, `cmSetCtabwidth`, `cmSetPtabwidth` |
| the hidden Quit menu | Alt+Q then X, Q, S, U |

## Keystrokes: the chords of the old menus

`Alt+F`, `Alt+Q` and `Alt+P` open the File, Quit and Print menus directly in QEdit, and then a letter chooses an item.  To keep that muscle memory
while the menus change, these three stay **chords**: Alt+F, Alt+Q, Alt+P followed by the same letters as today (Alt+Q X, Q, S, U; Alt+P A, B, F, L, P; Alt+F as in
the File menu of version 0.1.5), even for items that are no longer in a menu.  `Alt+F` and `Alt+P` still show the menu that now holds those commands.
The two-letter `Esc` paths (`Esc F S`) follow the new menus.

## Building it on mktui

| piece | mktui |
|---|---|
| the bar and drop-downs, check marks, shortcut text, hint line | `TuiMenuBar` (flat menus with separators, mouse, hot letters) |
| the command finder | `TuiList` with a filter line (needs checking: live filtering may need a small addition to mktui) |
| "Save as", "Go to line", "Run a command" prompts | `TuiUi.Input`, `TuiFiles` |
| the colour editor | `TuiAttr` |

The menus are defined once in `src/uDefs.pas` for the terminal and GUI editors.  The GUI could keep its current menus or take the new ones; the new
list is meant for both, with View and Help additions as now.

## Decided (2026-12-11)

1. The wording (Save as, Close file, Exit editor) is right.
2. `Alt+F` keeps the letters of the File menu of 0.1.5.
3. Go is a menu of its own.
4. The command finder needs live filtering that `TuiList` does not have: the request is in `mktui/PLAN.md` (roadmap item 8) for a session there.  Until
   it exists the finder can be the F1 command list as it is today (scrollable, type-ahead).
