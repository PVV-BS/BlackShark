{
-- Begin License block --

  Copyright (C) 2019-2022 Pavlov V.V. (PVV)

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

unit bs.shader.manager;

{$I BlackSharkCfg.inc}

interface

uses
    Classes
  , SysUtils
  , bs.collections
  , bs.shader
  , bs.shader.intf
  ;

type

  { BSShaderManager }

  BSShaderManager = class
  private
    class var FShadersByName: THashTable<string, IBlackSharkShader>;
    class var FLastUsedShader: IBlackSharkShader;
    class var FLastUsedShaderAttrEnabled: boolean;
    class var FShaderClasses: THashTable<string, TBlackSharkShaderClass>;
    class procedure Add(const BSShader: IBlackSharkShader);
    class constructor Create;
    class destructor Destroy;
  public
    class procedure RegisterShader(AShaderClass: TBlackSharkShaderClass);
    class function Load(const AFileNameVertex, AFileNameFragment: string;
      AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader; overload;
    class function Load(const AName: string;const ADataVertex, ADataFragment: AnsiString;
      AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader; overload;
    class function Load(const AName: string; const ADataVertex, ADataFragment: PAnsiChar;
      AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader; overload;
    class function Load(const AName: string; AShaderClass: TBlackSharkShaderClass;
      AMVPasUniform: boolean = true): IBlackSharkShader; overload;
    class function Load(const AName: string; AMVPasUniform: boolean = true): IBlackSharkShader; overload;
    class function Load(AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader; overload;
    class procedure Restore;
    class procedure UseShader(AShader: IBlackSharkShader; AEnableAttrib: boolean);
    class procedure FreeShader(Shader: IBlackSharkShader);
    class function ShaderByName(const Name: string; MvpAsUniform: boolean): IBlackSharkShader;
  end;

implementation

uses
    bs.log
  , bs.utils
  {$ifdef ultibo}
  , gles20
  {$else}
  , bs.gl.es
  {$endif}
  , bs.exceptions
  ;

{ BSShaderManager }

class procedure BSShaderManager.Add(const BSShader: IBlackSharkShader);
begin
  if not FShadersByName.TryAdd(BSShader.Name + BoolToStr(BSShader.MVPasUniform), BSShader) then
  begin
    BSWriteMsg(String('BSShaderManager.Add'), String('The shader with name "') + String(BSShader.DefaultName) + String('" already exists!'));
    exit;
  end;
end;

class function BSShaderManager.ShaderByName(const Name: string; MvpAsUniform: boolean): IBlackSharkShader;
begin
  FShadersByName.Find(Name + BoolToStr(MvpAsUniform), Result);
end;

class function BSShaderManager.Load(AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean): IBlackSharkShader;
begin
   Result := Load(AShaderClass.DefaultName, AShaderClass, AMVPasUniform);
end;

class function BSShaderManager.Load(const AName: string; AMVPasUniform: boolean): IBlackSharkShader;
var
  shaderClass: TBlackSharkShaderClass;
begin
  if not FShaderClasses.Find(AName, shaderClass) then
    raise EBlackShark.Create('The shader with name "' + AName + '" not exists');

  Result := Load(AName, shaderClass);
end;

class function BSShaderManager.Load(const AName: string; AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader;
var
  name: string;
  basePath: string;
begin
  if AName = '' then
    name := AShaderClass.DefaultName
  else
    name := AName;

  basePath := AppPath + 'Shaders' + PathDelim + name;
  if not FileExists(basePath + '.vsh') then
    basePath := basePath + '.ins';

  Result := Load(basePath + '.vsh', basePath + '.fsh', AShaderClass, AMVPasUniform);
end;

class procedure BSShaderManager.RegisterShader(AShaderClass: TBlackSharkShaderClass);
var
  shaderClass: TBlackSharkShaderClass;
begin
  if FShaderClasses.Find(AShaderClass.DefaultName, shaderClass) and (shaderClass = AShaderClass) then
    raise EBlackShark.Create('The shader with name "' + AShaderClass.DefaultName + '" already exists');
  FShaderClasses.TryAdd(AShaderClass.DefaultName, AShaderClass);
end;

class procedure BSShaderManager.Restore;
var
  bucket: THashTable<string, IBlackSharkShader>.TBucket;
  begin
  if FShadersByName.GetFirst(bucket) then
  repeat
    (bucket.Value as TBlackSharkShader).Reset;
    (bucket.Value as TBlackSharkShader).LoadShader;
  until not FShadersByName.GetNext(bucket);
end;

class procedure BSShaderManager.UseShader(AShader: IBlackSharkShader; AEnableAttrib: boolean);
begin
  if (AShader <> FLastUsedShader) or (FLastUsedShaderAttrEnabled <> AEnableAttrib) then
  begin
    FLastUsedShader := AShader;
    FLastUsedShaderAttrEnabled := AEnableAttrib;
    if Assigned(FLastUsedShader) then
      FLastUsedShader.UseProgram(AEnableAttrib)
    else
      glUseProgram(0);
  end;
end;

class constructor BSShaderManager.Create;
begin
  FShadersByName := THashTable<string, IBlackSharkShader>.Create(@GetHashBlackSharkS, @StrCmpBool);
  FShaderClasses := THashTable<string, TBlackSharkShaderClass>.Create;
end;

class destructor BSShaderManager.Destroy;
var
  bucket: THashTable<string, IBlackSharkShader>.TBucket;
begin
  if FShadersByName.GetFirst(bucket) then
  repeat
    bucket.Value := nil; // interface ref counting will free
  until not FShadersByName.GetNext(bucket);

  FShadersByName.Free;
  FShaderClasses.Free;
  inherited;
end;

class function BSShaderManager.Load(const AFileNameVertex, AFileNameFragment: string; AShaderClass: TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader;
var
  msfs: TMemoryStream;
  msvs: TMemoryStream;
  nu8: string;
  w: uint16;
begin

  nu8 := ChangeFileExt(ExtractFileName(AFileNameFragment), '');

  if FShadersByName.Find(nu8 + BoolToStr(AMVPasUniform), Result) then
    exit;

  {$ifdef DEBUG_BS}
  BSWriteMsg('BSShaderManager.Load: shader name', '"' + nu8 + '"');
  {$endif}

  {$ifdef DEBUG_BS}
  if not FileExists(AFileNameVertex) then
    BSWriteMsg('BSShaderManager.Load: ', 'The file "' + AFileNameVertex + '" does not exist');
  {$endif}

  {$ifdef DEBUG_BS}
  if not FileExists(AFileNameFragment) then
    BSWriteMsg('BSShaderManager.Load: ', 'The file "' + AFileNameFragment + '" does not exist');
  {$endif}

  msfs := TMemoryStream.Create;
  msvs := TMemoryStream.Create;
  try
    w := 0;
    msvs.LoadFromFile(AFileNameVertex);
    msvs.Position := msvs.Size;
    msvs.WriteBuffer(w, SizeOf(w));
    msfs.LoadFromFile(AFileNameFragment);
    msfs.Position := msfs.Size;
    msfs.WriteBuffer(w, SizeOf(w));
    Result := Load(nu8, PAnsiChar(msvs.Memory), PAnsiChar(msfs.Memory), AShaderClass, AMVPasUniform);
  finally
    msfs.Free;
    msvs.Free;
  end;
end;

class function BSShaderManager.Load(const AName: string; const ADataVertex,
  ADataFragment: AnsiString; AShaderClass :TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader;
begin
  Result := Load(AName, PAnsiChar(@ADataVertex[1]), PAnsiChar(@ADataFragment[1]), AShaderClass, AMVPasUniform);
end;

class function BSShaderManager.Load(const AName: string; const ADataVertex,
  ADataFragment: PAnsiChar; AShaderClass :TBlackSharkShaderClass; AMVPasUniform: boolean = true): IBlackSharkShader;
var
  name: string;
  res: TBlackSharkShader;
begin

  if AName = '' then
    name := AShaderClass.DefaultName
  else
    name := AName;

  if FShadersByName.Find(AName + BoolToStr(AMVPasUniform), Result) then
    exit;

  UseShader(nil, false);

  res := AShaderClass.Create(name, ADataVertex, ADataFragment, AMVPasUniform);
  glUseProgram(res.ProgramID);
  res.LinkLocations;
  Add(res);
  Result := res;
end;

class procedure BSShaderManager.FreeShader(Shader: IBlackSharkShader);
begin
  // Interface reference counting handles cleanup automatically
  // Just remove from hash table if present
  if Shader = nil then
    exit;
  FShadersByName.Delete((Shader as TBlackSharkShader).Name + BoolToStr((Shader as TBlackSharkShader).MVPasUniform));
  Shader := nil;
end;

initialization
  BSShaderManager.RegisterShader(TBlackSharkSmoothMSAA);
  BSShaderManager.RegisterShader(TBlackSharkSmoothFXAA);
  BSShaderManager.RegisterShader(TBlackSharkSmoothByKernelMSAA);
  BSShaderManager.RegisterShader(TBlackSharkTexToColorHLSShader);
  BSShaderManager.RegisterShader(TBlackSharkTextureOutShader);
  BSShaderManager.RegisterShader(TBlackSharkVectorToDoubleColorShader);
  BSShaderManager.RegisterShader(TBlackSharkVectorToSingleColorShader);
  BSShaderManager.RegisterShader(TBlackSharkTexturedSimpleQuadsShader);
  BSShaderManager.RegisterShader(TTextFromTextureShader);
  BSShaderManager.RegisterShader(TBlackSharkColoredVertexesShader);
  BSShaderManager.RegisterShader(TBlackSharkLayoutShader);
  BSShaderManager.RegisterShader(TBlackSharkFogOutShader);
  BSShaderManager.RegisterShader(TBlackSharkStrokeCurveMulticoloredShader);
  BSShaderManager.RegisterShader(TBlackSharkSkeletonTexturedShader);
end.

