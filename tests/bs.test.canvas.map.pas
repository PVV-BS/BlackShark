unit bs.test.canvas.map;

{$I BlackSharkCfg.inc}

interface

uses
    Classes
  , bs.basetypes
  , bs.scene
  , bs.renderer
  , bs.test
  , bs.events
  , bs.canvas
  , bs.canvas.map
  , bs.font
  , bs.animation
  , bs.collections
  , bs.gui.buttons
  , bs.thread
  ;

type

  TBSTestCanvasMap = class(TBSTest)
  private
    const
      COUNT_CHARS = 1000;
  private
    Canvas: TBCanvas;
    Canvas2: TBCanvas;
    CharsMap: TCanvasMapChars;
    AniLaw: IBAnimationLinearFloat;
    AniLawObsr: IBAnimationLinearFloatObsrv;
    Directions: TListVec<TVec2f>;
    Velocity: TListVec<BSFloat>;
    LastTime: TTimeCounter;
    procedure OnUpdateValue(const Value: BSFloat);
  public
    constructor Create(ARenderer: TBlackSharkRenderer); override;
    destructor Destroy; override;
    function Run: boolean; override;
    class function TestName: string; override;
  end;

  TBSTest2dMap = class(TBSTest)
  private
    FMap: TCanvasObjectsMap;
    FModels: TStringList;
    AniLaw: IBAnimationLinearFloat;
    AniLawObsr: IBAnimationLinearFloatObsrv;
    LastHolder: PModelHolder;

    Canvas: TBCanvas;
    infoSizeVP: TCanvasText;
    infoPosVP: TCanvasText;
    infoPosCam: TCanvasText;
    infoPosMouse: TCanvasText;
    procedure LoadBackground;
    procedure LoadBook;
    procedure LoadModels;
    procedure OnUpdateValue(const Value: BSFloat);
    procedure UpdateCameraPos(const Value: TVec3f);
    function GetViewPort3dCenter: TVec3f;
    procedure UpdateInfo;
  protected
    procedure OnMouseMove(const AData: BMouseData); override;
    procedure OnMouseWeel(const AData: BMouseData); override;
  public
    constructor Create(ARenderer: TBlackSharkRenderer); override;
    destructor Destroy; override;
    function Run: boolean; override;
    class function TestName: string; override;
  end;

implementation

uses
    SysUtils
  , bs.config
  , bs.align
  , bs.utils
  {$ifdef ultibo}
  , gles20
  {$else}
  , bs.gl.es
  {$endif}
  ;

{ TBSTestCanvasMap }

constructor TBSTestCanvasMap.Create(ARenderer: TBlackSharkRenderer);
begin
  inherited;
  TBTimer.UpdateTimer(LastTime);
  Directions := TListVec<TVec2f>.Create;
  Velocity := TListVec<BSFloat>.Create;
  Canvas := TBCanvas.Create(ARenderer, Self);
  CharsMap := TCanvasMapChars.Create(Canvas, nil);
  AniLaw := CreateAniFloatLinear(NextExecutor);
  AniLawObsr := AniLaw.CreateObserver(GUIThread, OnUpdateValue);
  AniLaw.Loop := true;
  AniLaw.Duration := 10000;
  AniLaw.StartValue := 0.0;
  AniLaw.StopValue := 1.0;
  Canvas2 := TBCanvas.Create(ARenderer, Self);
end;

destructor TBSTestCanvasMap.Destroy;
begin
  if AniLaw.IsRun then
    AniLaw.Stop;
  AniLawObsr := nil;
  AniLaw := nil;
  Velocity.Free;
  Directions.Free;
  Canvas.Free;
  Canvas2.Free;
  inherited;
end;

procedure TBSTestCanvasMap.OnUpdateValue(const Value: BSFloat);
var
  i: int32;
  pos: TVec3f;
  vel: BSFloat;
  dir: TVec2f;
  size_screen_half: TVec2f;
  // sf: BSFloat;
begin
  // exit;
  if LastTime.Counter - TBTimer.CurrentTime.Counter < 16 then
    exit;
  size_screen_half := vec2(Renderer.WindowWidth*0.5, Renderer.WindowHeight*0.5);
  LastTime := TBTimer.CurrentTime;
  for i := 0 to CharsMap.Particles.CountParticle - 1 do
  begin
    pos := CharsMap.Particles.Position[i];
    vel := Velocity.Items[i];
    dir := Directions.Items[i];
    pos := vec3(pos.x + (vel * dir.x), pos.y + (vel * dir.y), 0.0);
    // CharsMap.Particles.Position[i] := pos;
    // pos_abs := CharsMap.Data.AbsolutePosition;
    if (abs(pos.x - size_screen_half.x) > size_screen_half.x) or (abs(pos.y + size_screen_half.y) > size_screen_half.y) then
    begin
      if (abs(pos.x - size_screen_half.x) > size_screen_half.x) then
      begin
        dir.x := -dir.x;
        if pos.x < 0 then
          pos.x := 0.0
        else
          pos.x := Renderer.WindowWidth;
      end else
      begin
        dir.y := -dir.y;
        if pos.y < 0 then
          pos.y := -Renderer.WindowHeight
        else
          pos.y := 0.0;
      end;
      Directions.Items[i] := dir; // vec2(-dir.x, -dir.y);
      // while (abs(pos.x - size_screen_half.x) >= size_screen_half.x) or (abs(pos.y + size_screen_half.y) >= size_screen_half.y) do
      // pos := vec3(pos.x + BSConfig.VoxelSize*(vel * dir.x), pos.y + BSConfig.VoxelSize*(vel * dir.y), 0.0);
    end;
    CharsMap.Particles.Position[i] := pos;
  end;
end;

function TBSTestCanvasMap.Run: boolean;
var
  i: int32;
  ck: int32;
  ki: int32;
  key: PKeyInfo;
  count: int32;
  vec: TVec2f;
  pos: TVec2i;
  vel: BSFloat;
  // s: TString;
begin
  { with TTriangle.Create(Canvas2, nil) do begin
    A := vec2(234, 145);
    B := vec2(455, 243);
    C := vec2(134, 300);
    Color := BS_CL_BLUE;
    Fill := true;
    Build;
    Data.Opacity := 0.3;
    end; }
  CharsMap.Clear;
  Randomize;
  count := 0;
  Canvas.Font.BeginSelectChars;
  try
    ck := Canvas.Font.CountKeys;
    for i := 0 to COUNT_CHARS - 1 do
    begin
      key := nil;
      while key = nil do
      begin
        ki := Random(ck);
        key := Canvas.Font.Key[ki];
        // key := Canvas.Font.KeyByWideChar['d'];
      end;
      vec := VecNormalize(vec2((Random(1000)/1000 - 0.5)/0.5, (Random(1000)/1000 - 0.5)/0.5));
      pos := vec2(Random(Renderer.WindowWidth), Random(Renderer.WindowHeight));
      CharsMap.AddChar(pos.x, pos.y, widechar(key.Code));
      Directions.Add(vec);

      vel := 0;
      while vel = 0 do
        vel := Random(6);

      // vel := vel/100;

      Velocity.Add(vel);
      inc(count);

      // break;
    end;
    { ki := 0;
      for i := 0 to 10 do
      begin
      s := IntToStr(i);
      for ck := 1 to s.Len do
      begin
      key := CharsMap.AddChar(ki, 20, s.CharsUnsafeW(ck));
      inc(ki, round(key.Rect.Width));
      end;
      inc(ki, 5);
      end; }
  finally
    Canvas.Font.EndSelectChars;
  end;
  { Result := CharsMap.AddChar(100, 200, 'A') <> nil;
    CharsMap.AddChar(100, 100, 'b');
    CharsMap.AddChar(50, 50, 'c'); }
  // CharsMap.Build;
  if not AniLaw.IsRun then
    AniLaw.Run;
  Result := Count > 0;
  // CharsMap.Position2d :=  vec2(-CharsMap.Width * 0.5, -CharsMap.Height * 0.5); //vec2(0.0, 0.0);// Canvas.Position2d +
end;

class function TBSTestCanvasMap.TestName: string;
begin
  Result := 'The test Map Chars';
end;

{ TBSTest2dMap }

constructor TBSTest2dMap.Create(ARenderer: TBlackSharkRenderer);
var
  bb: TRoundRect;
begin
  inherited;
  ARenderer.Frustum.OrthogonalProjection := true;
  FMap := TCanvasObjectsMap.Create(Renderer);
  FModels := TStringList.Create;
  AniLaw := CreateAniFloatLinear(NextExecutor);
  AniLawObsr := AniLaw.CreateObserver(OnUpdateValue);
  AniLaw.Loop := true;
  AniLaw.Duration := 10000;
  AniLaw.StartValue := 0.0;
  AniLaw.StopValue := 1.0;

  Canvas := TBCanvas.Create(ARenderer, nil);
  bb := TRoundRect.Create(Canvas, nil);
  bb.Fill := false;
  bb.Color := BS_CL_WHITE;
  bb.Size := vec2(225, 100);
  bb.Layer2d := 20;
  bb.Build;
  bb.Position2d := vec2(10, 10);

  infoSizeVP := TCanvasText.Create(Canvas, bb);
  infoSizeVP.Text := 'Size vp: ';
  infoSizeVP.Position2d := vec2(10, 10);
  infoPosVP := TCanvasText.Create(Canvas, bb);
  infoPosVP.Text := 'Pos vp: ';
  infoPosVP.Position2d := vec2(10, 30);
  infoPosCam := TCanvasText.Create(Canvas, bb);
  infoPosCam.Text := 'Pos cam: ';
  infoPosCam.Position2d := vec2(10, 50);
  infoPosMouse := TCanvasText.Create(Canvas, bb);
  infoPosMouse.Text := 'Pos ms: x=0, y=0';
  infoPosMouse.Position2d := vec2(10, 70);

end;

destructor TBSTest2dMap.Destroy;
begin
  AniLaw := nil;
  AniLawObsr := nil;
  FMap.Free;
  FModels.Free;
  Canvas.Free;
  inherited;
end;

function TBSTest2dMap.GetViewPort3dCenter: TVec3f;
var
  vp2dCenter: TVec2f;
begin
  vp2dCenter := (FMap.ViewPortPosition + FMap.ViewPortSize*0.5)*BSConfig.VoxelSize;
  Result := vec3(vp2dCenter.x, -vp2dCenter.y, Renderer.Frustum.Position.z);
end;

procedure TBSTest2dMap.LoadBackground;
const
  SCALE_MC_PIC = 0.6;
  SCALE_SHIP_PIC = 0.5;
  SCALE_ORNAMENT_PIC = 0.25;
begin
  FMap.DrawPicture('./TestData/StringsMap/background.png', vec2(0.0, 0.0), FMap.ViewPortSize, 1.0);
  LastHolder := FMap.DrawPicture('./TestData/StringsMap/face.png', vec2(0.0, 0.0), FMap.ViewPortSize, 0.8, 1);
  FMap.TextMapper.TextStyle.Wrap := true;
  FMap.TextMapper.TextStyle.Bold := true;
  FMap.TextMapper.TextStyle.Italic := false;
  FMap.TextMapper.TextStyle.Size := 14;
  FMap.TextMapper.TextStyle.BoldWeightX := 0.2;
  FMap.TextMapper.TextStyle.Color := BS_CL_GREEN;
  LastHolder := FMap.DrawText('Alexandre Dumas', RectBS(0, 100.0, FMap.ViewPortSize.x, 0.0), TTextAlign.taCenter, 1);

  LastHolder := FMap.DrawPicture('./TestData/StringsMap/ornament.png', vec2((FMap.ViewPortSize.x - 1161*SCALE_ORNAMENT_PIC)*0.5, LastHolder.Rect.Y + LastHolder.Rect.Height + 15),
    vec2(1161, 186)*SCALE_ORNAMENT_PIC, 0.8, 1);

  FMap.TextMapper.TextStyle.Italic := true;
  FMap.TextMapper.TextStyle.Size := 12;
  FMap.TextMapper.TextStyle.BoldWeightX := 0.1;
  LastHolder := FMap.DrawText('LE COMTE' + sLineBreak + 'DE MONTE-CRISTO', RectBS(0, LastHolder.Rect.Y + LastHolder.Rect.Height + 20.0, FMap.ViewPortSize.x, 0.0), TTextAlign.taCenter, 1);

  LastHolder := FMap.DrawPicture('./TestData/StringsMap/MONTE-CRISTO.png', vec2((FMap.ViewPortSize.x - 140*SCALE_MC_PIC)*0.5, LastHolder.Rect.Y + LastHolder.Rect.Height + 20), vec2(140.0, 156.0)*SCALE_MC_PIC, 0.7, 5);
  LastHolder := FMap.DrawPicture('./TestData/StringsMap/ship.png', vec2((FMap.ViewPortSize.x - 365*SCALE_SHIP_PIC)*0.5, LastHolder.Rect.Y + LastHolder.Rect.Height + 15), vec2(365.0, 250.0)*SCALE_SHIP_PIC, 0.7, 5);
end;

procedure TBSTest2dMap.LoadBook;
type
  TMdTags = (None, Header0, Header1, Header2, Header3, Link, Picture);

var
  pathPicture: string;
  text: string;

  function GetMdTag(const AText: string): TMdTags;
  var
    i: int32;
    c: Char;
    pos0, pos1: int32;
  begin
    Result := None;
    for i := 1 to length(AText) do
    begin
      c := AText[i];
      if c = '#' then
      begin
        text := Copy(AText, 1, i-1);
        Result := Header0;
        if (i + 1 <= length(AText)) and (AText[i+1] = '#') then
        begin
          Result := Header1;
          if (i + 2 <= length(AText)) and (AText[i+2] = '#') then
          begin
            Result := Header2;
            if (i + 3 <= length(AText)) and (AText[i+3] = '#') then
            begin
              Result := Header3;
              text := text + Copy(AText, i + 4, length(AText) - i - 3);
            end else
              text := text + Copy(AText, i + 3, length(AText) - i - 2);
          end else
            text := text + Copy(AText, i + 2, length(AText) - i - 1);

        end else
          text := text + Copy(AText, i + 1, length(AText) - i);

        break;
      end else
      if c = '!' then
      begin
        if (i + 1 <= length(AText)) and (AText[i + 1] = '[') then
        begin
          pos0 := pos('](', AText, i + 1);
          if (pos0 > 0) then
          begin
            pos1 := pos(')', AText, pos0 + 2);
            if pos1 > 0 then
            begin
              pathPicture := Copy(AText, pos0 + 2, pos1 - pos0 - 2);
              exit(Picture);
            end;
          end;
        end;
      end else
      if c = '[' then
      begin // todo: link

      end;
    end;
  end;

const
  HEADER_SIZE: array[0..4] of int32 = (10, 18, 16, 14, 12);
  BOOK_PATH = 'TestData/StringsMap/';

var
  i: int32;
  pos: TVec2d;
  h: BSFloat;
  mdTag: TMdTags;
  str, remainder: string;
  pageCount: int32;
  pageEndPos: BSFloat;
  padding: BSFloat;

  procedure AddPage;
  const
    CORNER_SCALE = 0.28;
  var
    cornerSize: TVec2f;
    cornerSizeScaled: TVec2f;
    cornerSizeDeltaScaled: TVec2f;
  begin
    LastHolder := FMap.DrawPicture('./TestData/StringsMap/background.png', vec2(0.0, pageEndPos + 10), FMap.ViewPortSize, 1.0);
    cornerSize := vec2(350, 362);
    cornerSizeScaled := cornerSize*CORNER_SCALE;
    cornerSizeDeltaScaled := cornerSize - cornerSizeScaled;
    FMap.DrawInstancedPicture('./TestData/StringsMap/Corner.png', vec2(FMap.ViewPortSize.x - cornerSizeScaled.x - 2, pageEndPos + 12), cornerSize, vec3(0.0, 0.0, 180.0), CORNER_SCALE, 1, 10);
    FMap.DrawInstancedPicture('./TestData/StringsMap/Corner.png', vec2(4, pageEndPos + 10 + FMap.ViewPortSize.y - cornerSizeScaled.y - 2), cornerSize, CORNER_SCALE, 1, 10);
    FMap.DrawInstancedPicture('./TestData/StringsMap/Corner.png', vec2(4, pageEndPos + 12), cornerSize, vec3(0.0, 0.0, 90.0), CORNER_SCALE, 1, 10);
    FMap.DrawInstancedPicture('./TestData/StringsMap/Corner.png', vec2(FMap.ViewPortSize.x - cornerSizeScaled.x - 2, pageEndPos + 10 + FMap.ViewPortSize.y - cornerSizeScaled.y - 2), cornerSize, vec3(0.0, 180, 0.0), CORNER_SCALE, 1, 10);
    pageEndPos := LastHolder.Rect.Y + FMap.ViewPortSize.Height;
    pos := vec2(padding, LastHolder.Rect.Y + padding);
    inc(pageCount);
    FMap.TextMapper.TextStyle.Bold := false;
    FMap.TextMapper.TextStyle.Italic := false;
    FMap.TextMapper.TextStyle.Size := HEADER_SIZE[0];
    FMap.DrawText(IntToStr(pageCount), vec2(FMap.ViewPortSize.x * 0.5 - HEADER_SIZE[0], pageEndPos - padding), TTextAlign.taNone, 1);
  end;

begin
  FModels.LoadFromFile(GetFilePath(BOOK_PATH + 'LE COMTE DE MONTE-CRISTO.md'));
  FMap.TextMapper.Trim := false;
  FMap.TextMapper.TextStyle.Bold := false;
  FMap.TextMapper.TextStyle.Italic := false;
  FMap.TextMapper.TextStyle.Size := 12;
  FMap.TextMapper.TextStyle.Wrap := true;
  padding := FMap.ViewPortSize.Width*0.08;
  pageEndPos := FMap.ViewPortSize.Height;
  pageCount := 0;
  AddPage;
  i := 0;
  while i < FModels.Count do
  begin
    str := FModels.Strings[i];
    if str <> '' then
    begin
      mdTag := GetMdTag(str);

      case mdTag of

        None: begin
          FMap.TextMapper.TextStyle.Size := HEADER_SIZE[0];
          remainder := '';
          while str <> '' do
          begin
            LastHolder := FMap.DrawText(str, RectBSd(pos, vec2d(FMap.ViewPortSize.Width - padding*2, 0.0)), TTextAlign.taClient, 1);
            if pos.y + LastHolder.Rect.Height > pageEndPos - padding then
            begin
              h := LastHolder.Rect.Height;
              while (pos.y + h > pageEndPos - padding) and (FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines > 1) do
              begin
                FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines := FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines - 1;
                remainder := FMap.TextMapper.Prototype.SceneTextData.TextLine[FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines] + remainder;
                FMap.TextMapper.Prototype.Build;
                h := FMap.TextMapper.Prototype.Height;
              end;


              if (pos.y + h > pageEndPos - padding) then
              begin
                FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines := 0;
                FMap.Delete(LastHolder);
                AddPage;
                continue;
              end;

              str := FMap.TextMapper.Prototype.SceneTextData.GetTextLines(0, FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines - 1);
              FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.AllowedLines := 0;
              FMap.Delete(LastHolder);
              LastHolder := FMap.DrawText(str, RectBSd(pos, vec2d(FMap.ViewPortSize.Width - padding*2, 0.0)), TTextAlign.taClient, 1);
              str := remainder;
              AddPage;
            end
            else
              break;
          end;
          pos.y := pos.y + LastHolder.Rect.Height + 2;
        end;

        Header0,
        Header1,
        Header2,
        Header3: begin
          FMap.TextMapper.TextStyle.Bold := true;
          FMap.TextMapper.TextStyle.Size := HEADER_SIZE[int32(mdTag)];
          LastHolder := FMap.DrawText(trim(text), RectBSd(pos, vec2d(FMap.ViewPortSize.Width - padding*2, 0.0)), TTextAlign.taCenter, 1);
          pos.y := pos.y + LastHolder.Rect.Height + 2;
          FMap.TextMapper.TextStyle.Bold := false;
        end;

        Link: ;

        Picture: begin
        end;

      end;

    end
    else
      pos.y := pos.y + FMap.TextMapper.Prototype.Font.SizeInPixels + FMap.TextMapper.Prototype.SceneTextData.TxtProcessor.Interligne;

    if pos.y >= pageEndPos - padding then
      AddPage;

    inc(i);
  end;
end;

procedure TBSTest2dMap.LoadModels;
begin
  LoadBackground;
  LoadBook;
  // set camera to center of viewport
  UpdateCameraPos(GetViewPort3dCenter);
  // now we need to update the visible objects to update their MVP matrixes and display visible
  FMap.ViewPortPosition := FMap.ViewPortPosition;
  UpdateInfo;
end;

procedure TBSTest2dMap.OnMouseMove(const AData: BMouseData);
begin
  inherited;
  infoPosMouse.Text :=
    'Pos ms: x=' + intToStr(trunc(AData.X +
      Renderer.Frustum.Position.x*BSConfig.VoxelSizeInv - FMap.ViewPortSize.x*0.5)) +
    ', y=' +intToStr(trunc(AData.Y
      - Renderer.Frustum.Position.y*BSConfig.VoxelSizeInv - FMap.ViewPortSize.y*0.5));
end;

procedure TBSTest2dMap.OnMouseWeel(const AData: BMouseData);
var
  newVpPos2d: TVec2f;
  inScene2dCenter: TVec2f;
  newVpPos3d: TVec3f;
begin
  newVpPos2d := vec2(FMap.ViewPortPosition.x, FMap.ViewPortPosition.y - AData.DeltaWeel div 2);
  inScene2dCenter := (newVpPos2d + FMap.ViewPortSize*0.5)*BSConfig.VoxelSize;
  newVpPos3d := vec3(inScene2dCenter.x, -inScene2dCenter.y, Renderer.Frustum.Position.z);
  // need to change camera position, because when will be changed FMap.ViewPortPosition,
  // frustum/camera must has actual projection matrix for calculate correct MVP
  UpdateCameraPos(newVpPos3d);
  FMap.ViewPortPosition := newVpPos2d;
  UpdateInfo;
end;

procedure TBSTest2dMap.OnUpdateValue(const Value: BSFloat);
begin

end;

function TBSTest2dMap.Run: boolean;
begin
  FMap.ViewPortSize := vec2d(480, 580);
  LoadModels;
  Result := true;
end;

class function TBSTest2dMap.TestName: string;
begin
  Result := 'Canvas 2d map';
end;

procedure TBSTest2dMap.UpdateCameraPos(const Value: TVec3f);
begin
  Renderer.Frustum.Position := Value;
end;

procedure TBSTest2dMap.UpdateInfo;
begin
  infoPosVP.Text := 'Size vp: x=' + intToStr(trunc(FMap.ViewPortSize.x)) + ', y=' +intToStr(trunc(FMap.ViewPortSize.y));
  infoSizeVP.Text := 'Pos vp: x=' + intToStr(trunc(FMap.ViewPortPosition.x)) + ', y=' +intToStr(trunc(FMap.ViewPortPosition.y));
  infoPosCam.Text := 'Pos cam: x=' + intToStr(trunc(Renderer.Frustum.Position.x*BSConfig.VoxelSizeInv)) + ', y=' +intToStr(trunc(Renderer.Frustum.Position.y*BSConfig.VoxelSizeInv));
end;

end.
