{
-- Begin License block --

  Copyright (C) 2019-2022 Pavlov v.v. (PVV)

  "Black Shark Graphics Engine" for Delphi and Lazarus (named
"Library" in the file "License(LGPL).txt" included in this distribution).
The Library is free software.

  Last revised December, 2026

  This file is part of "Black Shark Graphics Engine", and may only be
used, modified, and distributed under the terms of the project license
"License(LGPL).txt". By continuing to use, modify, or distribute this
file you indicate that you have read the license and understand and
accept it fully.

  "Black Shark Graphics Engine" is distributed in the hope that it will be
useful, but WITHOUT ANY WARRANTY; without even the implied
warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

-- End License block --
}

unit bs.tileset;

{$I BlackSharkCfg.inc}

interface

uses
    Classes
  , SysUtils
  , XmlWriter
  , bs.basetypes
  , bs.collections
  , bs.texture
  , bs.canvas
  , bs.canvas.map
  ;

type

  TTileKind = (
    stBaseTerrain,
    stBaseTerrainTransition
  );

  TSideTransition = (
    stRight,
    stBottom
  );

  { Tile info from XML }

  TTileInfo = record
    ID: string;
    Name: string;
    Row, Column: int32;
    Bounds: TRectBSi;
    Pivot: TVec2i;
    AlphaThreshold: int32;
    NonTransparentPixels: int32;
    TileKind: TTileKind;
    TextureArea: PTextureArea;
    FromId: string;
    ToId: string;
    Side: TSideTransition;
  end;

  PTileInfo = ^TTileInfo;

  TTilesByKind = array[TTileKind] of TListVec<PTileInfo>;

  { Tileset collection from XML }

  TTilesetCollection = class
  private
    FName: string;
    FImage: string;
    FWidth, FHeight: int32;
    FFormat: string;
    FColorMode: string;
    FCoordinateOrigin: string;
    FLayout: string;
    FAlphaThreshold: int32;
    FTilesByKind: TTilesByKind;
    FTiles: TListVec<PTileInfo>;
    FTilesByID: THashTable<string, PTileInfo>;
    FTilesByName: THashTable<string, PTileInfo>;
    FTexture: IBlackSharkTexture;
    procedure CalcTileRect(AInfo: PTileInfo; AGridWidth, AGridHeight: int32);
  public
    constructor Create;
    destructor Destroy; override;
    function LoadFromFile(const AFileName: string): boolean;
    function LoadFromStream(AStream: TStream): boolean;
    function LoadFromXML(AXML: TheXmlWriter): boolean;

    function FindTileByID(const AID: string): PTileInfo;
    function FindTileByName(const AName: string): PTileInfo;
    function GetTileByIndex(AIndex: int32): PTileInfo;
    function GetTilesCount: int32;

    property Name: string read FName;
    property Image: string read FImage;
    property Width: int32 read FWidth;
    property Height: int32 read FHeight;
    property Tiles: TListVec<PTileInfo> read FTiles;
    property TilesByKind: TTilesByKind read FTilesByKind;
    property Texture: IBlackSharkTexture read FTexture;
  end;

  { Tileset manager - loads and caches tilesets }

  TTilesetManager = class
  private
    FTilesets: THashTable<string, TTilesetCollection>;
    FTextures: THashTable<string, PTextureArea>;
    function GetTileset(const AName: string): TTilesetCollection;
    function FindTilesetByName(const AName: string): TTilesetCollection;
  public
    constructor Create;
    destructor Destroy; override;
    function LoadTileset(const AFileName: string): TTilesetCollection;
    function GetTexture(const AImageName: string): PTextureArea;
    procedure Clear;

    function GetTilesetsCount: int32;
    property TilesetsCount: int32 read GetTilesetsCount;
  end;

{ Global tileset manager instance }

function TilesetManager: TTilesetManager;

implementation

uses
    bs.log
  ;

var
  FTilesetManager: TTilesetManager;

{ TTilesetCollection }

procedure TTilesetCollection.CalcTileRect(AInfo: PTileInfo; AGridWidth, AGridHeight: int32);
var
  GridX, GridY: int32;
begin
  // Calculate grid position from row/column (1-based)
  GridX := (AInfo.Column - 1) * AGridWidth;
  GridY := (AInfo.Row - 1) * AGridHeight;

  // Set Tile rect relative to grid cell
  AInfo.Bounds.X := GridX + AInfo.Bounds.X;
  AInfo.Bounds.Y := GridY + AInfo.Bounds.Y;
end;

constructor TTilesetCollection.Create;
var
  kind: TTileKind;
begin
  FTiles := TListVec<PTileInfo>.Create(nil);
  FTilesByID := THashTable<string, PTileInfo>.Create(GetHashBlackSharkS, StrCmpBool);
  FTilesByName := THashTable<string, PTileInfo>.Create(GetHashBlackSharkS, StrCmpBool);
  for kind := low(TTileKind) to high(TTileKind) do
  begin
    FTilesByKind[kind] := TListVec<PTileInfo>.Create;
  end;
end;

destructor TTilesetCollection.Destroy;
var
  i: int32;
  info: PTileInfo;
  kind: TTileKind;
begin
  for i := 0 to FTiles.Count - 1 do
  begin
    Dispose(FTiles.Items[i]);
  end;
  for kind := low(TTileKind) to high(TTileKind) do
  begin
    FTilesByKind[kind].Free;
  end;
  FTiles.Free;
  FTilesByID.Free;
  FTilesByName.Free;
  inherited;
end;

function TTilesetCollection.GetTileByIndex(AIndex: int32): PTileInfo;
begin
  if (AIndex < 0) or (AIndex >= FTiles.Count) then
    exit(nil);
  Result := FTiles.Items[AIndex];
end;

function TTilesetCollection.GetTilesCount: int32;
begin
  Result := FTiles.Count;
end;

function TTilesetCollection.LoadFromXML(AXML: TheXmlWriter): boolean;
var
  TileSheet, TilesNode, TileNode, boundsNode, pivotNode, alphaNode: TheXmlNode;
  i: int32;
  PInfo: PTileInfo;
  LayoutParts: TArray<string>;
  textArea: PTextureArea;
  category: string;
begin
  Result := false;

  // Find TileSheet node
  TileSheet := AXML.Root;
  if not Assigned(TileSheet) then
    exit;

  // Read TileSheet attributes
  FName := TileSheet.GetAttribute('name', '');
  FImage := TileSheet.GetAttribute('image', '');
  FWidth := TileSheet.GetAttribute('width', 0);
  FHeight := TileSheet.GetAttribute('height', 0);
  FFormat := TileSheet.GetAttribute('format', '');
  FColorMode := TileSheet.GetAttribute('colorMode', '');
  FCoordinateOrigin := TileSheet.GetAttribute('coordinateOrigin', '');
  FLayout := TileSheet.GetAttribute('layout', '');
  FAlphaThreshold := TileSheet.GetAttribute('alphaThreshold', 10);

  // Pre-load texture
  textArea := BSTextureManager.LoadTexture(ExtractFilePath(AXML.URL) + FImage, false, false);
  if Assigned(textArea) then
    FTexture := textArea.Texture
  else
    raise Exception.Create('File texture not loaded');

  // Find Tiles node
  TilesNode := TileSheet.FindChildNode('Tiles', false);
  if not Assigned(TilesNode) then
  begin
    TilesNode := TileSheet.FindChildNode('tiles', false);
    if not Assigned(TilesNode) then
      exit;
  end;

  // Load all Tiles
  for i := 0 to TilesNode.CountChilds - 1 do
  begin
    TileNode := TilesNode.Childs[i];

    New(PInfo);
    FillChar(PInfo^, SizeOf(TTileInfo), 0);

    PInfo.ID := TileNode.GetAttribute('id', '');
    PInfo.Name := TileNode.GetAttribute('name', '');
    PInfo.Row := TileNode.GetAttribute('row', 1) - 1;
    PInfo.Column := TileNode.GetAttribute('column', 1) - 1;

    // Parse bounds
    boundsNode := TileNode.FindChildNode('bounds', false);
    if Assigned(boundsNode) then
    begin
      PInfo.Bounds.X := boundsNode.GetAttribute('x', 0);
      PInfo.Bounds.Y := boundsNode.GetAttribute('y', 0);
      PInfo.Bounds.Width := boundsNode.GetAttribute('width', 0);
      PInfo.Bounds.Height := boundsNode.GetAttribute('height', 0);
    end else
    begin
      PInfo.Bounds.X := TileNode.GetAttribute('x', 0)+1;
      PInfo.Bounds.Y := TileNode.GetAttribute('y', 0)+1;
      PInfo.Bounds.Width := TileNode.GetAttribute('width', 0)-2;
      PInfo.Bounds.Height := TileNode.GetAttribute('height', 0)-2;
    end;
    PInfo.TextureArea := FTexture.GenFrameUV(PInfo.Bounds.X, FTexture.Picture.Height - PInfo.Bounds.Y - PInfo.Bounds.Height, PInfo.Bounds.Width, PInfo.Bounds.Height);

    category := TileNode.GetAttribute('category', 'base');
    if category = 'base' then
    begin
      PInfo.TileKind := TTileKind.stBaseTerrain;
    end else
    if category = 'transition' then
    begin
      PInfo.TileKind := TTileKind.stBaseTerrainTransition;
      PInfo.FromId := TileNode.GetAttribute('fromId', '');
      PInfo.ToId := TileNode.GetAttribute('toId', '');
    end;

    // Parse pivot
    pivotNode := TileNode.FindChildNode('pivot', false);
    if Assigned(pivotNode) then
    begin
      PInfo.Pivot.X := pivotNode.GetAttribute('x', 0);
      PInfo.Pivot.Y := pivotNode.GetAttribute('y', 0);
    end;

    // Parse alpha info
    alphaNode := TileNode.FindChildNode('alphaInfo', false);
    if Assigned(alphaNode) then
    begin
      PInfo.AlphaThreshold := alphaNode.GetAttribute('threshold', 10);
      PInfo.NonTransparentPixels := alphaNode.GetAttribute('nonTransparentPixels', 0);
    end;

    // Calculate absolute bounds in texture
    //CalcTileRect(PInfo, GridWidth, GridHeight);

    // Add to collections
    FTilesByKind[PInfo.TileKind].Add(PInfo);
    FTiles.Add(PInfo);
    FTilesByID.Items[PInfo.ID] := PInfo;
    FTilesByName.Items[PInfo.Name] := PInfo;
  end;

  Result := true;
end;

function TTilesetCollection.LoadFromFile(const AFileName: string): boolean;
var
  XML: TheXmlWriter;
begin
  XML := TheXmlWriter.Create(AFileName, true);
  try
    Result := LoadFromXML(XML);
  finally
    XML.Free;
  end;
end;

function TTilesetCollection.LoadFromStream(AStream: TStream): boolean;
var
  XML: TheXmlWriter;
begin
  XML := TheXmlWriter.Create('', false);
  try
    XML.LoadFromStream(AStream);
    Result := LoadFromXML(XML);
  finally
    XML.Free;
  end;
end;

function TTilesetCollection.FindTileByID(const AID: string): PTileInfo;
begin
  FTilesByID.Find(AID, Result);
end;

function TTilesetCollection.FindTileByName(const AName: string): PTileInfo;
begin
  FTilesByName.Find(AName, Result);
end;

{ TTilesetManager }

constructor TTilesetManager.Create;
begin
  FTilesets := THashTable<string, TTilesetCollection>.Create(GetHashBlackSharkS, StrCmpBool);
  FTextures := THashTable<string, PTextureArea>.Create(GetHashBlackSharkS, StrCmpBool);
end;

destructor TTilesetManager.Destroy;
var
  bucket: THashTable<string, TTilesetCollection>.TBucket;
begin
  if FTilesets.GetFirst(bucket) then
    repeat
      bucket.Value.Free;
    until not FTilesets.GetNext(bucket);
  FTilesets.Free;
  FTextures.Free;
  inherited;
end;

function TTilesetManager.GetTileset(const AName: string): TTilesetCollection;
begin
  FTilesets.Find(AName, Result);
end;

function TTilesetManager.FindTilesetByName(const AName: string): TTilesetCollection;
begin
  FTilesets.Find(AName, Result);
end;

function TTilesetManager.GetTilesetsCount: int32;
var
  Bucket: THashTable<string, TTilesetCollection>.TBucket;
  C: int32;
begin
  C := 0;
  if FTilesets.GetFirst(Bucket) then
    repeat
      inc(C);
    until not FTilesets.GetNext(Bucket);
  Result := C;
end;

function TTilesetManager.GetTexture(const AImageName: string): PTextureArea;
begin
  if not FTextures.Find(AImageName, Result) then
  begin
    Result := BSTextureManager.LoadTexture(AImageName, false, false);
    if Assigned(Result) then
      FTextures.Items[AImageName] := Result;
  end;
end;

function TTilesetManager.LoadTileset(const AFileName: string): TTilesetCollection;
var
  fn: string;
  BaseName: string;
  Tileset: TTilesetCollection;
begin
  fn := AFileName.Replace({$ifdef MSWINDOWS} '/' {$ELSE} '\' {$ENDIF}, PathDelim);
  // Extract base name without extension
  BaseName := ChangeFileExt(ExtractFileName(fn), '');

  // Check if already loaded
  if FTilesets.Find(BaseName, Result) then
    exit(Result);

  Tileset := TTilesetCollection.Create;
  if Tileset.LoadFromFile(fn) then
  begin
    FTilesets.Items[BaseName] := Tileset;
    Result := Tileset;
  end
  else
  begin
    Tileset.Free;
    Result := nil;
  end;
end;

procedure TTilesetManager.Clear;
var
  bucket: THashTable<string, TTilesetCollection>.TBucket;
begin
  if FTilesets.GetFirst(bucket) then
    repeat
      bucket.Value.Free;
    until not FTilesets.GetNext(bucket);
  FTilesets.Clear();

  FTextures.Clear();
end;

function TilesetManager: TTilesetManager;
begin
  if not Assigned(FTilesetManager) then
    FTilesetManager := TTilesetManager.Create;
  Result := FTilesetManager;
end;

initialization

finalization
  FTilesetManager.Free;

end.
