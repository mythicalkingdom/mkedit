unit uMdView;
{$mode objfpc}{$H+}
{ The Markdown preview: the text of the document is turned into a TRichDoc by mkdoc's Markdown import and shown by mkgui's
  TRichView in viewer mode (AttachViewer): a strip as wide as the pane, scroll bar, zoom, selection and copy; a click
  on a link opens it in the browser. Read only. }

interface

uses
  Classes, SysUtils, Controls, LCLIntf, uRich, uMarkdown, uRichView, uTheme;

type
  TMdPreview = class(TRichView)
  private
    FMd: TRichDoc;
    FText: string;
    FBase: string;
    FTruncated: Boolean;
    procedure LinkClicked(Sender: TObject; const URL: string);
    procedure Dress;
  public
    SansName: string;                    { the font of the text (set before the first text is given) }
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { the text of the document and the folder that relative picture paths are looked for in; Truncated: only the start }
    procedure SetMarkdown(const AText, ABaseDir: string; Truncated: Boolean);
  end;

{ the colours of mkgui's controls (the scroll bar of the view): light or dark }
procedure MdViewTheme(ADark: Boolean);

implementation

procedure MdViewTheme(ADark: Boolean);
begin
  uTheme.InitScale;
  uTheme.ApplyThemeColors(ADark);
end;

constructor TMdPreview.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  SansName := 'sans';
  FMd := TRichDoc.Create;
  OnLinkClick := @LinkClicked;
  AttachViewer(FMd);
end;

destructor TMdPreview.Destroy;
begin
  FMd.Free;
  inherited Destroy;
end;

procedure TMdPreview.LinkClicked(Sender: TObject; const URL: string);
begin
  if (Pos('http://', URL) = 1) or (Pos('https://', URL) = 1) or (Pos('mailto:', URL) = 1) then OpenURL(URL);
end;

{ what the importer leaves plain: a line round every table cell, a grey ground under code }
procedure TMdPreview.Dress;
var
  i, first, last: Integer;
  tp: TTableProps;
  s: TStyleDef;
begin
  i := 0;
  while i < FMd.ParaCount do
    begin
    if FMd.InTable(i) and FMd.TableExtent(i, first, last) then
      begin
      tp := FMd.TableProps(i);
      if not tp.Borders then
        begin
        tp.Borders := True;
        FMd.SetTableProps(i, tp);
        end;
      i := last + 1;
      end
    else
      Inc(i);
    end;
  if FMd.FindStyle('Preformatted', i) then
    begin
    s := FMd.StyleAt(i);
    s.Para.Has := s.Para.Has + [pfShade];
    s.Para.V.Shade := $F0F0F0;
    FMd.DefineStyle(s);
    end;
  if FMd.FindStyle('Code', i) then
    begin
    s := FMd.StyleAt(i);
    s.Char.Has := s.Char.Has + [cfHighlight];
    s.Char.Highlight := HighlightOn or $EEEEEE;
    FMd.DefineStyle(s);
    end;
end;

procedure TMdPreview.SetMarkdown(const AText, ABaseDir: string; Truncated: Boolean);
var
  at: TCharAttrs;
  U: UnicodeString;
  warn: TStringList;
begin
  if (AText = FText) and (ABaseDir = FBase) and (Truncated = FTruncated) then Exit;
  FText := AText;
  FBase := ABaseDir;
  FTruncated := Truncated;
  U := UTF8Decode(AText);
  if Truncated then U := U + #10#10 + UTF8Decode('*The preview shows only the start of a very long file.*');
  warn := TStringList.Create;
  try
    ImportMarkdown(FMd, U, warn, ABaseDir);
  finally
    warn.Free;
  end;
  Dress;
  at := FMd.DefaultAttrs;
  at.FontName := SansName;
  at.SizeHalfPt := 22;
  at.Color := $222222;
  FMd.DefaultAttrs := at;
  DocumentReplaced;
end;

end.
