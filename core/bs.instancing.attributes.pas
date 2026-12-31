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

unit bs.instancing.attributes;

{$I BlackSharkCfg.inc}

interface

uses
    bs.collections
  , bs.shader.intf
  ;

type
  TInstanceAttribute = record
    ShaderType: TShaderBaseTypes;
    Offset: int32;   // offset where this attribute is placed after all previous attributes
    Size: int32;
    constructor Create(AShaderType: TShaderBaseTypes; AOffset: int32);
  end;
  PInstanceAttribute = ^TInstanceAttribute;


  { TInstanceAttributes
    buffer for instancing }

  TInstanceAttributes = class
  private
    FInstanceAttributes: TListVec<TInstanceAttribute>;
    FInstanceAttributesSize: int32;
    FInstancesData: TListVec<Byte>;
    FBuffForCopy: TArray<Byte>;
    function GetData: Pointer;
    function GetDataSize: int32;
    function GetInstanceAttributes(Index: int32): TInstanceAttribute;
    function GetInstanceAttributesCount: int32;
    function GetInstanceCount: int32;
    procedure SetInstanceCount(const Value: int32);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    function AddInstanceAttribute(AShaderType: TShaderBaseTypes): int32;
    procedure ReadInstanceAttribute(AInstanceIndex, AAttributeIndex: int32; out AOutAttrData); overload;
    procedure ReadInstanceAttribute(AInstanceIndex, AAttributeIndex: int32; AOutAttrData: Pointer); overload;
    procedure WriteInstanceAttribute(AInstanceIndex, AAttributeIndex: int32; const AAttrData);
    procedure ReadInstanceAttributeVector(AInstanceIndex, AAttributeIndex, AAttributeVectorIndex: int32; out AOutAttrVectorData);
    procedure WriteInstanceAttributeVector(AInstanceIndex, AAttributeIndex, AAttributeVectorIndex: int32; const AInAttrVectorData);
    procedure ReadInstanceAttributes(AInstanceIndex: int32; out AOutData);
    procedure WriteInstanceAttributes(AInstanceIndex: int32; const AInData);
    procedure RemoveInstance(AInstanceIndex: int32);
    procedure ExchangeInstanceAttributes(AInstanceIndex1, AInstanceIndex2: int32);

    property Data: Pointer read GetData;
    property DataSize: int32 read GetDataSize;
    property InstanceCount: int32 read GetInstanceCount write SetInstanceCount;
    property InstanceAttributesCount: int32 read GetInstanceAttributesCount;
    property InstanceAttributes[Index: int32]: TInstanceAttribute read GetInstanceAttributes;
    property InstanceAttributesSize: int32 read FInstanceAttributesSize;
  end;

implementation

uses
    bs.exceptions
  ;

{ TInstanceAttributes }

function TInstanceAttributes.AddInstanceAttribute(AShaderType: TShaderBaseTypes): int32;
var
  attr: TInstanceAttribute;
begin
  Result := FInstanceAttributes.Count;
  attr := TInstanceAttribute.Create(AShaderType, FInstanceAttributesSize);
  FInstanceAttributes.Add(attr);
  inc(FInstanceAttributesSize, attr.Size);
  SetLength(FBuffForCopy, FInstanceAttributesSize);
end;

procedure TInstanceAttributes.Clear;
begin
  FInstancesData.Clear;
  FInstanceAttributes.Clear;
  FInstanceAttributesSize := 0;
end;

constructor TInstanceAttributes.Create;
begin
  FInstanceAttributes := TListVec<TInstanceAttribute>.Create;
  FInstancesData := TListVec<Byte>.Create;
end;

destructor TInstanceAttributes.Destroy;
begin
  FInstanceAttributes.Free;
  FInstancesData.Free;
  inherited;
end;

procedure TInstanceAttributes.ExchangeInstanceAttributes(AInstanceIndex1, AInstanceIndex2: int32);
var
  off1, off2: int32;
  data: PByte;
begin
  if AInstanceIndex1 = AInstanceIndex2 then
    exit;
  off1 := AInstanceIndex1 * FInstanceAttributesSize;
  off2 := AInstanceIndex2 * FInstanceAttributesSize;
  data := FInstancesData.ShiftData[0];
  move(data[off1], FBuffForCopy[0], FInstanceAttributesSize);
  move(data[off2], data[off1], FInstanceAttributesSize);
  move(FBuffForCopy[0], data[off2], FInstanceAttributesSize);
end;

function TInstanceAttributes.GetData: Pointer;
begin
  if FInstancesData.Count > 0 then
    Result := FInstancesData.ShiftData[0]
  else
    Result := nil;
end;

function TInstanceAttributes.GetDataSize: int32;
begin
  Result := FInstancesData.Count;
end;

function TInstanceAttributes.GetInstanceAttributes(Index: int32): TInstanceAttribute;
begin
  Result := FInstanceAttributes.Items[Index];
end;

function TInstanceAttributes.GetInstanceAttributesCount: int32;
begin
  Result := FInstanceAttributes.Count;
end;

function TInstanceAttributes.GetInstanceCount: int32;
begin
  if FInstanceAttributesSize > 0 then
    Result := FInstancesData.Count div FInstanceAttributesSize
  else
    Result := 0;
end;

procedure TInstanceAttributes.RemoveInstance(AInstanceIndex: int32);
var
  offTo, offLast: int32;
begin
  offTo := AInstanceIndex * FInstanceAttributesSize;
  offLast := FInstancesData.Count - FInstanceAttributesSize;
  if (offLast > offTo) then
    move( FInstancesData.ShiftData[offLast]^, FInstancesData.ShiftData[offTo]^, FInstanceAttributesSize);
  FInstancesData.Count := offLast;
end;

procedure TInstanceAttributes.ReadInstanceAttribute(AInstanceIndex, AAttributeIndex: int32; out AOutAttrData);
var
  attr: PInstanceAttribute;
  off: int32;
begin
  attr := FInstanceAttributes.ShiftData[AAttributeIndex];
  off := AInstanceIndex*FInstanceAttributesSize + attr.Offset;
  if off >= FInstancesData.Count then
    raise EBlackShark.Create('Index out of bounds!');
  move(FInstancesData.ShiftData[off]^, AOutAttrData, attr.Size);
end;

procedure TInstanceAttributes.ReadInstanceAttribute(AInstanceIndex, AAttributeIndex: int32; AOutAttrData: Pointer);
var
  attr: PInstanceAttribute;
  off: int32;
begin
  attr := FInstanceAttributes.ShiftData[AAttributeIndex];
  off := AInstanceIndex*FInstanceAttributesSize + attr.Offset;
  if off >= FInstancesData.Count then
    raise EBlackShark.Create('Index out of bounds!');
  move(FInstancesData.ShiftData[off]^, PByte(AOutAttrData)^, attr.Size);
end;

procedure TInstanceAttributes.ReadInstanceAttributes(AInstanceIndex: int32; out AOutData);
var
  off: int32;
begin
  off := AInstanceIndex*FInstanceAttributesSize;
  if off >= FInstancesData.Count then
    raise EBlackShark.Create('Index out of bounds!');
  move(FInstancesData.ShiftData[off]^, AOutData, FInstanceAttributesSize);
end;

procedure TInstanceAttributes.ReadInstanceAttributeVector(AInstanceIndex, AAttributeIndex, AAttributeVectorIndex: int32; out AOutAttrVectorData);
var
  attr: PInstanceAttribute;
  off: int32;
begin
  attr := FInstanceAttributes.ShiftData[AAttributeIndex];
  off := AInstanceIndex*FInstanceAttributesSize + attr.Offset + AAttributeVectorIndex*SHADER_TYPE_CONTENT[attr.ShaderType].VectorSize*SHADER_TYPE_CONTENT[attr.ShaderType].PrimitiveSize;
  if off >= FInstancesData.Count then
    raise EBlackShark.Create('Index out of bounds!');
  move(FInstancesData.ShiftData[off]^, AOutAttrVectorData, SHADER_TYPE_CONTENT[attr.ShaderType].VectorSize*SHADER_TYPE_CONTENT[attr.ShaderType].PrimitiveSize);
end;

procedure TInstanceAttributes.SetInstanceCount(const Value: int32);
begin
  FInstancesData.Count := Value * FInstanceAttributesSize;
end;

procedure TInstanceAttributes.WriteInstanceAttribute(AInstanceIndex, AAttributeIndex: int32; const AAttrData);
var
  attr: PInstanceAttribute;
  off: int32;
begin
  attr := FInstanceAttributes.ShiftData[AAttributeIndex];
  off := AInstanceIndex*FInstanceAttributesSize + attr.Offset;
  if off >= FInstancesData.Count then
    FInstancesData.Count := (AInstanceIndex+1)*FInstanceAttributesSize;
  move(AAttrData, FInstancesData.ShiftData[off]^, attr.Size);
end;

procedure TInstanceAttributes.WriteInstanceAttributes(AInstanceIndex: int32; const AInData);
var
  off: int32;
begin
  off := AInstanceIndex*FInstanceAttributesSize;
  if off >= FInstancesData.Count then
    FInstancesData.Count := off + FInstanceAttributesSize;
  move(AInData, FInstancesData.ShiftData[off]^, FInstanceAttributesSize);
end;

procedure TInstanceAttributes.WriteInstanceAttributeVector(AInstanceIndex, AAttributeIndex, AAttributeVectorIndex: int32; const AInAttrVectorData);
var
  attr: PInstanceAttribute;
  off: int32;
begin
  attr := FInstanceAttributes.ShiftData[AAttributeIndex];
  off := AInstanceIndex*FInstanceAttributesSize + attr.Offset + AAttributeVectorIndex*SHADER_TYPE_CONTENT[attr.ShaderType].VectorSize*SHADER_TYPE_CONTENT[attr.ShaderType].PrimitiveSize;
  if off >= FInstancesData.Count then
    FInstancesData.Count := (AInstanceIndex+1)*FInstanceAttributesSize;
  move(AInAttrVectorData, FInstancesData.ShiftData[off]^, SHADER_TYPE_CONTENT[attr.ShaderType].VectorSize*SHADER_TYPE_CONTENT[attr.ShaderType].PrimitiveSize);
end;

{ TInstanceAttribute }

constructor TInstanceAttribute.Create(AShaderType: TShaderBaseTypes; AOffset: int32);
begin
  ShaderType := AShaderType;
  Offset := AOffset;
  Size := SHADER_TYPE_CONTENT[ShaderType].PrimitiveSize*SHADER_TYPE_CONTENT[ShaderType].VectorSize*SHADER_TYPE_CONTENT[ShaderType].VectorsCount;
end;

end.
