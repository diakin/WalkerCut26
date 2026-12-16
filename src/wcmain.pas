{ WalkerCut26: the main window.

  The window is built in code (no .lfm). Left: the frame at the current time, the slider and the
  start and end of the piece. Right: what the file holds, how to cut, the output file, the
  progress of the export. FFmpeg runs as a separate program (wcffmpeg), so the window stays
  responsive during an export. }
unit wcmain;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Dialogs, Graphics, LCLType,
  IniFiles, LazFileUtils, wclang, wcffmpeg;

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
    StepButtons: array[0..5] of TButton;
    StartLabel, EndLabel, LengthLabel: TLabel;
    StartEdit, EndEdit: TEdit;
    SetStartButton, SetEndButton, WholeButton: TButton;
    KeysLabel: TLabel;
    { work }
    PreviewTimer, PollTimer: TTimer;
    OpenDialog: TOpenDialog;
    SaveDialog: TSaveDialog;
    Media: TMediaInfo;
    Grabber: TFrameGrabber;
    Job: TExportJob;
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
  StepSeconds: array[0..5] of Double = (-10, -1, 0, 0, 1, 10);   { 2 and 3: a frame back and forward }
  StepCaptions: array[0..5] of string = ('« 10 s', '‹ 1 s', '‹ |', '| ›', '1 s ›', '10 s »');
  PreviewHeight = 540;

{ TMainWindow }

constructor TMainWindow.Create(TheOwner: TComponent);
begin
  inherited CreateNew(TheOwner, 0);
  Grabber := TFrameGrabber.Create;
  Job := TExportJob.Create;
  Media := Default(TMediaInfo);
  BuildWindow;
  LoadSettings;
  ApplyLanguage;
  SelectSavedHeight;
  QualityChange(nil);
  UpdateControls;
end;

destructor TMainWindow.Destroy;
begin
  Job.Free;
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
  Height := 740;
  if Height > Screen.WorkAreaHeight - 40 then
    Height := Screen.WorkAreaHeight - 40;
  if Width > Screen.WorkAreaWidth - 20 then
    Width := Screen.WorkAreaWidth - 20;
  Constraints.MinWidth := 900;
  Constraints.MinHeight := 600;
  Position := poScreenCenter;
  KeyPreview := True;
  AllowDropFiles := True;
  OnKeyDown := @WindowKeyDown;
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
  TopPanel.ChildSizing.ControlsPerLine := 5;
  OpenButton := AddButton(TopPanel, 120, @OpenClick);
  ExportButton := AddButton(TopPanel, 120, @ExportClick);
  CancelButton := AddButton(TopPanel, 120, @CancelClick);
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
  BottomPanel.Height := 150;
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
  TimeRow.ChildSizing.ControlsPerLine := 7;
  TimeLabel := TLabel.Create(Self);
  TimeLabel.Parent := TimeRow;
  TimeLabel.Font.Style := [fsBold];
  TimeLabel.Layout := tlCenter;
  TimeLabel.Constraints.MinWidth := 230;
  for Index := 0 to High(StepButtons) do
  begin
    StepButtons[Index] := AddButton(TimeRow, 64, @StepClick);
    StepButtons[Index].Tag := Index;
    StepButtons[Index].Caption := StepCaptions[Index];
    StepButtons[Index].TabStop := False;
  end;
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

  PreviewTimer := TTimer.Create(Self);
  PreviewTimer.Enabled := False;
  PreviewTimer.Interval := 120;
  PreviewTimer.OnTimer := @PreviewTimerTick;
  PollTimer := TTimer.Create(Self);
  PollTimer.Interval := 100;
  PollTimer.OnTimer := @PollTimerTick;
  PollTimer.Enabled := True;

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
  SpeedLabel.Caption := Tr(txtSpeed);
  OutputLabel.Caption := Tr(txtOutput);
  BrowseButton.Caption := Tr(txtBrowse);
  StartLabel.Caption := Tr(txtStart);
  EndLabel.Caption := Tr(txtEnd);
  SetStartButton.Caption := Tr(txtSetStart);
  SetEndButton.Caption := Tr(txtSetEnd);
  WholeButton.Caption := Tr(txtWholeFile);
  KeysLabel.Caption := Tr(txtKeysHelp);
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
    SpeedBox.ItemIndex := SpeedBox.Items.IndexOf(Ini.ReadString('export', 'preset', 'veryfast'));
    if SpeedBox.ItemIndex < 0 then
      SpeedBox.ItemIndex := 2;
    OpenDialog.InitialDir := Ini.ReadString('window', 'folder', '');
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
      Ini.WriteString('export', 'preset', SpeedBox.Text);
      if OpenDialog.InitialDir <> '' then
        Ini.WriteString('window', 'folder', OpenDialog.InitialDir);
    finally
      Ini.Free;
    end;
  except
    { settings are a convenience: a read-only folder is not an error }
  end;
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
    LengthLabel.Caption := Tr(txtPieceLength) + ': —';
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
  QualityBar.Enabled := (ModeGroup.ItemIndex = 1) and not Running;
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
  for Index := 0 to High(StepButtons) do
    StepButtons[Index].Enabled := HaveFile;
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
  Args: TStringArray;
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
  Args := BuildExportArgs(Media.FileName, Target, StartSec, EndSec - StartSec, GetSettings, Media);
  Job.Start(Args, EndSec - StartSec, Target);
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
  Index := (Sender as TButton).Tag;
  case Index of
    2: SetCurrentTime(CurrentTime - FrameStep);
    3: SetCurrentTime(CurrentTime + FrameStep);
  else
    SetCurrentTime(CurrentTime + StepSeconds[Index]);
  end;
end;

procedure TMainWindow.SetStartClick(Sender: TObject);
begin
  StartEdit.Text := FormatTime(CurrentTime);
  UpdateLength;
end;

procedure TMainWindow.SetEndClick(Sender: TObject);
begin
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
  if FrameTime > Media.Duration - FrameStep then
    FrameTime := Media.Duration - FrameStep;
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
          if (Job.Speed <> '') and (TimeLeft >= 0) then
            StatusText := StatusText + ', ' + Format(Tr(txtRemaining), [Job.Speed, FormatTime(TimeLeft, False)]);
          StatusLabel.Caption := StatusText;
        end;
      esDone:
        begin
          StatusLabel.Caption := Format(Tr(txtExportDone), [Job.Target]);
          OutputEdit.Text := DefaultTarget;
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
  if not Media.Valid then
    Exit;
  case Key of
    VK_LEFT, VK_RIGHT:
      begin
        if ssCtrl in Shift then
          Step := FrameStep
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
    SaveSettings;
end;

end.
