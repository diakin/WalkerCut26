{ WalkerCut26: the main window.

  The window is built in code (no .lfm). Left: the frame at the current time, the slider and the
  start and end of the piece. Right: what the file holds, how to cut, the output file, the
  progress of the export. FFmpeg runs as a separate program (wcffmpeg), so the window stays
  responsive during an export. }
unit wcmain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Dialogs, Graphics, LCLType, Buttons,
  IniFiles, LazFileUtils, Math, wclang, wcffmpeg, wcjoin, wcplayer;

type
  TMainWindow = class(TForm)
  private
    { top }
    TopPanel: TPanel;
    OpenButton, ExportButton, CancelButton: TButton;
    LanguageLabel: TLabel;
    LanguageBox: TComboBox;
    { right }
    RightPanel: TPanel;
    InfoTitle: TLabel;
    InfoMemo: TMemo;
    ModeGroup: TRadioGroup;
    ModeNote: TLabel;
    HeightLabel: TLabel;
    HeightBox: TComboBox;
    QualityLabel, QualityValue: TLabel;
    QualityBar: TTrackBar;
    SpeedLabel: TLabel;
    SpeedBox: TComboBox;
    SizeRow: TPanel;
    SizeCheck: TCheckBox;
    SizeEdit: TEdit;
    SizeNote: TLabel;
    BatchButton: TButton;
    SelectFolderDialog: TSelectDirectoryDialog;
    BatchRunning: Boolean;
    BatchFolder: string;
    BatchCount: Integer;
    OutputLabel: TLabel;
    OutputPanel: TPanel;
    OutputEdit: TEdit;
    BrowseButton: TButton;
    StatusPanel: TPanel;
    ExportProgress: TProgressBar;
    StatusLabel: TLabel;
    { middle and bottom }
    LeftPanel, PreviewPanel: TPanel;
    PreviewImage: TImage;
    BottomPanel: TPanel;
    PositionBar: TTrackBar;
    TimeRow, RangeRow: TPanel;
    TimeLabel: TLabel;
    { to the start, -10 s, -1 s, a frame back, a frame forward, +1 s, +10 s, to the end }
    TransportButtons: array[0..7] of TSpeedButton;
    VolumeIcon: TImage;
    VolumeBar: TTrackBar;
    RateBox: TComboBox;
    PlayGlyph, PauseGlyph: TBitmap;
    StartLabel, EndLabel, LengthLabel: TLabel;
    StartEdit, EndEdit: TEdit;
    SetStartButton, SetEndButton, WholeButton: TButton;
    KeysLabel: TLabel;
    { the list of pieces }
    ListPanel, ListButtons: TPanel;
    PieceView: TListView;
    AddPieceButton, ReplacePieceButton, DeletePieceButton, UpButton, DownButton, ClearButton,
      OpenListButton, SaveListButton, JoinButton: TButton;
    TotalLabel: TLabel;
    ListOpenDialog: TOpenDialog;
    ListSaveDialog, JoinDialog: TSaveDialog;
    Pieces: TPieceList;
    JoinRunning: Boolean;
    { playback (libVLC) }
    VideoView: TPanel;
    PlayButton, PlayPieceButton: TSpeedButton;
    Player: TVideoPlayer;
    PlayMode: (pmNone, pmPlaying);
    PlayUntil: Double;            { the end of the piece being played, -1: to the end }
    PlayStart: Double;            { where the playback started }
    VlcTime: Double;              { the last time VLC gave (-1: none yet) }
    VlcTick: QWord;               { when it changed }
    { work }
    PreviewTimer, PollTimer: TTimer;
    OpenDialog: TOpenDialog;
    SaveDialog: TSaveDialog;
    Media: TMediaInfo;
    Grabber: TFrameGrabber;
    Job: TBatchJob;
    CurrentTime: Double;
    FUpdating: Boolean;
    SettingsFile: string;
    SavedHeight: Integer;
    procedure SelectSavedHeight;
    procedure BuildWindow;
    function AddLabel(Container: TWinControl; TopPos: Integer): TLabel;
    function AddButton(Container: TWinControl; ButtonWidth: Integer; Handler: TNotifyEvent): TButton;
    procedure ApplyLanguage;
    procedure LoadSettings;
    procedure SaveSettings;
    procedure OpenMedia(const FileName: string);
    procedure ShowInfo;
    procedure SetCurrentTime(Seconds: Double; MoveSlider: Boolean = True);
    procedure UpdateTimeLabel;
    procedure UpdateLength;
    procedure UpdateControls;
    function DefaultTarget: string;
    function GetSettings: TExportSettings;
    function FrameStep: Double;
    procedure OpenClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure BrowseClick(Sender: TObject);
    procedure LanguageChange(Sender: TObject);
    procedure ModeClick(Sender: TObject);
    procedure SettingChange(Sender: TObject);
    procedure QualityChange(Sender: TObject);
    procedure PositionChange(Sender: TObject);
    procedure StepClick(Sender: TObject);
    procedure SetStartClick(Sender: TObject);
    procedure SetEndClick(Sender: TObject);
    procedure WholeClick(Sender: TObject);
    procedure RangeEditDone(Sender: TObject);
    procedure PreviewTimerTick(Sender: TObject);
    procedure PollTimerTick(Sender: TObject);
    procedure WindowKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure WindowDropFiles(Sender: TObject; const FileNames: array of string);
    procedure WindowCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure WindowShow(Sender: TObject);
    procedure BuildList;
    procedure ShowPieces(SelectIndex: Integer);
    function SelectedPiece: Integer;
    function CurrentPiece(out Piece: TPiece): Boolean;
    function JoinTarget(const Settings: TExportSettings): string;
    procedure AddPieceClick(Sender: TObject);
    procedure ReplacePieceClick(Sender: TObject);
    procedure DeletePieceClick(Sender: TObject);
    procedure MovePieceClick(Sender: TObject);
    procedure ClearPiecesClick(Sender: TObject);
    procedure OpenListClick(Sender: TObject);
    procedure SaveListClick(Sender: TObject);
    procedure JoinClick(Sender: TObject);
    procedure PieceSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure UpdateSizeNote;
    procedure SizeChange(Sender: TObject);
    function SizeAccepted(const Settings: TExportSettings; Seconds: Double; HasAudio: Boolean): Boolean;
    procedure BatchClick(Sender: TObject);
    procedure StartPlayback(FromSeconds, UntilSeconds: Double);
    procedure StopPlayback;
    procedure TogglePlay;
    procedure ShowPlayTime(Seconds: Double);
    procedure RefreshPlayTime;
    function PlayTime: Double;
    procedure UpdatePlayButton;
    procedure ApplyHints;
    procedure VolumeChange(Sender: TObject);
    procedure RateChange(Sender: TObject);
    function AddTransport(Glyph: TBitmap; const ButtonText: string; ButtonWidth: Integer; Handler: TNotifyEvent): TSpeedButton;
    procedure CheckPlayback;
    procedure PlayClick(Sender: TObject);
    procedure PlayPieceClick(Sender: TObject);
    procedure WindowKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  MainWindow: TMainWindow;

implementation

const
  HeightValues: array[0..5] of Integer = (0, 1080, 720, 480, 360, 240);
  Presets: array[0..5] of string = ('ultrafast', 'superfast', 'veryfast', 'faster', 'medium', 'slow');
  { the transport buttons: 0 to the start, 3 and 4 a frame, 7 to the end; the rest seconds }
  StepSeconds: array[0..7] of Double = (0, -10, -1, 0, 0, 1, 10, 0);
  Rates: array[0..8] of Double = (0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4);
  PreviewHeight = 540;

type
  TGlyphKind = (gkToStart, gkFrameBack, gkPlay, gkPause, gkFrameFwd, gkToEnd, gkPiece, gkSpeaker);

{ the pictures of the transport buttons, drawn here: the fonts of Windows 7 have no such signs }
function MakeGlyph(Kind: TGlyphKind): TBitmap;
const
  Ink = TColor($303030);
  Back = clFuchsia;
begin
  Result := TBitmap.Create;
  Result.SetSize(16, 16);
  with Result.Canvas do
  begin
    Brush.Color := Back;
    FillRect(0, 0, 16, 16);
    Brush.Color := Ink;
    Pen.Color := Ink;
    case Kind of
      gkPlay:
        Polygon([Point(4, 2), Point(12, 8), Point(4, 14)]);
      gkPause:
        begin
          FillRect(4, 3, 7, 14);
          FillRect(9, 3, 12, 14);
        end;
      gkToStart:
        begin
          FillRect(2, 3, 4, 14);
          Polygon([Point(13, 3), Point(5, 8), Point(13, 13)]);
        end;
      gkToEnd:
        begin
          FillRect(12, 3, 14, 14);
          Polygon([Point(2, 3), Point(10, 8), Point(2, 13)]);
        end;
      gkFrameBack:
        begin
          Polygon([Point(10, 3), Point(3, 8), Point(10, 13)]);
          FillRect(11, 3, 13, 14);
        end;
      gkFrameFwd:
        begin
          FillRect(3, 3, 5, 14);
          Polygon([Point(6, 3), Point(13, 8), Point(6, 13)]);
        end;
      gkPiece:
        begin
          FillRect(1, 2, 3, 14);
          FillRect(1, 2, 5, 4);
          FillRect(1, 12, 5, 14);
          FillRect(13, 2, 15, 14);
          FillRect(11, 2, 15, 4);
          FillRect(11, 12, 15, 14);
          Polygon([Point(6, 5), Point(10, 8), Point(6, 11)]);
        end;
      gkSpeaker:
        begin
          FillRect(1, 6, 4, 11);
          Polygon([Point(4, 6), Point(8, 2), Point(8, 14), Point(4, 10)]);
          Line(10, 6, 10, 11);
          Line(12, 4, 12, 13);
          Line(14, 2, 14, 15);
        end;
    end;
  end;
  Result.TransparentColor := Back;
  Result.TransparentMode := tmFixed;
  Result.Transparent := True;
end;

{ TMainWindow }

constructor TMainWindow.Create(TheOwner: TComponent);
begin
  inherited CreateNew(TheOwner, 0);
  Grabber := TFrameGrabber.Create;
  Job := TBatchJob.Create;
  Pieces := TPieceList.Create;
  Media := Default(TMediaInfo);
  PlayMode := pmNone;
  PlayUntil := -1;
  BuildWindow;
  Player := TVideoPlayer.Create(VideoView);
  Player.SetVolume(VolumeBar.Position);
  Player.SetRate(Rates[RateBox.ItemIndex]);
  LoadSettings;
  ApplyLanguage;
  SelectSavedHeight;
  QualityChange(nil);
  UpdateControls;
end;

destructor TMainWindow.Destroy;
begin
  Player.Free;
  PlayGlyph.Free;
  PauseGlyph.Free;
  Job.Free;
  Pieces.Free;
  Grabber.Free;
  inherited Destroy;
end;

function TMainWindow.AddLabel(Container: TWinControl; TopPos: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Container;
  Result.Align := alTop;
  Result.Top := TopPos;
  Result.BorderSpacing.Top := 8;
end;

function TMainWindow.AddButton(Container: TWinControl; ButtonWidth: Integer; Handler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Container;
  Result.Width := ButtonWidth;
  Result.OnClick := Handler;
end;

procedure TMainWindow.BuildWindow;
var
  Index, NextTop: Integer;
begin
  Caption := 'WalkerCut26';
  Width := 1180;
  Height := 880;
  if Height > Screen.WorkAreaHeight - 40 then
    Height := Screen.WorkAreaHeight - 40;
  if Width > Screen.WorkAreaWidth - 20 then
    Width := Screen.WorkAreaWidth - 20;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 600;
  Position := poScreenCenter;
  KeyPreview := True;
  ShowHint := True;
  AllowDropFiles := True;
  OnKeyDown := @WindowKeyDown;
  OnKeyUp := @WindowKeyUp;
  OnDropFiles := @WindowDropFiles;
  OnCloseQuery := @WindowCloseQuery;
  OnShow := @WindowShow;

  { top: open, export, cancel, language }
  TopPanel := TPanel.Create(Self);
  TopPanel.Parent := Self;
  TopPanel.Align := alTop;
  TopPanel.Height := 40;
  TopPanel.BevelOuter := bvNone;
  TopPanel.ChildSizing.LeftRightSpacing := 8;
  TopPanel.ChildSizing.TopBottomSpacing := 6;
  TopPanel.ChildSizing.HorizontalSpacing := 8;
  TopPanel.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  TopPanel.ChildSizing.ControlsPerLine := 6;
  OpenButton := AddButton(TopPanel, 120, @OpenClick);
  ExportButton := AddButton(TopPanel, 120, @ExportClick);
  CancelButton := AddButton(TopPanel, 120, @CancelClick);
  BatchButton := AddButton(TopPanel, 110, @BatchClick);
  BatchButton.ShowHint := True;
  LanguageLabel := TLabel.Create(Self);
  LanguageLabel.Parent := TopPanel;
  LanguageLabel.Layout := tlCenter;
  LanguageBox := TComboBox.Create(Self);
  LanguageBox.Parent := TopPanel;
  LanguageBox.Style := csDropDownList;
  LanguageBox.Width := 120;
  LanguageBox.Items.Add('Русский');
  LanguageBox.Items.Add('English');
  LanguageBox.OnChange := @LanguageChange;

  { right: the file and the export }
  RightPanel := TPanel.Create(Self);
  RightPanel.Parent := Self;
  RightPanel.Align := alRight;
  RightPanel.Width := 350;
  RightPanel.BevelOuter := bvNone;
  RightPanel.BorderSpacing.Around := 8;
  NextTop := 0;
  InfoTitle := AddLabel(RightPanel, NextTop);
  InfoTitle.Font.Style := [fsBold];
  InfoTitle.BorderSpacing.Top := 0;
  Inc(NextTop, 20);
  InfoMemo := TMemo.Create(Self);
  InfoMemo.Parent := RightPanel;
  InfoMemo.Align := alTop;
  InfoMemo.Top := NextTop;
  InfoMemo.Height := 142;
  InfoMemo.ReadOnly := True;
  InfoMemo.ScrollBars := ssAutoVertical;
  InfoMemo.TabStop := False;
  Inc(NextTop, 152);
  ModeGroup := TRadioGroup.Create(Self);
  ModeGroup.Parent := RightPanel;
  ModeGroup.Align := alTop;
  ModeGroup.Top := NextTop;
  ModeGroup.Height := 76;
  ModeGroup.BorderSpacing.Top := 8;
  ModeGroup.Items.Add('fast');
  ModeGroup.Items.Add('accurate');
  ModeGroup.ItemIndex := 1;
  ModeGroup.OnClick := @ModeClick;
  Inc(NextTop, 90);
  ModeNote := AddLabel(RightPanel, NextTop);
  { always shown, a fixed height: an alTop control that is hidden and shown again moves in the column }
  ModeNote.WordWrap := True;
  ModeNote.AutoSize := False;
  ModeNote.Height := 50;
  ModeNote.Font.Color := clGrayText;
  Inc(NextTop, 60);
  HeightLabel := AddLabel(RightPanel, NextTop);
  Inc(NextTop, 20);
  HeightBox := TComboBox.Create(Self);
  HeightBox.Parent := RightPanel;
  HeightBox.Align := alTop;
  HeightBox.Top := NextTop;
  HeightBox.Style := csDropDownList;
  HeightBox.OnChange := @SettingChange;
  Inc(NextTop, 30);
  QualityLabel := AddLabel(RightPanel, NextTop);
  Inc(NextTop, 20);
  QualityBar := TTrackBar.Create(Self);
  QualityBar.Parent := RightPanel;
  QualityBar.Align := alTop;
  QualityBar.Top := NextTop;
  QualityBar.Height := 32;
  QualityBar.Min := 16;
  QualityBar.Max := 36;
  QualityBar.Position := 26;
  QualityBar.TickStyle := tsNone;
  QualityBar.OnChange := @QualityChange;
  Inc(NextTop, 34);
  QualityValue := AddLabel(RightPanel, NextTop);
  QualityValue.BorderSpacing.Top := 0;
  QualityValue.Font.Color := clGrayText;
  Inc(NextTop, 20);
  { instead of the CRF: a size of the file (two passes) }
  SizeRow := TPanel.Create(Self);
  SizeRow.Parent := RightPanel;
  SizeRow.Align := alTop;
  SizeRow.Top := NextTop;
  SizeRow.Height := 28;
  SizeRow.BevelOuter := bvNone;
  SizeRow.BorderSpacing.Top := 6;
  SizeEdit := TEdit.Create(Self);
  SizeEdit.Parent := SizeRow;
  SizeEdit.Align := alRight;
  SizeEdit.Width := 70;
  SizeEdit.Text := '50';
  SizeEdit.OnChange := @SizeChange;
  SizeCheck := TCheckBox.Create(Self);
  SizeCheck.Parent := SizeRow;
  SizeCheck.Align := alClient;
  SizeCheck.OnChange := @SizeChange;
  Inc(NextTop, 34);
  SizeNote := AddLabel(RightPanel, NextTop);
  SizeNote.BorderSpacing.Top := 0;
  SizeNote.Font.Color := clGrayText;
  Inc(NextTop, 20);
  SpeedLabel := AddLabel(RightPanel, NextTop);
  Inc(NextTop, 20);
  SpeedBox := TComboBox.Create(Self);
  SpeedBox.Parent := RightPanel;
  SpeedBox.Align := alTop;
  SpeedBox.Top := NextTop;
  SpeedBox.Style := csDropDownList;
  for Index := 0 to High(Presets) do
    SpeedBox.Items.Add(Presets[Index]);
  SpeedBox.ItemIndex := 2;
  SpeedBox.OnChange := @SettingChange;
  Inc(NextTop, 30);
  OutputLabel := AddLabel(RightPanel, NextTop);
  Inc(NextTop, 20);
  OutputPanel := TPanel.Create(Self);
  OutputPanel.Parent := RightPanel;
  OutputPanel.Align := alTop;
  OutputPanel.Top := NextTop;
  OutputPanel.Height := 28;
  OutputPanel.BevelOuter := bvNone;
  BrowseButton := AddButton(OutputPanel, 32, @BrowseClick);
  BrowseButton.Align := alRight;
  OutputEdit := TEdit.Create(Self);
  OutputEdit.Parent := OutputPanel;
  OutputEdit.Align := alClient;
  OutputEdit.BorderSpacing.Right := 4;
  { the progress and the status: at the bottom of the column, always in view }
  StatusPanel := TPanel.Create(Self);
  StatusPanel.Parent := RightPanel;
  StatusPanel.Align := alBottom;
  StatusPanel.Height := 84;
  StatusPanel.BevelOuter := bvNone;
  ExportProgress := TProgressBar.Create(Self);
  ExportProgress.Parent := StatusPanel;
  ExportProgress.Align := alTop;
  ExportProgress.Height := 20;
  ExportProgress.BorderSpacing.Top := 8;
  ExportProgress.Max := 1000;
  StatusLabel := TLabel.Create(Self);
  StatusLabel.Parent := StatusPanel;
  StatusLabel.Align := alClient;
  StatusLabel.BorderSpacing.Top := 6;
  StatusLabel.WordWrap := True;
  StatusLabel.AutoSize := False;

  { left: the frame and, under it, the slider, the time and the piece (the right column keeps the
    full height) }
  LeftPanel := TPanel.Create(Self);
  LeftPanel.Parent := Self;
  LeftPanel.Align := alClient;
  LeftPanel.BevelOuter := bvNone;
  BottomPanel := TPanel.Create(Self);
  BottomPanel.Parent := LeftPanel;
  BottomPanel.Align := alBottom;
  BottomPanel.Height := 150 + 180;
  BottomPanel.BevelOuter := bvNone;
  PositionBar := TTrackBar.Create(Self);
  PositionBar.Parent := BottomPanel;
  PositionBar.Align := alTop;
  PositionBar.Height := 34;
  PositionBar.TickStyle := tsNone;
  PositionBar.Max := 1;
  PositionBar.OnChange := @PositionChange;
  PositionBar.BorderSpacing.Left := 8;
  PositionBar.BorderSpacing.Right := 8;
  TimeRow := TPanel.Create(Self);
  TimeRow.Parent := BottomPanel;
  TimeRow.Align := alTop;
  TimeRow.Top := 40;
  TimeRow.Height := 36;
  TimeRow.BevelOuter := bvNone;
  TimeRow.ChildSizing.LeftRightSpacing := 8;
  TimeRow.ChildSizing.TopBottomSpacing := 4;
  TimeRow.ChildSizing.HorizontalSpacing := 6;
  TimeRow.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  TimeRow.ChildSizing.HorizontalSpacing := 3;
  TimeRow.ChildSizing.ControlsPerLine := 15;
  PlayGlyph := MakeGlyph(gkPlay);
  PauseGlyph := MakeGlyph(gkPause);
  { to the start, -10 s, -1 s, a frame back, play, a frame forward, +1 s, +10 s, to the end, the piece }
  TransportButtons[0] := AddTransport(MakeGlyph(gkToStart), '', 30, @StepClick);
  TransportButtons[1] := AddTransport(nil, '', 44, @StepClick);
  TransportButtons[2] := AddTransport(nil, '', 40, @StepClick);
  TransportButtons[3] := AddTransport(MakeGlyph(gkFrameBack), '', 30, @StepClick);
  PlayButton := AddTransport(nil, '', 40, @PlayClick);
  TransportButtons[4] := AddTransport(MakeGlyph(gkFrameFwd), '', 30, @StepClick);
  TransportButtons[5] := AddTransport(nil, '', 40, @StepClick);
  TransportButtons[6] := AddTransport(nil, '', 44, @StepClick);
  TransportButtons[7] := AddTransport(MakeGlyph(gkToEnd), '', 30, @StepClick);
  for Index := 0 to High(TransportButtons) do
    TransportButtons[Index].Tag := Index;
  PlayPieceButton := AddTransport(MakeGlyph(gkPiece), '', 30, @PlayPieceClick);
  TimeLabel := TLabel.Create(Self);
  TimeLabel.Parent := TimeRow;
  TimeLabel.Font.Style := [fsBold];
  TimeLabel.Layout := tlCenter;
  TimeLabel.Alignment := taCenter;
  TimeLabel.Constraints.MinWidth := 190;
  VolumeIcon := TImage.Create(Self);
  VolumeIcon.Parent := TimeRow;
  VolumeIcon.Width := 18;
  VolumeIcon.Center := True;
  VolumeIcon.Transparent := True;
  VolumeIcon.Picture.Bitmap := MakeGlyph(gkSpeaker);
  VolumeBar := TTrackBar.Create(Self);
  VolumeBar.Parent := TimeRow;
  VolumeBar.Width := 80;
  VolumeBar.Min := 0;
  VolumeBar.Max := 100;
  VolumeBar.Position := 100;
  VolumeBar.TickStyle := tsNone;
  VolumeBar.LineSize := 5;
  VolumeBar.PageSize := 10;
  VolumeBar.TabStop := False;
  VolumeBar.OnChange := @VolumeChange;
  RateBox := TComboBox.Create(Self);
  RateBox.Parent := TimeRow;
  RateBox.Style := csDropDownList;
  RateBox.Width := 64;
  for Index := 0 to High(Rates) do
    RateBox.Items.Add(FormatFloat('0.##', Rates[Index]) + '×');
  RateBox.ItemIndex := 3;
  RateBox.TabStop := False;
  RateBox.OnChange := @RateChange;
  RangeRow := TPanel.Create(Self);
  RangeRow.Parent := BottomPanel;
  RangeRow.Align := alTop;
  RangeRow.Top := 80;
  RangeRow.Height := 36;
  RangeRow.BevelOuter := bvNone;
  RangeRow.ChildSizing.LeftRightSpacing := 8;
  RangeRow.ChildSizing.TopBottomSpacing := 4;
  RangeRow.ChildSizing.HorizontalSpacing := 6;
  RangeRow.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  RangeRow.ChildSizing.ControlsPerLine := 8;
  StartLabel := TLabel.Create(Self);
  StartLabel.Parent := RangeRow;
  StartLabel.Layout := tlCenter;
  StartEdit := TEdit.Create(Self);
  StartEdit.Parent := RangeRow;
  StartEdit.Width := 125;
  StartEdit.OnEditingDone := @RangeEditDone;
  SetStartButton := AddButton(RangeRow, 130, @SetStartClick);
  EndLabel := TLabel.Create(Self);
  EndLabel.Parent := RangeRow;
  EndLabel.Layout := tlCenter;
  EndEdit := TEdit.Create(Self);
  EndEdit.Parent := RangeRow;
  EndEdit.Width := 125;
  EndEdit.OnEditingDone := @RangeEditDone;
  SetEndButton := AddButton(RangeRow, 130, @SetEndClick);
  WholeButton := AddButton(RangeRow, 100, @WholeClick);
  LengthLabel := TLabel.Create(Self);
  LengthLabel.Parent := RangeRow;
  LengthLabel.Layout := tlCenter;
  KeysLabel := TLabel.Create(Self);
  KeysLabel.Parent := BottomPanel;
  KeysLabel.Align := alTop;
  KeysLabel.Top := 120;
  KeysLabel.BorderSpacing.Left := 8;
  KeysLabel.Font.Color := clGrayText;
  BuildList;

  { the frame }
  PreviewPanel := TPanel.Create(Self);
  PreviewPanel.Parent := LeftPanel;
  PreviewPanel.Align := alClient;
  PreviewPanel.BevelOuter := bvNone;
  PreviewPanel.Color := clBlack;
  PreviewPanel.Font.Color := clSilver;
  PreviewPanel.BorderSpacing.Around := 8;
  PreviewImage := TImage.Create(Self);
  PreviewImage.Parent := PreviewPanel;
  PreviewImage.Align := alClient;
  PreviewImage.Center := True;
  PreviewImage.Proportional := True;
  PreviewImage.Stretch := True;
  { the window VLC draws into while playing; the still frame (PreviewImage) otherwise }
  VideoView := TPanel.Create(Self);
  VideoView.Parent := PreviewPanel;
  VideoView.Align := alClient;
  VideoView.BevelOuter := bvNone;
  VideoView.Color := clBlack;
  VideoView.Visible := False;
  { the window of VLC inside takes no clicks or focus: the keys stay with the program }
  VideoView.Enabled := False;

  PreviewTimer := TTimer.Create(Self);
  PreviewTimer.Enabled := False;
  PreviewTimer.Interval := 120;
  PreviewTimer.OnTimer := @PreviewTimerTick;
  PollTimer := TTimer.Create(Self);
  PollTimer.Interval := 100;
  PollTimer.OnTimer := @PollTimerTick;
  PollTimer.Enabled := True;

  SelectFolderDialog := TSelectDirectoryDialog.Create(Self);
  OpenDialog := TOpenDialog.Create(Self);
  OpenDialog.Options := OpenDialog.Options + [ofFileMustExist];
  SaveDialog := TSaveDialog.Create(Self);
  SaveDialog.DefaultExt := 'mp4';
end;

procedure TMainWindow.ApplyLanguage;
var
  Index, Saved: Integer;
begin
  Caption := 'WalkerCut26';
  if Media.Valid then
    Caption := 'WalkerCut26 — ' + ExtractFileName(Media.FileName);
  OpenButton.Caption := Tr(txtOpen);
  OpenButton.Hint := Tr(txtOpenHint);
  ExportButton.Caption := Tr(txtExport);
  CancelButton.Caption := Tr(txtCancel);
  LanguageLabel.Caption := Tr(txtLanguage);
  InfoTitle.Caption := Tr(txtFileInfo);
  ModeGroup.Caption := Tr(txtModeGroup);
  ModeGroup.Items[0] := Tr(txtModeFast);
  ModeGroup.Items[1] := Tr(txtModeAccurate);
  HeightLabel.Caption := Tr(txtHeight);
  Saved := HeightBox.ItemIndex;
  HeightBox.Items.Clear;
  for Index := 0 to High(HeightValues) do
    if HeightValues[Index] = 0 then
      HeightBox.Items.Add(Tr(txtHeightKeep))
    else
      HeightBox.Items.Add(IntToStr(HeightValues[Index]) + 'p');
  if Saved < 0 then
    Saved := 0;
  HeightBox.ItemIndex := Saved;
  QualityLabel.Caption := Tr(txtQuality);
  QualityValue.Caption := IntToStr(QualityBar.Position) + ' — ' + Tr(txtQualityNote);
  SizeCheck.Caption := Tr(txtTargetSize);
  UpdateSizeNote;
  BatchButton.Caption := Tr(txtBatch);
  BatchButton.Hint := Tr(txtBatchHint);
  SelectFolderDialog.Title := Tr(txtBatchTitle);
  SpeedLabel.Caption := Tr(txtSpeed);
  OutputLabel.Caption := Tr(txtOutput);
  BrowseButton.Caption := Tr(txtBrowse);
  StartLabel.Caption := Tr(txtStart);
  EndLabel.Caption := Tr(txtEnd);
  SetStartButton.Caption := Tr(txtSetStart);
  SetEndButton.Caption := Tr(txtSetEnd);
  WholeButton.Caption := Tr(txtWholeFile);
  UpdatePlayButton;
  TransportButtons[1].Caption := Tr(txtStepBack10);
  TransportButtons[2].Caption := Tr(txtStepBack1);
  TransportButtons[5].Caption := Tr(txtStepFwd1);
  TransportButtons[6].Caption := Tr(txtStepFwd10);
  ApplyHints;
  KeysLabel.Caption := Tr(txtKeysHelp);
  AddPieceButton.Caption := Tr(txtAddPiece);
  ReplacePieceButton.Caption := Tr(txtReplacePiece);
  DeletePieceButton.Caption := Tr(txtDeletePiece);
  UpButton.Caption := Tr(txtMoveUp);
  DownButton.Caption := Tr(txtMoveDown);
  ClearButton.Caption := Tr(txtClearPieces);
  OpenListButton.Caption := Tr(txtOpenList);
  SaveListButton.Caption := Tr(txtSaveList);
  JoinButton.Caption := Tr(txtJoin);
  PieceView.Columns[1].Caption := Tr(txtColFile);
  PieceView.Columns[2].Caption := Tr(txtStart);
  PieceView.Columns[3].Caption := Tr(txtEnd);
  PieceView.Columns[4].Caption := Tr(txtColLength);
  TotalLabel.Caption := Format(Tr(txtTotal), [Pieces.Count, FormatTime(Pieces.TotalLength)]) +
    '.   ' + Tr(txtKeysHelpList);
  ListOpenDialog.Title := Tr(txtOpenList);
  ListOpenDialog.Filter := Tr(txtListFiles) + ' (*.wcut)|*.wcut|' + Tr(txtAllFiles) + '|*.*';
  ListSaveDialog.Title := Tr(txtSaveList);
  ListSaveDialog.Filter := ListOpenDialog.Filter;
  JoinDialog.Filter := 'MP4|*.mp4|MKV|*.mkv|' + Tr(txtAllFiles) + '|*.*';
  OpenDialog.Title := Tr(txtOpenHint);
  OpenDialog.Filter := Tr(txtVideoFiles) + '|*.mp4;*.mkv;*.avi;*.mov;*.wmv;*.webm;*.flv;*.m4v;*.mpg;*.mpeg;*.ts;*.mts;*.m2ts;*.3gp|' +
    Tr(txtAllFiles) + '|*.*';
  SaveDialog.Filter := 'MP4|*.mp4|MKV|*.mkv|' + Tr(txtAllFiles) + '|*.*';
  FUpdating := True;
  LanguageBox.ItemIndex := Ord(CurrentLanguage);
  FUpdating := False;
  ShowInfo;
  UpdateTimeLabel;
  UpdateLength;
  UpdateControls;
end;

procedure TMainWindow.LoadSettings;
var
  Ini: TIniFile;
  Probe: TFileStream;
begin
  { next to the program (portable); if that folder is not writable, the folder of the user }
  SettingsFile := ExtractFilePath(ParamStr(0)) + 'WalkerCut26.ini';
  if not FileExists(SettingsFile) then
  begin
    try
      Probe := TFileStream.Create(SettingsFile, fmCreate);
      Probe.Free;
    except
      SettingsFile := IncludeTrailingPathDelimiter(GetAppConfigDir(False)) + 'WalkerCut26.ini';
      ForceDirectories(ExtractFilePath(SettingsFile));
    end;
  end;
  Ini := TIniFile.Create(SettingsFile);
  try
    if Ini.ReadString('window', 'language', 'ru') = 'en' then
      CurrentLanguage := langEnglish
    else
      CurrentLanguage := langRussian;
    ModeGroup.ItemIndex := Ini.ReadInteger('export', 'mode', 1);
    SavedHeight := Ini.ReadInteger('export', 'height', 0);
    QualityBar.Position := Ini.ReadInteger('export', 'crf', 26);
    SizeEdit.Text := IntToStr(Ini.ReadInteger('export', 'sizemb', 50));
    VolumeBar.Position := Ini.ReadInteger('play', 'volume', 100);
    RateBox.ItemIndex := Ini.ReadInteger('play', 'rate', 3);
    if RateBox.ItemIndex < 0 then
      RateBox.ItemIndex := 3;
    SizeCheck.Checked := Ini.ReadBool('export', 'sizeon', False);
    SelectFolderDialog.InitialDir := Ini.ReadString('window', 'batchfolder', '');
    SpeedBox.ItemIndex := SpeedBox.Items.IndexOf(Ini.ReadString('export', 'preset', 'veryfast'));
    if SpeedBox.ItemIndex < 0 then
      SpeedBox.ItemIndex := 2;
    OpenDialog.InitialDir := Ini.ReadString('window', 'folder', '');
    ListOpenDialog.InitialDir := Ini.ReadString('window', 'listfolder', '');
  finally
    Ini.Free;
  end;
end;

{ the height of the settings, once ApplyLanguage has filled the list }
procedure TMainWindow.SelectSavedHeight;
var
  Index: Integer;
begin
  for Index := 0 to High(HeightValues) do
    if HeightValues[Index] = SavedHeight then
      HeightBox.ItemIndex := Index;
end;

procedure TMainWindow.SaveSettings;
var
  Ini: TIniFile;
  HeightIndex: Integer;
begin
  try
    Ini := TIniFile.Create(SettingsFile);
    try
      if CurrentLanguage = langEnglish then
        Ini.WriteString('window', 'language', 'en')
      else
        Ini.WriteString('window', 'language', 'ru');
      Ini.WriteInteger('export', 'mode', ModeGroup.ItemIndex);
      HeightIndex := HeightBox.ItemIndex;
      if (HeightIndex >= 0) and (HeightIndex <= High(HeightValues)) then
        Ini.WriteInteger('export', 'height', HeightValues[HeightIndex]);
      Ini.WriteInteger('export', 'crf', QualityBar.Position);
      Ini.WriteInteger('export', 'sizemb', StrToIntDef(Trim(SizeEdit.Text), 50));
      Ini.WriteInteger('play', 'volume', VolumeBar.Position);
      Ini.WriteInteger('play', 'rate', RateBox.ItemIndex);
      Ini.WriteBool('export', 'sizeon', SizeCheck.Checked);
      if SelectFolderDialog.InitialDir <> '' then
        Ini.WriteString('window', 'batchfolder', SelectFolderDialog.InitialDir);
      Ini.WriteString('export', 'preset', SpeedBox.Text);
      if OpenDialog.InitialDir <> '' then
        Ini.WriteString('window', 'folder', OpenDialog.InitialDir);
      if ListOpenDialog.InitialDir <> '' then
        Ini.WriteString('window', 'listfolder', ListOpenDialog.InitialDir);
    finally
      Ini.Free;
    end;
  except
    { settings are a convenience: a read-only folder is not an error }
  end;
end;

{ the list of pieces: under the slider and the piece, the rest of BottomPanel }
procedure TMainWindow.BuildList;
var
  Column: TListColumn;
begin
  ListPanel := TPanel.Create(Self);
  ListPanel.Parent := BottomPanel;
  ListPanel.Align := alClient;
  ListPanel.BevelOuter := bvNone;
  ListPanel.BorderSpacing.Left := 8;
  ListPanel.BorderSpacing.Right := 8;
  ListPanel.BorderSpacing.Top := 4;
  ListButtons := TPanel.Create(Self);
  ListButtons.Parent := ListPanel;
  ListButtons.Align := alTop;
  ListButtons.Height := 34;
  ListButtons.BevelOuter := bvNone;
  ListButtons.ChildSizing.TopBottomSpacing := 3;
  ListButtons.ChildSizing.HorizontalSpacing := 4;
  ListButtons.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  ListButtons.ChildSizing.ControlsPerLine := 10;
  AddPieceButton := AddButton(ListButtons, 96, @AddPieceClick);
  ReplacePieceButton := AddButton(ListButtons, 76, @ReplacePieceClick);
  DeletePieceButton := AddButton(ListButtons, 70, @DeletePieceClick);
  UpButton := AddButton(ListButtons, 56, @MovePieceClick);
  UpButton.Tag := -1;
  DownButton := AddButton(ListButtons, 56, @MovePieceClick);
  DownButton.Tag := 1;
  ClearButton := AddButton(ListButtons, 76, @ClearPiecesClick);
  OpenListButton := AddButton(ListButtons, 116, @OpenListClick);
  SaveListButton := AddButton(ListButtons, 130, @SaveListClick);
  JoinButton := AddButton(ListButtons, 86, @JoinClick);
  JoinButton.Font.Style := [fsBold];
  TotalLabel := TLabel.Create(Self);
  TotalLabel.Parent := ListPanel;
  TotalLabel.Align := alBottom;
  TotalLabel.BorderSpacing.Top := 2;
  TotalLabel.BorderSpacing.Bottom := 4;
  PieceView := TListView.Create(Self);
  PieceView.Parent := ListPanel;
  PieceView.Align := alClient;
  PieceView.ReadOnly := True;
  PieceView.RowSelect := True;
  PieceView.HideSelection := False;
  PieceView.MultiSelect := False;
  Column := PieceView.Columns.Add;
  Column.Caption := '#';
  Column.Width := 36;
  Column := PieceView.Columns.Add;
  Column.Width := 330;
  Column := PieceView.Columns.Add;
  Column.Width := 100;
  Column := PieceView.Columns.Add;
  Column.Width := 100;
  Column := PieceView.Columns.Add;
  Column.Width := 100;
  PieceView.ViewStyle := vsReport;
  PieceView.OnSelectItem := @PieceSelect;

  ListOpenDialog := TOpenDialog.Create(Self);
  ListOpenDialog.Options := ListOpenDialog.Options + [ofFileMustExist];
  ListSaveDialog := TSaveDialog.Create(Self);
  ListSaveDialog.DefaultExt := 'wcut';
  ListSaveDialog.Options := ListSaveDialog.Options + [ofOverwritePrompt];
  JoinDialog := TSaveDialog.Create(Self);
  JoinDialog.DefaultExt := 'mp4';
end;

procedure TMainWindow.ShowPieces(SelectIndex: Integer);
var
  Index: Integer;
  Item: TListItem;
  Piece: TPiece;
begin
  FUpdating := True;
  PieceView.Items.BeginUpdate;
  try
    PieceView.Items.Clear;
    for Index := 0 to Pieces.Count - 1 do
    begin
      Piece := Pieces[Index];
      Item := PieceView.Items.Add;
      Item.Caption := IntToStr(Index + 1);
      Item.SubItems.Add(ExtractFileName(Piece.FileName));
      Item.SubItems.Add(FormatTime(Piece.StartTime));
      Item.SubItems.Add(FormatTime(Piece.EndTime));
      Item.SubItems.Add(FormatTime(PieceLength(Piece)));
    end;
  finally
    PieceView.Items.EndUpdate;
  end;
  if (SelectIndex >= 0) and (SelectIndex < PieceView.Items.Count) then
  begin
    PieceView.Selected := PieceView.Items[SelectIndex];
    PieceView.Selected.MakeVisible(False);
  end;
  FUpdating := False;
  TotalLabel.Caption := Format(Tr(txtTotal), [Pieces.Count, FormatTime(Pieces.TotalLength)]) +
    '.   ' + Tr(txtKeysHelpList);
  UpdateControls;
end;

function TMainWindow.SelectedPiece: Integer;
begin
  Result := -1;
  if PieceView.Selected <> nil then
    Result := PieceView.Selected.Index;
end;

{ the piece now marked in the window: the open file, Start and End }
function TMainWindow.CurrentPiece(out Piece: TPiece): Boolean;
begin
  Piece := Default(TPiece);
  Result := False;
  if not Media.Valid then
    Exit;
  if not ParseTime(StartEdit.Text, Piece.StartTime) or not ParseTime(EndEdit.Text, Piece.EndTime) then
  begin
    MessageDlg(Tr(txtBadTime), mtWarning, [mbOK], 0);
    Exit;
  end;
  if Piece.EndTime > Media.Duration then
    Piece.EndTime := Media.Duration;
  if Piece.EndTime - Piece.StartTime < 0.05 then
  begin
    MessageDlg(Tr(txtBadRange), mtWarning, [mbOK], 0);
    Exit;
  end;
  Piece.FileName := Media.FileName;
  Piece.Media := Media;
  Result := True;
end;

procedure TMainWindow.AddPieceClick(Sender: TObject);
var
  Piece: TPiece;
begin
  if (Job.State = esRunning) or not CurrentPiece(Piece) then
    Exit;
  Pieces.Add(Piece);
  ShowPieces(Pieces.Count - 1);
end;

procedure TMainWindow.ReplacePieceClick(Sender: TObject);
var
  Piece: TPiece;
  Index: Integer;
begin
  Index := SelectedPiece;
  if Index < 0 then
  begin
    MessageDlg(Tr(txtSelectPiece), mtInformation, [mbOK], 0);
    Exit;
  end;
  if (Job.State = esRunning) or not CurrentPiece(Piece) then
    Exit;
  Pieces.Replace(Index, Piece);
  ShowPieces(Index);
end;

procedure TMainWindow.DeletePieceClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := SelectedPiece;
  if (Index < 0) or (Job.State = esRunning) then
    Exit;
  Pieces.Delete(Index);
  if Index >= Pieces.Count then
    Index := Pieces.Count - 1;
  ShowPieces(Index);
end;

procedure TMainWindow.MovePieceClick(Sender: TObject);
var
  Index, Other: Integer;
begin
  Index := SelectedPiece;
  if (Index < 0) or (Job.State = esRunning) then
    Exit;
  Other := Index + (Sender as TButton).Tag;
  if (Other < 0) or (Other >= Pieces.Count) then
    Exit;
  Pieces.Exchange(Index, Other);
  ShowPieces(Other);
end;

procedure TMainWindow.ClearPiecesClick(Sender: TObject);
begin
  if (Pieces.Count = 0) or (Job.State = esRunning) then
    Exit;
  if MessageDlg(Tr(txtClearAsk), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Pieces.Clear;
  ShowPieces(-1);
end;

procedure TMainWindow.OpenListClick(Sender: TObject);
var
  Missing: TStringList;
begin
  if not ListOpenDialog.Execute then
    Exit;
  Missing := TStringList.Create;
  try
    Screen.Cursor := crHourGlass;
    try
      try
        Pieces.LoadFromFile(ListOpenDialog.FileName, Missing);
      except
        on Error: Exception do
        begin
          Screen.Cursor := crDefault;
          MessageDlg(Format(Tr(txtListFailed), [Error.Message]), mtError, [mbOK], 0);
        end;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    ListOpenDialog.InitialDir := ExtractFilePath(ListOpenDialog.FileName);
    ListSaveDialog.FileName := ListOpenDialog.FileName;
    ShowPieces(-1);
    if Missing.Count > 0 then
      MessageDlg(Format(Tr(txtListMissing), [LineEnding + Missing.Text]), mtWarning, [mbOK], 0);
  finally
    Missing.Free;
  end;
end;

procedure TMainWindow.SaveListClick(Sender: TObject);
begin
  if Pieces.Count = 0 then
  begin
    MessageDlg(Tr(txtNoPieces), mtInformation, [mbOK], 0);
    Exit;
  end;
  if ListSaveDialog.FileName = '' then
    ListSaveDialog.FileName := ExtractFileNameOnly(Pieces[0].FileName) + '.wcut';
  if ListSaveDialog.InitialDir = '' then
    ListSaveDialog.InitialDir := ExtractFilePath(Pieces[0].FileName);
  if not ListSaveDialog.Execute then
    Exit;
  try
    Pieces.SaveToFile(ListSaveDialog.FileName);
    ListOpenDialog.InitialDir := ExtractFilePath(ListSaveDialog.FileName);
  except
    on Error: Exception do
      MessageDlg(Error.Message, mtError, [mbOK], 0);
  end;
end;

function TMainWindow.JoinTarget(const Settings: TExportSettings): string;
var
  Base, Suffix: string;
  Number: Integer;
begin
  Result := '';
  if Pieces.Count = 0 then
    Exit;
  Base := ExtractFilePath(Pieces[0].FileName) + ExtractFileNameOnly(Pieces[0].FileName) + '_' + Tr(txtJoined);
  Suffix := '';
  if (Settings.Mode = emAccurate) and (Settings.MaxHeight > 0) then
    Suffix := '_' + IntToStr(Settings.MaxHeight) + 'p';
  Result := Base + Suffix + '.mp4';
  Number := 2;
  while FileExists(Result) do
  begin
    Result := Base + Suffix + '_' + IntToStr(Number) + '.mp4';
    Inc(Number);
  end;
end;

procedure TMainWindow.JoinClick(Sender: TObject);
var
  Settings: TExportSettings;
  Difference, Target, TempDir: string;
  Index: Integer;
begin
  if Job.State = esRunning then
    Exit;
  if Pieces.Count = 0 then
  begin
    MessageDlg(Tr(txtNoPieces), mtInformation, [mbOK], 0);
    Exit;
  end;
  Settings := GetSettings;
  if (Settings.Mode = emFast) and not PiecesCompatible(Pieces, Difference) then
  begin
    if MessageDlg(Format(Tr(txtIncompatible), [LineEnding, Difference, LineEnding + LineEnding]),
      mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    ModeGroup.ItemIndex := 1;
    UpdateControls;
    Settings := GetSettings;
  end;
  JoinDialog.Title := Tr(txtJoinTitle);
  Target := JoinTarget(Settings);
  JoinDialog.InitialDir := ExtractFilePath(Target);
  JoinDialog.FileName := ExtractFileName(Target);
  if not JoinDialog.Execute then
    Exit;
  Target := JoinDialog.FileName;
  if ExtractFileExt(Target) = '' then
    Target := Target + '.mp4';
  for Index := 0 to Pieces.Count - 1 do
    if CompareFilenames(ExpandFileName(Target), ExpandFileName(Pieces[Index].FileName)) = 0 then
    begin
      MessageDlg(Tr(txtSameFile), mtError, [mbOK], 0);
      Exit;
    end;
  if FileExists(Target) and
    (MessageDlg(Format(Tr(txtOverwrite), [Target]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  if (Settings.Mode = emAccurate) and not SizeAccepted(Settings, Pieces.TotalLength, True) then
    Exit;
  try
    BuildJoinJob(Pieces, Target, Settings, Job, TempDir);
  except
    on Error: Exception do
    begin
      MessageDlg(Error.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  JoinRunning := True;
  BatchRunning := False;
  Job.Start(Target, TempDir);
  ExportProgress.Position := 0;
  StatusLabel.Caption := Tr(txtBusy);
  SaveSettings;
  UpdateControls;
end;

procedure TMainWindow.PieceSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  Piece: TPiece;
begin
  if FUpdating then
    Exit;
  UpdateControls;
  if not Selected or (Item = nil) or (Job.State = esRunning) then
    Exit;
  Piece := Pieces[Item.Index];
  if not Media.Valid or (CompareFilenames(Media.FileName, Piece.FileName) <> 0) then
    OpenMedia(Piece.FileName);
  if not Media.Valid or (CompareFilenames(Media.FileName, Piece.FileName) <> 0) then
    Exit;
  StartEdit.Text := FormatTime(Piece.StartTime);
  EndEdit.Text := FormatTime(Piece.EndTime);
  UpdateLength;
  SetCurrentTime(Piece.StartTime);
end;

procedure TMainWindow.WindowShow(Sender: TObject);
begin
  OnShow := nil;
  if not ToolsFound then
  begin
    StatusLabel.Caption := Tr(txtNoTools);
    MessageDlg(Tr(txtNoTools), mtError, [mbOK], 0);
    Exit;
  end;
  if (ParamCount >= 1) and FileExists(ParamStr(1)) then
    OpenMedia(ParamStr(1));
end;

function TMainWindow.FrameStep: Double;
begin
  if Media.FrameRate > 0 then
    Result := 1 / Media.FrameRate
  else
    Result := 1 / 25;
end;

procedure TMainWindow.OpenMedia(const FileName: string);
var
  Info: TMediaInfo;
begin
  if Job.State = esRunning then
    Exit;
  if PlayMode <> pmNone then
    StopPlayback;
  Screen.Cursor := crHourGlass;
  try
    Info := ProbeMedia(FileName);
  finally
    Screen.Cursor := crDefault;
  end;
  if not Info.Valid then
  begin
    MessageDlg(Format(Tr(txtProbeFailed), [FileName + LineEnding + Info.ErrorText]), mtError, [mbOK], 0);
    Exit;
  end;
  Media := Info;
  OpenDialog.InitialDir := ExtractFilePath(FileName);
  FUpdating := True;
  PositionBar.Max := Round(Media.Duration * 1000);
  PositionBar.Position := 0;
  PositionBar.PageSize := 10000;
  PositionBar.LineSize := 1000;
  FUpdating := False;
  StartEdit.Text := FormatTime(0);
  EndEdit.Text := FormatTime(Media.Duration);
  OutputEdit.Text := DefaultTarget;
  PreviewImage.Picture.Clear;
  StatusLabel.Caption := '';
  ExportProgress.Position := 0;
  ApplyLanguage;
  SetCurrentTime(0);
  UpdateControls;
end;

procedure TMainWindow.ShowInfo;
var
  Lines: TStringList;
  AudioText: string;
begin
  Lines := TStringList.Create;
  try
    if not Media.Valid then
      Lines.Add(Tr(txtNoFile))
    else
    begin
      Lines.Add(ExtractFileName(Media.FileName));
      Lines.Add(Tr(txtDuration) + ': ' + FormatTime(Media.Duration));
      Lines.Add(Tr(txtVideo) + ': ' + Media.VideoCodec + ', ' + IntToStr(Media.Width) + 'x' +
        IntToStr(Media.Height) + ', ' + FormatFloat('0.##', Media.FrameRate) + ' fps');
      if Media.HasAudio then
      begin
        AudioText := Media.AudioCodec + ', ' + IntToStr(Media.AudioRate) + ' Hz, ' + IntToStr(Media.AudioChannels) + ' ch';
        Lines.Add(Tr(txtAudio) + ': ' + AudioText);
      end
      else
        Lines.Add(Tr(txtAudio) + ': —');
      Lines.Add(Tr(txtSize) + ': ' + SizeText(Media.FileSize));
      if Media.BitRate > 0 then
        Lines.Add(Tr(txtBitRate) + ': ' + IntToStr(Media.BitRate div 1000) + ' kbit/s');
      Lines.Add(Tr(txtContainer) + ': ' + Media.Container);
    end;
    InfoMemo.Lines.Assign(Lines);
  finally
    Lines.Free;
  end;
end;

function TMainWindow.DefaultTarget: string;
var
  Base, Suffix: string;
  Number: Integer;
begin
  Result := '';
  if not Media.Valid then
    Exit;
  Base := ExtractFilePath(Media.FileName) + ExtractFileNameOnly(Media.FileName) + '_' + Tr(txtCut);
  Suffix := '';
  if (ModeGroup.ItemIndex = 1) and (HeightBox.ItemIndex > 0) and (HeightBox.ItemIndex <= High(HeightValues)) then
    Suffix := '_' + IntToStr(HeightValues[HeightBox.ItemIndex]) + 'p';
  Result := Base + Suffix + '.mp4';
  Number := 2;
  while FileExists(Result) do
  begin
    Result := Base + Suffix + '_' + IntToStr(Number) + '.mp4';
    Inc(Number);
  end;
end;

function TMainWindow.GetSettings: TExportSettings;
begin
  Result := Default(TExportSettings);
  if ModeGroup.ItemIndex = 0 then
    Result.Mode := emFast
  else
    Result.Mode := emAccurate;
  if (HeightBox.ItemIndex >= 0) and (HeightBox.ItemIndex <= High(HeightValues)) then
    Result.MaxHeight := HeightValues[HeightBox.ItemIndex];
  Result.Crf := QualityBar.Position;
  Result.Preset := SpeedBox.Text;
  if SizeCheck.Checked then
    Result.TargetMB := StrToIntDef(Trim(SizeEdit.Text), 0);
  if Result.Preset = '' then
    Result.Preset := 'veryfast';
end;

procedure TMainWindow.SetCurrentTime(Seconds: Double; MoveSlider: Boolean);
begin
  if not Media.Valid then
    Exit;
  if Seconds < 0 then
    Seconds := 0;
  if Seconds > Media.Duration then
    Seconds := Media.Duration;
  { while playing: VLC jumps there and plays on }
  if PlayMode = pmPlaying then
  begin
    Player.Seek(Seconds);
    PlayUntil := -1;
    PlayStart := Seconds;
    VlcTime := -1;
    VlcTick := GetTickCount64;
    CurrentTime := Seconds;
    if MoveSlider then
    begin
      FUpdating := True;
      PositionBar.Position := Round(Seconds * 1000);
      FUpdating := False;
    end;
    UpdateTimeLabel;
    Exit;
  end;
  CurrentTime := Seconds;
  if MoveSlider then
  begin
    FUpdating := True;
    PositionBar.Position := Round(Seconds * 1000);
    FUpdating := False;
  end;
  UpdateTimeLabel;
  PreviewTimer.Enabled := False;
  PreviewTimer.Enabled := True;
end;

procedure TMainWindow.UpdateTimeLabel;
begin
  if Media.Valid then
    TimeLabel.Caption := FormatTime(CurrentTime) + ' / ' + FormatTime(Media.Duration)
  else
    TimeLabel.Caption := FormatTime(0) + ' / ' + FormatTime(0);
end;

procedure TMainWindow.UpdateLength;
var
  StartSec, EndSec: Double;
begin
  if Media.Valid and ParseTime(StartEdit.Text, StartSec) and ParseTime(EndEdit.Text, EndSec) and (EndSec > StartSec) then
    LengthLabel.Caption := Tr(txtPieceLength) + ': ' + FormatTime(EndSec - StartSec)
  else
    LengthLabel.Caption := Tr(txtPieceLength) + ': —';  UpdateSizeNote;
end;

procedure TMainWindow.UpdateControls;
var
  Running, HaveFile: Boolean;
  Index: Integer;
begin
  Running := Job.State = esRunning;
  HaveFile := Media.Valid;
  OpenButton.Enabled := not Running;
  ExportButton.Enabled := HaveFile and not Running;
  CancelButton.Enabled := Running;
  ModeGroup.Enabled := not Running;
  HeightBox.Enabled := (ModeGroup.ItemIndex = 1) and not Running;
  QualityBar.Enabled := (ModeGroup.ItemIndex = 1) and not Running and not SizeCheck.Checked;
  SizeCheck.Enabled := (ModeGroup.ItemIndex = 1) and not Running;
  SizeEdit.Enabled := (ModeGroup.ItemIndex = 1) and not Running and SizeCheck.Checked;
  BatchButton.Enabled := not Running;
  SpeedBox.Enabled := (ModeGroup.ItemIndex = 1) and not Running;
  if ModeGroup.ItemIndex = 0 then
    ModeNote.Caption := Tr(txtModeFastNote)
  else
    ModeNote.Caption := Tr(txtModeAccurateNote);
  OutputEdit.Enabled := HaveFile and not Running;
  BrowseButton.Enabled := HaveFile and not Running;
  PositionBar.Enabled := HaveFile;
  StartEdit.Enabled := HaveFile and not Running;
  EndEdit.Enabled := HaveFile and not Running;
  SetStartButton.Enabled := HaveFile and not Running;
  SetEndButton.Enabled := HaveFile and not Running;
  WholeButton.Enabled := HaveFile and not Running;
  for Index := 0 to High(TransportButtons) do
    TransportButtons[Index].Enabled := HaveFile;
  PlayButton.Enabled := HaveFile;
  PlayPieceButton.Enabled := HaveFile;
  AddPieceButton.Enabled := HaveFile and not Running;
  ReplacePieceButton.Enabled := HaveFile and not Running and (PieceView.Selected <> nil);
  DeletePieceButton.Enabled := not Running and (PieceView.Selected <> nil);
  UpButton.Enabled := not Running and (PieceView.Selected <> nil) and (PieceView.Selected.Index > 0);
  DownButton.Enabled := not Running and (PieceView.Selected <> nil) and
    (PieceView.Selected.Index < Pieces.Count - 1);
  ClearButton.Enabled := not Running and (Pieces.Count > 0);
  OpenListButton.Enabled := not Running;
  SaveListButton.Enabled := Pieces.Count > 0;
  JoinButton.Enabled := not Running and (Pieces.Count > 0);
  PieceView.Enabled := not Running;
end;

procedure TMainWindow.OpenClick(Sender: TObject);
begin
  if OpenDialog.Execute then
    OpenMedia(OpenDialog.FileName);
end;

procedure TMainWindow.ExportClick(Sender: TObject);
var
  StartSec, EndSec: Double;
  Target: string;
  TempDir: string;
begin
  if not Media.Valid then
    Exit;
  if not ParseTime(StartEdit.Text, StartSec) or not ParseTime(EndEdit.Text, EndSec) then
  begin
    MessageDlg(Tr(txtBadTime), mtWarning, [mbOK], 0);
    Exit;
  end;
  if EndSec > Media.Duration then
    EndSec := Media.Duration;
  if (EndSec - StartSec < 0.05) then
  begin
    MessageDlg(Tr(txtBadRange), mtWarning, [mbOK], 0);
    Exit;
  end;
  Target := Trim(OutputEdit.Text);
  if Target = '' then
  begin
    Target := DefaultTarget;
    OutputEdit.Text := Target;
  end;
  if ExtractFileExt(Target) = '' then
  begin
    Target := Target + '.mp4';
    OutputEdit.Text := Target;
  end;
  if CompareFilenames(ExpandFileName(Target), ExpandFileName(Media.FileName)) = 0 then
  begin
    MessageDlg(Tr(txtSameFile), mtError, [mbOK], 0);
    Exit;
  end;
  if FileExists(Target) and
    (MessageDlg(Format(Tr(txtOverwrite), [Target]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  if not SizeAccepted(GetSettings, EndSec - StartSec, Media.HasAudio) then
    Exit;
  try
    BuildExportJob(Media, Target, StartSec, EndSec - StartSec, GetSettings, Job, TempDir);
  except
    on Error: Exception do
    begin
      MessageDlg(Error.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  JoinRunning := False;
  BatchRunning := False;
  Job.Start(Target, TempDir);
  ExportProgress.Position := 0;
  StatusLabel.Caption := Tr(txtBusy);
  SaveSettings;
  UpdateControls;
end;

procedure TMainWindow.CancelClick(Sender: TObject);
begin
  Job.Cancel;
  ExportProgress.Position := 0;
  StatusLabel.Caption := Tr(txtExportCanceled);
  UpdateControls;
end;

procedure TMainWindow.BrowseClick(Sender: TObject);
begin
  SaveDialog.FileName := OutputEdit.Text;
  SaveDialog.InitialDir := ExtractFilePath(OutputEdit.Text);
  if SaveDialog.Execute then
    OutputEdit.Text := SaveDialog.FileName;
end;

procedure TMainWindow.LanguageChange(Sender: TObject);
var
  OldTarget: string;
begin
  if FUpdating then
    Exit;
  OldTarget := DefaultTarget;
  if LanguageBox.ItemIndex = 1 then
    CurrentLanguage := langEnglish
  else
    CurrentLanguage := langRussian;
  ApplyLanguage;
  if Job.State <> esRunning then
    StatusLabel.Caption := '';
  { the name made by the program follows the language; a name typed by the user stays }
  if (OutputEdit.Text = OldTarget) and Media.Valid then
    OutputEdit.Text := DefaultTarget;
  SaveSettings;
end;

procedure TMainWindow.ModeClick(Sender: TObject);
begin
  SettingChange(Sender);
end;

procedure TMainWindow.SettingChange(Sender: TObject);
var
  Typed: Boolean;
begin
  { a name made by the program changes with the height; one typed by the user does not }
  Typed := (OutputEdit.Text <> '') and (Pos('_' + Tr(txtCut), ExtractFileName(OutputEdit.Text)) = 0);
  if Media.Valid and not Typed then
    OutputEdit.Text := DefaultTarget;
  UpdateControls;
end;

{ the bit rate the size gives the piece marked now }
procedure TMainWindow.UpdateSizeNote;
var
  StartSec, EndSec: Double;
  SizeMB: Integer;
begin
  SizeNote.Caption := '';
  SizeMB := StrToIntDef(Trim(SizeEdit.Text), 0);
  if not SizeCheck.Checked or (SizeMB <= 0) or not Media.Valid then
    Exit;
  if not ParseTime(StartEdit.Text, StartSec) or not ParseTime(EndEdit.Text, EndSec) or (EndSec <= StartSec) then
    Exit;
  SizeNote.Caption := Format(Tr(txtTargetNote), [TargetVideoBitrate(SizeMB, EndSec - StartSec, Media.HasAudio)]);
end;

procedure TMainWindow.SizeChange(Sender: TObject);
begin
  UpdateSizeNote;
  UpdateControls;
end;

{ a size that leaves little for the video is asked about; a wrong number is refused }
function TMainWindow.SizeAccepted(const Settings: TExportSettings; Seconds: Double; HasAudio: Boolean): Boolean;
var
  Bitrate: Integer;
begin
  Result := True;
  if (Settings.Mode <> emAccurate) or not SizeCheck.Checked then
    Exit;
  if Settings.TargetMB <= 0 then
  begin
    MessageDlg(Tr(txtTargetBad), mtWarning, [mbOK], 0);
    Exit(False);
  end;
  Bitrate := TargetVideoBitrate(Settings.TargetMB, Seconds, HasAudio);
  if Bitrate < 150 then
    Result := MessageDlg(Format(Tr(txtTargetLow), [FormatTime(Seconds, False), Settings.TargetMB, Bitrate]),
      mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

{ every video of one folder, whole, re-encoded with the settings on the right into its subfolder
  WalkerCut26 }
procedure TMainWindow.BatchClick(Sender: TObject);
var
  Files, Unreadable: TStringList;
  Sources: array of TMediaInfo;
  Info: TMediaInfo;
  Settings: TExportSettings;
  Folder, OutFolder, SettingsText, HeightText, TempDir: string;
  Index: Integer;
begin
  if Job.State = esRunning then
    Exit;
  if not SelectFolderDialog.Execute then
    Exit;
  Folder := ExcludeTrailingPathDelimiter(SelectFolderDialog.FileName);
  if (Folder = '') or not DirectoryExists(Folder) then
    Exit;
  SelectFolderDialog.InitialDir := Folder;
  Settings := GetSettings;
  Settings.Mode := emAccurate;
  if SizeCheck.Checked and (Settings.TargetMB <= 0) then
  begin
    MessageDlg(Tr(txtTargetBad), mtWarning, [mbOK], 0);
    Exit;
  end;
  Files := TStringList.Create;
  Unreadable := TStringList.Create;
  try
    FindVideoFiles(Folder, Files);
    Sources := nil;
    Screen.Cursor := crHourGlass;
    try
      for Index := 0 to Files.Count - 1 do
      begin
        Info := ProbeMedia(Files[Index]);
        if Info.Valid and (Info.Duration > 0) then
        begin
          SetLength(Sources, Length(Sources) + 1);
          Sources[High(Sources)] := Info;
        end
        else
          Unreadable.Add(ExtractFileName(Files[Index]));
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    if Length(Sources) = 0 then
    begin
      MessageDlg(Format(Tr(txtBatchNone), [Folder]), mtInformation, [mbOK], 0);
      Exit;
    end;
    if Unreadable.Count > 0 then
      MessageDlg(Format(Tr(txtBatchUnreadable), [LineEnding + Unreadable.Text]), mtWarning, [mbOK], 0);
    OutFolder := IncludeTrailingPathDelimiter(Folder) + 'WalkerCut26';
    HeightText := HeightBox.Text;
    if Settings.TargetMB > 0 then
      SettingsText := Format(Tr(txtSettingsSize), [HeightText, Settings.TargetMB, Settings.Preset])
    else
      SettingsText := Format(Tr(txtSettingsCrf), [HeightText, Settings.Crf, Settings.Preset]);
    if MessageDlg(Format(Tr(txtBatchAsk), [Length(Sources), LineEnding, Folder, LineEnding + LineEnding,
      SettingsText, LineEnding + LineEnding, LineEnding, OutFolder, LineEnding + LineEnding]),
      mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    if not ForceDirectories(OutFolder) then
    begin
      MessageDlg(Format(Tr(txtExportFailed), [OutFolder]), mtError, [mbOK], 0);
      Exit;
    end;
    try
      BuildBatchJob(Sources, OutFolder, Settings, Job, TempDir);
    except
      on Error: Exception do
      begin
        MessageDlg(Error.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
    if PlayMode <> pmNone then
      StopPlayback;
    BatchRunning := True;
    JoinRunning := False;
    BatchFolder := OutFolder;
    BatchCount := Length(Sources);
    Job.Start('', TempDir, True);
    ExportProgress.Position := 0;
    StatusLabel.Caption := Tr(txtBusy);
    SaveSettings;
    UpdateControls;
  finally
    Unreadable.Free;
    Files.Free;
  end;
end;

procedure TMainWindow.QualityChange(Sender: TObject);
begin
  QualityValue.Caption := IntToStr(QualityBar.Position) + ' — ' + Tr(txtQualityNote);
end;

procedure TMainWindow.PositionChange(Sender: TObject);
begin
  if FUpdating or not Media.Valid then
    Exit;
  SetCurrentTime(PositionBar.Position / 1000, False);
end;

procedure TMainWindow.StepClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := (Sender as TControl).Tag;
  { a frame step stops the playback: the frames come from ffmpeg }
  if (Index in [3, 4]) and (PlayMode <> pmNone) then
  begin
    RefreshPlayTime;
    StopPlayback;
  end;
  case Index of
    0: SetCurrentTime(0);
    3: SetCurrentTime(CurrentTime - FrameStep);
    4: SetCurrentTime(CurrentTime + FrameStep);
    7: SetCurrentTime(Media.Duration);
  else
    SetCurrentTime(CurrentTime + StepSeconds[Index]);
  end;
end;

procedure TMainWindow.SetStartClick(Sender: TObject);
begin
  RefreshPlayTime;
  StartEdit.Text := FormatTime(CurrentTime);
  UpdateLength;
end;

procedure TMainWindow.SetEndClick(Sender: TObject);
begin
  RefreshPlayTime;
  EndEdit.Text := FormatTime(CurrentTime);
  UpdateLength;
end;

procedure TMainWindow.WholeClick(Sender: TObject);
begin
  StartEdit.Text := FormatTime(0);
  EndEdit.Text := FormatTime(Media.Duration);
  UpdateLength;
end;

procedure TMainWindow.RangeEditDone(Sender: TObject);
var
  Seconds: Double;
  Edit: TEdit;
begin
  Edit := Sender as TEdit;
  if ParseTime(Edit.Text, Seconds) then
  begin
    if Seconds > Media.Duration then
      Seconds := Media.Duration;
    Edit.Text := FormatTime(Seconds);
    SetCurrentTime(Seconds);
  end
  else if Trim(Edit.Text) <> '' then
    StatusLabel.Caption := Tr(txtBadTime);
  UpdateLength;
end;

procedure TMainWindow.PreviewTimerTick(Sender: TObject);
var
  FrameTime: Double;
begin
  PreviewTimer.Enabled := False;
  if not Media.Valid then
    Exit;
  { at the very end there is no frame to decode: show the last one }
  FrameTime := CurrentTime;
  if FrameTime > Media.Duration - FrameStep * 1.5 then
    FrameTime := Media.Duration - FrameStep * 1.5;   { the last frame starts a frame before the end }
  if FrameTime < 0 then
    FrameTime := 0;
  Grabber.Request(Media.FileName, FrameTime, PreviewHeight);
end;

procedure TMainWindow.PollTimerTick(Sender: TObject);
var
  Failed: Boolean;
  TimeLeft: Double;
  StatusText: string;
begin
  CheckPlayback;
  if Grabber.Poll(PreviewImage.Picture, Failed) then
    PreviewImage.Invalidate
  else if Failed then
    PreviewImage.Picture.Clear;
  if Job.State = esRunning then
  begin
    Job.Poll;
    ExportProgress.Position := Round(Job.Fraction * 1000);
    case Job.State of
      esRunning:
        begin
          StatusText := Format(Tr(txtProgress), [Round(Job.Fraction * 100)]);
          TimeLeft := Job.SecondsLeft;
          if Job.StepCount > 1 then
            StatusText := StatusText + ', ' + Format(Tr(txtStep), [Job.CurrentStep + 1, Job.StepCount]);
          if BatchRunning then
            StatusText := StatusText + ', ' + Format(Tr(txtBatchFile), [Job.CurrentTitle]);
          if (Job.Speed <> '') and (TimeLeft >= 0) then
            StatusText := StatusText + ', ' + Format(Tr(txtRemaining), [Job.Speed, FormatTime(TimeLeft, False)]);
          StatusLabel.Caption := StatusText;
        end;
      esDone:
        begin
          if BatchRunning then
          begin
            StatusLabel.Caption := Format(Tr(txtBatchDone), [BatchCount - Job.Failures.Count, BatchCount, BatchFolder]);
            UpdateControls;
            if Job.Failures.Count > 0 then
              MessageDlg(Format(Tr(txtBatchFailed), [LineEnding + Job.Failures.Text]), mtWarning, [mbOK], 0);
            Exit;
          end
          else if JoinRunning then
            StatusLabel.Caption := Format(Tr(txtJoinDone), [Job.Target])
          else
          begin
            StatusLabel.Caption := Format(Tr(txtExportDone), [Job.Target]);
            OutputEdit.Text := DefaultTarget;
          end;
          UpdateControls;
        end;
      esFailed:
        begin
          StatusLabel.Caption := Format(Tr(txtExportFailed), ['']);
          UpdateControls;
          MessageDlg(Format(Tr(txtExportFailed), [LineEnding + Job.ErrorText]), mtError, [mbOK], 0);
        end;
    end;
  end;
end;

procedure TMainWindow.WindowKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Step: Double;
begin
  { typing in a text field is left alone }
  if (ActiveControl is TEdit) or (ActiveControl is TMemo) then
    Exit;
  { in the list the arrows move the selection; Delete removes the piece }
  if ActiveControl = PieceView then
  begin
    if Key = VK_DELETE then
    begin
      DeletePieceClick(nil);
      Key := 0;
    end
    else if (Key = VK_SPACE) and Media.Valid then
    begin
      TogglePlay;
      Key := 0;
    end;
    Exit;
  end;
  if not Media.Valid then
    Exit;
  if Key = VK_SPACE then
  begin
    TogglePlay;
    Key := 0;
    Exit;
  end;
  if Key = VK_A then
  begin
    AddPieceClick(nil);
    Key := 0;
    Exit;
  end;
  case Key of
    VK_LEFT, VK_RIGHT:
      begin
        if ssCtrl in Shift then
        begin
          Step := FrameStep;
          if PlayMode <> pmNone then
          begin
            RefreshPlayTime;
            StopPlayback;
          end;
        end
        else if ssShift in Shift then
          Step := 10
        else
          Step := 1;
        if Key = VK_LEFT then
          Step := -Step;
        SetCurrentTime(CurrentTime + Step);
        Key := 0;
      end;
    VK_HOME:
      begin
        SetCurrentTime(0);
        Key := 0;
      end;
    VK_END:
      begin
        SetCurrentTime(Media.Duration);
        Key := 0;
      end;
    VK_I:
      begin
        SetStartClick(nil);
        Key := 0;
      end;
    VK_O:
      begin
        SetEndClick(nil);
        Key := 0;
      end;
  end;
end;

procedure TMainWindow.WindowDropFiles(Sender: TObject; const FileNames: array of string);
begin
  if Length(FileNames) > 0 then
    OpenMedia(FileNames[0]);
end;

procedure TMainWindow.WindowCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if Job.State = esRunning then
  begin
    CanClose := MessageDlg(Tr(txtBusy) + '. ' + Tr(txtCancel) + '?', mtConfirmation, [mbYes, mbNo], 0) = mrYes;
    if CanClose then
      Job.Cancel;
  end;
  if CanClose then
  begin
    if PlayMode <> pmNone then
      StopPlayback;
    SaveSettings;
  end;
end;

{ playback }

function TMainWindow.AddTransport(Glyph: TBitmap; const ButtonText: string; ButtonWidth: Integer;
  Handler: TNotifyEvent): TSpeedButton;
begin
  Result := TSpeedButton.Create(Self);
  Result.Parent := TimeRow;
  Result.Width := ButtonWidth;
  Result.Height := 28;
  Result.Caption := ButtonText;
  if Glyph <> nil then
  begin
    Result.Glyph := Glyph;
    Glyph.Free;
  end;
  Result.OnClick := Handler;
end;

procedure TMainWindow.VolumeChange(Sender: TObject);
begin
  if Player <> nil then
    Player.SetVolume(VolumeBar.Position);
  VolumeBar.Hint := Format(Tr(hintVolume), [VolumeBar.Position]);
  VolumeIcon.Hint := VolumeBar.Hint;
end;

procedure TMainWindow.RateChange(Sender: TObject);
var
  Seconds: Double;
begin
  if (Player = nil) or (RateBox.ItemIndex < 0) then
    Exit;
  if PlayMode = pmPlaying then
  begin
    { the time counted so far at the old speed, then from there at the new one }
    Seconds := PlayTime;
    Player.SetRate(Rates[RateBox.ItemIndex]);
    PlayStart := Seconds;
    VlcTime := -1;
    VlcTick := GetTickCount64;
  end
  else
    Player.SetRate(Rates[RateBox.ItemIndex]);
end;

procedure TMainWindow.ApplyHints;
begin
  OpenButton.Hint := Tr(hintOpen);
  ExportButton.Hint := Tr(hintExport);
  CancelButton.Hint := Tr(hintCancel);
  LanguageBox.Hint := Tr(hintLanguage);
  LanguageLabel.Hint := LanguageBox.Hint;
  TransportButtons[0].Hint := Tr(hintToStart);
  TransportButtons[1].Hint := Tr(hintBack10);
  TransportButtons[2].Hint := Tr(hintBack1);
  TransportButtons[3].Hint := Tr(hintFrameBack);
  TransportButtons[4].Hint := Tr(hintFrameFwd);
  TransportButtons[5].Hint := Tr(hintFwd1);
  TransportButtons[6].Hint := Tr(hintFwd10);
  TransportButtons[7].Hint := Tr(hintToEnd);
  PlayButton.Hint := Tr(hintPlay);
  PlayPieceButton.Hint := Tr(hintPlayPiece);
  VolumeBar.Hint := Format(Tr(hintVolume), [VolumeBar.Position]);
  VolumeIcon.Hint := VolumeBar.Hint;
  RateBox.Hint := Tr(hintRate);
  PositionBar.Hint := Tr(hintSlider);
  TimeLabel.Hint := Tr(hintTime);
  StartEdit.Hint := Tr(hintStartEdit);
  EndEdit.Hint := Tr(hintEndEdit);
  SetStartButton.Hint := Tr(hintSetStart);
  SetEndButton.Hint := Tr(hintSetEnd);
  WholeButton.Hint := Tr(hintWhole);
  InfoMemo.Hint := Tr(hintInfo);
  ModeGroup.Hint := Tr(hintMode);
  HeightBox.Hint := Tr(hintHeight);
  HeightLabel.Hint := HeightBox.Hint;
  QualityBar.Hint := Tr(hintQuality);
  QualityLabel.Hint := QualityBar.Hint;
  SizeCheck.Hint := Tr(hintSize);
  SizeEdit.Hint := SizeCheck.Hint;
  SpeedBox.Hint := Tr(hintPreset);
  SpeedLabel.Hint := SpeedBox.Hint;
  OutputEdit.Hint := Tr(hintOutput);
  BrowseButton.Hint := Tr(hintBrowse);
  AddPieceButton.Hint := Tr(hintAdd);
  ReplacePieceButton.Hint := Tr(hintReplace);
  DeletePieceButton.Hint := Tr(hintDelete);
  UpButton.Hint := Tr(hintUp);
  DownButton.Hint := Tr(hintDown);
  ClearButton.Hint := Tr(hintClear);
  OpenListButton.Hint := Tr(hintOpenList);
  SaveListButton.Hint := Tr(hintSaveList);
  JoinButton.Hint := Tr(hintJoin);
  PieceView.Hint := Tr(hintList);
end;

procedure TMainWindow.UpdatePlayButton;
begin
  if PlayMode = pmPlaying then
    PlayButton.Glyph := PauseGlyph
  else
    PlayButton.Glyph := PlayGlyph;
end;

procedure TMainWindow.ShowPlayTime(Seconds: Double);
begin
  if Seconds > Media.Duration then
    Seconds := Media.Duration;
  CurrentTime := Seconds;
  FUpdating := True;
  PositionBar.Position := Round(Seconds * 1000);
  FUpdating := False;
  UpdateTimeLabel;
end;

{ The time of the frame VLC shows. VLC 3 updates its time in steps of up to about a third of a
  second, so between the steps the time is counted on from the last step by the clock. }
function TMainWindow.PlayTime: Double;
var
  Seconds: Double;
  NowTick: QWord;
begin
  NowTick := GetTickCount64;
  Seconds := Player.Position;
  { before the start, or before a jump is made, VLC gives an old time }
  if (Seconds >= 0) and ((VlcTime >= 0) or (Abs(Seconds - PlayStart) < 1)) and
    (Abs(Seconds - VlcTime) > 0.0005) then
  begin
    VlcTime := Seconds;
    VlcTick := NowTick;
  end;
  if VlcTime < 0 then
    Exit(PlayStart);
  Result := VlcTime + Min(NowTick - VlcTick, 500) / 1000 * Player.Rate;
end;

procedure TMainWindow.RefreshPlayTime;
begin
  if PlayMode = pmPlaying then
    ShowPlayTime(PlayTime);
end;

procedure TMainWindow.StartPlayback(FromSeconds, UntilSeconds: Double);
var
  Problem: string;
begin
  if not Media.Valid then
    Exit;
  if not Player.Available then
  begin
    Problem := Player.ErrorText;
    if Problem <> '' then
      Problem := LineEnding + LineEnding + Problem;
    MessageDlg(Format(Tr(txtNoVlc), ['', Problem]), mtWarning, [mbOK], 0);
    Exit;
  end;
  if PlayMode <> pmNone then
    StopPlayback;
  if FromSeconds >= Media.Duration - 0.05 then
    FromSeconds := 0;
  PreviewTimer.Enabled := False;
  VideoView.Visible := True;
  VideoView.BringToFront;
  VideoView.HandleNeeded;
  Application.ProcessMessages;
  if not Player.PlayFrom(Media.FileName, FromSeconds) then
  begin
    VideoView.Visible := False;
    MessageDlg(Format(Tr(txtPlayFailed), [Media.FileName]), mtError, [mbOK], 0);
    Exit;
  end;
  PlayMode := pmPlaying;
  PlayUntil := UntilSeconds;
  PlayStart := FromSeconds;
  VlcTime := -1;
  VlcTick := GetTickCount64;
  ShowPlayTime(FromSeconds);
  UpdatePlayButton;
end;

procedure TMainWindow.StopPlayback;
begin
  Player.Stop;
  VideoView.Visible := False;
  PlayMode := pmNone;
  PlayUntil := -1;
  UpdatePlayButton;
end;

{ The pause stops VLC and shows the frame of ffmpeg at that time: what is seen is the frame the
  marks I and O take. Play starts VLC again from there. }
procedure TMainWindow.TogglePlay;
var
  Seconds: Double;
begin
  if PlayMode = pmPlaying then
  begin
    Seconds := PlayTime;
    StopPlayback;
    SetCurrentTime(Seconds);
  end
  else
    StartPlayback(CurrentTime, -1);
  UpdatePlayButton;
end;

{ from the timer: the time of VLC to the slider, the end of the piece or of the file }
procedure TMainWindow.CheckPlayback;
var
  PlayState: TPlayerState;
  Seconds: Double;
begin
  if PlayMode = pmNone then
    Exit;
  PlayState := Player.State;
  if PlayState in [psEnded, psError] then
  begin
    StopPlayback;
    if PlayState = psError then
      StatusLabel.Caption := Format(Tr(txtPlayFailed), [Media.FileName]);
    SetCurrentTime(Media.Duration);
    Exit;
  end;
  Seconds := PlayTime;
  if (PlayUntil >= 0) and (Seconds >= PlayUntil) then
  begin
    { the piece is played: the still frame of its end }
    Seconds := PlayUntil;
    StopPlayback;
    SetCurrentTime(Seconds);
    Exit;
  end;
  ShowPlayTime(Seconds);
end;

procedure TMainWindow.PlayClick(Sender: TObject);
begin
  TogglePlay;
end;

procedure TMainWindow.PlayPieceClick(Sender: TObject);
var
  StartSec, EndSec: Double;
begin
  if not Media.Valid then
    Exit;
  if not ParseTime(StartEdit.Text, StartSec) or not ParseTime(EndEdit.Text, EndSec) then
  begin
    MessageDlg(Tr(txtBadTime), mtWarning, [mbOK], 0);
    Exit;
  end;
  if EndSec <= StartSec then
  begin
    MessageDlg(Tr(txtBadRange), mtWarning, [mbOK], 0);
    Exit;
  end;
  StartPlayback(StartSec, EndSec);
end;

{ Space was handled in KeyDown; on key up it must not press a focused button }
procedure TMainWindow.WindowKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_SPACE) and not ((ActiveControl is TEdit) or (ActiveControl is TMemo)) then
    Key := 0;
end;

end.
