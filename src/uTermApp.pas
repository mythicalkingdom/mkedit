unit uTermApp;
{$mode objfpc}{$H+}
{ The terminal front end: the editor core (uApp) drawn on the cell buffer of the Video unit, keys read from
  the terminal, prompts, menus, help and the colour editor as text mode overlays. }

interface

uses
  SysUtils, Classes, BaseUnix, termio, Video, uCP437, uKeyDefs, uKeys, uScreen, uText, uDoc, uDefs, uHelpData, uApp;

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
    procedure DrawAll;
    procedure DrawWin(i: Integer);
    procedure DrawTextLine(w: TWin; y: Integer; ln: Int64);
    procedure DrawMessage;
    procedure CheckResize;
    procedure Run;
    procedure SaveColors;
    function Prompt(const title, initial: string; out res: string): Boolean; override;
    function AskKey(const text, valid: string): Char; override;
    function PickFile(const spec: string; out res: string): Boolean; override;
    procedure ShowHelp; override;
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

procedure TTermApp.DrawWin(i: Integer);
var
  w: TWin;
  r, rows: Integer;
  fg, bg: Byte;
  st: string;
begin
  w := wins[i];
  if zoomed and (i <> cur) then Exit;
  if (nwins > 1) and (not zoomed) and (w.y >= ScrH) then Exit;
  rows := w.h - 1;
  SyncWin(w);
  if i = cur then begin fg := cStatFg; bg := cStatBg; end else begin fg := cStatOffFg; bg := cStatOffBg; end;
  ScrFill(0, w.y, ScrW, 32, fg, bg);
  st := StatusText(w);
  ScrPutsN(0, w.y, st, ScrW, fg, bg);
  for r := 0 to rows - 1 do DrawTextLine(w, w.y + 1 + r, w.top + r);
end;

procedure TTermApp.DrawMessage;
var
  s: string;
begin
  if msgText = '' then Exit;
  s := ' ' + msgText + ' ';
  ScrFill(0, ScrH - 1, ScrW, 32, cMsgFg, cMsgBg);
  ScrPutsN(0, ScrH - 1, s, ScrW, cMsgFg, cMsgBg);
end;

procedure TTermApp.DrawAll;
var
  i: Integer;
begin
  ScrClear(cTextFg, cTextBg);
  for i := 0 to nwins - 1 do
    if i <> cur then DrawWin(i);
  DrawWin(cur);     { last: leaves the cursor's document positioned for editing }
  DrawMessage;
end;

procedure TTermApp.CheckResize;
var
  ws: TWinSize;
  m: TVideoMode;
begin
  if fpIoctl(1, TIOCGWINSZ, @ws) = 0 then
    if (ws.ws_col > 0) and ((ws.ws_col <> ScreenWidth) or (ws.ws_row <> ScreenHeight)) then begin
      GetVideoMode(m);
      m.Col := ws.ws_col;
      m.Row := ws.ws_row;
      SetVideoMode(m);
      UpdateScreen(True);
      resized := True;
    end;
end;

procedure TTermApp.Refresh;
begin
  vCols := ScrW;
  vRows := ScrH;
  Relayout;
  Adjust(CW);
  DrawAll;
  ScrCursor(CW.col - CW.left, CW.y + 1 + (CW.line - CW.top), not optInsert);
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
  KeysDone;
  DoneVideo;
  WriteLn('Type "exit" to return to mkedit.');
  sh := GetEnvironmentVariable('SHELL');
  if sh = '' then sh := '/bin/sh';
  fpSystem(sh);
  InitVideo;
  KeysInit;
  ClearScreen;
  UpdateScreen(True);
end;

procedure TTermApp.RunCommandUI(const cmd: string);
begin
  KeysDone;
  DoneVideo;
  fpSystem(cmd);
  Write(LineEnding + 'Press Enter to return to mkedit...');
  ReadLn;
  InitVideo;
  KeysInit;
  ClearScreen;
  UpdateScreen(True);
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
