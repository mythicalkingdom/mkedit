{ ===================================================================== prompts }

function TTermApp.Prompt(const title, initial: string; out res: string): Boolean;
var
  s: string;
  p, w, x, y, fw, cc, vstart: Integer;
  fresh: Boolean;
  k: TKey;
  n, i: Integer;
begin
  s := initial;
  p := Length(s) + 1;
  fresh := initial <> '';
  Result := False;
  res := '';
  repeat
    DrawAll;
    w := ScrW - 2;
    if w > 76 then w := 76;
    if w < 24 then w := ScrW;
    x := (ScrW - w) div 2;
    y := ScrH div 2 - 2;
    if y < 0 then y := 0;
    ScrBox(x, y, w, 4, cBoxFg, cBoxBg, False);
    ScrPutsN(x + 2, y + 1, title, w - 4, cBoxFg, cBoxBg);
    fw := w - 4;
    cc := Utf8Len(Copy(s, 1, p - 1));
    vstart := 0;
    if cc >= fw then vstart := cc - fw + 1;
    { show the part of the text that holds the cursor (by characters) }
    n := 1;
    if vstart > 0 then begin
      i := vstart;
      while (i > 0) and (n <= Length(s)) do begin Inc(n, CharLen(s, n)); Dec(i); end;
    end;
    ScrFill(x + 2, y + 2, fw, 32, 0, 7);
    ScrPutsN(x + 2, y + 2, Copy(s, n, MaxInt), fw, 0, 7);
    if fresh then ScrAttr(x + 2, y + 2, Min(Utf8Len(s), fw), 15, 0);
    ScrCursor(x + 2 + cc - vstart, y + 2, False);
    ScrFlush;
    k := GetKey;
    case k.code of
      kcNone: ;
      kcEnter: begin res := s; Exit(True); end;
      kcEsc: Exit(False);
      kcBack: begin
        if fresh then begin s := ''; p := 1; end
        else if p > 1 then begin
          n := CharPrev(s, p);
          Delete(s, n, p - n);
          p := n;
        end;
        fresh := False;
      end;
      kcDel: begin
        if fresh then begin s := ''; p := 1; end
        else if p <= Length(s) then Delete(s, p, CharLen(s, p));
        fresh := False;
      end;
      kcLeft: begin if p > 1 then p := CharPrev(s, p); fresh := False; end;
      kcRight: begin if p <= Length(s) then p := CharNext(s, p); fresh := False; end;
      kcHome: begin p := 1; fresh := False; end;
      kcEnd: begin p := Length(s) + 1; fresh := False; end;
      kcChar: begin
        if (mCtrl in k.mods) then begin
          if k.ch = 'y' then begin s := ''; p := 1; end;
          fresh := False;
        end else if not (mAlt in k.mods) then begin
          if fresh then begin s := ''; p := 1; end;
          fresh := False;
          Insert(k.ch, s, p);
          Inc(p, Length(k.ch));
        end;
      end;
    end;
  until False;
end;

function TTermApp.AskKey(const text, valid: string): Char;
var
  k: TKey;
  c: Char;
begin
  repeat
    DrawAll;
    ScrFill(0, ScrH - 1, ScrW, 32, cMsgFg, cMsgBg);
    ScrPutsN(1, ScrH - 1, text, ScrW - 2, cMsgFg, cMsgBg);
    ScrCursor(Min(ScrW - 1, Utf8Len(text) + 2), ScrH - 1, False);
    ScrFlush;
    k := GetKey;
    if k.code = kcEsc then Exit(#27);
    if (k.code = kcChar) and ((k.mods - [mShift]) = []) and (Length(k.ch) = 1) then begin
      c := UpCase(k.ch[1]);
      if Pos(c, UpperCase(valid)) > 0 then Exit(c);
    end;
  until False;
end;

{ ===================================================================== file picker }

{ * and ? wildcards, case-insensitive }
function WildMatch(const mask, name: string): Boolean;
var
  mi, ni, star, mark: Integer;
begin
  mi := 1; ni := 1; star := 0; mark := 0;
  while ni <= Length(name) do begin
    if (mi <= Length(mask)) and ((mask[mi] = '?') or (UpCase(mask[mi]) = UpCase(name[ni]))) then begin
      Inc(mi); Inc(ni);
    end else if (mi <= Length(mask)) and (mask[mi] = '*') then begin
      star := mi; mark := ni; Inc(mi);
    end else if star > 0 then begin
      mi := star + 1; Inc(mark); ni := mark;
    end else
      Exit(False);
  end;
  while (mi <= Length(mask)) and (mask[mi] = '*') do Inc(mi);
  Result := mi > Length(mask);
end;

function TTermApp.PickFile(const spec: string; out res: string): Boolean;
var
  dir, mask: string;
  names: TStringList;
  sr: TSearchRec;
  sel, topIdx, bw, bh, x, y, rows, i: Integer;
  k: TKey;
  isDir: Boolean;
  nm: string;

  procedure Load;
  var
    dl, fl: TStringList;
    i: Integer;
  begin
    names.Clear;
    dl := TStringList.Create;
    fl := TStringList.Create;
    try
      if FindFirst(dir + '*', faAnyFile, sr) = 0 then begin
        repeat
          if sr.Name = '.' then Continue;
          if (sr.Attr and faDirectory) <> 0 then dl.Add(sr.Name)
          else if WildMatch(mask, sr.Name) then fl.Add(sr.Name);
        until FindNext(sr) <> 0;
        FindClose(sr);
      end;
      dl.Sort;
      fl.Sort;
      for i := 0 to dl.Count - 1 do names.Add('/' + dl[i]);
      for i := 0 to fl.Count - 1 do names.Add(fl[i]);
    finally
      dl.Free;
      fl.Free;
    end;
    sel := 0;
    if (names.Count > 1) and (names[0] = '/..') then sel := 1;
    topIdx := 0;
  end;

begin
  Result := False;
  res := '';
  dir := ExtractFilePath(spec);
  mask := ExtractFileName(spec);
  if dir = '' then dir := './';
  if mask = '' then mask := '*';
  names := TStringList.Create;
  try
    Load;
    if (names.Count = 0) or ((names.Count = 1) and (names[0] = '/..')) then begin
      Msg('No files match ' + spec);
      Exit;
    end;
    repeat
      DrawAll;
      bw := Min(ScrW - 4, 64);
      bh := Min(ScrH - 4, 22);
      if bh < 5 then bh := Min(ScrH, 5);
      x := (ScrW - bw) div 2;
      y := (ScrH - bh) div 2;
      rows := bh - 2;
      if sel < topIdx then topIdx := sel;
      if sel >= topIdx + rows then topIdx := sel - rows + 1;
      ScrBox(x, y, bw, bh, 0, 7, True);
      ScrPutsN(x + 2, y, ' ' + dir + mask + ' ', bw - 4, 0, 7);
      for i := 0 to rows - 1 do
        if topIdx + i < names.Count then begin
          nm := names[topIdx + i];
          if topIdx + i = sel then begin
            ScrFill(x + 1, y + 1 + i, bw - 2, 32, 15, 0);
            ScrPutsN(x + 2, y + 1 + i, nm, bw - 4, 15, 0);
          end else
            ScrPutsN(x + 2, y + 1 + i, nm, bw - 4, 0, 7);
        end;
      ScrHideCursor;
      ScrFlush;
      k := GetKey;
      case k.code of
        kcEsc: Exit(False);
        kcUp: if sel > 0 then Dec(sel);
        kcDown: if sel < names.Count - 1 then Inc(sel);
        kcPgUp: sel := Max(0, sel - rows);
        kcPgDn: sel := Min(names.Count - 1, sel + rows);
        kcHome: sel := 0;
        kcEnd: sel := names.Count - 1;
        kcEnter: begin
          nm := names[sel];
          isDir := (nm <> '') and (nm[1] = '/');
          if isDir then begin
            Delete(nm, 1, 1);
            dir := ExpandFileName(IncludeTrailingPathDelimiter(dir) + nm);
            dir := IncludeTrailingPathDelimiter(dir);
            Load;
          end else begin
            res := dir + nm;
            Exit(True);
          end;
        end;
        kcChar: begin
          { type-ahead: jump to the first name starting with the character }
          if (k.mods = []) and (Length(k.ch) = 1) then
            for i := 0 to names.Count - 1 do begin
              nm := names[i];
              if (nm <> '') and (nm[1] = '/') then Delete(nm, 1, 1);
              if (nm <> '') and (UpCase(nm[1]) = UpCase(k.ch[1])) then begin sel := i; Break; end;
            end;
        end;
      end;
    until False;
  finally
    names.Free;
  end;
end;

{ ===================================================================== help }

{ The help screen scrolls: on a wide terminal the QEdit style overview comes first, then every
  command with all its keys (as currently bound) and its menu path. }
procedure TTermApp.ShowHelp;
const
  OVERVIEW_H = 33;
var
  lines: TStringList;
  W2, H2, top, i, wl, rest, wm, wr, x2, x3, hy, oh, total, vis, y, ci: Integer;
  oy: Integer;
  k: TKey;
  t, keys, path: string;
  typed: string;
  c: TCmd;

  procedure Section(const title: string; const rows: array of string; x, y0, w: Integer);
  var
    r, p, lw: Integer;
    lbl, keyt: string;
  begin
    ScrBox(x, y0 + oy, w, Length(rows) + 2, 11, 1, False);
    ScrPutsN(x + 1, y0 + oy, title, w - 2, 15, 1);
    lw := 17;
    for r := 0 to High(rows) do begin
      p := Pos('|', rows[r]);
      lbl := Copy(rows[r], 1, p - 1);
      keyt := Copy(rows[r], p + 1, MaxInt);
      ScrPutsN(x + 1, y0 + oy + 1 + r, lbl, lw, 7, 1);
      ScrPutsN(x + 1 + lw, y0 + oy + 1 + r, keyt, w - 2 - lw, 14, 1);
    end;
  end;

  procedure DrawOverview;
  var
    i: Integer;
  begin
    ScrBox(0, oy, W2, OVERVIEW_H, 15, 1, False);
    ScrPutsN(2, oy, ' mkedit Help ', 20, 15, 1);
    ScrPutsN(18, oy, ' every command follows below: scroll with PgDn ', W2 - 20, 14, 1);
    wl := 34;
    rest := W2 - wl - 4;
    wm := rest div 2;
    wr := rest - wm - 1;
    x2 := wl + 2;
    x3 := x2 + wm + 1;
    Section('Block', HelpBlock, 2, 1, wl);
    Section('Edit', HelpEdit, 2, 1 + Length(HelpBlock) + 2, wl);
    ScrBox(x2, oy + 1, rest + 1, Length(HelpCursor1) + 2, 11, 1, False);
    ScrPutsN(x2 + 1, oy + 1, 'Cursor', 10, 15, 1);
    for i := 0 to High(HelpCursor1) do begin
      t := HelpCursor1[i];
      ScrPutsN(x2 + 1, oy + 2 + i, Copy(t, 1, Pos('|', t) - 1), 17, 7, 1);
      ScrPutsN(x2 + 18, oy + 2 + i, Copy(t, Pos('|', t) + 1, MaxInt), 8, 14, 1);
      t := HelpCursor2[i];
      ScrPutsN(x3, oy + 2 + i, Copy(t, 1, Pos('|', t) - 1), 17, 7, 1);
      ScrPutsN(x3 + 18, oy + 2 + i, Copy(t, Pos('|', t) + 1, MaxInt), 8, 14, 1);
    end;
    hy := 1 + Length(HelpCursor1) + 2;
    Section('Files', HelpFiles, x2, hy, wm);
    Section('Macro', HelpMacro, x2, hy + Length(HelpFiles) + 2, wm);
    Section('Windows', HelpWindows, x3, hy, wr + 1);
    Section('Search/Replace', HelpSearch, x3, hy + Length(HelpWindows) + 2, wr + 1);
  end;

begin
  typed := '';
  W2 := ScrW;
  H2 := ScrH;
  if W2 >= 96 then oh := OVERVIEW_H else oh := 0;
  lines := TStringList.Create;
  try
    { the full command reference, built from the live key table }
    for ci := 0 to High(HelpCats) do begin
      lines.Add('=' + HelpCats[ci].title);
      for c := HelpCats[ci].first to HelpCats[ci].last do begin
        keys := KeysFor(bindMap, c);
        path := MenuPathFor(c);
        if (keys = '') and (path = '') then keys := '(no key)';
        lines.Add(Format('%-20s', [CmdNames[c]]) + Format('%-34s', [keys]) + path);
      end;
      lines.Add('');
    end;
    lines.Add('Legend: ^ = Ctrl, @ = Alt, # = Shift.  ^K B means Ctrl-K then B.  Esc F S means Esc, F, S in the menus.');
    lines.Add('Keys can be changed in ~/.config/mkedit/mkedit.cfg (key NAME = Command).');
    total := oh + lines.Count;
    vis := H2 - 1;
    top := 0;
    repeat
      if top > total - vis then top := total - vis;
      if top < 0 then top := 0;
      ScrClear(7, 1);
      oy := -top;
      if oh > 0 then DrawOverview;
      for i := 0 to lines.Count - 1 do begin
        y := oh + i - top;
        if (y < 0) or (y >= vis) then Continue;
        t := lines[i];
        if (t <> '') and (t[1] = '=') then begin
          ScrFill(0, y, W2, 196, 11, 1);
          ScrPutsN(1, y, ' ' + Copy(t, 2, MaxInt) + ' ', W2 - 2, 15, 1);
        end else if t <> '' then begin
          ScrPutsN(2, y, Copy(t, 1, 20), 20, 7, 1);
          ScrPutsN(22, y, Copy(t, 21, 34), 34, 14, 1);
          ScrPutsN(56, y, Copy(t, 55, MaxInt), W2 - 57, 11, 1);
        end;
      end;
      ScrFill(0, H2 - 1, W2, 32, 0, 7);
      ScrPutsN(1, H2 - 1, 'Up/Down PgUp/PgDn Home/End scroll   type = find a command   Esc = menus   other key = back', W2 - 2, 0, 7);
      ScrHideCursor;
      ScrFlush;
      k := GetKey;
      case k.code of
        kcUp: Dec(top);
        kcDown: Inc(top);
        kcPgUp: Dec(top, vis - 1);
        kcPgDn: Inc(top, vis - 1);
        kcHome: top := 0;
        kcEnd: top := total;
        kcNone: ;
        kcChar: if (k.mods = []) and (k.ch <> ' ') then begin typed := k.ch; Break; end else Break;
      else
        Break;
      end;
    until False;
  finally
    lines.Free;
  end;
  if typed <> '' then FindCommand(typed)
  else if k.code = kcEsc then RunMenu(-1);
end;

{ The command finder: every command with its keys and menu path; typed words narrow the list (all words must
  appear), Up / Down / PgUp / PgDn move, Enter runs the command, Esc leaves. }
procedure TTermApp.FindCommand(const first: string);
var
  names: array of TCmd;
  lines: TStringList;
  shown: array of Integer;
  filt, hay, w: string;
  ci, i, n, sel, top, vis, y, W2, H2, p: Integer;
  c: TCmd;
  k: TKey;
  keys, path: string;
  go: TCmd;
  ok: Boolean;

  procedure Refilter;
  var
    j: Integer;
    ws: TStringList;
    q: Integer;
  begin
    ws := TStringList.Create;
    try
      ws.Delimiter := ' ';
      ws.StrictDelimiter := True;
      ws.DelimitedText := LowerCase(filt);
      n := 0;
      SetLength(shown, Length(names));
      for j := 0 to High(names) do begin
        hay := LowerCase(lines[j]);
        ok := True;
        for q := 0 to ws.Count - 1 do
          if (ws[q] <> '') and (Pos(ws[q], hay) = 0) then begin ok := False; Break; end;
        if ok then begin shown[n] := j; Inc(n); end;
      end;
    finally
      ws.Free;
    end;
    if sel >= n then sel := n - 1;
    if sel < 0 then sel := 0;
  end;

begin
  lines := TStringList.Create;
  try
    for ci := 0 to High(HelpCats) do
      for c := HelpCats[ci].first to HelpCats[ci].last do begin
        keys := KeysFor(bindMap, c);
        path := MenuPathFor(c);
        SetLength(names, Length(names) + 1);
        names[High(names)] := c;
        lines.Add(Format('%-20s', [CmdNames[c]]) + Format('%-34s', [keys]) + path);
      end;
    filt := first;
    sel := 0; top := 0;
    go := cmNone;
    Refilter;
    repeat
      W2 := ScrW; H2 := ScrH;
      vis := H2 - 4;
      if sel < top then top := sel;
      if sel >= top + vis then top := sel - vis + 1;
      ScrClear(7, 1);
      ScrBox(0, 0, W2, H2 - 1, 15, 1, False);
      ScrPutsN(2, 0, ' Find a command ', 20, 15, 1);
      ScrPutsN(2, 1, 'Find: ' + filt, W2 - 4, 14, 1);
      ScrFill(1, 2, W2 - 2, 196, 11, 1);
      for i := 0 to vis - 1 do begin
        if top + i >= n then Break;
        p := shown[top + i];
        y := 3 + i;
        if top + i = sel then ScrFill(1, y, W2 - 2, 32, 0, 3);
        if top + i = sel then begin
          ScrPutsN(2, y, Copy(lines[p], 1, 20), 20, 0, 3);
          ScrPutsN(22, y, Copy(lines[p], 21, 34), 34, 0, 3);
          ScrPutsN(56, y, Copy(lines[p], 55, MaxInt), W2 - 58, 0, 3);
        end else begin
          ScrPutsN(2, y, Copy(lines[p], 1, 20), 20, 7, 1);
          ScrPutsN(22, y, Copy(lines[p], 21, 34), 34, 14, 1);
          ScrPutsN(56, y, Copy(lines[p], 55, MaxInt), W2 - 58, 11, 1);
        end;
      end;
      if n = 0 then ScrPutsN(2, 3, 'no command matches', W2 - 4, 12, 1);
      ScrFill(0, H2 - 1, W2, 32, 0, 7);
      ScrPutsN(1, H2 - 1, 'Type to filter   Up/Down PgUp/PgDn   Enter = go   Esc = clear, then close', W2 - 2, 0, 7);
      ScrCursor(Min(W2 - 2, 8 + Utf8Len(filt)), 1, False);
      ScrFlush;
      k := GetKey;
      case k.code of
        kcUp: if sel > 0 then Dec(sel);
        kcDown: if sel < n - 1 then Inc(sel);
        kcPgUp: begin Dec(sel, vis - 1); if sel < 0 then sel := 0; end;
        kcPgDn: begin Inc(sel, vis - 1); if sel > n - 1 then sel := n - 1; if sel < 0 then sel := 0; end;
        kcHome: sel := 0;
        kcEnd: sel := Max(0, n - 1);
        kcEnter: begin if n > 0 then go := names[shown[sel]]; Break; end;
        kcEsc: begin if filt <> '' then begin filt := ''; Refilter; end else Break; end;
        kcBack: if filt <> '' then begin
          p := Length(filt);
          while (p > 1) and ((Ord(filt[p]) and $C0) = $80) do Dec(p);
          SetLength(filt, p - 1);
          sel := 0; Refilter;
        end;
        kcChar: if (k.mods = []) and (k.ch <> '') then begin filt := filt + k.ch; sel := 0; Refilter; end;
        kcNone: ;
      end;
    until False;
  finally
    lines.Free;
  end;
  if go <> cmNone then Execute(go);
end;

{ ===================================================================== menus }

{ startIdx: index of the pull-down to open, or -1 to begin with the bar only }
procedure TTermApp.RunMenu(startIdx: Integer);
var
  sel, item, i, j, x, y, w, mw, wmax, kw: Integer;
  open: Boolean;
  k: TKey;
  chosen: TCmd;
  c: Char;
  t, hint: string;
  mx: array of Integer;
  nvis: Integer;
  hints: array of string;

  procedure Layout;
  var
    j, xx: Integer;
  begin
    SetLength(mx, Length(Menus));
    xx := 1;
    for j := 0 to High(Menus) do
      if j < nvis then begin
        mx[j] := xx;
        Inc(xx, Length(Menus[j].title) + 2);
      end else mx[j] := 1 + 0;   { a hidden menu (Quit) drops down at the left, under File }
  end;

begin
  chosen := cmNone;
  inMenu := True;
  nvis := 0;
  while (nvis <= High(Menus)) and not Menus[nvis].hidden do Inc(nvis);
  Layout;
  if startIdx >= 0 then begin sel := startIdx; open := True; end else begin sel := 0; open := False; end;
  item := 0;
  repeat
    DrawAll;
    { the bar }
    ScrFill(0, 0, ScrW, 32, cMenuFg, cMenuBg);
    for i := 0 to nvis - 1 do begin
      t := ' ' + Menus[i].title + ' ';
      if i = sel then ScrPutsN(mx[i] - 1, 0, t, ScrW, cMenuSelFg, cMenuSelBg)
      else begin
        ScrPutsN(mx[i] - 1, 0, t, ScrW, cMenuFg, cMenuBg);
        j := Pos(LowerCase(Menus[i].hot), LowerCase(Menus[i].title));
        if j > 0 then ScrAttr(mx[i] + j - 1, 0, 1, cHotFg, cMenuBg);
      end;
    end;
    if open then begin
      wmax := 0;
      kw := 0;
      SetLength(hints, Length(Menus[sel].items));
      for i := 0 to High(Menus[sel].items) do begin
        wmax := Max(wmax, Length(Menus[sel].items[i].text));
        hints[i] := KeyHint(bindMap, Menus[sel].items[i].cmd);
        kw := Max(kw, Length(hints[i]));
      end;
      w := wmax + kw + 5;
      if kw = 0 then w := wmax + 4;
      x := mx[sel] - 1;
      if x + w > ScrW then x := Max(0, ScrW - w);
      y := 1;
      ScrBox(x, y, w, Length(Menus[sel].items) + 2, cMenuFg, cMenuBg, False);
      for i := 0 to High(Menus[sel].items) do begin
        if i = item then begin
          ScrFill(x + 1, y + 1 + i, w - 2, 32, cMenuSelFg, cMenuSelBg);
          ScrPutsN(x + 2, y + 1 + i, Menus[sel].items[i].text, w - 4, cMenuSelFg, cMenuSelBg);
          ScrPutsN(x + w - 2 - Length(hints[i]), y + 1 + i, hints[i], w - 4, cMenuSelFg, cMenuSelBg);
        end else begin
          ScrPutsN(x + 2, y + 1 + i, Menus[sel].items[i].text, w - 4, cMenuFg, cMenuBg);
          ScrPutsN(x + w - 2 - Length(hints[i]), y + 1 + i, hints[i], w - 4, 1, cMenuBg);
        end;
      end;
    end;
    ScrHideCursor;
    ScrFlush;
    k := GetKey;
    case k.code of
      kcNone: ;
      kcEsc: begin if open and (startIdx < 0) then open := False else Break; end;
      kcLeft: begin sel := (Min(sel, nvis - 1) + nvis - 1) mod nvis; item := 0; end;
      kcRight: begin sel := (Min(sel, nvis - 1) + 1) mod nvis; item := 0; end;
      kcDown: begin
        if not open then begin open := True; item := 0; end
        else item := (item + 1) mod Length(Menus[sel].items);
      end;
      kcUp: begin
        if open then item := (item + Length(Menus[sel].items) - 1) mod Length(Menus[sel].items);
      end;
      kcHome: item := 0;
      kcEnd: if open then item := High(Menus[sel].items);
      kcEnter: begin
        if not open then begin open := True; item := 0; end
        else begin chosen := Menus[sel].items[item].cmd; Break; end;
      end;
      kcChar: begin
        if (k.mods = []) and (Length(k.ch) = 1) then begin
          c := UpCase(k.ch[1]);
          if open then begin
            for i := 0 to High(Menus[sel].items) do
              if UpCase(Menus[sel].items[i].hot) = c then begin
                chosen := Menus[sel].items[i].cmd;
                Break;
              end;
            if chosen = cmNone then
              for i := 0 to High(Menus[sel].aliases) do
                if UpCase(Menus[sel].aliases[i].hot) = c then begin
                  chosen := Menus[sel].aliases[i].cmd;
                  Break;
                end;
            if chosen <> cmNone then Break;
          end else
            for i := 0 to nvis - 1 do
              if Menus[i].hot = c then begin sel := i; open := True; item := 0; Break; end;
        end;
      end;
    end;
  until False;
  inMenu := False;
  if chosen <> cmNone then Execute(chosen);
end;

{ ===================================================================== colours }

type
  TColorItem = record
    name, text: string;
    fg, bg: PByte;
  end;

var
  ColorItems: array[0..8] of TColorItem;

procedure InitColorItems;
  procedure S(i: Integer; const n, t: string; f, b: PByte);
  begin
    ColorItems[i].name := n; ColorItems[i].text := t; ColorItems[i].fg := f; ColorItems[i].bg := b;
  end;
begin
  S(0, 'text', 'Text area', @cTextFg, @cTextBg);
  S(1, 'block', 'Marked block', @cBlockFg, @cBlockBg);
  S(2, 'status', 'Status line', @cStatFg, @cStatBg);
  S(3, 'statusoff', 'Other status lines', @cStatOffFg, @cStatOffBg);
  S(4, 'menu', 'Menus', @cMenuFg, @cMenuBg);
  S(5, 'menuselect', 'Selected menu item', @cMenuSelFg, @cMenuSelBg);
  S(6, 'box', 'Prompt boxes', @cBoxFg, @cBoxBg);
  S(7, 'message', 'Messages', @cMsgFg, @cMsgBg);
  S(8, 'menuhot', 'Menu hot letter', @cHotFg, nil);
end;

{ Write the colours into mkedit.cfg, replacing existing color_ lines and keeping everything else. }
procedure TTermApp.SaveColors;
var
  fn, key, line: string;
  sl: TStringList;
  i, j, p: Integer;
  done: Boolean;
begin
  fn := ConfigDir + 'mkedit.cfg';
  sl := TStringList.Create;
  try
    try
      ForceDirectories(ConfigDir);
      if FileExists(fn) then sl.LoadFromFile(fn);
      for i := 0 to High(ColorItems) do begin
        key := 'color_' + ColorItems[i].name;
        if ColorItems[i].bg <> nil then line := key + ' = ' + IntToStr(ColorItems[i].fg^) + ',' + IntToStr(ColorItems[i].bg^)
        else line := key + ' = ' + IntToStr(ColorItems[i].fg^) + ',0';
        done := False;
        for j := 0 to sl.Count - 1 do begin
          p := Pos('=', sl[j]);
          if (p > 0) and (LowerCase(Trim(Copy(sl[j], 1, p - 1))) = key) then begin
            sl[j] := line; done := True; Break;
          end;
        end;
        if not done then sl.Add(line);
      end;
      sl.SaveToFile(fn);
      Msg('Colours saved to ' + fn);
    except
      on E: Exception do Msg('Cannot save ' + fn);
    end;
  finally
    sl.Free;
  end;
end;

{ Colour editor: changes show at once on the real screen behind the box. }
procedure TTermApp.ShowColors;
var
  saved: array[0..8, 0..1] of Byte;
  sel, i, w, h, x, y: Integer;
  k: TKey;
  row: string;
  c: Char;
begin
  InitColorItems;
  for i := 0 to High(ColorItems) do begin
    saved[i, 0] := ColorItems[i].fg^;
    if ColorItems[i].bg <> nil then saved[i, 1] := ColorItems[i].bg^;
  end;
  sel := 0;
  repeat
    DrawAll;
    w := Min(ScrW, 66);
    h := Length(ColorItems) + 5;
    x := (ScrW - w) div 2;
    y := Max(0, (ScrH - h) div 2);
    ScrBox(x, y, w, h, cBoxFg, cBoxBg, False);
    ScrPutsN(x + 2, y, ' Colors ', 10, cBoxFg, cBoxBg);
    for i := 0 to High(ColorItems) do begin
      if i = sel then ScrPutsN(x + 1, y + 1 + i, '>', 1, 15, cBoxBg);
      ScrPutsN(x + 3, y + 1 + i, ColorItems[i].text, 20, cBoxFg, cBoxBg);
      row := 'fg ' + Format('%2d', [ColorItems[i].fg^]);
      if ColorItems[i].bg <> nil then row := row + '  bg ' + IntToStr(ColorItems[i].bg^);
      ScrPutsN(x + 24, y + 1 + i, row, 14, cBoxFg, cBoxBg);
      if ColorItems[i].bg <> nil then
        ScrPutsN(x + 40, y + 1 + i, ' Sample text ', 13, ColorItems[i].fg^, ColorItems[i].bg^)
      else
        ScrPutsN(x + 40, y + 1 + i, ' Sample ', 8, ColorItems[i].fg^, cMenuBg);
    end;
    ScrPutsN(x + 2, y + h - 3, 'Up/Down item   Left/Right foreground', w - 4, cBoxFg, cBoxBg);
    ScrPutsN(x + 2, y + h - 2, 'PgUp/PgDn background   S save   Enter keep   Esc cancel', w - 4, cBoxFg, cBoxBg);
    ScrHideCursor;
    ScrFlush;
    k := GetKey;
    case k.code of
      kcUp: sel := (sel + High(ColorItems)) mod Length(ColorItems);
      kcDown: sel := (sel + 1) mod Length(ColorItems);
      kcLeft: ColorItems[sel].fg^ := (ColorItems[sel].fg^ + 15) mod 16;
      kcRight: ColorItems[sel].fg^ := (ColorItems[sel].fg^ + 1) mod 16;
      kcPgUp: if ColorItems[sel].bg <> nil then ColorItems[sel].bg^ := (ColorItems[sel].bg^ + 7) mod 8;
      kcPgDn: if ColorItems[sel].bg <> nil then ColorItems[sel].bg^ := (ColorItems[sel].bg^ + 1) mod 8;
      kcEnter: Break;
      kcEsc: begin
        for i := 0 to High(ColorItems) do begin
          ColorItems[i].fg^ := saved[i, 0];
          if ColorItems[i].bg <> nil then ColorItems[i].bg^ := saved[i, 1];
        end;
        Break;
      end;
      kcChar: begin
        if (k.mods = []) and (Length(k.ch) = 1) then begin
          c := UpCase(k.ch[1]);
          if c = 'S' then begin SaveColors; Break; end;
        end;
      end;
    end;
  until False;
end;
