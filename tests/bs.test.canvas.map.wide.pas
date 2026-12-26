unit bs.test.canvas.map.wide;

{$I BlackSharkCfg.inc}

interface

uses
    Classes
  , SysUtils
  , bs.basetypes
  , bs.scene
  , bs.renderer
  , bs.test
  , bs.events
  , bs.canvas
  , bs.canvas.map
  , bs.texture
  , bs.font
  , bs.animation
  , bs.collections
  , bs.gui.buttons
  , bs.thread
  , bs.tileset
  ;

type

  TBSTest2dMapWide = class(TBSTest)
  const
    TILES_X = 100;
    TILES_Y = 100;
  private
    Map: TCanvasObjectsMap;
    Tileset: TTilesetCollection;

    ViewPortAnimRotate: IBAnimationLinearFloat;
    ViewPortAnimRotateObserver: IBAnimationLinearFloatObsrv;
    ViewPortAnimMove: IBAnimationLinearFloat;
    ViewPortAnimMoveObserver: IBAnimationLinearFloatObsrv;
    ViewPortMoveDir: TVec2f;

    Hero: TGraphicObject;
    Canvas: TBCanvas;
    infoSizeVP: TCanvasText;
    infoPosVP: TCanvasText;
    infoPosHero: TCanvasText;
    infoPosMouse: TCanvasText;
    infoVisibleTiles: TCanvasText;

    procedure CreateHero;
    procedure Load;
    procedure LoadMap(const AFileName: string);
//    procedure GenerateTerrain;
//    procedure GenerateSimplest;
    procedure DoSetRenderViewPortPos(ASpeed: BSFloat);
    procedure UpdateInfoVP;
    function GetHeroPos2d: TVec2f;
  protected
    procedure OnResizeViewport({%H-}const Data: BResizeEventData); override;
    procedure OnKeyDown({%H-}const Data: BKeyData); override;
    procedure OnKeyUp({%H-}const Data: BKeyData); override;
    procedure OnMouseMove(const AData: BMouseData); override;
    procedure OnRotateViewPort(const AValue: BSFloat); virtual;
    procedure OnMoveViewPort(const AValue: BSFloat); virtual;
  public
    constructor Create(ARenderer: TBlackSharkRenderer); override;
    destructor Destroy; override;
    function Run: boolean; override;
    class function TestName: string; override;
  end;

implementation

uses
    bs.math
  , bs.config
  , bs.scene.objects
  , XmlWriter
  ;

{ TBSTest2dMapWide }

constructor TBSTest2dMapWide.Create(ARenderer: TBlackSharkRenderer);
var
  bb: TRoundRect;
begin
  inherited;
  ARenderer.Frustum.OrthogonalProjection := true;
  Canvas := TBCanvas.Create(ARenderer, nil);
  bb := TRoundRect.Create(Canvas, nil);
  bb.Fill := true;
  bb.Color := BS_CL_DARK;
  bb.Size := vec2(225, 120);
  bb.Layer2d := 20;
  bb.Build;
  bb.Position2d := vec2(10, 10);

  bb := TRoundRect.Create(Canvas, bb);
  bb.Fill := false;
  bb.Color := BS_CL_WHITE;
  bb.Size := vec2(225, 120);
  bb.Layer2d := 20;
  bb.Build;
  //bb.Position2d := vec2(0, 0);

  infoSizeVP := TCanvasText.Create(Canvas, bb);
  infoSizeVP.Text := 'Size vp: x=0, y=0';
  infoSizeVP.Position2d := vec2(10, 10);
  infoPosVP := TCanvasText.Create(Canvas, bb);
  infoPosVP.Text := 'Pos vp: x=0, y=0';
  infoPosVP.Position2d := vec2(10, 30);
  infoPosHero := TCanvasText.Create(Canvas, bb);
  infoPosHero.Text := 'Pos hero: x=0, y=0';
  infoPosHero.Position2d := vec2(10, 50);
  infoPosMouse := TCanvasText.Create(Canvas, bb);
  infoPosMouse.Text := 'Pos ms: x=0, y=0';
  infoPosMouse.Position2d := vec2(10, 70);
  infoVisibleTiles := TCanvasText.Create(Canvas, bb);
  infoVisibleTiles.Text := 'Visible tiles: 0';
  infoVisibleTiles.Position2d := vec2(10, 90);


  Map := TCanvasObjectsMap.Create(Renderer);

  ViewPortAnimRotate := CreateAniFloatLinear;
  ViewPortAnimRotate.Duration := 5000;
  ViewPortAnimRotate.Loop := true;
  { for max FPS }
  ViewPortAnimRotate.IntervalUpdate := 0;
  ViewPortAnimRotateObserver := CreateAniFloatLivearObsrv(ViewPortAnimRotate, OnRotateViewPort);

  ViewPortAnimMove := CreateAniFloatLinear;
  ViewPortAnimMove.Duration := 5000;
  ViewPortAnimMove.Loop := true;
  { for max FPS }
  ViewPortAnimMove.IntervalUpdate := 0;
  ViewPortAnimMoveObserver := CreateAniFloatLivearObsrv(ViewPortAnimMove, OnMoveViewPort);

  ViewPortMoveDir := vec2(0, -1);
  Map.ViewPortPadding := vec2(168*2, 168*2);

  //Map.Canvas.RootObject.AngleX := 30;
  //Map.Canvas.RootObject.Position := vec3(0, 0, -1.0);
end;

procedure TBSTest2dMapWide.CreateHero;
var
  trapeze: TTrapeze;
begin
  Hero := TColoredVertexes.Create(nil, nil, Renderer.Scene);

  trapeze := TTrapeze.Create(Map.Canvas, nil);
  trapeze.LowerBase := 50;
  trapeze.UpperBase := 120;
  trapeze.HeightBwBases := 100;
  trapeze.Fill := true;
  trapeze.Color := BS_CL_WHITE;
  trapeze.Data.Opacity := 0.5;
  trapeze.Layer2d := 50;
  trapeze.Build;
  trapeze.Position2d := (Renderer.ScreenSize - vec2(trapeze.Width, trapeze.Height)) * 0.5;

  Hero.Shader := trapeze.Data.Shader;
  Hero.Mesh.Assign(trapeze.Data.Mesh);
  Hero.Mesh.TransformScale(vec3(trapeze.Data.ServiceScale, trapeze.Data.ServiceScale, trapeze.Data.ServiceScale));
  Hero.ChangedMesh;
  Hero.Color := BS_CL_WHITE;
  Hero.Opacity := 0.5;
  //Hero.Position := trapeze.Data.AbsolutePosition;
  trapeze.Free;
end;

destructor TBSTest2dMapWide.Destroy;
begin
  Map.Free;
  Hero.Free;
  Canvas.Free;
  inherited;
end;

procedure TBSTest2dMapWide.DoSetRenderViewPortPos(ASpeed: BSFloat);
var
  delta: TVec2f;
  newPos: TVec3f;
begin
  delta := ViewPortMoveDir * ViewPortAnimMove.StartValue * ASpeed;
  Map.ViewPortPosition := Map.ViewPortPosition + delta;
  newPos := Hero.Position + vec3(delta.x*bs.config.BSConfig.VoxelSize, -delta.y*bs.config.BSConfig.VoxelSize, Hero.Position.z);
  Renderer.Frustum.Position := vec3(newPos.x, newPos.y, Renderer.Frustum.Position.z);
  Hero.Position := vec3(newPos.x, newPos.y, Hero.Position.z);
  UpdateInfoVP;
end;

//procedure TBSTest2dMapWide.GenerateSimplest;
//var
//  x,y: int32;
//  tileCount: int32;
//  tile: PTileInfo;
//begin
//  tileCount := Tileset.GetTilesCount;
//  for y := 0 to TILES_Y - 1 do
//  begin
//    for x := 0 to TILES_X - 1 do
//    begin
//      tile := Tileset.GetTileByIndex(random(tileCount));
//      Map.DrawInstancedPicture(tile.TextureArea, vec2(x*126, y*126), tile.Bounds.Size, 1.0, 0);
//    end;
//  end;
//end;
//
//procedure TBSTest2dMapWide.GenerateTerrain;
//type
//  TArea = record
//    x, y, w, h: int32;
//    tile: PTileInfo;
//  end;
//const
//  MAX_SIZE_AREA = 4;
//  MIN_SIZE_AREA = 4;
//  MAX_COUNT_AREAS = 15;
//  MIN_COUNT_AREAS = 10;
//  EMPTY_AREA: TArea = (
//    x:0; y: 0; w: 0; h: 0; tile: nil;
//  );
//var
//  tilesMap: array of TArea;
//  i, index: Integer;
//  countArea, countAreas: int32;
//  listAreas: TListVec<int32>;
//
//function GetNearest(var AX, AY: int32): boolean;
//var
//  x,y,xy, _ax, _ay, max_x, max_y: int32;
//begin
//  _ax := AX;
//  _ay := AY;
//  max_x := MAX_SIZE_AREA;
//  max_y := MAX_SIZE_AREA;
//  while true do
//  begin
//    for y := _ay downto _ay - max_y do
//    begin
//      if y < 0 then
//        break;
//      for x := _ax downto _ax - max_x do
//      begin
//        if x < 0 then
//          break;
//        xy := y*TILES_Y + x;
//        if Assigned(tilesMap[xy].tile) then
//        begin
//          AX := x; AY := y;
//          Exit(True);
//        end;
//      end;
//    end;
//
//    _ax := _ax - max_x;
//    if _ax < 0 then
//    begin
//      _ay := _ay - max_y;
//      _ax := TILES_X - 1;
//      if _ay < 0 then
//        exit(false);
//    end;
//    max_x := 1;
//
//  end;
//
//  Result := false;
//end;
//
//var
//  x, xx, y, yy, w, h, xy, _x, _y: int32;
//  tile: TArea;
//  ptile: PTileInfo;
//  ok: boolean;
//begin
//  SetLength(tilesMap, TILES_Y*TILES_X);
//  for i := 0 to length(tilesMap) - 1 do
//    tilesMap[i] := EMPTY_AREA;
//  countAreas := max(MIN_COUNT_AREAS, random(MAX_COUNT_AREAS));
//  countArea := 0;
//  listAreas := TListVec<int32>.Create;
//  Randomize;
//  while countArea < countAreas do
//  begin
//    y := random(TILES_Y);
//    x := random(TILES_Y);
//    index := x*y;
//
//    if Assigned(tilesMap[index].tile) then
//      continue;
//
//    w := MIN_SIZE_AREA + Random(MAX_SIZE_AREA - MIN_SIZE_AREA);
//    h := MIN_SIZE_AREA + Random(MAX_SIZE_AREA - MIN_SIZE_AREA);
//    ok := true;
//    for yy := y - 2 to y + 2 - 1 do
//    begin
//      if (yy >= TILES_Y) then
//        break;
//
//      if (yy < 0) then
//        continue;
//
//      for xx := x - 2 to x + 2 - 1 do
//      begin
//        if (xx >= TILES_X) then
//          break;
//
//        if (xx < 0) then
//          continue;
//
//        if Assigned(tilesMap[yy*TILES_X + xx].tile) then
//        begin
//          ok := false;
//          break;
//        end;
//      end;
//    end;
//
//    if not ok then
//      continue;
//
//    tilesMap[index].w := w;
//    tilesMap[index].h := h;
//    tilesMap[index].x := x;
//    tilesMap[index].y := y;
//    tilesMap[index].tile := Tileset.TilesByKind[stBaseTerrain].Items[random(Tileset.TilesByKind[stBaseTerrain].Count)];
//
//    inc(countArea);
//    listAreas.Add(index);
//  end;
//
////  for i := 0 to listAreas.Count - 1 do
////  begin
////    index := listAreas.Items[i];
////    tile := tilesMap[index];
////    for yy := tile.y - tile.h div 2 to tile.y + tile.h div 2 - 1 do
////    begin
////      if (yy < 0) then
////        continue;
////
////      if (yy >= TILES_Y) then
////        break;
////
////      for xx := tile.x - tile.w div 2 to tile.x + tile.w div 2 - 1 do
////      begin
////        if (xx >= TILES_X) then
////          break;
////        xy := yy*TILES_Y + xx;
////        if (xx < 0) or (tilesMap[xy].tile = tile.tile) then
////          continue;
////
////        tilesMap[xy].tile := tile.tile;
////      end;
////    end;
////  end;
//
//  y := TILES_Y - 1;
//  x := TILES_X - 1;
//  while y >= 0 do
//  begin
//    while x >=0 do
//    begin
//      //xy := y*TILES_Y + x;
//      _x := x; _y := y;
//      if not GetNearest(_x, _y) then
//      begin
//        y := -1;
//        break;
//      end;
//      ptile := tilesMap[TILES_Y*_y + _x].tile;
//      yy := y;
//      while y <> _y do
//      begin
//        xx := x;
//        while (x <> _x) and (x >= 0) do
//        begin
//          tilesMap[TILES_Y*y + x].tile := ptile;
//          dec(x);
//        end;
//        x := xx;
//        dec(y);
//      end;
//      y := yy;
//      x := _x - 1;
//    end;
//    x := TILES_X - 1;
//    dec(y);
//  end;
//
//  for y := 0 to TILES_Y - 1 do
//  begin
//    for x := 0 to TILES_X - 1 do
//    begin
//      xy := y*TILES_Y + x;
//      if Assigned(tilesMap[xy].tile) then
//      begin
//        if x mod 2 = 0 then
//          Map.DrawInstancedPicture(tilesMap[xy].tile.TextureArea, vec2(x*124, y*124), tilesMap[xy].tile.Bounds.Size, 1.0, 0)
//        else
//          Map.DrawInstancedPicture(tilesMap[xy].tile.TextureArea, vec2(x*124, y*124), tilesMap[xy].tile.Bounds.Size, vec3(0.0, 180.0, 0.0), 1.0, 0);
//      end else
//      begin
//        //raise Exception.Create('Error Message');
//      end;
//
//
//    end;
//  end;
//  listAreas.Free;
//end;

function TBSTest2dMapWide.GetHeroPos2d: TVec2f;
begin
  Result := Renderer.ScenePositionToAbsolute2d(Hero.Position);
  Result.y := -Result.y;
end;

procedure TBSTest2dMapWide.Load;
const
  FILE_TILES_SET = 'terrain_corner_atlas.xml';
var
  BasePath: string;
begin
  CreateHero;

  // Load terrain tileset
  BasePath := './TestData/CanvasWideMap/';

  // Try to load the tileset XML
  Tileset := TilesetManager.LoadTileset(BasePath + FILE_TILES_SET);
  if not Assigned(Tileset) then
  begin
    WriteLn('Failed to load tileset: ' + BasePath + FILE_TILES_SET);
    exit;
  end;

//  GenerateTerrain;
//  GenerateSimplest;
  LoadMap(BasePath + 'terrain_natural_map_200x200.xml');
  // make reload visibility
  Map.ViewPortSize := Renderer.ScreenSize;
  Map.ViewPortPosition := GetHeroPos2d - Map.ViewPortSize*0.5;
end;

procedure TBSTest2dMapWide.LoadMap(const AFileName: string);
var
  x, y: int32;
  xml: TheXmlWriter;
  row: TheXmlNode;
  tileXml: TheXmlNode;
  //cellsData: string;
  //cells: TArray<string>;
  cell: string;
  tile: PTileInfo;
  rotY, rotZ: int32;
begin
  xml := TheXmlWriter.Create(AFileName.Replace({$ifdef MSWINDOWS} '/' {$ELSE} '\' {$ENDIF}, PathDelim), true);
  try
    for y := 0 to xml.Root.CountChilds - 1 do
    begin
      row := xml.Root.Childs[y];
      for x := 0 to row.CountChilds - 1 do
      begin
        tileXml := row.Childs[x];
        cell := tileXml.GetAttribute('id', '');
        rotY := tileXml.GetAttribute('rotationY', 0);
        rotZ := tileXml.GetAttribute('rotationZ', 0);
        tile := Tileset.FindTileByID(cell);
        Map.DrawInstancedPicture(tile.TextureArea, vec2(x*126, y*126), tile.Bounds.Size, vec3(0.0, rotY, rotZ), 1.0, 0);
      end;
//      cellsData := string(row.StrData);
//      cells := cellsData.Split([' ']);
//      for x := 0 to Length(cells) - 1 do
//      begin
//        tile := Tileset.FindTileByID(cells[x]);
//        Map.DrawInstancedPicture(tile.TextureArea, vec2(x*126, y*126), tile.Bounds.Size, 1.0, 0);
//      end;
    end;

  finally
    xml.Free;
  end;
end;

procedure TBSTest2dMapWide.OnKeyDown(const Data: BKeyData);
begin
  inherited;
  if not ViewPortAnimRotate.IsRun then
  begin
    if Data.Key = 37 then
    begin
      ViewPortAnimRotate.StartValue := 360 + Hero.Angle.z;
      ViewPortAnimRotate.StopValue := Hero.Angle.z;
      ViewPortAnimRotate.Run;
    end else
    if Data.Key = 39 then
    begin
      ViewPortAnimRotate.StartValue := Hero.Angle.z;
      ViewPortAnimRotate.StopValue := 360 + ViewPortAnimRotate.StartValue;
      ViewPortAnimRotate.Run;
    end;
  end;
  if not ViewPortAnimMove.IsRun then
  begin
    if Data.Key in [38] then // forward
    begin
      ViewPortAnimMove.StartValue := 1.0;
      ViewPortAnimMove.StopValue := 0;
      ViewPortAnimMove.Run;
    end else
    if Data.Key in [40] then // backward
    begin
      ViewPortAnimMove.StartValue := -1.0;
      ViewPortAnimMove.StopValue := 0;
      ViewPortAnimMove.Run;
    end;
  end;
end;

procedure TBSTest2dMapWide.OnKeyUp(const Data: BKeyData);
begin
  inherited;
  if (Data.Key in [37, 39]) and ViewPortAnimRotate.IsRun then
    ViewPortAnimRotate.Stop;
  if (Data.Key in [38, 40]) and ViewPortAnimMove.IsRun then
    ViewPortAnimMove.Stop;
end;

procedure TBSTest2dMapWide.OnMouseMove(const AData: BMouseData);
begin
  inherited;
  infoPosMouse.Text :=
    'Pos ms: x=' + intToStr(trunc(AData.X +
      Renderer.Frustum.Position.x*BSConfig.VoxelSizeInv - Map.ViewPortSize.x*0.5)) +
    ', y=' +intToStr(trunc(AData.Y
      - Renderer.Frustum.Position.y*BSConfig.VoxelSizeInv - Map.ViewPortSize.y*0.5));
end;

procedure TBSTest2dMapWide.OnMoveViewPort(const AValue: BSFloat);
const
  SPEED = 10;
begin
  DoSetRenderViewPortPos(SPEED);
end;

procedure TBSTest2dMapWide.OnResizeViewport(const Data: BResizeEventData);
var
  newSizeVP: TVec2d;
begin
  inherited;
  newSizeVP := vec2d(Renderer.WindowWidth, Renderer.WindowHeight);
  Map.ViewPortSize := newSizeVP;
  Map.ViewPortPosition := GetHeroPos2d - Map.ViewPortSize*0.5;
  UpdateInfoVP;
end;

procedure TBSTest2dMapWide.OnRotateViewPort(const AValue: BSFloat);
begin
  Hero.Angle := vec3(0.0, 0.0, AValue);
  ViewPortMoveDir := vec2(BS_Sin(Hero.Angle.z), -BS_Cos(Hero.Angle.z));
end;

function TBSTest2dMapWide.Run: boolean;
begin
  Result := true;
  Load;
  UpdateInfoVP;
end;

class function TBSTest2dMapWide.TestName: string;
begin
  Result := 'Canvas 2d wide map';
end;

procedure TBSTest2dMapWide.UpdateInfoVP;
var
  pos: TVec2f;
begin
  infoPosVP.Text := 'Pos VP: x=' + intToStr(trunc(Map.ViewPortPosition.x)) + ', y=' +intToStr(trunc(Map.ViewPortPosition.y));
  infoSizeVP.Text := 'Size VP: x=' + intToStr(trunc(Map.ViewPortSize.x)) + ', y=' +intToStr(trunc(Map.ViewPortSize.y));
  pos := GetHeroPos2d;
  infoPosHero.Text := 'Pos Hero: x=' + intToStr(trunc(pos.x)) + ', y=' +intToStr(trunc(pos.y));
  infoVisibleTiles.Text := 'Visible tiles: ' + IntToStr(Map.CountShowed);
end;

end.
