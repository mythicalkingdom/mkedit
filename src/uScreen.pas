unit uScreen;
{$mode objfpc}{$H+}
{$POINTERMATH ON}
{ The screen of the terminal front end, on mktui's TuiScreen (UTF-8 terminal, changes only). The program still draws in
  CP437 bytes and the 16 colours of the old DOS look; each byte is shown as its Unicode character. Strings passed to
  ScrPuts are UTF-8 and are mapped to CP437 (characters with no CP437 equivalent show as '?'). }

interface

uses uCP437;

{ Take over the terminal (raw mode, alternate screen) / give it back. }
function ScrOpen: Boolean;
procedure ScrClose;
{ The terminal has another size: the frame follows. True when it changed since the last call. }
function ScrCheckResize: Boolean;
{ Look at the size now; the next ScrCheckResize still says True when it changed. }
procedure ScrNoteResize;
{ Draw everything again at the next flush. }
procedure ScrRepaint;
var
  ScrHangup: Boolean = False;     { SIGHUP / SIGTERM arrived (the caller saves its work and leaves) }
function ScrW: Integer;
function ScrH: Integer;
procedure ScrClear(fg, bg: Byte);
procedure ScrPut(x, y: Integer; ch: Byte; fg, bg: Byte);
function ScrPutsN(x, y: Integer; const s: string; maxCols: Integer; fg, bg: Byte): Integer;
function ScrPuts(x, y: Integer; const s: string; fg, bg: Byte): Integer;
procedure ScrFill(x, y, w: Integer; ch: Byte; fg, bg: Byte);
procedure ScrFlush;
procedure ScrCursor(x, y: Integer; block: Boolean);
procedure ScrHideCursor;
{ Rectangle with single or double line border, filled inside with blanks }
procedure ScrBox(x, y, w, h: Integer; fg, bg: Byte; dbl: Boolean);
{ Draw a CP437 byte / change only the colours of a run of cells }
procedure ScrAttr(x, y, w: Integer; fg, bg: Byte);
function ScrCharAt(x, y: Integer): Byte;

implementation

uses BaseUnix, TuiCell, TuiKeys, TuiScreen, TuiTerm, MKCp437;

var
  scr: TTuiScreen = nil;
  resizedFlag: Boolean = False;
  uni: array[0..255] of LongWord;
  haveUni: Boolean = False;
  shape: Integer = 2;
  shapeSent: Integer = 0;

procedure InitUni;
var
  i, p: Integer;
begin
  for i := 0 to 255 do begin
    p := 1;
    uni[i] := TuiDecode(Cp437ToUtf8(Byte(i)), p);
  end;
  uni[0] := 32;
  haveUni := True;
end;

procedure NeedScr;
var
  c, r: Integer;
begin
  if scr <> nil then Exit;
  if not haveUni then InitUni;
  c := 80; r := 25;
  TuiTermSize(c, r);
  scr := TTuiScreen.Create(c, r, TuiTermDepth);
  scr.Mouse := False;
end;

procedure OnHup(sig: cint); cdecl;
begin
  ScrHangup := True;
end;

function ScrOpen: Boolean;
begin
  NeedScr;
  TuiCtrlJIsKey := True;                     { ^J is go to line, not Enter }
  Result := scr.Open;
  if Result then begin
    fpSignal(SIGHUP, @OnHup);                { mktui would restore the terminal and halt; the editor saves first }
    fpSignal(SIGTERM, @OnHup);
    TuiWrite(#27'[?2004h');                  { bracketed paste }
    ScrCheckResize;
  end;
end;

procedure ScrClose;
begin
  if scr = nil then Exit;
  TuiWrite(#27'[?2004l'#27'[0 q');
  shapeSent := 0;
  scr.Close;
end;

procedure ScrNoteResize;
var
  c, r: Integer;
begin
  NeedScr;
  if TuiTermSize(c, r) and ((c <> scr.Cols) or (r <> scr.Rows)) then begin
    scr.Resize(c, r);
    resizedFlag := True;
  end;
end;

function ScrCheckResize: Boolean;
begin
  ScrNoteResize;
  Result := resizedFlag;
  resizedFlag := False;
end;

procedure ScrRepaint;
begin
  NeedScr;
  scr.Invalidate;
end;

function ScrW: Integer;
begin
  NeedScr;
  Result := scr.Cols;
end;

function ScrH: Integer;
begin
  NeedScr;
  Result := scr.Rows;
end;

{ the DOS colour numbers (bit 0 blue, 1 green, 2 red) to the terminal's (bit 0 red, 1 green, 2 blue) }
function Col(c: Byte): TTuiColour;
begin
  Result := TuiIndex((c and 8) or ((c and 1) shl 2) or (c and 2) or ((c and 4) shr 2));
end;

procedure SetCell(x, y: Integer; u: LongWord; fg, bg: Byte);
begin
  scr.Next.Put(x, y, u, Col(fg), Col(bg and 7), 0);
end;

procedure ScrClear(fg, bg: Byte);
var
  x, y: Integer;
begin
  NeedScr;
  for y := 0 to scr.Rows - 1 do
    for x := 0 to scr.Cols - 1 do SetCell(x, y, 32, fg, bg);
end;

procedure ScrPut(x, y: Integer; ch: Byte; fg, bg: Byte);
begin
  NeedScr;
  SetCell(x, y, uni[ch], fg, bg);
end;

{ Write at most maxCols characters; returns the next x. }
function ScrPutsN(x, y: Integer; const s: string; maxCols: Integer; fg, bg: Byte): Integer;
var
  i, k, cols, m: Integer;
  cp: Cardinal;
  b: Byte;
begin
  NeedScr;
  i := 1;
  cols := 0;
  while (i <= Length(s)) and (cols < maxCols) do begin
    k := Utf8Decode(@s[i], Length(s) - i + 1, cp);
    if k = 0 then begin
      b := Byte(s[i]);
      k := 1;
    end else if cp < 128 then
      b := Byte(cp)
    else begin
      m := UniToCp437(cp);
      if m < 0 then b := 63 else b := m;
    end;
    SetCell(x + cols, y, uni[b], fg, bg);
    Inc(cols);
    Inc(i, k);
  end;
  Result := x + cols;
end;

function ScrPuts(x, y: Integer; const s: string; fg, bg: Byte): Integer;
begin
  Result := ScrPutsN(x, y, s, MaxInt, fg, bg);
end;

procedure ScrFill(x, y, w: Integer; ch: Byte; fg, bg: Byte);
var
  i: Integer;
begin
  for i := 0 to w - 1 do ScrPut(x + i, y, ch, fg, bg);
end;

procedure ScrFlush;
begin
  NeedScr;
  if shape <> shapeSent then begin            { the cursor's shape: block (overwrite) or underline (insert) }
    if shape = 1 then TuiWrite(#27'[2 q') else TuiWrite(#27'[4 q');
    shapeSent := shape;
  end;
  scr.Flush;
end;

procedure ScrCursor(x, y: Integer; block: Boolean);
begin
  NeedScr;
  if block then shape := 1 else shape := 2;
  scr.SetCursor(x, y, (x >= 0) and (y >= 0) and (x < scr.Cols) and (y < scr.Rows));
end;

procedure ScrHideCursor;
begin
  NeedScr;
  scr.SetCursor(0, 0, False);
end;

procedure ScrBox(x, y, w, h: Integer; fg, bg: Byte; dbl: Boolean);
var
  i, j: Integer;
  tl, tr, bl, br, hz, vt: Byte;
begin
  if dbl then begin tl := 201; tr := 187; bl := 200; br := 188; hz := 205; vt := 186; end
  else begin tl := 218; tr := 191; bl := 192; br := 217; hz := 196; vt := 179; end;
  for j := 0 to h - 1 do
    for i := 0 to w - 1 do begin
      if (j = 0) and (i = 0) then ScrPut(x, y, tl, fg, bg)
      else if (j = 0) and (i = w - 1) then ScrPut(x + i, y, tr, fg, bg)
      else if (j = h - 1) and (i = 0) then ScrPut(x, y + j, bl, fg, bg)
      else if (j = h - 1) and (i = w - 1) then ScrPut(x + i, y + j, br, fg, bg)
      else if (j = 0) or (j = h - 1) then ScrPut(x + i, y + j, hz, fg, bg)
      else if (i = 0) or (i = w - 1) then ScrPut(x + i, y + j, vt, fg, bg)
      else ScrPut(x + i, y + j, 32, fg, bg);
    end;
end;

procedure ScrAttr(x, y, w: Integer; fg, bg: Byte);
var
  i: Integer;
  c: PTuiCell;
begin
  NeedScr;
  for i := x to x + w - 1 do begin
    c := scr.Next.At(i, y);
    if c <> nil then begin c^.Fg := Col(fg); c^.Bg := Col(bg and 7); end;
  end;
end;

function ScrCharAt(x, y: Integer): Byte;
var
  c: PTuiCell;
  m: Integer;
begin
  NeedScr;
  c := scr.Next.At(x, y);
  if (c = nil) or (c^.Ch = 0) then Exit(32);
  if c^.Ch < 128 then Exit(Byte(c^.Ch));
  m := UniToCp437(c^.Ch);
  if m < 0 then Result := 63 else Result := m;
end;

end.
