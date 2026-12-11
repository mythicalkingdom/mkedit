unit uKeys;
{$mode objfpc}{$H+}
{ Keyboard input for the terminal front end, on mktui's TuiTerm / TuiKeys (raw mode, xterm / VT / Linux console sequences,
  UTF-8 text, bracketed paste, a short time-out so a lone Esc is delivered as Esc). Keys are normalised to the editor's
  TKey, named 'C-K', 'A-x', 'F5', 'S-F5', 'C-PGUP' ... for the key binding table and the macro files. The terminal itself
  (raw mode, alternate screen) is opened by uScreen. }

interface

uses uKeyDefs;

var
  Hangup: Boolean = False;      { the terminal went away, or SIGHUP/SIGTERM arrived }

{ Non-blocking: True with the next key if one is ready. }
function KeyRead(out k: TKey): Boolean;
{ Wait up to ms milliseconds for input to arrive. }
procedure KeyWait(ms: Integer);
procedure KeysFlush;

implementation

uses SysUtils, TuiCell, TuiKeys, TuiTerm, uScreen;

var
  pend: array of TKey;        { keys made from one event (a paste) or read ahead by KeyWait }
  npend: Integer = 0;

procedure Push(const k: TKey);
begin
  if npend >= Length(pend) then SetLength(pend, npend + 64);
  pend[npend] := k;
  Inc(npend);
end;

function Blank: TKey;
begin
  Result.code := kcNone; Result.mods := []; Result.ch := ''; Result.n := 0;
end;

function Conv(const t: TTuiKey): TMods;
begin
  Result := [];
  if (t.Mods and kmShift) <> 0 then Include(Result, mShift);
  if (t.Mods and kmAlt) <> 0 then Include(Result, mAlt);
  if (t.Mods and kmCtrl) <> 0 then Include(Result, mCtrl);
end;

{ Turn one event into keys on the queue (none for mouse reports and the like). }
procedure Take(const t: TTuiKey);
var
  k: TKey;
  cp: LongWord;
  s: string;
  j: Integer;
begin
  k := Blank;
  k.mods := Conv(t);
  case t.Kind of
    kkChar: begin
      cp := t.Ch;
      if (mAlt in k.mods) and (cp >= Ord('A')) and (cp <= Ord('Z')) then cp := cp + 32;   { Alt+letter is the lower case name }
      if (cp >= 33) and (cp <= 126) and (mShift in k.mods) then Exclude(k.mods, mShift);
      k.code := kcChar;
      k.ch := TuiEncode(cp);
      Push(k);
    end;
    kkKey: begin
      case t.Code of
        kUp: k.code := kcUp;
        kDown: k.code := kcDown;
        kRight: k.code := kcRight;
        kLeft: k.code := kcLeft;
        kHome: k.code := kcHome;
        kEnd: k.code := kcEnd;
        kPgUp: k.code := kcPgUp;
        kPgDn: k.code := kcPgDn;
        kIns: k.code := kcIns;
        kDel: k.code := kcDel;
        kBack: k.code := kcBack;
        kEnter: k.code := kcEnter;
        kTab: k.code := kcTab;
        kEsc: k.code := kcEsc;
        kF1..kF12: begin k.code := kcF; k.n := t.Code - kF1 + 1; end;
      else
        Exit;
      end;
      Push(k);
    end;
    kkPaste: begin
      k.code := kcPasteBegin; Push(k);
      s := t.Text;
      j := 1;
      while j <= Length(s) do begin
        cp := TuiDecode(s, j);
        k := Blank;
        case cp of
          13: begin if (j <= Length(s)) and (s[j] = #10) then Inc(j); k.code := kcEnter; end;
          10: k.code := kcEnter;
          9: k.code := kcTab;
        else
          if cp < 32 then Continue;
          k.code := kcChar; k.ch := TuiEncode(cp);
        end;
        Push(k);
      end;
      k := Blank; k.code := kcPasteEnd; Push(k);
    end;
    kkResize: ScrNoteResize;
  end;
end;

{ Read events (waiting up to ms) until some key is queued. }
procedure Fetch(ms: Integer);
var
  t: TTuiKey;
begin
  if npend > 0 then Exit;
  if TuiReadKey(t, ms) then Take(t)
  else if TuiKeyGone then Hangup := True;
  if ScrHangup then Hangup := True;
  while (npend = 0) and TuiReadKey(t, 0) do Take(t);
end;

function KeyRead(out k: TKey): Boolean;
var
  i: Integer;
begin
  Fetch(0);
  k := Blank;
  Result := npend > 0;
  if not Result then Exit;
  k := pend[0];
  Dec(npend);
  for i := 0 to npend - 1 do pend[i] := pend[i + 1];
end;

procedure KeyWait(ms: Integer);
begin
  Fetch(ms);
end;

procedure KeysFlush;
var
  t: TTuiKey;
begin
  npend := 0;
  while TuiReadKey(t, 0) do ;
end;

end.
