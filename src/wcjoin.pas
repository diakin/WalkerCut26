{ WalkerCut26: the list of pieces and the join.

  - TPieceList: pieces (file, start, end) from one or more files; saved as a plain text file,
    one piece a line: start<TAB>end<TAB>file;
  - TBatchJob: one or more runs of ffmpeg one after another with one progress (a join without
    re-encoding is a cut of every piece and then a concat);
  - BuildJoinJob: the runs for a join, fast (stream copy: the pieces must have the same codecs
    and frame size) or exact (one ffmpeg with the concat filter, the pieces brought to one frame
    size, frame rate and sound format). }
unit wcjoin;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, wclang, wcffmpeg;

type
  TPiece = record
    FileName: string;
    StartTime, EndTime: Double;   { seconds }
    Media: TMediaInfo;
  end;

  TPieceList = class
  private
    FItems: array of TPiece;
    function GetCount: Integer;
    function GetItem(Index: Integer): TPiece;
  public
    procedure Add(const Piece: TPiece);
    procedure Replace(Index: Integer; const Piece: TPiece);
    procedure Delete(Index: Integer);
    procedure Exchange(First, Second: Integer);
    procedure Clear;
    function TotalLength: Double;
    procedure SaveToFile(const ListFile: string);
    { Missing: the files of the list that are not found (their pieces are left out);
      a file not found by its path is also looked for next to the list }
    procedure LoadFromFile(const ListFile: string; Missing: TStrings);
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TPiece read GetItem; default;
  end;

  TBatchStep = record
    Args: TStringArray;
    Seconds: Double;              { length of the video this run writes: the weight in the progress }
    Target: string;
    WorkDir: string;              { the current folder of ffmpeg, '' : not set }
    Group: Integer;               { the steps of one file (two passes) }
    Title: string;                { the source file, for the status and the list of failures }
  end;

  TBatchJob = class
  private
    FSteps: array of TBatchStep;
    FCurrent: Integer;
    FJob: TExportJob;
    FState: TExportState;
    FTotal, FDoneBefore: Double;
    FTarget, FTempDir, FErrorText: string;
    FStartTick: QWord;
    FKeepGoing: Boolean;
    FFailures: TStringList;
    procedure StartStep;
    procedure Finish;
    procedure RemoveTemp;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure AddStep(const Args: TStringArray; Seconds: Double; const Target: string;
      const WorkDir: string = ''; Group: Integer = 0; const Title: string = '');
    { Target: the file the user gets (removed if the job fails or is canceled; '' for a batch);
      TempDir: removed with its files at the end, '' if none;
      KeepGoing: a failed file is written to Failures and the next one is taken (a batch) }
    procedure Start(const Target, TempDir: string; KeepGoing: Boolean = False);
    procedure Poll;
    procedure Cancel;
    function Fraction: Double;
    function SecondsLeft: Double;   { -1 if not known yet }
    function Speed: string;
    function StepCount: Integer;
    function CurrentTitle: string;
    property CurrentStep: Integer read FCurrent;
    property Failures: TStringList read FFailures;
    property State: TExportState read FState;
    property ErrorText: string read FErrorText;
    property Target: string read FTarget;
  end;

function PieceLength(const Piece: TPiece): Double;
function MediaFormatText(const Media: TMediaInfo): string;
{ True if the pieces can be joined without re-encoding; Difference: the first piece that differs }
function PiecesCompatible(Pieces: TPieceList; out Difference: string): Boolean;
{ Fills Job with the runs of a join of all the pieces into Target; TempDir gets the files of the
  fast join (made by this function) }
procedure BuildJoinJob(Pieces: TPieceList; const Target: string; const Settings: TExportSettings;
  Job: TBatchJob; out TempDir: string);

{ the video bit rate (kbit/s) that fits Seconds of video with sound into TargetMB megabytes
  (1 MB = 1024 * 1024 bytes; 5 % kept for the container and the error of the rate control, 10 % for
  a video under a minute: on short videos x264 misses the rate more) }
function TargetVideoBitrate(TargetMB: Integer; Seconds: Double; HasAudio: Boolean): Integer;
{ the steps of one encode: Args are made for the CRF; with Settings.TargetMB > 0 they become two
  passes with a bit rate (the log of the passes in WorkDir) }
procedure AddEncodeSteps(Job: TBatchJob; const Args: TStringArray; Seconds: Double;
  const Target: string; const Settings: TExportSettings; HasAudio: Boolean; const WorkDir: string;
  Group: Integer = 0; const Title: string = '');
{ one piece of one file (the Export button) }
procedure BuildExportJob(const Media: TMediaInfo; const Target: string; StartSeconds, LengthSeconds: Double;
  const Settings: TExportSettings; Job: TBatchJob; out TempDir: string);
{ the video files of a folder (not of its subfolders), sorted by name }
procedure FindVideoFiles(const Folder: string; Files: TStrings);
{ every file whole, re-encoded with Settings, into OutFolder as <name>.mp4 }
procedure BuildBatchJob(Sources: array of TMediaInfo; const OutFolder: string;
  const Settings: TExportSettings; Job: TBatchJob; out TempDir: string);
function NewTempDir: string;

implementation

var
  PointFormat: TFormatSettings;

function PieceLength(const Piece: TPiece): Double;
begin
  Result := Piece.EndTime - Piece.StartTime;
  if Result < 0 then
    Result := 0;
end;

function MediaFormatText(const Media: TMediaInfo): string;
begin
  Result := Media.VideoCodec + ' ' + IntToStr(Media.Width) + 'x' + IntToStr(Media.Height);
  if Media.HasAudio then
    Result := Result + ', ' + Media.AudioCodec + ' ' + IntToStr(Media.AudioRate) + ' Hz ' +
      IntToStr(Media.AudioChannels) + ' ch'
  else
    Result := Result + ', ' + Tr(txtNoSound);
end;

function PiecesCompatible(Pieces: TPieceList; out Difference: string): Boolean;
var
  Index: Integer;
  First, Other: TMediaInfo;
begin
  Result := True;
  Difference := '';
  if Pieces.Count < 2 then
    Exit;
  First := Pieces[0].Media;
  for Index := 1 to Pieces.Count - 1 do
  begin
    Other := Pieces[Index].Media;
    if (Other.VideoCodec <> First.VideoCodec) or (Other.Width <> First.Width) or
      (Other.Height <> First.Height) or (Other.HasAudio <> First.HasAudio) or
      (Other.HasAudio and ((Other.AudioCodec <> First.AudioCodec) or
      (Other.AudioRate <> First.AudioRate) or (Other.AudioChannels <> First.AudioChannels))) then
    begin
      Difference := '1: ' + MediaFormatText(First) + LineEnding + IntToStr(Index + 1) + ': ' +
        MediaFormatText(Other);
      Exit(False);
    end;
  end;
end;

{ TPieceList }

function TPieceList.GetCount: Integer;
begin
  Result := Length(FItems);
end;

function TPieceList.GetItem(Index: Integer): TPiece;
begin
  Result := FItems[Index];
end;

procedure TPieceList.Add(const Piece: TPiece);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := Piece;
end;

procedure TPieceList.Replace(Index: Integer; const Piece: TPiece);
begin
  FItems[Index] := Piece;
end;

procedure TPieceList.Delete(Index: Integer);
var
  Shift: Integer;
begin
  for Shift := Index to High(FItems) - 1 do
    FItems[Shift] := FItems[Shift + 1];
  SetLength(FItems, Length(FItems) - 1);
end;

procedure TPieceList.Exchange(First, Second: Integer);
var
  Saved: TPiece;
begin
  Saved := FItems[First];
  FItems[First] := FItems[Second];
  FItems[Second] := Saved;
end;

procedure TPieceList.Clear;
begin
  SetLength(FItems, 0);
end;

function TPieceList.TotalLength: Double;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 0 to High(FItems) do
    Result := Result + PieceLength(FItems[Index]);
end;

procedure TPieceList.SaveToFile(const ListFile: string);
var
  Lines: TStringList;
  Index: Integer;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('# WalkerCut26: список кусков / piece list');
    Lines.Add('# начало<TAB>конец<TAB>файл / start<TAB>end<TAB>file');
    for Index := 0 to High(FItems) do
      Lines.Add(FormatTime(FItems[Index].StartTime) + #9 + FormatTime(FItems[Index].EndTime) + #9 +
        FItems[Index].FileName);
    Lines.WriteBOM := False;
    Lines.SaveToFile(ListFile);
  finally
    Lines.Free;
  end;
end;

procedure TPieceList.LoadFromFile(const ListFile: string; Missing: TStrings);
var
  Lines, Probed: TStringList;
  Index, TabPos, ProbedIndex: Integer;
  Line, StartText, EndText, FileName, Nearby: string;
  Piece: TPiece;
  Info: TMediaInfo;
  Cache: array of TMediaInfo;
begin
  Clear;
  Cache := nil;
  Lines := TStringList.Create;
  Probed := TStringList.Create;
  try
    Lines.LoadFromFile(ListFile);
    for Index := 0 to Lines.Count - 1 do
    begin
      Line := Lines[Index];
      if (Index = 0) and (Copy(Line, 1, 3) = #$EF#$BB#$BF) then
        System.Delete(Line, 1, 3);
      if (Trim(Line) = '') or (Trim(Line)[1] = '#') then
        Continue;
      TabPos := Pos(#9, Line);
      if TabPos = 0 then
        Continue;
      StartText := Copy(Line, 1, TabPos - 1);
      System.Delete(Line, 1, TabPos);
      TabPos := Pos(#9, Line);
      if TabPos = 0 then
        Continue;
      EndText := Copy(Line, 1, TabPos - 1);
      FileName := Trim(Copy(Line, TabPos + 1, MaxInt));
      Piece := Default(TPiece);
      if not ParseTime(StartText, Piece.StartTime) or not ParseTime(EndText, Piece.EndTime) then
        Continue;
      if not FileExists(FileName) then
      begin
        Nearby := ExtractFilePath(ExpandFileName(ListFile)) + ExtractFileName(FileName);
        if FileExists(Nearby) then
          FileName := Nearby
        else
        begin
          if Missing.IndexOf(FileName) < 0 then
            Missing.Add(FileName);
          Continue;
        end;
      end;
      ProbedIndex := Probed.IndexOf(FileName);
      if ProbedIndex >= 0 then
        Info := Cache[ProbedIndex]
      else
      begin
        Info := ProbeMedia(FileName);
        Probed.Add(FileName);
        SetLength(Cache, Length(Cache) + 1);
        Cache[High(Cache)] := Info;
      end;
      if not Info.Valid then
      begin
        if Missing.IndexOf(FileName) < 0 then
          Missing.Add(FileName);
        Continue;
      end;
      if Piece.EndTime > Info.Duration then
        Piece.EndTime := Info.Duration;
      if Piece.EndTime <= Piece.StartTime then
        Continue;
      Piece.FileName := FileName;
      Piece.Media := Info;
      Add(Piece);
    end;
  finally
    Probed.Free;
    Lines.Free;
  end;
end;

{ TBatchJob }

constructor TBatchJob.Create;
begin
  inherited Create;
  FJob := TExportJob.Create;
  FFailures := TStringList.Create;
  FState := esIdle;
end;

destructor TBatchJob.Destroy;
begin
  Cancel;
  FJob.Free;
  FFailures.Free;
  inherited Destroy;
end;

function TBatchJob.CurrentTitle: string;
begin
  Result := '';
  if (FCurrent >= 0) and (FCurrent < Length(FSteps)) then
    Result := FSteps[FCurrent].Title;
end;

procedure TBatchJob.Clear;
begin
  SetLength(FSteps, 0);
  FTotal := 0;
end;

procedure TBatchJob.AddStep(const Args: TStringArray; Seconds: Double; const Target: string;
  const WorkDir: string; Group: Integer; const Title: string);
begin
  SetLength(FSteps, Length(FSteps) + 1);
  FSteps[High(FSteps)].Args := Args;
  FSteps[High(FSteps)].Seconds := Seconds;
  FSteps[High(FSteps)].Target := Target;
  FSteps[High(FSteps)].WorkDir := WorkDir;
  FSteps[High(FSteps)].Group := Group;
  FSteps[High(FSteps)].Title := Title;
  FTotal := FTotal + Seconds;
end;

procedure TBatchJob.StartStep;
begin
  FJob.WorkDir := FSteps[FCurrent].WorkDir;
  FJob.Start(FSteps[FCurrent].Args, FSteps[FCurrent].Seconds, FSteps[FCurrent].Target);
end;

procedure TBatchJob.Finish;
begin
  FState := esDone;
  FCurrent := High(FSteps);
  RemoveTemp;
end;

procedure TBatchJob.Start(const Target, TempDir: string; KeepGoing: Boolean);
begin
  FTarget := Target;
  FTempDir := TempDir;
  FKeepGoing := KeepGoing;
  FFailures.Clear;
  FErrorText := '';
  FCurrent := 0;
  FDoneBefore := 0;
  FStartTick := GetTickCount64;
  if Length(FSteps) = 0 then
  begin
    FState := esDone;
    Exit;
  end;
  FState := esRunning;
  StartStep;
end;

procedure TBatchJob.RemoveTemp;
var
  Found: TSearchRec;
begin
  if (FTempDir = '') or not DirectoryExists(FTempDir) then
    Exit;
  if FindFirst(IncludeTrailingPathDelimiter(FTempDir) + '*', faAnyFile, Found) = 0 then
  try
    repeat
      if (Found.Attr and faDirectory) = 0 then
        DeleteFile(IncludeTrailingPathDelimiter(FTempDir) + Found.Name);
    until FindNext(Found) <> 0;
  finally
    FindClose(Found);
  end;
  RemoveDir(FTempDir);
  FTempDir := '';
end;

procedure TBatchJob.Poll;
var
  FailedGroup: Integer;
begin
  if FState <> esRunning then
    Exit;
  FJob.Poll;
  case FJob.State of
    esDone:
      begin
        FDoneBefore := FDoneBefore + FSteps[FCurrent].Seconds;
        Inc(FCurrent);
        if FCurrent < Length(FSteps) then
          StartStep
        else
          Finish;
      end;
    esFailed:
      begin
        FErrorText := FJob.ErrorText;
        { the unfinished file of this step }
        if (FSteps[FCurrent].Target <> '') and FileExists(FSteps[FCurrent].Target) then
          DeleteFile(FSteps[FCurrent].Target);
        if FKeepGoing then
        begin
          { the file is left out (with its second pass), the next one is taken }
          FFailures.Add(FSteps[FCurrent].Title + ': ' + Trim(Copy(FErrorText, 1, 300)));
          FailedGroup := FSteps[FCurrent].Group;
          while (FCurrent < Length(FSteps)) and (FSteps[FCurrent].Group = FailedGroup) do
          begin
            FDoneBefore := FDoneBefore + FSteps[FCurrent].Seconds;
            Inc(FCurrent);
          end;
          if FCurrent < Length(FSteps) then
            StartStep
          else
            Finish;
          Exit;
        end;
        FState := esFailed;
        RemoveTemp;
        if (FTarget <> '') and FileExists(FTarget) then
          DeleteFile(FTarget);
      end;
  end;
end;

procedure TBatchJob.Cancel;
begin
  if FState <> esRunning then
    Exit;
  FJob.Cancel;
  FState := esCanceled;
  RemoveTemp;
  { an unfinished file is not a video: removed }
  if (FTarget <> '') and FileExists(FTarget) then
    DeleteFile(FTarget);
end;

function TBatchJob.Fraction: Double;
begin
  if FTotal <= 0 then
    Exit(0);
  if FState = esDone then
    Exit(1);
  Result := FDoneBefore;
  if (FState = esRunning) and (FCurrent < Length(FSteps)) then
    Result := Result + FJob.Fraction * FSteps[FCurrent].Seconds;
  Result := Result / FTotal;
  if Result > 1 then
    Result := 1;
end;

function TBatchJob.SecondsLeft: Double;
var
  Spent, Done: Double;
begin
  Result := -1;
  Spent := (GetTickCount64 - FStartTick) / 1000;
  Done := Fraction;
  if (Done < 0.01) or (Spent < 2) then
    Exit;
  Result := Spent / Done - Spent;
end;

function TBatchJob.Speed: string;
begin
  Result := FJob.Speed;
end;

function TBatchJob.StepCount: Integer;
begin
  Result := Length(FSteps);
end;

{ the join }

function NewTempDir: string;
var
  Attempt: Integer;
begin
  for Attempt := 1 to 100 do
  begin
    Result := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'WalkerCut26-' +
      IntToStr(GetProcessID) + '-' + IntToStr(GetTickCount64 mod 1000000) + '-' + IntToStr(Attempt);
    if not DirectoryExists(Result) and ForceDirectories(Result) then
      Exit;
  end;
  raise Exception.Create('Cannot create a temporary folder in ' + GetTempDir(False));
end;

procedure AddCommonStart(Args: TStrings);
begin
  Args.Add('-hide_banner');
  Args.Add('-nostdin');
  Args.Add('-y');
  Args.Add('-loglevel');
  Args.Add('error');
  Args.Add('-nostats');
  Args.Add('-progress');
  Args.Add('pipe:1');
end;

procedure AddFastStart(Args: TStrings; const Target: string);
begin
  if SameText(ExtractFileExt(Target), '.mp4') or SameText(ExtractFileExt(Target), '.mov') then
  begin
    Args.Add('-movflags');
    Args.Add('+faststart');
  end;
end;

{ fast: every piece cut without re-encoding into the temporary folder, then the concat demuxer }
procedure BuildFastJoin(Pieces: TPieceList; const Target: string; const Settings: TExportSettings;
  Job: TBatchJob; const TempDir: string);
var
  Index: Integer;
  PieceFile, ListFile: string;
  ListLines: TStringList;
  Args: TStringList;
begin
  ListLines := TStringList.Create;
  Args := TStringList.Create;
  try
    for Index := 0 to Pieces.Count - 1 do
    begin
      { Matroska takes every codec; the names are plain, so the list needs no quoting rules }
      PieceFile := Format('piece%.3d.mkv', [Index + 1]);
      Job.AddStep(BuildExportArgs(Pieces[Index].FileName, IncludeTrailingPathDelimiter(TempDir) + PieceFile,
        Pieces[Index].StartTime, PieceLength(Pieces[Index]), Settings, Pieces[Index].Media),
        PieceLength(Pieces[Index]), IncludeTrailingPathDelimiter(TempDir) + PieceFile);
      ListLines.Add('file ''' + PieceFile + '''');
    end;
    ListFile := IncludeTrailingPathDelimiter(TempDir) + 'list.txt';
    ListLines.WriteBOM := False;
    ListLines.SaveToFile(ListFile);
    AddCommonStart(Args);
    Args.Add('-f');
    Args.Add('concat');
    Args.Add('-i');
    Args.Add(ListFile);
    Args.Add('-map');
    Args.Add('0');
    Args.Add('-c');
    Args.Add('copy');
    AddFastStart(Args, Target);
    Args.Add(Target);
    { the copy is quick: a small weight in the progress }
    Job.AddStep(Args.ToStringArray, Pieces.TotalLength * 0.2, Target);
  finally
    Args.Free;
    ListLines.Free;
  end;
end;

{ exact: one ffmpeg, every piece an input (-ss and -t before -i), the concat filter }
procedure BuildExactJoin(Pieces: TPieceList; const Target: string; const Settings: TExportSettings;
  Job: TBatchJob; const WorkDir: string);
var
  Index, OutWidth, OutHeight: Integer;
  AnyAudio: Boolean;
  FrameRate: Double;
  Graph, Inputs, FrameSize, RateText: string;
  Args: TStringList;
  First: TMediaInfo;
begin
  First := Pieces[0].Media;
  OutWidth := First.Width;
  OutHeight := First.Height;
  if (Settings.MaxHeight > 0) and (OutHeight > Settings.MaxHeight) and (OutHeight > 0) then
  begin
    { as scale=-2:H of a single piece: the nearest even width }
    OutWidth := Round(OutWidth * Settings.MaxHeight / OutHeight / 2) * 2;
    OutHeight := Settings.MaxHeight;
  end;
  OutWidth := (OutWidth div 2) * 2;
  OutHeight := (OutHeight div 2) * 2;
  if (OutWidth < 2) or (OutHeight < 2) then
  begin
    OutWidth := 1280;
    OutHeight := 720;
  end;
  FrameRate := First.FrameRate;
  if (FrameRate <= 0) or (FrameRate > 240) then
    FrameRate := 25;
  FrameSize := IntToStr(OutWidth) + ':' + IntToStr(OutHeight);
  RateText := FormatFloat('0.###', FrameRate, PointFormat);
  AnyAudio := False;
  for Index := 0 to Pieces.Count - 1 do
    if Pieces[Index].Media.HasAudio then
      AnyAudio := True;

  Args := TStringList.Create;
  try
    AddCommonStart(Args);
    Graph := '';
    Inputs := '';
    for Index := 0 to Pieces.Count - 1 do
    begin
      if Pieces[Index].StartTime > 0 then
      begin
        Args.Add('-ss');
        Args.Add(SecondsArg(Pieces[Index].StartTime));
      end;
      Args.Add('-t');
      Args.Add(SecondsArg(PieceLength(Pieces[Index])));
      Args.Add('-i');
      Args.Add(Pieces[Index].FileName);
      { the same frame size (the picture fitted in, black bars), frame rate and pixel format }
      Graph := Graph + Format('[%d:v:0]scale=%s:force_original_aspect_ratio=decrease,' +
        'pad=%s:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=%s,format=yuv420p,setpts=PTS-STARTPTS[v%d];',
        [Index, FrameSize, FrameSize, RateText, Index]);
      Inputs := Inputs + Format('[v%d]', [Index]);
      if AnyAudio then
      begin
        if Pieces[Index].Media.HasAudio then
          Graph := Graph + Format('[%d:a:0]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,' +
            'asetpts=PTS-STARTPTS[a%d];', [Index, Index])
        else
          { a piece without sound gets silence of its length }
          Graph := Graph + Format('anullsrc=channel_layout=stereo:sample_rate=48000,atrim=duration=%s[a%d];',
            [SecondsArg(PieceLength(Pieces[Index])), Index]);
        Inputs := Inputs + Format('[a%d]', [Index]);
      end;
    end;
    if AnyAudio then
      Graph := Graph + Inputs + Format('concat=n=%d:v=1:a=1[vout][aout]', [Pieces.Count])
    else
      Graph := Graph + Inputs + Format('concat=n=%d:v=1:a=0[vout]', [Pieces.Count]);
    Args.Add('-filter_complex');
    Args.Add(Graph);
    Args.Add('-map');
    Args.Add('[vout]');
    if AnyAudio then
    begin
      Args.Add('-map');
      Args.Add('[aout]');
    end;
    Args.Add('-c:v');
    Args.Add('libx264');
    Args.Add('-preset');
    Args.Add(Settings.Preset);
    Args.Add('-crf');
    Args.Add(IntToStr(Settings.Crf));
    Args.Add('-pix_fmt');
    Args.Add('yuv420p');
    if AnyAudio then
    begin
      Args.Add('-c:a');
      Args.Add('aac');
      Args.Add('-b:a');
      Args.Add('128k');
    end;
    AddFastStart(Args, Target);
    Args.Add(Target);
    AddEncodeSteps(Job, Args.ToStringArray, Pieces.TotalLength, Target, Settings, AnyAudio, WorkDir);
  finally
    Args.Free;
  end;
end;

procedure BuildJoinJob(Pieces: TPieceList; const Target: string; const Settings: TExportSettings;
  Job: TBatchJob; out TempDir: string);
begin
  Job.Clear;
  TempDir := '';
  if Pieces.Count = 0 then
    Exit;
  if Settings.Mode = emFast then
  begin
    TempDir := NewTempDir;
    BuildFastJoin(Pieces, Target, Settings, Job, TempDir);
  end
  else
  begin
    if Settings.TargetMB > 0 then
      TempDir := NewTempDir;
    BuildExactJoin(Pieces, Target, Settings, Job, TempDir);
  end;
end;

{ fitting into a size, the export of a piece, the batch }

function TargetVideoBitrate(TargetMB: Integer; Seconds: Double; HasAudio: Boolean): Integer;
var
  TotalKbit: Double;
begin
  if Seconds < 0.1 then
    Seconds := 0.1;
  if Seconds >= 60 then
    TotalKbit := TargetMB * 1024.0 * 1024.0 * 8 / 1000 * 0.95
  else
    TotalKbit := TargetMB * 1024.0 * 1024.0 * 8 / 1000 * 0.90;
  Result := Trunc(TotalKbit / Seconds);
  if HasAudio then
    Dec(Result, 128);
end;

const
  PassLog = 'walkercut26pass';   { relative: in the WorkDir, a plain name whatever the path }

function TwoPassArgs(const Args: TStringArray; Bitrate, Pass: Integer): TStringArray;
var
  Output: TStringList;
  Index, Last: Integer;
begin
  Output := TStringList.Create;
  try
    Last := High(Args);   { the target }
    Index := 0;
    while Index < Last do
    begin
      if Args[Index] = '-crf' then
      begin
        Output.Add('-b:v');
        Output.Add(IntToStr(Bitrate) + 'k');
        Inc(Index, 2);
        Continue;
      end;
      if (Pass = 1) and (Args[Index] = '-movflags') then
      begin
        Inc(Index, 2);
        Continue;
      end;
      Output.Add(Args[Index]);
      Inc(Index);
    end;
    Output.Add('-pass');
    Output.Add(IntToStr(Pass));
    Output.Add('-passlogfile');
    Output.Add(PassLog);
    if Pass = 1 then
    begin
      { the first pass only measures: nothing is written }
      Output.Add('-f');
      Output.Add('null');
      Output.Add('-');
    end
    else
      Output.Add(Args[Last]);
    Result := Output.ToStringArray;
  finally
    Output.Free;
  end;
end;

procedure AddEncodeSteps(Job: TBatchJob; const Args: TStringArray; Seconds: Double;
  const Target: string; const Settings: TExportSettings; HasAudio: Boolean; const WorkDir: string;
  Group: Integer; const Title: string);
var
  Bitrate: Integer;
begin
  if (Settings.Mode = emFast) or (Settings.TargetMB <= 0) then
  begin
    Job.AddStep(Args, Seconds, Target, WorkDir, Group, Title);
    Exit;
  end;
  Bitrate := TargetVideoBitrate(Settings.TargetMB, Seconds, HasAudio);
  if Bitrate < 32 then
    Bitrate := 32;
  { the first pass is faster (x264 makes it simpler): a smaller weight }
  Job.AddStep(TwoPassArgs(Args, Bitrate, 1), Seconds * 0.6, '', WorkDir, Group, Title);
  Job.AddStep(TwoPassArgs(Args, Bitrate, 2), Seconds, Target, WorkDir, Group, Title);
end;

procedure BuildExportJob(const Media: TMediaInfo; const Target: string; StartSeconds, LengthSeconds: Double;
  const Settings: TExportSettings; Job: TBatchJob; out TempDir: string);
begin
  Job.Clear;
  TempDir := '';
  if (Settings.Mode = emAccurate) and (Settings.TargetMB > 0) then
    TempDir := NewTempDir;
  AddEncodeSteps(Job, BuildExportArgs(Media.FileName, Target, StartSeconds, LengthSeconds, Settings, Media),
    LengthSeconds, Target, Settings, Media.HasAudio, TempDir);
end;

const
  VideoExtensions = ';.mp4;.mkv;.avi;.mov;.wmv;.webm;.flv;.m4v;.mpg;.mpeg;.ts;.mts;.m2ts;.3gp;.vob;.ogv;';

procedure FindVideoFiles(const Folder: string; Files: TStrings);
var
  Found: TSearchRec;
  Names: TStringList;
begin
  Names := TStringList.Create;
  try
    if FindFirst(IncludeTrailingPathDelimiter(Folder) + '*', faAnyFile, Found) = 0 then
    try
      repeat
        if ((Found.Attr and faDirectory) = 0) and
          (Pos(';' + LowerCase(ExtractFileExt(Found.Name)) + ';', VideoExtensions) > 0) then
          Names.Add(IncludeTrailingPathDelimiter(Folder) + Found.Name);
      until FindNext(Found) <> 0;
    finally
      FindClose(Found);
    end;
    Names.Sort;
    Files.AddStrings(Names);
  finally
    Names.Free;
  end;
end;

procedure BuildBatchJob(Sources: array of TMediaInfo; const OutFolder: string;
  const Settings: TExportSettings; Job: TBatchJob; out TempDir: string);
var
  Index, Number: Integer;
  Base, Target: string;
  Planned: TStringList;
  Accurate: TExportSettings;
begin
  Job.Clear;
  Accurate := Settings;
  Accurate.Mode := emAccurate;
  TempDir := '';
  if Accurate.TargetMB > 0 then
    TempDir := NewTempDir;
  Planned := TStringList.Create;
  try
    for Index := 0 to High(Sources) do
    begin
      Base := IncludeTrailingPathDelimiter(OutFolder) + ChangeFileExt(ExtractFileName(Sources[Index].FileName), '');
      Target := Base + '.mp4';
      Number := 2;
      { a.mp4 and a.mkv would both give a.mp4; files already there are kept }
      while FileExists(Target) or (Planned.IndexOf(Target) >= 0) do
      begin
        Target := Base + '_' + IntToStr(Number) + '.mp4';
        Inc(Number);
      end;
      Planned.Add(Target);
      AddEncodeSteps(Job, BuildExportArgs(Sources[Index].FileName, Target, 0, Sources[Index].Duration,
        Accurate, Sources[Index]), Sources[Index].Duration, Target, Accurate, Sources[Index].HasAudio,
        TempDir, Index, ExtractFileName(Sources[Index].FileName));
    end;
  finally
    Planned.Free;
  end;
end;

initialization
  PointFormat := DefaultFormatSettings;
  PointFormat.DecimalSeparator := '.';
  PointFormat.ThousandSeparator := #0;
end.
