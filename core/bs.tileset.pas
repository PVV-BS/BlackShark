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

  { Sprite info from XML }

  TSpriteInfo = record
    ID: string;
    Name: string;
    Row, Column: int32;
    Bounds: TRectBSi;
    Pivot: TVec2i;
    AlphaThreshold: int32;
    NonTransparentPixels: int32;
    TextureArea: PTextureArea;
  end;

  PSpriteInfo = ^TSpriteInfo;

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
    FSprites: TListVec<PSpriteInfo>;
    FSpritesByID: THashTable<string, PSpriteInfo>;
    FSpritesByName: THashTable<string, PSpriteInfo>;
    FTexture: IBlackSharkTexture;
    procedure LoadSpritesFromXML(ASprites: TheXmlNode);
    procedure CalcSpriteRect(AInfo: PSpriteInfo; AGridWidth, AGridHeight: int32);
  public
    constructor Create;
    destructor Destroy; override;
    function LoadFromFile(const AFileName: string): boolean;
    function LoadFromStream(AStream: TStream): boolean;
    function LoadFromXML(AXML: TheXmlWriter): boolean;

    function FindSpriteByID(const AID: string): PSpriteInfo;
    function FindSpriteByName(const AName: string): PSpriteInfo;
    function GetSpriteByIndex(AIndex: int32): PSpriteInfo;
    function GetSpritesCount: int32;

    property Name: string read FName;
    property Image: string read FImage;
    property Width: int32 read FWidth;
    property Height: int32 read FHeight;
    property Sprites: TListVec<PSpriteInfo> read FSprites;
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

procedure TTilesetCollection.CalcSpriteRect(AInfo: PSpriteInfo; AGridWidth, AGridHeight: int32);
var
  GridX, GridY: int32;
begin
  // Calculate grid position from row/column (1-based)
  GridX := (AInfo.Column - 1) * AGridWidth;
  GridY := (AInfo.Row - 1) * AGridHeight;

  // Set sprite rect relative to grid cell
  AInfo.Bounds.X := GridX + AInfo.Bounds.X;
  AInfo.Bounds.Y := GridY + AInfo.Bounds.Y;
end;

constructor TTilesetCollection.Create;
begin
  FSprites := TListVec<PSpriteInfo>.Create(nil);
  FSpritesByID := THashTable<string, PSpriteInfo>.Create(GetHashBlackSharkS, StrCmpBool);
  FSpritesByName := THashTable<string, PSpriteInfo>.Create(GetHashBlackSharkS, StrCmpBool);
end;

destructor TTilesetCollection.Destroy;
var
  i: int32;
  PInfo: PSpriteInfo;
begin
  for i := 0 to FSprites.Count - 1 do
  begin
    PInfo := FSprites.Items[i];
    if Assigned(PInfo) then
      Dispose(PInfo);
  end;
  FSprites.Free;
  FSpritesByID.Free;
  FSpritesByName.Free;
  inherited;
end;

function TTilesetCollection.GetSpriteByIndex(AIndex: int32): PSpriteInfo;
begin
  if (AIndex < 0) or (AIndex >= FSprites.Count) then
    exit(nil);
  Result := FSprites.Items[AIndex];
end;

function TTilesetCollection.GetSpritesCount: int32;
begin
  Result := FSprites.Count;
end;

function TTilesetCollection.LoadFromXML(AXML: TheXmlWriter): boolean;
var
  spriteSheet, spritesNode, spriteNode, boundsNode, pivotNode, alphaNode: TheXmlNode;
  i: int32;
  PInfo: PSpriteInfo;
  GridWidth, GridHeight: int32;
  LayoutParts: TArray<string>;
  Columns, Rows: int32;
  textArea: PTextureArea;
begin
  Result := false;

  // Find spriteSheet node
  spriteSheet := AXML.Root;
  if not Assigned(spriteSheet) or (spriteSheet.Name <> 'spriteSheet') then
    exit;

  // Read spriteSheet attributes
  FName := spriteSheet.GetAttribute('name', '');
  FImage := spriteSheet.GetAttribute('image', '');
  FWidth := spriteSheet.GetAttribute('width', 0);
  FHeight := spriteSheet.GetAttribute('height', 0);
  FFormat := spriteSheet.GetAttribute('format', '');
  FColorMode := spriteSheet.GetAttribute('colorMode', '');
  FCoordinateOrigin := spriteSheet.GetAttribute('coordinateOrigin', '');
  FLayout := spriteSheet.GetAttribute('layout', '');
  FAlphaThreshold := spriteSheet.GetAttribute('alphaThreshold', 10);

  // Pre-load texture
  textArea := BSTextureManager.LoadTexture(ExtractFilePath(AXML.URL) + FImage, false, true);
  if Assigned(textArea) then
    FTexture := textArea.Texture
  else
    raise Exception.Create('File texture not loaded');

  // Parse layout to get columns and rows
  Columns := 0;
  Rows := 0;
  if FLayout <> '' then
  begin
    // Layout format: "N columns by M rows"
    // Split by space manually
    LayoutParts := FLayout.Split([' ']);
    for i := Low(LayoutParts) to High(LayoutParts) do
    begin
      if SameText(LayoutParts[i], 'columns') then
      begin
        if i > 0 then
          Columns := StrToIntDef(LayoutParts[i - 1], 0);
      end
      else if SameText(LayoutParts[i], 'rows') then
      begin
        if i > 0 then
          Rows := StrToIntDef(LayoutParts[i - 1], 0);
      end;
    end;
  end;

  if (Columns <= 0) or (Rows <= 0) then
  begin
    BSWriteMsg('TTilesetCollection.LoadFromXML', 'Invalid layout: ' + FLayout);
    exit;
  end;

  GridWidth := FWidth div Columns;
  GridHeight := FHeight div Rows;

  // Find sprites node
  spritesNode := spriteSheet.FindChildNode('sprites', false);
  if not Assigned(spritesNode) then
    exit;

  // Load all sprites
  for i := 0 to spritesNode.CountChilds - 1 do
  begin
    spriteNode := spritesNode.Childs[i];
    if UpperCase(spriteNode.Name) <> 'SPRITE' then
      continue;

    New(PInfo);
    FillChar(PInfo^, SizeOf(TSpriteInfo), 0);

    PInfo.ID := spriteNode.GetAttribute('id', '');
    PInfo.Name := spriteNode.GetAttribute('name', '');
    PInfo.Row := spriteNode.GetAttribute('row', 1) - 1;
    PInfo.Column := spriteNode.GetAttribute('column', 1) - 1;

    // Parse bounds
    boundsNode := spriteNode.FindChildNode('bounds', false);
    PInfo.Bounds.X := boundsNode.GetAttribute('x', 0);
    PInfo.Bounds.Y := boundsNode.GetAttribute('y', 0);
    PInfo.Bounds.Width := boundsNode.GetAttribute('width', 0);
    PInfo.Bounds.Height := boundsNode.GetAttribute('height', 0);
    PInfo.TextureArea := FTexture.GenFrameUV(PInfo.Bounds.X, FTexture.Picture.Height - PInfo.Bounds.Y - PInfo.Bounds.Height, PInfo.Bounds.Width, PInfo.Bounds.Height);

    // Parse pivot
    pivotNode := spriteNode.FindChildNode('pivot', false);
    if Assigned(pivotNode) then
    begin
      PInfo.Pivot.X := pivotNode.GetAttribute('x', 0);
      PInfo.Pivot.Y := pivotNode.GetAttribute('y', 0);
    end;

    // Parse alpha info
    alphaNode := spriteNode.FindChildNode('alphaInfo', false);
    if Assigned(alphaNode) then
    begin
      PInfo.AlphaThreshold := alphaNode.GetAttribute('threshold', 10);
      PInfo.NonTransparentPixels := alphaNode.GetAttribute('nonTransparentPixels', 0);
    end;

    // Calculate absolute bounds in texture
    //CalcSpriteRect(PInfo, GridWidth, GridHeight);

    // Add to collections
    FSprites.Add(PInfo);
    FSpritesByID.Items[PInfo.ID] := PInfo;
    FSpritesByName.Items[PInfo.Name] := PInfo;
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

procedure TTilesetCollection.LoadSpritesFromXML(ASprites: TheXmlNode);
begin
  // Legacy method - kept for compatibility
end;

function TTilesetCollection.FindSpriteByID(const AID: string): PSpriteInfo;
begin
  FSpritesByID.Find(AID, Result);
end;

function TTilesetCollection.FindSpriteByName(const AName: string): PSpriteInfo;
begin
  FSpritesByName.Find(AName, Result);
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
  Tileset: TTilesetCollection;
begin
  if FTilesets.GetFirst(bucket) then
    repeat
      Tileset := bucket.Value;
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
  Tileset: TTilesetCollection;
begin
  if FTilesets.GetFirst(bucket) then
    repeat
      Tileset := bucket.Value;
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
