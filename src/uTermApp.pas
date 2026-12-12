unit uTermApp;
{$mode objfpc}{$H+}
{ The terminal front end: the editor core (uApp) drawn on the cell buffer of the Video unit, keys read from
  the terminal, prompts, menus, help and the colour editor as text mode overlays. }

interface

uses
  SysUtils, Classes, BaseUnix, termio, uCP437, uKeyDefs, uKeys, uScreen, uText, uDoc, uDefs, uHelpData, uApp;

var
  { colours: fg 0..15, bg 0..7; "color_NAME = fg,bg" in the config file changes them }
  cTextFg: Byte = 7;   cTextBg: Byte = 1;
  cBlockFg: Byte = 0;  cBlockBg: Byte = 7;
  cStatFg: Byte = 0;   cStatBg: Byte = 3;
  cStatOffFg: Byte = 0; cStatOffBg: Byte = 7;
  cMenuFg: Byte = 0;   cMenuBg: Byte = 7;
  cMenuSelFg: Byte = 15; cMenuSelBg: Byte = 0;
  cHotFg: Byte = 4;
  cBoxFg: Byte = 15;   cBoxBg: Byte = 3;
  cMsgFg: Byte = 15;   cMsgBg: Byte = 2;

type
  TTermApp = class(TApp)
  public
    inMenu: Boolean;
    procedure DrawAll;
    procedure DrawWin(i: Integer);
    procedure DrawTextLine(w: TWin; y: Integer; ln: Int64);
    procedure DrawStatus;
    procedure DrawBarIdle;
    function TopRow: Integer;
    procedure UpdateArea;
    procedure CheckResize;
    procedure Run;
    procedure SaveColors;
    function Prompt(const title, initial: string; out res: string): Boolean; override;
    function AskKey(const text, valid: string): Char; override;
    function PickFile(const spec: string; out res: string): Boolean; override;
    procedure ShowHelp; override;
    procedure FindCommand(const first: string); override;
    procedure RunMenu(startIdx: Integer); override;
    procedure ShowColors; override;
    procedure Refresh; override;
    function WaitKey: TKey; override;
    function AbortRequested: Boolean; override;
    procedure RunShell; override;
    procedure RunCommandUI(const cmd: string); override;
    function ConfigLine(const k, v: string): Boolean; override;
  end;

implementation

uses Math, Unix;

procedure TTermApp.DrawTextLine(w: TWin; y: Integer; ln: Int64);
var
  s: string;
  i, col, n, k, tw, c1, c2, x, m: Integer;
  cp: Cardinal;
  b: Byte;
  hasBlk, blkHere, isLast: Boolean;
  fg, bg: Byte;
  width: Integer;
begin
  width := ScrW;
  ScrFill(0, y, width, 32, cTextFg, cTextBg);
  isLast := w.doc.LastLineKnown and (ln > w.doc.LastLine);
  if optEof and w.doc.LastLineKnown and (ln = w.doc.LastLine + 1) then
    ScrPutsN(0, y, '<*** End of File ***>', width, 15, cTextBg);
  if isLast or (not w.doc.InBuf(ln)) then Exit;
  s := w.doc.Get(ln);
  tw := ptab;
  hasBlk := BlockCols(w.doc, ln, c1, c2);
  col := 0;
  i := 1;
  while (i <= Length(s)) and (col < w.left + width) do begin
    if s[i] = #9 then begin
      n := tw - (col mod tw);
      b := 32;
      k := 1;
    end else begin
      n := 1;
      if Byte(s[i]) < $80 then begin b := Byte(s[i]); k := 1; end
      else begin
        k := Utf8Decode(@s[i], Length(s) - i + 1, cp);
        if k = 0 then begin b := Byte(s[i]); k := 1; end
        else begin
          m := UniToCp437(cp);
          if m < 0 then b := 63 else b := m;
        end;
      end;
    end;
    while n > 0 do begin
      if col >= w.left then begin
        x := col - w.left;
        blkHere := hasBlk and (col >= c1) and (col < c2);
        if blkHere then begin fg := cBlockFg; bg := cBlockBg; end else begin fg := cTextFg; bg := cTextBg; end;
        ScrPut(x, y, b, fg, bg);
      end;
      Inc(col);
      Dec(n);
    end;
    Inc(i, k);
  end;
  { the string just found }
  if (hlLen > 0) and (ln = hlLine) and (w = wins[cur]) then
    for x := hlCol to hlCol + hlLen - 1 do
      if (x >= w.left) and (x - w.left < width) then ScrAttr(x - w.left, y, 1, 0, 6);
  { block highlight beyond the end of the text }
  if hasBlk then begin
    if col < w.left then col := w.left;
    if c2 = MaxInt then begin
      { whole-line and continuing blocks: highlight one cell past the text for stream blocks }
      if bKind = bkLine then begin
        for x := col - w.left to width - 1 do ScrAttr(x, y, 1, cBlockFg, cBlockBg);
      end else if col - w.left < width then
        ScrAttr(col - w.left, y, 1, cBlockFg, cBlockBg);
    end else begin
      for x := Max(col, c1) to c2 - 1 do
        if (x >= w.left) and (x - w.left < width) then ScrAttr(x - w.left, y, 1, cBlockFg, cBlockBg);
    end;
  end;
end;

{ the screen: the menu bar (unless it is hidden), the windows, the status line at the bottom }
function TTermApp.TopRow: Integer;
begin
  if optHideMenu then Result := 0 else Result := 1;
end;

procedure TTermApp.UpdateArea;
begin
  vCols := ScrW;
  vRows := ScrH - TopRow - 1;
  if vRows < 3 then vRows := 3;
end;

procedure TTermApp.DrawWin(i: Integer);
var
  w: TWin;
  r, rows, hdr, y0: Integer;
  fg, bg: Byte;
  nm: string;
begin
  w := wins[i];
  if zoomed and (i <> cur) then Exit;
  y0 := TopRow + w.y;
  if (nwins > 1) and (not zoomed) and (y0 >= ScrH - 1) then Exit;
  hdr := HdrRows;
  rows := WinRows(w);
  SyncWin(w);
  if hdr > 0 then begin               { several windows: a title row for each, the current one lit }
    if i = cur then begin fg := cStatFg; bg := cStatBg; end else begin fg := cStatOffFg; bg := cStatOffBg; end;
    ScrFill(0, y0, ScrW, 32, fg, bg);
    nm := StatusName(w, ScrW - 14);
    ScrPutsN(1, y0, nm, ScrW - 2, fg, bg);
    nm := StatusPos(w);
    ScrPutsN(ScrW - Length(nm) - 1, y0, nm, Length(nm), fg, bg);
  end;
  for r := 0 to rows - 1 do
    if y0 + hdr + r < ScrH - 1 then DrawTextLine(w, y0 + hdr + r, w.top + r);
end;

{ The status line, the last row: INS/OVR, line:column, the modes, the file, then the message or the help for what was just done. }
procedure TTermApp.DrawStatus;
var
  y, x, nw: Integer;
  mode, pos, fl, nm, stext, bar: string;
  fg, bg: Byte;
begin
  y := ScrH - 1;
  fg := cStatFg; bg := cStatBg;
  ScrFill(0, y, ScrW, 32, fg, bg);
  mode := StatusMode;
  pos := StatusPos(CW);
  fl := StatusFlags;
  bar := ' ' + mode + '  ' + pos;
  if fl <> '' then bar := bar + '  ' + fl;
  bar := bar + '  ';
  x := ScrPutsN(0, y, bar, ScrW, fg, bg);
  nw := ScrW div 3;
  if nw < 14 then nw := 14;
  nm := StatusName(CW, nw);
  x := ScrPutsN(x, y, nm, ScrW - x, 15, bg);
  { the rest of the line: what happened, or help }
  if msgText <> '' then begin stext := msgText; fg := cMsgFg; bg := cMsgBg; end
  else begin stext := StatusHint; fg := cStatFg; bg := cStatBg; end;
  if (stext <> '') and (x + 3 < ScrW) then begin
    ScrFill(x + 1, y, ScrW - x - 1, 32, fg, bg);
    ScrPutsN(x + 2, y, stext, ScrW - x - 3, fg, bg);
  end;
end;

procedure TTermApp.DrawBarIdle;
var
  i, x, nvis, j: Integer;
  t: string;
begin
  nvis := 0;
  while (nvis <= High(Menus)) and not Menus[nvis].hidden do Inc(nvis);
  ScrFill(0, 0, ScrW, 32, cMenuFg, cMenuBg);
  x := 1;
  for i := 0 to nvis - 1 do begin
    t := ' ' + Menus[i].title + ' ';
    ScrPutsN(x - 1, 0, t, ScrW, cMenuFg, cMenuBg);
    j := Pos(LowerCase(Menus[i].hot), LowerCase(Menus[i].title));
    if j > 0 then ScrAttr(x + j - 1, 0, 1, cHotFg, cMenuBg);
    Inc(x, Length(Menus[i].title) + 2);
  end;
  t := 'Esc = menus';
  if x + Length(t) + 2 < ScrW then ScrPutsN(ScrW - Length(t) - 1, 0, t, Length(t), 8, cMenuBg);
end;

procedure TTermApp.DrawAll;
var
  i: Integer;
begin
  ScrClear(cTextFg, cTextBg);
  for i := 0 to nwins - 1 do
    if i <> cur then DrawWin(i);
  DrawWin(cur);     { last: leaves the cursor's document positioned for editing }
  if (TopRow = 1) and (not inMenu) then DrawBarIdle;
  DrawStatus;
end;

procedure TTermApp.CheckResize;
begin
  if ScrCheckResize then resized := True;
end;

procedure TTermApp.Refresh;
begin
  UpdateArea;
  Relayout;
  Adjust(CW);
  DrawAll;
  ScrCursor(CW.col - CW.left, TopRow + CW.y + HdrRows + (CW.line - CW.top), not optInsert);
  ScrFlush;
end;

{ Blocks for a key; kcNone is returned after a terminal resize so that the caller redraws. }
function TTermApp.WaitKey: TKey;
var
  k: TKey;
begin
  repeat
    if KeyRead(k) then Exit(k);
    if Hangup then raise EHangup.Create('terminal hangup');
    CheckResize;
    if resized then begin
      resized := False;
      k.code := kcNone; k.mods := []; k.ch := ''; k.n := 0;
      Exit(k);
    end;
    KeyWait(100);
  until False;
end;

{ Esc pressed while a long search or scan is running }
function TTermApp.AbortRequested: Boolean;
var
  k: TKey;
begin
  Result := KeyRead(k) and (k.code = kcEsc);
end;

procedure TTermApp.Run;
var
  k: TKey;
begin
  while running do begin
    if nwins = 0 then Break;
    if not HasInjected then Refresh else Adjust(CW);
    k := GetKey;
    ProcessKey(k);
  end;
end;

procedure TTermApp.RunShell;
var
  sh: string;
begin
  ScrClose;
  WriteLn('Type "exit" to return to mkedit.');
  sh := GetEnvironmentVariable('SHELL');
  if sh = '' then sh := '/bin/sh';
  fpSystem(sh);
  ScrOpen;
  ScrRepaint;
end;

procedure TTermApp.RunCommandUI(const cmd: string);
begin
  ScrClose;
  fpSystem(cmd);
  Write(LineEnding + 'Press Enter to return to mkedit...');
  ReadLn;
  ScrOpen;
  ScrRepaint;
end;

{ color_NAME = fg,bg }
function TTermApp.ConfigLine(const k, v: string): Boolean;
var
  j, n, m2: Integer;
  kn: string;
begin
  Result := False;
  if Copy(k, 1, 6) <> 'color_' then Exit;
  j := Pos(',', v);
  if j > 0 then begin
    n := StrToIntDef(Trim(Copy(v, 1, j - 1)), -1);
    m2 := StrToIntDef(Trim(Copy(v, j + 1, MaxInt)), -1);
    if (n >= 0) and (n <= 15) and (m2 >= 0) and (m2 <= 7) then begin
      kn := Copy(k, 7, MaxInt);
      if kn = 'text' then begin cTextFg := n; cTextBg := m2; end
      else if kn = 'block' then begin cBlockFg := n; cBlockBg := m2; end
      else if kn = 'status' then begin cStatFg := n; cStatBg := m2; end
      else if kn = 'statusoff' then begin cStatOffFg := n; cStatOffBg := m2; end
      else if kn = 'menu' then begin cMenuFg := n; cMenuBg := m2; end
      else if kn = 'menuselect' then begin cMenuSelFg := n; cMenuSelBg := m2; end
      else if kn = 'box' then begin cBoxFg := n; cBoxBg := m2; end
      else if kn = 'message' then begin cMsgFg := n; cMsgBg := m2; end
      else if kn = 'menuhot' then cHotFg := n;
      Result := True;
    end;
  end;
end;

{$I term_ui.inc}

end.
