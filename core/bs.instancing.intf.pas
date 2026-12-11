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

unit bs.instancing.intf;

interface

uses
    bs.basetypes
  , bs.scene
  , bs.texture
  , bs.shader.intf
  ;

type

  { IBlackSharkParticles }

  IBlackSharkParticles = interface
  ['{4EE11CB1-C6BA-4CBE-9951-8B116A3C4E1D}']
    function GetParticlePrototype: TGraphicObject;
    procedure Clear;
    procedure Remove(AIndex: int32);
    procedure Sort;

    function GetCountParticle: int32;
    procedure SetCountParticle(const Value: int32);
    procedure SetCapacity(const Value: int32);
    function GetCapacity: int32;
    function GetTexture: PTextureArea;
    procedure SetTexture(const Value: PTextureArea);
    procedure SetPosition(index: int32; const Value: TVec3f);
    function GetPosition(AIndex: int32): TVec3f;
    property ParticleBox: TGraphicObject read GetParticlePrototype;
    property CountParticle: int32 read GetCountParticle write SetCountParticle;
    property Capacity: int32 read GetCapacity write SetCapacity;
    { The source of images for particles; assigned from out ! The calss doesn't
      watch for the time of live ! }
    property Texture: PTextureArea read GetTexture write SetTexture;
    { properties every a particle }
    property Position[index: int32]: TVec3f read GetPosition write SetPosition;
  end;

  { IBlackSharkParticlesMultiUV }

  IBlackSharkParticlesMultiUV = interface(IBlackSharkParticles)
  ['{221CD683-7D93-400B-B6E9-53B1A1848165}']
    function GetPositionUV(AIndex: int32): TVec2f;
    procedure SetPositionUV(index: int32; const Value: TVec2f);
    function GetRect(AIndex: int32): TRectBSF;
    procedure SetRect(index: int32; const Value: TRectBSF);

    procedure Change(Index: int32; const Pos: TVec3f; const Rect: TTextureRect);
    { position UV areas on texture }
    property PositionUV[index: int32]: TVec2f read GetPositionUV write SetPositionUV;
    property Rect[index: int32]: TRectBSF read GetRect write SetRect;
  end;

  { IBlackSharkParticlesMultiUVSingleColor }

  IBlackSharkParticlesMultiUVSingleColor = interface(IBlackSharkParticlesMultiUV)
  ['{0D336E9F-340C-4840-A946-025BA7E97521}']
    function GetColor: TVec4f;
    procedure SetColor(const Value: TVec4f);
    property Color: TVec4f read GetColor write SetColor;
  end;

  { IBlackSharkParticleShader }

  IBlackSharkParticleShader = interface(IBlackSharkShader)
  ['{3135CA4F-EAF8-4679-84FE-5DF1C9E2AE03}']
    function GetMVP: PShaderParametr;
    function GetPosition: PShaderParametr;
    { input uniforms }
    property MVP: PShaderParametr read GetMVP;
    { input variables }
    property Position: PShaderParametr read GetPosition;
  end;

  { IParticlesMultiUVShader }

  IParticlesMultiUVShader = interface(IBlackSharkParticleShader)
  ['{EC6B414D-2052-4DD1-B44C-29EF45683F8B}']
    function GetTexSampler: PShaderParametr;
    function GetUVPosition: PShaderParametr;
    property TexSampler: PShaderParametr read GetTexSampler;
    property UVPosition: PShaderParametr read GetUVPosition;
  end;

  { IBlackSharkParticlePointShader }

  IBlackSharkParticlePointShader = interface(IBlackSharkParticleShader)
  ['{56C3C7A1-BC0A-4BB1-8BAD-F98C4B15453B}']
    function GetColor: PShaderParametr;
    { input variable }
    property Color: PShaderParametr read GetColor;
  end;

  { ITexturedParticleShader }

  ITexturedParticleShader = interface(IBlackSharkParticleShader)
  ['{4427ACF8-516A-487D-852E-5CC732F3BA4E}']
    function GetTexSampler: PShaderParametr;
    function GetUV: PShaderParametr;
    property UV: PShaderParametr read GetUV;
    property TexSampler: PShaderParametr read GetTexSampler;
  end;

  { IParticlesMultiUVSingleColorShader }

  IParticlesMultiUVSingleColorShader = interface(IParticlesMultiUVShader)
  ['{14ABF828-B6D1-419A-80B5-3FB375A19A1E}']
    function GetColor: PShaderParametr;
    property Color: PShaderParametr read GetColor;
  end;

implementation

end.
