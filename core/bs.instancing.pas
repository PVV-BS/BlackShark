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


unit bs.instancing;

{$I BlackSharkCfg.inc}

interface

uses
  {$ifndef fpc}
    math ,
  {$endif}
    bs.basetypes
  {$ifdef ultibo}
  , gles20
  {$else}
  , bs.gl.es
  {$endif}
  , bs.collections
  , bs.renderer
  , bs.scene
  , bs.scene.objects
  , bs.texture
  , bs.shader.intf
  , bs.shader
  , bs.mesh
  , bs.mesh.primitives
  , bs.canvas
  , bs.events
  , bs.instancing.intf
  , bs.instancing.attributes
  , bs.instancing.shaders
  ;

type
  TCPUInstanceAttributes = class
  private
    FPosition: TVec3f;
    FOpacity: BSFloat;
    FScale: BSFloat;
    FAngle: TVec3f;
    FTexture: PTextureArea;
    FDistance: Double;
    FIsVisible: boolean;
    FData: Pointer;
    FIndex: int32;
    FLastProdStackMatrix: TMatrix4f;
  protected
    FUpdatedModelViewMatrix: boolean;
  public
    constructor Create(AData: Pointer); virtual;
    destructor Destroy; override;
    property Index: int32 read FIndex;
    property Position: TVec3f read FPosition;
    property Opacity: BSFloat read FOpacity;
    property Scale: BSFloat read FScale;
    property Angle: TVec3f read FAngle;
    property Texture: PTextureArea read FTexture;
    property Distance: Double read FDistance;
    property IsVisible: boolean read FIsVisible;
    property Data: Pointer read FData;
  end;

  { TBlackSharkInstancing
    The class implements Draw one mesh many times with different Position, Angle,
    and so on ... }

  // TODO: sort instances

  TBlackSharkInstancing<T: TCPUInstanceAttributes> = class
  private
    FRenderer: TBlackSharkRenderer;
    FPrototype: TObjectVertexes;
    FInstancesInVBOCount: Int32;
    FGPUInstanceAttributes: TInstanceAttributes;
    FCPUInstanceAttributes: TListVec<T>;
    VBO: GLuint;
    MvpAttr: PShaderParametr;
    HalfSizeAttr: PShaderParametr;
    TexCoordPointAttr: PShaderParametr;
    TexCoordHalfSizeAttr: PShaderParametr;
    OffsetDirAttr: PShaderParametr;
    ColorAttr: PShaderParametr;
    GIMethodDefault: TDrawInstanceMethod;
    FUpdatedInstance: T;
    ProtoSceneInstance: PGraphicInstance;
    ProtoRendererInstance: PRendererGraphicInstance;
    OpacityUniform: PShaderParametr;
    HandleCMVP: IBChangeMVPEventObserver;
    FLinkLocations: array of int32;
    FCountVisible: int32;
    FDefaultVisibility: boolean;

    procedure Update(AInstance: T); inline;
    procedure UpadateAll;
    procedure DrawProto(Inst: PRendererGraphicInstance);
    function GetAngle(AIndex: int32): TVec3f;
    function GetOpacity(AIndex: int32): BSFloat;
    function GetPosition(AIndex: int32): TVec3f;
    function GetScale(AIndex: int32): BSFloat;
    procedure SetAngle(AIndex: int32; const Value: TVec3f);
    procedure SetOpacity(AIndex: int32; const Value: BSFloat);
    procedure SetPosition(AIndex: int32; const Value: TVec3f);
    procedure SetScale(AIndex: int32; const Value: BSFloat);
    function GetColor(AIndex: int32): TColor4f;
    procedure SetColor(AIndex: int32; const Value: TColor4f);
    procedure OnChangeMVP({%H}const Value: BTransformData);
    procedure UpdateVBO(AInstance: T);
    function GetVisible(AIndex: int32): boolean;
    procedure SetVisible(AIndex: int32; const Value: boolean);
    function GetCountInstance: int32;
    procedure AddInstancingParam(AParam: PShaderParametr);
    function GetTexture(AIndex: int32): PTextureArea;
    procedure SetTexture(AIndex: int32; const Value: PTextureArea);
    function GetInstance(Index: int32): T;
  protected
    procedure SetPrototype(const Value: TObjectVertexes); virtual;
    procedure SetCountInstance(const Value: int32); virtual;
    property GPUInstanceAttributes: TInstanceAttributes read FGPUInstanceAttributes;
    property CPUInstanceAttributes: TListVec<T> read FCPUInstanceAttributes;
  public
    constructor Create(ARenderer: TBlackSharkRenderer; APrototype: TObjectVertexes);
    destructor Destroy; override;
    function Add(AData: Pointer): T;
    procedure Remove(AInstance: T);
    procedure BeginUpdate; overload;
    procedure BeginUpdate(AInstance: T); overload;
    procedure EndUpdate;
    procedure UpdateInstance(AInstance: T);
    procedure Clear;
    property DefaultVisibility: boolean read FDefaultVisibility write FDefaultVisibility;
    property Prototype: TObjectVertexes read FPrototype write SetPrototype;
    property CountInstance: int32 read GetCountInstance write SetCountInstance;
    property Opacity[Index: int32]: BSFloat read GetOpacity write SetOpacity;
    property Scale[Index: int32]: BSFloat read GetScale write SetScale;
    property Angle[Index: int32]: TVec3f read GetAngle write SetAngle;
    property Position[Index: int32]: TVec3f read GetPosition write SetPosition;
    property Texture[Index: int32]: PTextureArea read GetTexture write SetTexture;
    property Color[Index: int32]: TColor4f read GetColor write SetColor;
    property Visible[Index: int32]: boolean read GetVisible write SetVisible;
    property Instance[Index: int32]: T read GetInstance;
  end;

  TBlackSharkInstancing3d = class(TBlackSharkInstancing<TCPUInstanceAttributes>);

  TCPUInstanceAttributes2d = class(TCPUInstanceAttributes)
  private
    FPositions2d: TVec2f;
  public
    property Positions2d: TVec2f read FPositions2d;
  end;

  TBlackSharkInstancing2d = class(TBlackSharkInstancing<TCPUInstanceAttributes2d>)
  private
    FPrototypeCanvasObject: TCanvasObject;
    function GetPosition2d(AIndex: int32): TVec2f;
    procedure SetPosition2d(AIndex: int32; const AValue: TVec2f);
  public
    constructor Create(ARenderer: TBlackSharkRenderer; APrototype: TCanvasObject);
    property Position2d[index: int32]: TVec2f read GetPosition2d write SetPosition2d;
    property PrototypeCanvasObject: TCanvasObject read FPrototypeCanvasObject;
  end;

  { TODO: GLES 3.0 - Particle System using Transform Feedback }

  { TBlackSharkParticles
  	Implements drawing many textured particles by single call glDrawElements
    for all patricles; the every particle is a quad from a texture if property
    TBlackSharkParticles<T, I, S>.IsPoints seted in false, otherwise as points;
  }

  TBlackSharkParticles<T; I: IBlackSharkParticleShader; S: TBlackSharkParticleShader, IBlackSharkParticleShader> = class(TInterfacedObject, IBlackSharkParticles)
  public
    type

      PParticle = ^TParticle;
      TParticle = record
        Position: TVec4f;
        //Distance: Double;
        Data: T;
      end;

      PParticleArray = ^TParticleArray;
      TParticleArray = array[0..$FFFFFF] of TParticle;
      TListParticles = TListVec<TParticle>;

      TDefaultGraphicObject = class (TGraphicObject)
      public
        procedure AfterConstruction; override;
        class function CreateMesh: TMesh; override;
      end;

  private
    const
      // max draw for one time (), in realy, not limited
      MAX_COUNT_PARTICLE = 65536;
      {%H-}MAX_COUNT_PARTICLE_ONE_OF_FOUR = MAX_COUNT_PARTICLE div 4;
    type
      TListDistances = TListVec<BSFloat>;
  private
    FRenderer: TBlackSharkRenderer;
    FCountParticle: int32;
    FParticles: TListParticles;
    FIsPoints: boolean;
    OwnProto: boolean;
    Distances: TListDistances;
    DistancesData: TListDistances.PArrayOfT;
    ParticlesData: TListParticles.PArrayOfT;
    FTexture: PTextureArea;
    FTextureHolder: IBlackSharkTexture;
    procedure SetCapacity(const Value: int32);
    function GetCapacity: int32;
    procedure DoSort(L, R: int32);
    procedure FillBaseQuad;
    function GetParticlePrototype: TGraphicObject;
    function GetCountParticle: int32;
    function GetTexture: PTextureArea;
  protected
    { size a texture in 3d relative center of rect }
    Quad: array[0..3] of TVec3f;
    { uv poitns the texture  }
    UV: array[0..3] of TVec2f;
    FParticlePrototype: TGraphicObject;
    Shader: I;
    Indexes: TListVec1s;
    procedure SetCountParticle(const Value: int32); virtual;
    procedure SetParticlePrototype(const Value: TGraphicObject); virtual;
    procedure SetPosition(index: int32; const Value: TVec3f); virtual;
    function GetPosition(AIndex: int32): TVec3f; virtual;
    procedure SetTexture(const Value: PTextureArea); virtual;
    procedure GetShaderCode(out Vertex, Fragment: string); virtual; abstract;
    procedure DoCreateShader;
    procedure CreateShader; virtual; abstract;
  public
    constructor Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject); virtual;
    destructor Destroy; override;
    { a sort need for correct draw particles: farther away from a screen - draws
      first }
    procedure Sort;
    procedure Clear; virtual;
    procedure Remove(AIndex: int32); virtual;
    property ParticleBox: TGraphicObject read GetParticlePrototype;
    property CountParticle: int32 read GetCountParticle write SetCountParticle;
    property Capacity: int32 read GetCapacity write SetCapacity;
    { The source of images for particles; assigned from out ! The calss doesn't
      watch for the time of live ! }
    property Texture: PTextureArea read GetTexture write SetTexture;
    { properties every a particle }
    property Position[index: int32]: TVec3f read GetPosition write SetPosition;
  end;

  TEmptyProp = record

  end;

  { TParticlesSingleUV }

  TParticlesSingleUV = class(TBlackSharkParticles<TEmptyProp, ITexturedParticleShader, TTexturedParticleShader>)
  private
    const
      VSH = '// uniforms' + sLineBreak +
            'uniform vec2 uv[4];' + sLineBreak +
            'uniform mat4 MVP;' + sLineBreak +
            '// input attributes' + sLineBreak +
            'attribute vec4 a_position;' + sLineBreak +
            '// out parameters' + sLineBreak +
            'varying vec2 v_texCoord;' + sLineBreak +

            'void main()' + sLineBreak +
            '{' + sLineBreak +
              'int i = int(a_position.a);' + sLineBreak +
	            'gl_Position = MVP*vec4(a_position.xyz, 1.0);' + sLineBreak +
	            'v_texCoord = uv[i];' + sLineBreak +
            '}';

      FSH = 'precision mediump float;' + sLineBreak +
            '// uniforms' + sLineBreak +
            'uniform sampler2D s_texture;' + sLineBreak +
            '// input color variables' + sLineBreak +
            'varying vec2 v_texCoord;' + sLineBreak +
            'void main()' + sLineBreak +
            '{' + sLineBreak +
	            'gl_FragColor = texture2D( s_texture, v_texCoord );' + sLineBreak +
            '}';

  strict private
    procedure DrawProto(Instance: PRendererGraphicInstance);
  protected
    procedure GetShaderCode(out Vertex, Fragment: string); override;
    procedure CreateShader; override;
  public
    constructor Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject); override;
  end;

  { TParticlesMultiUV
    to attributes vertexes add UV (texture) coordinate,
    that is for every particle may use different texture coordinates; for example,
    usefull for out a text, or 2d scene with many units placed in single texture
    (often called as "atlas"); the colors save original from texture }

  TParticlesMultiUV<I: IParticlesMultiUVShader; S: TParticlesMultiUVShader, IParticlesMultiUVShader> = class(TBlackSharkParticles<TVec2f, I, S>, IBlackSharkParticlesMultiUV)
  strict private
    procedure DrawProto(Instance: PRendererGraphicInstance);
  private
    function GetPositionUV(AIndex: int32): TVec2f;
    procedure SetPositionUV(index: int32; const Value: TVec2f);
    function GetRect(AIndex: int32): TRectBSF;
    procedure SetRect(index: int32; const Value: TRectBSF);
  protected
    function GetPosition(AIndex: int32): TVec3f; override;
    procedure SetPosition(index: int32; const Value: TVec3f); override;
    procedure GetShaderCode(out Vertex, Fragment: string); override;
    procedure CreateShader; override;
  public
    constructor Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject); override;
    procedure Change(Index: int32; const Position: TVec3f; const Rect: TTextureRect);
    { position UV areas on texture }
    property PositionUV[index: int32]: TVec2f read GetPositionUV write SetPositionUV;
    property Rect[index: int32]: TRectBSF read GetRect write SetRect;
  end;

  TParticlesMultiUVImpl = class(TParticlesMultiUV<IParticlesMultiUVShader, TParticlesMultiUVShader>)
  end;

  {
    TParticlesMultiUVSingleColor

    all particles draws a single color; from the texture takes only the alpha }

  TParticlesMultiUVSingleColor = class(TParticlesMultiUV<IParticlesMultiUVSingleColorShader, TParticlesMultiUVSingleColorShader>, IBlackSharkParticlesMultiUVSingleColor)
  strict private
    procedure DrawProto(Instance: PRendererGraphicInstance);
  private
    FColor: TVec4f;
    HLS: TVec3f;
    function GetColor: TVec4f;
  protected
    TranslateColorAsHLS: boolean;
    procedure GetShaderCode(out Vertex, Fragment: string); override;
    procedure SetColor(const Value: TVec4f); virtual;
    procedure CreateShader; override;
  public
    constructor Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject); override;
    property Color: TVec4f read GetColor write SetColor;
  end;

  {
    TParticlesMultiUVSingleColor

    Draws particles a single color but, the color from texture replaces by HLS
    on Color;
    TODO: it doesn't work

  }

  { TParticlesMultiUVReplaceSingleColor }

  TParticlesMultiUVReplaceSingleColor = class(TParticlesMultiUVSingleColor)
  protected
    procedure GetShaderCode(out Vertex, Fragment: string); override;
  public
    constructor Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject); override;
  end;


implementation

uses
    SysUtils
  {$ifndef fpc}
  , bs.log
  , bs.frustum
  {$endif}
  , bs.utils
  , bs.math
  , bs.config
  , bs.shader.manager
  ;

function InstanceComparator(const A, B: TCPUInstanceAttributes): int8;
var
  delta: double;
begin
  delta := A.Distance - B.Distance;
  if delta > 0 then
    Result := -1
  else
  if delta < 0 then
    Result := 1
  else
    Result := 0;
end;

{ TBlackSharkInstansing }

function TBlackSharkInstancing<T>.Add(AData: Pointer): T;
begin
  Result := T.Create(AData);
  Result.FIndex := FCPUInstanceAttributes.Count;
  FCPUInstanceAttributes.Add(Result);

  FGPUInstanceAttributes.InstanceCount := FCPUInstanceAttributes.Count;
  Result.FData := AData;
  if FDefaultVisibility then
    SetVisible(Result.FIndex, true);
end;

procedure TBlackSharkInstancing<T>.BeginUpdate(AInstance: T);
begin
  FUpdatedInstance := AInstance;
end;

procedure TBlackSharkInstancing<T>.BeginUpdate;
begin
  FUpdatedInstance := nil;
end;

procedure TBlackSharkInstancing<T>.Clear;
var
  i: Integer;
begin
  for i := 0 to FCPUInstanceAttributes.Count - 1 do
  begin
    FCPUInstanceAttributes.Items[i].Destroy;
  end;
  FCountVisible := 0;
  FInstancesInVBOCount := 0;
  FGPUInstanceAttributes.Clear;
  FCPUInstanceAttributes.Clear;
  if VBO > 0 then
  begin
    glDeleteBuffers(1, @VBO);
    VBO := 0;
  end;
end;

constructor TBlackSharkInstancing<T>.Create(ARenderer: TBlackSharkRenderer; APrototype: TObjectVertexes);
begin
  FRenderer := ARenderer;
  FGPUInstanceAttributes := TInstanceAttributes.Create;
  FCPUInstanceAttributes := TListVec<T>.Create;
  Prototype := APrototype;
end;

destructor TBlackSharkInstancing<T>.Destroy;
begin
  Clear;
  if Assigned(FPrototype) then
    FPrototype.DrawInstance := GIMethodDefault;
  HandleCMVP := nil;

  FGPUInstanceAttributes.Free;
  FCPUInstanceAttributes.Free;
  inherited;
end;

procedure TBlackSharkInstancing<T>.DrawProto(Inst: PRendererGraphicInstance);
const OFFSET_DIR: array[0..3] of TVec2f = (
    (x:-1.0; y:-1.0),
    (x:1.0; y:-1.0),
    (x:1.0; y:1.0),
    (x:-1.0; y:1.0)
);
var
  i: int32;
  instCPUData: TCPUInstanceAttributes;
  color: TColor4f;
  hSize: TVec2f;
  texCoordPoint: TVec2f;
  texCoordHalfSize: TVec2f;
begin

  {$ifndef ultibo}
  if FPrototype.VAO > 0 then
  begin
    { hardware Instansing }
    if FCountVisible > 0 then
      glDrawElementsInstanced(FPrototype.Mesh.DrawingPrimitive, FPrototype.Mesh.Indexes.Count, FPrototype.Mesh.Indexes.Kind, nil, FCountVisible);
  end else
  {$endif}
  begin
    { software Instansing }
    if Assigned(OffsetDirAttr) then
      glUniform2fv(OffsetDirAttr.Location, 4, @OFFSET_DIR);

    for i := 0 to FCountVisible - 1 do
    begin
      instCPUData := CPUInstanceAttributes.Items[i];
      if not instCPUData.IsVisible then
        break;

      GPUInstanceAttributes.ReadInstanceAttribute(instCPUData.FIndex, FLinkLocations[MvpAttr.Location], Inst.LastMVP);
      if Assigned(OpacityUniform) then
        glUniform1f(OpacityUniform^.Location, instCPUData.Opacity);

      if Assigned(ColorAttr) then
      begin
        GPUInstanceAttributes.ReadInstanceAttribute(instCPUData.FIndex, FLinkLocations[ColorAttr.Location], color);
        glUniform4fv(ColorAttr^.Location, 1, @color);
      end;

      if Assigned(HalfSizeAttr) then
      begin
        FGPUInstanceAttributes.ReadInstanceAttribute(instCPUData.Index, FLinkLocations[HalfSizeAttr.Location], hSize);
        FGPUInstanceAttributes.ReadInstanceAttribute(instCPUData.Index, FLinkLocations[TexCoordPointAttr.Location], texCoordPoint);
        FGPUInstanceAttributes.ReadInstanceAttribute(instCPUData.Index, FLinkLocations[TexCoordHalfSizeAttr.Location], texCoordHalfSize);
        glUniform2fv(HalfSizeAttr.Location, 1, @hSize);
        glUniform2fv(TexCoordPointAttr.Location, 1, @texCoordPoint);
        glUniform2fv(TexCoordHalfSizeAttr.Location, 1, @texCoordHalfSize);
      end;

      GIMethodDefault(Inst);
    end;

  end;
end;

procedure TBlackSharkInstancing<T>.EndUpdate;
begin
  if Assigned(FUpdatedInstance) then
    Update(FUpdatedInstance)
  else
    UpadateAll;
  UpdateVBO(FUpdatedInstance);
end;

procedure TBlackSharkInstancing<T>.Update(AInstance: T);
begin
  { forming matrix transformations }
  if AInstance.FUpdatedModelViewMatrix {or ARecalcMVP} then
  begin
    AInstance.FUpdatedModelViewMatrix := false;
    // set orientation
    ProtoSceneInstance.SetAngleInstance(AInstance.Angle);
    // set scale
    ProtoSceneInstance.SetScaleInstance(vec3(AInstance.Scale, AInstance.Scale, AInstance.Scale));
    // set position
    ProtoSceneInstance.SetPositionInstance(AInstance.Position);
    // generate new model matrix
    ProtoSceneInstance.GenerateModelMatrixFromAllTransformations;
    ProtoSceneInstance.GenerateProdStackMatrix;
    AInstance.FLastProdStackMatrix := ProtoSceneInstance.ProdStackModelMatrix;
    AInstance.FDistance := PlaneDotProduct(FRenderer.Frustum.Frustum.P[TBoxPlanes.bpNear], TVec3f(AInstance.FLastProdStackMatrix.M3));
  end else
  begin
    ProtoSceneInstance.ProdStackModelMatrix := AInstance.FLastProdStackMatrix;
  end;

  FRenderer.UpdateInstanceLastMVP(ProtoRendererInstance);
  // write final MVP matrix
  GPUInstanceAttributes.WriteInstanceAttribute(AInstance.FIndex, FLinkLocations[MvpAttr.Location], ProtoRendererInstance.LastMVP);
end;

procedure TBlackSharkInstancing<T>.UpdateInstance(AInstance: T);
begin
  Update(AInstance);
  UpdateVBO(AInstance);
end;

function TBlackSharkInstancing<T>.GetAngle(AIndex: int32): TVec3f;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit(vec3(0.0, 0.0, 0.0));
  Result := CPUInstanceAttributes.Items[AIndex].Angle;
end;

function TBlackSharkInstancing<T>.GetColor(AIndex: int32): TColor4f;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) or not Assigned(ColorAttr) then
    exit(BS_CL_BLACK);
  GPUInstanceAttributes.ReadInstanceAttribute(AIndex, FLinkLocations[ColorAttr.Location], Result);
end;

function TBlackSharkInstancing<T>.GetCountInstance: int32;
begin
  Result := FCPUInstanceAttributes.Count;
end;

function TBlackSharkInstancing<T>.GetInstance(Index: int32): T;
begin
  Result := CPUInstanceAttributes.Items[Index];
end;

function TBlackSharkInstancing<T>.GetOpacity(AIndex: int32): BSFloat;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit(0.0);
  Result := CPUInstanceAttributes.Items[AIndex].Opacity;
end;

function TBlackSharkInstancing<T>.GetPosition(AIndex: int32): TVec3f;
var
  v: TVec4f;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit(vec3(0.0, 0.0, 0.0));
  GPUInstanceAttributes.ReadInstanceAttributeVector(AIndex, FLinkLocations[MvpAttr.Location], 3, v);
  Result := vec3(v.x, v.y, v.z);
end;

function TBlackSharkInstancing<T>.GetScale(AIndex: int32): BSFloat;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit(0.0);
  Result := CPUInstanceAttributes.Items[AIndex].Scale;
end;

function TBlackSharkInstancing<T>.GetTexture(AIndex: int32): PTextureArea;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit(nil);
  Result := CPUInstanceAttributes.Items[AIndex].Texture;
end;

function TBlackSharkInstancing<T>.GetVisible(AIndex: int32): boolean;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit(False);
  Result := CPUInstanceAttributes.Items[AIndex].IsVisible;
end;

procedure TBlackSharkInstancing<T>.OnChangeMVP(const Value: BTransformData);
begin
  UpadateAll;
end;

procedure TBlackSharkInstancing<T>.Remove(AInstance: T);
var
  off_end: int32;
begin
  off_end := CountInstance - 1;
  if (AInstance.Index < off_end) and (CountInstance > 1) then
  begin
    GPUInstanceAttributes.RemoveInstance(AInstance.Index);
    CPUInstanceAttributes.Items[AInstance.Index] := CPUInstanceAttributes.Items[off_end];
    CPUInstanceAttributes.Items[AInstance.Index].FIndex := AInstance.Index;
  end;
  CPUInstanceAttributes.Count := off_end;

  if AInstance.IsVisible then
    dec(FCountVisible);
  AInstance.Destroy;
end;

procedure TBlackSharkInstancing<T>.SetAngle(AIndex: int32; const Value: TVec3f);
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit;
  CPUInstanceAttributes.Items[AIndex].FAngle := AngleEulerClamp3d(Value);
  CPUInstanceAttributes.Items[AIndex].FUpdatedModelViewMatrix := true;
end;

procedure TBlackSharkInstancing<T>.SetColor(AIndex: int32; const Value: TColor4f);
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) or not Assigned(ColorAttr) then
    exit;
  GPUInstanceAttributes.WriteInstanceAttribute(AIndex, FLinkLocations[ColorAttr.Location], Value);
end;

procedure TBlackSharkInstancing<T>.SetCountInstance(const Value: int32);
var
  i: int32;
  delta: int32;
begin
  if Value = CountInstance then
    exit;

  delta := Value - CPUInstanceAttributes.Count;
  if delta > 0 then
  begin
    for i := FCPUInstanceAttributes.Count to Value - 1 do
      Add(nil);
  end
  else
  begin
    for i := CPUInstanceAttributes.Count - 1 downto Value do
      Remove(CPUInstanceAttributes.Items[i]);
  end;

end;

procedure TBlackSharkInstancing<T>.AddInstancingParam(AParam: PShaderParametr);
begin
  if length(FLinkLocations) <= AParam.Location then
    SetLength(FLinkLocations, AParam.Location + 1);
  FLinkLocations[AParam.Location] := FGPUInstanceAttributes.AddInstanceAttribute(AParam.ParametrType);
end;

procedure TBlackSharkInstancing<T>.SetPrototype(const Value: TObjectVertexes);
var
  i: int32;
  shaderNameInstanced: string;
  shader: IBlackSharkShader;
begin
  if FPrototype = Value then
    exit;
  { return old draw instanse method }
  if Assigned(FPrototype) then
    FPrototype.DrawInstance := GIMethodDefault;
  FPrototype := Value;
  OpacityUniform := nil;
  ColorAttr := nil;
  MvpAttr := nil;
  { remember default draw instanse method }
  if Assigned(FPrototype) then
  begin
    FPrototype.SceneSpaceTreeClient := false;
    if Assigned(FPrototype.Parent) then
      HandleCMVP := FPrototype.Parent.EventChangeMVP.CreateObserver(OnChangeMVP)
    else
      HandleCMVP := nil;

    GIMethodDefault := FPrototype.DrawInstance;
    FPrototype.DrawInstance := DrawProto;
    ProtoSceneInstance := FPrototype.BaseInstance;
    ProtoRendererInstance := FRenderer.SceneInstanceToRenderInstance(ProtoSceneInstance);

    FGPUInstanceAttributes.Clear;
    shader := nil;
    if FPrototype.Shader.GetInstancedObjectShaderClass = FPrototype.Shader.ClassType then
      shader := FPrototype.Shader
    else
    if SupportsVAO then
    begin
      shaderNameInstanced := GetFilePath(FPrototype.Shader.Name + '.ins.vsh', 'Shaders');

      if FileExists(shaderNameInstanced) then
      begin
        // set instanced shader, which accepts mvp as attribute of a vertex
        shader := BSShaderManager.Load(shaderNameInstanced, ExtractFilePath(shaderNameInstanced) + FPrototype.Shader.Name + '.ins.fsh', TBlackSharkShaderClass(FPrototype.Shader.GetInstancedObjectShaderClass), false);
        if CheckErrorGL('TBlackSharkInstancing<T>.SetPrototype', tcProgramm, FPrototype.Shader.ProgramID) then
        begin
          SupportsVAO := false;
          shader := nil;
        end else
          FPrototype.Shader := shader;
      end;
    end;
    MvpAttr := FPrototype.Shader.Attribute['MVP'];
    OpacityUniform := FPrototype.Shader.Uniform['Opacity'];
    if Assigned(ColorAttr) and (ColorAttr.TypeLocation <> TShaderTypeLocations.slInstanceAttribute) then
      ColorAttr := nil;

    if Assigned(shader) then
    begin
      // hardware instancing
      ColorAttr := FPrototype.Shader.Attribute['a_Color'];
      HalfSizeAttr := FPrototype.Shader.Attribute['a_halfSize'];
      TexCoordPointAttr := FPrototype.Shader.Attribute['a_texCoordPoint'];
      TexCoordHalfSizeAttr := FPrototype.Shader.Attribute['a_texCoordHalfSize'];
      for i := 0 to Prototype.Shader.CountInstanceAttributes - 1 do
        AddInstancingParam(Prototype.Shader.InstanceAttribute[i]);
    end
    else
    begin
      // software instancing
      ColorAttr := FPrototype.Shader.Uniform['Color'];
      HalfSizeAttr := FPrototype.Shader.Uniform['halfSize'];
      TexCoordPointAttr := FPrototype.Shader.Uniform['texCoordPoint'];
      TexCoordHalfSizeAttr := FPrototype.Shader.Uniform['texCoordHalfSize'];
      OffsetDirAttr := FPrototype.Shader.Uniform['OFFSET_DIR'];

      if Assigned(MvpAttr) then
        AddInstancingParam(MvpAttr);
      if Assigned(ColorAttr) then
        AddInstancingParam(ColorAttr);

      if Assigned(HalfSizeAttr) then
        AddInstancingParam(HalfSizeAttr);
      if Assigned(TexCoordPointAttr) then
        AddInstancingParam(TexCoordPointAttr);
      if Assigned(TexCoordHalfSizeAttr) then
        AddInstancingParam(TexCoordHalfSizeAttr);
    end;
    UpdateVBO(nil);
  end;

end;

procedure TBlackSharkInstancing<T>.SetOpacity(AIndex: int32; const Value: BSFloat);
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit;
  CPUInstanceAttributes.Items[AIndex].FOpacity := Value;
end;

procedure TBlackSharkInstancing<T>.SetPosition(AIndex: int32; const Value: TVec3f);
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit;
  CPUInstanceAttributes.Items[AIndex].FPosition := Value;
  CPUInstanceAttributes.Items[AIndex].FUpdatedModelViewMatrix := true;
end;

procedure TBlackSharkInstancing<T>.SetScale(AIndex: int32; const Value: BSFloat);
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit;
  CPUInstanceAttributes.Items[AIndex].FScale := Value;
  CPUInstanceAttributes.Items[AIndex].FUpdatedModelViewMatrix := true;
end;


procedure TBlackSharkInstancing<T>.SetTexture(AIndex: int32; const Value: PTextureArea);
var
  pos, size: TVec2f;
  attrs: T;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit;
  attrs := CPUInstanceAttributes.Items[AIndex];
  attrs.FTexture := Value;
  if Assigned(HalfSizeAttr) then
  begin
    size := Value.Rect.Size*0.5;
    FGPUInstanceAttributes.WriteInstanceAttribute(attrs.Index, FLinkLocations[HalfSizeAttr.Location], size);
    size := Value.UV.Size*0.5;
    pos := Value.UV.Position + size;
    FGPUInstanceAttributes.WriteInstanceAttribute(attrs.Index, FLinkLocations[TexCoordPointAttr.Location], pos);
    FGPUInstanceAttributes.WriteInstanceAttribute(attrs.Index, FLinkLocations[TexCoordHalfSizeAttr.Location], size);
  end;
end;

procedure TBlackSharkInstancing<T>.SetVisible(AIndex: int32; const Value: boolean);
var
  attrs, exchanged: T;
begin
  if (AIndex < 0) or (AIndex >= FCPUInstanceAttributes.Count) then
    exit;

  attrs := CPUInstanceAttributes.Items[AIndex];
  if attrs.IsVisible = Value then
    exit;

  attrs.FIsVisible := Value;
  if Value then
  begin
    if FCountVisible <> AIndex then
    begin
      exchanged := FCPUInstanceAttributes.Items[FCountVisible];
      exchanged.FIndex := AIndex;
      attrs.FIndex := FCountVisible;
      FCPUInstanceAttributes.Exchange(attrs.FIndex, AIndex);
      FGPUInstanceAttributes.ExchangeInstanceAttributes(attrs.FIndex, AIndex);
    end;

    if FCountVisible = 0 then
      FPrototype.PersistenceVisibility := pvAlwaysVisible;

    //UpdateInstance(attrs);
    inc(FCountVisible);
  end else
  begin
    dec(FCountVisible);
    if AIndex < FCountVisible then
    begin
      exchanged := FCPUInstanceAttributes.Items[FCountVisible];
      exchanged.FIndex := AIndex;
      attrs.FIndex := FCountVisible;
      FCPUInstanceAttributes.Exchange(AIndex, attrs.FIndex);
      FGPUInstanceAttributes.ExchangeInstanceAttributes(AIndex, attrs.FIndex);
      if VBO > 0 then
        UpdateVBO(exchanged);
    end;

    if FCountVisible = 0 then
      FPrototype.PersistenceVisibility := pvAlwaysInvisible;

  end;
end;

procedure TBlackSharkInstancing<T>.UpdateVBO(AInstance: T);
var
  fullReload: boolean;
  i, j: Integer;
  shaderAttr: PShaderParametr;
  instAttr: TInstanceAttribute;
begin

  if (CountInstance = 0) or (MvpAttr = nil) then
  begin
    if VBO > 0 then
    begin
      glDeleteBuffers(1, @VBO);
      VBO := 0;
    end;
    exit;
  end;

  //FPrototype.Shader.UseProgram(true);

  {$ifndef ultibo}
  fullReload := (VBO = 0) or not Assigned(AInstance) or (FInstancesInVBOCount < FGPUInstanceAttributes.InstanceCount);
  if fullReload then
  begin
    if VBO = 0 then
    begin
      if FPrototype.VAO > 0 then
      begin
        glBindVertexArray(FPrototype.VAO);
        CreateVBO(VBO, GL_ARRAY_BUFFER, FGPUInstanceAttributes.Data, FGPUInstanceAttributes.DataSize);
        for i := 0 to Prototype.Shader.CountInstanceAttributes - 1 do
        begin
          shaderAttr := Prototype.Shader.InstanceAttribute[i];
          if shaderAttr.Location < 0 then
            continue;
          instAttr := FGPUInstanceAttributes.InstanceAttributes[FLinkLocations[shaderAttr.Location]];
          for j := 0 to SHADER_TYPE_CONTENT[shaderAttr.ParametrType].VectorsCount - 1 do
          begin
            glEnableVertexAttribArray(shaderAttr.Location + j);
            glVertexAttribPointer(shaderAttr.Location + j,
              SHADER_TYPE_CONTENT[shaderAttr.ParametrType].VectorSize,
              SHADER_TYPE_CONTENT[shaderAttr.ParametrType].GLPrimitieType,
              GL_FALSE,
              FGPUInstanceAttributes.InstanceAttributesSize,
              Pointer(instAttr.Offset + j*SHADER_TYPE_CONTENT[shaderAttr.ParametrType].PrimitiveSize*SHADER_TYPE_CONTENT[shaderAttr.ParametrType].VectorSize)
            );
            // Enable instancing - one MVP per instance
            glVertexAttribDivisor(shaderAttr.Location + j, 1);
          end;
        end;
        glBindVertexArray(GL_NONE);
      end
      else
        CreateVBO(VBO, GL_ARRAY_BUFFER, FGPUInstanceAttributes.Data, FGPUInstanceAttributes.DataSize);

    end else
    begin
      glBindBuffer(GL_ARRAY_BUFFER, VBO);
      glBufferData(GL_ARRAY_BUFFER, FGPUInstanceAttributes.DataSize, FGPUInstanceAttributes.Data, GL_STATIC_DRAW);
    end;

    FInstancesInVBOCount := FGPUInstanceAttributes.InstanceCount;

  end else
  {$endif}
  begin
    glBindBuffer(GL_ARRAY_BUFFER, VBO);
    i := AInstance.FIndex * FGPUInstanceAttributes.InstanceAttributesSize;
    glBufferSubData(GL_ARRAY_BUFFER, i, FGPUInstanceAttributes.InstanceAttributesSize, PByte(FGPUInstanceAttributes.Data) + i);
  end;
  {$ifdef DEBUG}
  CheckErrorGL('TBlackSharkInstancing<T>.TryCreateMvpVbo', tcProgramm, FPrototype.Shader.ProgramID);
  {$endif}
end;

procedure TBlackSharkInstancing<T>.UpadateAll;
var
  i: int32;
begin
  //Instances.Sort;

  for i := 0 to FCPUInstanceAttributes.Count - 1 do
    Update(FCPUInstanceAttributes.Items[i]);

end;

{ TBlackSharkParticles }

procedure TBlackSharkParticles<T, I, S>.Clear;
begin
  CountParticle := 0;
end;

constructor TBlackSharkParticles<T, I, S>.Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject);
var
  proto: TGraphicObject;
begin
  FRenderer := ARenderer;
  FParticles := TListParticles.Create;
  Distances := TListDistances.Create;
  Indexes := TListVec1s.Create;
  if AParticleBox <> nil then
  begin
    OwnProto := false;
    AParticleBox.StaticObject := false;
    SetParticlePrototype(AParticleBox);
  end else
  begin
    OwnProto := true;
    proto := TDefaultGraphicObject.Create(Self, nil, FRenderer.Scene);
    proto.StaticObject := false;
    TBlackSharkFactoryShapesP.GenerateCube(proto.Mesh, vec3(0.5, 0.5, 0.5));
    proto.ChangedMesh;
    SetParticlePrototype(proto);
  end;
  FParticlePrototype.Opacity := 0.0;
  FParticlePrototype.Color := BS_CL_GREEN;
  CreateShader;
  FParticlePrototype.Interactive := false;
end;

destructor TBlackSharkParticles<T, I, S>.Destroy;
begin
  Indexes.Free;
  Distances.Free;
  if OwnProto then
    FParticlePrototype.Free;
  FParticles.Free;
  inherited;
end;

(*
procedure TBlackSharkParticles<T, I, S>.DrawProto(Instance: PGraphicInstance);
begin
  if FCountParticle = 0 then
    exit;
  glBindBuffer ( GL_ARRAY_BUFFER, 0 );
  glUniformMatrix4fv( Shader.MVP^.Location, 1, GL_FALSE, @Instance.LastMVP );
  glVertexAttribPointer(Shader.FPosition.Location, 4, GL_FLOAT, GL_FALSE, SizeOf(TParticle), FParticles.ShiftData[0]);
  glVertexAttribPointer(Shader.FOpacity.Location, 1, GL_FLOAT, GL_FALSE, SizeOf(TParticle), @(PParticle(FParticles.ShiftData[0])^.Opacity));
  glVertexAttribPointer(Shader.FScale.Location, 1, GL_FLOAT, GL_FALSE, SizeOf(TParticle), @(PParticle(FParticles.ShiftData[0])^.Scale));
  //glVertexAttribPointer(Shader.FOpacity.Location, 1, GL_FLOAT, GL_FALSE, SizeOf(TParticle), Pointer(SizeOf(TVec4f)));
  //glVertexAttribPointer(Shader.FScale.Location, 1, GL_FLOAT, GL_FALSE, SizeOf(TParticle), Pointer(SizeOf(TVec4f)+SizeOf(BSFloat)));
  if FIsPoints then
    begin
    { show bitmap by points; very slowly glDrawArrays for GL_POINTS, looking for
     reasons in sources "libGLESv2.dll" ...}
    if FUseMultiColor then
      glVertexAttribPointer(TBlackSharkParticlePointShader(Shader).FColor.Location, 3, GL_FLOAT, GL_FALSE, SizeOf(TVec3f), FColors.ShiftData[0]) else
      glUniform3f(TBlackSharkParticlePointShaderSingleColor(Shader).FColor.Location, FDefaultColor.r, FDefaultColor.g, FDefaultColor.b);
    glDrawArrays(GL_POINTS, 0, FParticles.Count);
    end else
    begin
    { show bitmap from texture areas }
    FParticlePrototype.Scene.UseTexture(FParticlePrototype.Texture^.Texture);
    if FUseUV then
      begin
      glVertexAttribPointer(TBlackSharkParticleMultiUVTextureShader(Shader).UV.Location, 2,
        GL_FLOAT, GL_FALSE, SizeOf(TVec2f), FUVAreas.ShiftData[0]);
      glVertexAttribPointer(TBlackSharkParticleMultiUVTextureShader(Shader).Delta.Location, 2,
        GL_FLOAT, GL_FALSE, SizeOf(TVec2f), FAreas.ShiftData[0]);
      if FUseColor then
        begin
        if FUseMultiColor then
          glVertexAttribPointer(TBlackSharkParticleMultiUVAndColorShader(Shader).FUVColor.Location, 3, GL_FLOAT, GL_FALSE, SizeOf(TVec3f), FColors.ShiftData[0])  else
        if FReplaceColor then
          begin
          //glUniform3f(TBlackSharkParticleMultiUVAndSingleColorShader(Shader).FUVColor.Location, FDefaultColor.r, FDefaultColor.g, FDefaultColor.b);
          glUniform3fv(TBlackSharkParticleMultiUVAndReplaceColorShader(Shader).FHLS.Location, 1, @HLSDefCol);
          end else
          glUniform3fv(TBlackSharkParticleMultiUVAndSingleColorShader(Shader).FColor.Location, 1, @FDefaultColor);
        end;
      end else
      begin
      glUniform2fv( TBlackSharkParticleTextureShader(Shader).FUV^.Location, 4, @UV );
      glUniform3fv( TBlackSharkParticleTextureShader(Shader).FQuad^.Location, 4, Pointer(@Quad[0]) );    // FParticlePrototype.Mesh.VertexesData
      end;
    glDrawArrays(GL_TRIANGLES, 0, FParticles.Count);
    end;
end;

  *)

function TBlackSharkParticles<T, I, S>.GetCapacity: int32;
begin
  if FIsPoints then
    Result := FParticles.Capacity
  else
    Result := FParticles.Capacity shr 2;
end;

function TBlackSharkParticles<T, I, S>.GetCountParticle: int32;
begin
  Result := FCountParticle;
end;

function TBlackSharkParticles<T, I, S>.GetParticlePrototype: TGraphicObject;
begin
  Result := FParticlePrototype;
end;

{function TBlackSharkParticles<T, I, S>.GetColor(AIndex: int32): TVec3f;
begin
  if FIsPoints then
    Result := FColors.Items[index] else
    Result := FColors.Items[index*6];
end;

function TBlackSharkParticles<T, I, S>.GetOpacity(AIndex: int32): BSFloat;
begin
  if FIsPoints then
    Result := FParticles.Items[index].Opacity else
    Result := FParticles.Items[index*6].Opacity;
end;

function TBlackSharkParticles<T, I, S>.GetScale(AIndex: int32): BSFloat;
begin
  if FIsPoints then
    Result := FParticles.Items[index].Scale else
    Result := FParticles.Items[index*6].Scale;
end; }

function TBlackSharkParticles<T, I, S>.GetPosition(AIndex: int32): TVec3f;
begin
  if FIsPoints then
    Result := TVec3f(FParticles.Items[AIndex].Position)
  else
    Result := TVec3f((FParticles.Items[AIndex*4 + 1].Position + FParticles.Items[AIndex*4].Position)*0.5);
end;

function TBlackSharkParticles<T, I, S>.GetTexture: PTextureArea;
begin
  Result := FTexture;
end;

{class function TBlackSharkParticles<T, I, S>.Particle(const Position: TVec4f; Opacity, Scale: BSFloat): TParticle;
begin
  Result.Position := Position;
  Result.Opacity := Opacity;
  Result.Scale := Scale;
end;}

procedure TBlackSharkParticles<T, I, S>.Remove(AIndex: int32);
var
  off_end: int32;
  off_start: int32;
begin
  off_end := FCountParticle - 1;
  if (FCountParticle = 0) or (AIndex > off_end) then
    exit;
  if (FCountParticle > 1) and (AIndex < off_end) then
  begin
    FParticles.Items[AIndex] := FParticles.Items[off_end];
    off_end := (off_end) * 6;
    off_start := AIndex * 6;
    Indexes.Items[off_start    ] := Indexes.Items[off_end];
    Indexes.Items[off_start + 1] := Indexes.Items[off_end + 1];
    Indexes.Items[off_start + 2] := Indexes.Items[off_end + 2];
    Indexes.Items[off_start + 3] := Indexes.Items[off_end + 3];
    Indexes.Items[off_start + 4] := Indexes.Items[off_end + 4];
    Indexes.Items[off_start + 5] := Indexes.Items[off_end + 5];
    if FIsPoints then
    begin
      //FColors.Items[index] := FColors.Items[off_end];
      //FColors.Count := off_end;
    end else
    begin
      move(PByte(FParticles.ShiftData[off_end])^, pByte(FParticles.ShiftData[off_end])^, SizeOf(TParticle)*6);
    end;
  end;

  FParticles.Count := off_end;

  dec(FCountParticle);
end;

(*procedure TBlackSharkParticles<T, I, S>.SelectShader;
begin
  if FIsPoints then
    begin
    if FUseMultiColor then
      begin
      if FColors = nil then
        begin
        FColors := TListVec<TVec3f>.Create;
        FColors.DefaultValue := vec3(FDefaultColor.x, FDefaultColor.y, FDefaultColor.z);
        end;
      FParticlePrototype.Shader := TBlackSharkParticlePointShader(FParticlePrototype.Scene.ShaderManager.Load(
        'ParticlesPoint', TBlackSharkParticlePointShader));
      end else
      begin
      FParticlePrototype.Shader := TBlackSharkParticlePointShaderSingleColor(FParticlePrototype.Scene.ShaderManager.Load(
        'ParticlesPoint2', TBlackSharkParticlePointShaderSingleColor));
      if FColors <> nil then
        FreeAndNil(FColors);
      end;
    end else
  if FUseUV then
    begin
    { for every particle self texture coordinates }
    if FUseColor then
      begin
      { for every particle self color ? }
      if FUseMultiColor then
        begin
        FParticlePrototype.Shader := TBlackSharkParticleMultiUVAndColorShader(FParticlePrototype.Scene.ShaderManager.Load(
          'ParticlesQuad3', TBlackSharkParticleMultiUVAndColorShader));
        if FColors = nil then
          begin
          FColors := TListVec<TVec3f>.Create;
          FColors.DefaultValue := vec3(FDefaultColor.x, FDefaultColor.y, FDefaultColor.z);
          end;
        end else
      if FReplaceColor then
        begin
        FParticlePrototype.Shader := TBlackSharkParticleMultiUVAndSingleColorShader(FParticlePrototype.Scene.ShaderManager.Load(
          'ParticlesQuad4', TBlackSharkParticleMultiUVAndSingleColorShader));
        if FColors <> nil then
          FreeAndNil(FColors);
        end else
        begin
        FParticlePrototype.Shader := TBlackSharkParticleMultiUVAndSingleColorShader(FParticlePrototype.Scene.ShaderManager.Load(
          'ParticlesQuad5', TBlackSharkParticleMultiUVAndSingleColorShader));
        if FColors <> nil then
          FreeAndNil(FColors);
        end;
      end else
      begin
      { every particle draws only from texture }
      FParticlePrototype.Shader := TBlackSharkParticleTextureShader(FParticlePrototype.Scene.ShaderManager.Load(
        'ParticlesQuad2', TBlackSharkParticleMultiUVTextureShader));
      if FColors <> nil then
        FreeAndNil(FColors);
      end;
    end else
    begin
    { single texture coordinates (as uniform) }
    FParticlePrototype.Shader := TBlackSharkParticleTextureShader(FParticlePrototype.Scene.ShaderManager.Load(
      'ParticlesQuad', TBlackSharkParticleTextureShader));
    if FColors <> nil then
      FreeAndNil(FColors);
    end;
  Shader := TBlackSharkParticleShader(FParticlePrototype.Shader);
end; *)

procedure TBlackSharkParticles<T, I, S>.SetCapacity(const Value: int32);
begin
  if FParticles.Capacity = Value then
    exit;
  //FCapacity := Value;
  if FIsPoints then
  begin
    FParticles.Capacity := Value;
    //FColors.Capacity := FParticles.Capacity;
    //FUVAreas.Clear;
    //FAreas.Clear;
  end else
  begin
    FParticles.Capacity := Value shl 2;
    Indexes.Count := Value*6;
    //FUVAreas.Capacity := FParticles.Capacity;
    //FAreas.Capacity := FParticles.Capacity;
  end;
  Distances.Capacity := Value;
end;

{
procedure TBlackSharkParticles<T, I, S>.SetColor(index: int32; const Value: TVec3f);
begin
  if not FUseMultiColor then
    exit;
  if index < FCountParticle then
    FColors.Items[index] := Value;
end;  }

procedure TBlackSharkParticles<T, I, S>.SetCountParticle(const Value: int32);
var
  ptr: PArrayShorti;
  ind: Smallint;
  i, j: int32;
  was_part: int32;
begin
  if FCountParticle = Value then
    exit;
  was_part := FCountParticle;
  FCountParticle := Value;
  Distances.Count := FCountParticle;
  if FIsPoints then
  begin
    FParticles.Count := FCountParticle;
    {if FColors <> nil then
      begin
      if FParticles.Capacity <> FColors.Capacity then
        FColors.Capacity := FParticles.Capacity;
      FColors.Count := FCountParticle;
      end;
    FUVAreas.Clear;
    FAreas.Clear;  }
    Indexes.Count := FCountParticle;
  end else
  begin
    FParticles.Count := FCountParticle shl 2;// * 6; // evry particle is a quad texture
    Indexes.Count := FCountParticle * 6;
    {FUVAreas.Count := FParticles.Count;
    FAreas.Count := FParticles.Count;
    if FColors <> nil then
      FColors.Count := FParticles.Count;}
    if FCountParticle > was_part then
    begin
      ptr := Indexes.ShiftData[0];
      j := was_part*6;

      { every particle is described by four vertexes and six indexes }

      for i := was_part to FCountParticle - 1 do
      begin
        ind := (i shl 2) mod MAX_COUNT_PARTICLE;
        ptr[j+0] := ind;
        ptr[j+1] := ind+1;
        ptr[j+2] := ind+2;
        ptr[j+3] := ind;
        ptr[j+4] := ind+1;
        ptr[j+5] := ind+3;
        inc(j, 6);
      end;

    end;
  end;
end;

{procedure TBlackSharkParticles<T, I, S>.SetDefaultColor(const Value: TColor4f);
begin
  FDefaultColor := Value;
  HLSDefCol := RGBtoHLS(vec3(FDefaultColor.x, FDefaultColor.y, FDefaultColor.z));
  //if FColors <> nil then
  //  FColors.DefaultValue := vec3(FDefaultColor.x, FDefaultColor.y, FDefaultColor.z);
  //BrightnessDefCol := 0.299*FDefaultColor.r + 0.587*FDefaultColor.g + 0.114*FDefaultColor.b;
end;  }

{procedure TBlackSharkParticles<T, I, S>.SetOpacity(index: int32; const Value: BSFloat);
var
  off: int32;
begin
  if index >= FCountParticle then
    exit;
  if FIsPoints then
    begin
    PParticle(FParticles.ShiftData[index]).Opacity := Value;
    end else
    begin
    off := index*6;
    //FParticles.Items[index]
    PParticle(FParticles.ShiftData[off+0]).Opacity := Value;
    PParticle(FParticles.ShiftData[off+1]).Opacity := Value;
    PParticle(FParticles.ShiftData[off+2]).Opacity := Value;
    PParticle(FParticles.ShiftData[off+3]).Opacity := Value;
    PParticle(FParticles.ShiftData[off+4]).Opacity := Value;
    PParticle(FParticles.ShiftData[off+5]).Opacity := Value;
    end;
end;  }

procedure TBlackSharkParticles<T, I, S>.SetParticlePrototype(const Value: TGraphicObject);
begin
  { return old draw instanse method }
  //if FParticlePrototype <> nil then
  //  FParticlePrototype.DrawInstance := GIDrawDefault;
  FParticlePrototype := Value;
  { remember default draw instanse method }
  {if FParticlePrototype <> nil then
    begin
    GIDrawDefault := FParticlePrototype.DrawInstance;
    end;}
end;

procedure TBlackSharkParticles<T, I, S>.SetPosition(index: int32; const Value: TVec3f);
var
  ptr_part: PParticleArray;
  i: int32;
begin
  if index >= FCountParticle then
    CountParticle := index + 1;
  Distances.Items[index] := PlaneDotProduct(FRenderer.Frustum.Frustum.P[TBoxPlanes.bpNear], Value);
  if FIsPoints then
  begin
    PParticle(FParticles.ShiftData[index]).Position := vec4(Value.x, Value.y, Value.z, 0.0);
  end else
  begin
    i := index shl 2;
    ptr_part := FParticles.ShiftData[i];
    ptr_part[0].Position := vec4(Value.x + Quad[0].x, Value.y + Quad[0].y, Value.z, 0);
    ptr_part[1].Position := vec4(Value.x + Quad[1].x, Value.y + Quad[1].y, Value.z, 1);
    ptr_part[2].Position := vec4(Value.x + Quad[2].x, Value.y + Quad[2].y, Value.z, 2);
    ptr_part[3].Position := vec4(Value.x + Quad[3].x, Value.y + Quad[3].y, Value.z, 3);
  end;
end;

{procedure TBlackSharkParticles<T, I, S>.SetScale(index: int32; const Value: BSFloat);
var
  off: int32;
begin
  if index >= FCountParticle then
    CountParticle := index+1;
  if FIsPoints then
    begin
    PParticle(FParticles.ShiftData[index]).Scale := Value;
    end else
    begin
    off := index*6;
    PParticle(FParticles.ShiftData[off+0]).Scale := Value;
    PParticle(FParticles.ShiftData[off+1]).Scale := Value;
    PParticle(FParticles.ShiftData[off+2]).Scale := Value;
    PParticle(FParticles.ShiftData[off+3]).Scale := Value;
    PParticle(FParticles.ShiftData[off+4]).Scale := Value;
    PParticle(FParticles.ShiftData[off+5]).Scale := Value;
    end;
end; }

procedure TBlackSharkParticles<T, I, S>.SetTexture(const Value: PTextureArea);
begin
  if Value = FTexture then
    exit;
  FTexture := Value;
  if Assigned(FTexture) then
  begin
    FTextureHolder := Value.Texture;
    FillBaseQuad;
  end else
    FTextureHolder := nil;
end;

procedure TBlackSharkParticles<T, I, S>.DoCreateShader;
var
  f, v: string;
begin
  GetShaderCode(v, f);
  FParticlePrototype.Shader := BSShaderManager.Load(ClassName, AnsiString(v), AnsiString(f), S);
end;

procedure TBlackSharkParticles<T, I, S>.DoSort(L, R: int32);
var
  i, j, mul_i, mul_j: int32;
  P, Q: BSFloat;
  pat: TParticle;
  k: int8;
begin

  repeat
    i := L;
    j := R;
    P := DistancesData^[ ((L + R) shr 1) ];

    repeat

      while P < DistancesData^[i] do
       inc(i);

      while P > DistancesData^[j] do
       dec(j);

      if i <= j then
      begin
        Q := DistancesData^[i];
        DistancesData^[i] := DistancesData^[j];
        DistancesData^[j] := Q;
        if FIsPoints then
        begin
          pat := ParticlesData^[i];
          ParticlesData^[i] := ParticlesData^[j];
          ParticlesData^[j] := pat;
          //Indexes.Exchange(i, j);
        end else
        begin
//          mul_i := i*6;
//          mul_j := j*6;
          {for k := 0 to 5 do
            Indexes.Exchange(mul_i + k, mul_j + k);}
          mul_i := i shl 2;
          mul_j := j shl 2;
          for k := 0 to 3 do
          begin
            pat := ParticlesData^[mul_i + k];
            ParticlesData^[mul_i + k] := ParticlesData^[mul_j + k];
            ParticlesData^[mul_j + k] := pat;
          end;
        end;
        inc(i);
        dec(j);
      end;

    until i > j;

    // sort the smaller range recursively
    // sort the bigger range via the loop
    // Reasons: memory usage is O(log(n)) instead of O(n) and loop is faster than recursion
    if j - L < R - i then
    begin
      if L < j then
        DoSort(L, j);
      L := i;
    end else
    begin
      if i < R then
        DoSort(i, R);
      R := j;
    end;
  until L >= R;

end;

procedure TBlackSharkParticles<T, I, S>.FillBaseQuad;
var
  w, h: BSFloat;
begin
  if (FTexture = nil) then
    exit;
  w := BSConfig.VoxelSize * FTexture.Rect.Width * 0.5;
  h := BSConfig.VoxelSize * FTexture.Rect.Height * 0.5;
  Quad[0] := vec3(-w, -h, 0.0);
  Quad[1] := vec3( w,  h, 0.0);
  Quad[2] := vec3(-w,  h, 0.0);
  Quad[3] := vec3( w, -h, 0.0);
  UV[0] := vec2(FTexture.UV.U, FTexture.UV.V);
  UV[1] := vec2(FTexture.UV.U + FTexture.UV.Width, FTexture.UV.V + FTexture.UV.Height);
  UV[2] := vec2(FTexture.UV.U,  FTexture.UV.V + FTexture.UV.Height);
  UV[3] := vec2(FTexture.UV.U + FTexture.UV.Width, FTexture.UV.V);
end;

procedure TBlackSharkParticles<T, I, S>.Sort;
begin
  DistancesData := Distances.Data;
  ParticlesData := FParticles.Data;
  DoSort(0, Distances.Count - 1);
end;

procedure TBlackSharkParticles<T, I, S>.TDefaultGraphicObject.AfterConstruction;
begin
  inherited;
  if FMesh = nil then
    Mesh := CreateMesh;
end;

class function TBlackSharkParticles<T, I, S>.TDefaultGraphicObject.CreateMesh: TMesh;
begin
  Result := TMeshP.Create;
end;

{ TParticlesSingleUV }

constructor TParticlesSingleUV.Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject);
begin
  inherited;
  FParticlePrototype.DrawInstance := DrawProto;
end;

procedure TParticlesSingleUV.CreateShader;
begin
  DoCreateShader;
  Supports(FParticlePrototype.Shader, ITexturedParticleShader, Shader);
end;

procedure TParticlesSingleUV.DrawProto(Instance: PRendererGraphicInstance);
var
  i, pos_ar, pos_ind: int32;
  step: int32;
begin
  if FCountParticle = 0 then
    exit;

  glBindBuffer(GL_ARRAY_BUFFER, 0);
  glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0); // define draw method by indexes
  Shader.UseProgram(true);
  glUniformMatrix4fv( Shader.MVP^.Location, 1, GL_FALSE, @Instance.LastMVP );
  { show bitmap from texture areas }
  BSTextureManager.UseTexture(FTexture^.Texture);
  glUniform2fv(Shader.UV^.Location, 4, @UV);
  //glUniform3fv( TBlackSharkParticleTextureShader(Shader).FQuad^.Location, 4, Pointer(@Quad[0]) );    // FParticlePrototype.Mesh.VertexesData
  //glVertexAttrib1f
  i := 0;
  pos_ar := 0;
  pos_ind := 0;
  while i < FCountParticle do
  begin
    if i + TParticlesSingleUV.MAX_COUNT_PARTICLE_ONE_OF_FOUR > FCountParticle then
      step := FCountParticle - i
    else
      step := TParticlesSingleUV.MAX_COUNT_PARTICLE_ONE_OF_FOUR;
    glVertexAttribPointer(Shader.Position.Location, 4, GL_FLOAT, GL_FALSE, SizeOf(TParticle), FParticles.ShiftData[pos_ar]);
    if FIsPoints then
    begin
      { show bitmap by points; very slowly glDrawArrays for GL_POINTS, look for
       reasons in sources "libGLESv2.dll" ...}
      //if FUseMultiColor then
      //  glVertexAttribPointer(TBlackSharkParticlePointShader(Shader).FColor.Location, 3, GL_FLOAT, GL_FALSE, SizeOf(TVec3f), FColors.ShiftData[0]) else
      //  glUniform3f(TBlackSharkParticlePointShaderSingleColor(Shader).FColor.Location, FDefaultColor.r, FDefaultColor.g, FDefaultColor.b);
      glDrawArrays(GL_POINTS, 0, FParticles.Count);
    end else
    begin
      glDrawElements(GL_TRIANGLES, step*6, GL_UNSIGNED_SHORT, Indexes.ShiftData[pos_ind]);
    end;
    inc(pos_ind, step * 6);
    inc(pos_ar, step shl 2);
    inc(i, step);
  end;
end;

procedure TParticlesSingleUV.GetShaderCode(out Vertex, Fragment: string);
begin
  inherited;
  Vertex := VSH;
  Fragment := FSH;
end;

{ TParticlesMultiUV }

constructor TParticlesMultiUV<I, S>.Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject);
begin
  inherited;
  FParticlePrototype.DrawInstance := DrawProto;
end;

procedure TParticlesMultiUV<I, S>.CreateShader;
begin
  DoCreateShader;
  Supports(FParticlePrototype.Shader, IParticlesMultiUVShader, Shader);
end;

procedure TParticlesMultiUV<I, S>.DrawProto(Instance: PRendererGraphicInstance);
var
  i, pos_ar, pos_ind: int32;
  step: int32;
begin
  if FCountParticle = 0 then
    exit;

  // define draw method by indexes
  glBindBuffer(GL_ARRAY_BUFFER, 0);
  glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0);

  Shader.UseProgram(true);

  glUniformMatrix4fv(Shader.MVP^.Location, 1, GL_FALSE, @Instance.LastMVP);
  { show bitmap from texture areas }
  BSTextureManager.UseTexture(FTexture^.Texture);
  i := 0;
  pos_ar := 0;
  pos_ind := 0;
  while i < FCountParticle do
  begin
    if i + MAX_COUNT_PARTICLE_ONE_OF_FOUR > FCountParticle then
      step := FCountParticle - i
    else
      step := MAX_COUNT_PARTICLE_ONE_OF_FOUR;
    glVertexAttribPointer(Shader.Position.Location, 4, GL_FLOAT, GL_FALSE, SizeOf(TParticle), FParticles.ShiftData[pos_ar]);
    glVertexAttribPointer(Shader.UVPosition.Location, 2,
      GL_FLOAT, GL_FALSE, SizeOf(TParticle), @(PParticle(FParticles.ShiftData[pos_ar])^.Data));

    if FIsPoints then
    begin
      { TODO: draw points }
      { show bitmap by points; very slowly glDrawArrays for GL_POINTS, look for
       reasons in sources "libGLESv2.dll" ...}
      //if FUseMultiColor then
      //  glVertexAttribPointer(TBlackSharkParticlePointShader(Shader).FColor.Location, 3, GL_FLOAT, GL_FALSE, SizeOf(TVec3f), FColors.ShiftData[0]) else
      //  glUniform3f(TBlackSharkParticlePointShaderSingleColor(Shader).FColor.Location, FDefaultColor.r, FDefaultColor.g, FDefaultColor.b);
      //glDrawArrays(GL_POINTS, 0, FParticles.Count);
    end else
    begin
      glDrawElements(GL_TRIANGLES, step*6, GL_UNSIGNED_SHORT, Indexes.ShiftData[pos_ind]);
    end;
    inc(pos_ind, step*6);
    inc(pos_ar, step shl 2);
    inc(i, step);
  end;
end;

function TParticlesMultiUV<I, S>.GetPosition(AIndex: int32): TVec3f;
begin
  Result := TVec3f(FParticles.Items[AIndex*4].Position + FParticles.Items[AIndex*4 + 1].Position) * 0.5;
end;

function TParticlesMultiUV<I, S>.GetPositionUV(AIndex: int32): TVec2f;
begin
  Result := FParticles.Items[AIndex*4].Data;
end;

function TParticlesMultiUV<I, S>.GetRect(AIndex: int32): TRectBSF;
var
  ptr_part: PParticleArray;
begin
  ptr_part := PParticleArray(FParticles.ShiftData[AIndex*4]);
  Result.Position := ptr_part[0].Data;
  Result.Size := ptr_part[1].Data - Result.Position;
end;

procedure TParticlesMultiUV<I, S>.GetShaderCode(out Vertex, Fragment: string);
begin
  inherited;
  Vertex := TParticlesMultiUVShader.VSH;
  Fragment := TParticlesMultiUVShader.FSH
end;

procedure TParticlesMultiUV<I, S>.SetPosition(index: int32; const Value: TVec3f);
var
  h: TVec2f;
  ptr_part: PParticleArray;
begin
  ptr_part := FParticles.ShiftData[index shl 2];
  h := (ptr_part[1].Position.xy - ptr_part[0].Position.xy)*0.5;
  ptr_part[0].Position := vec4(Value.x - h.x, Value.y - h.y, Value.z, 0);
  ptr_part[1].Position := vec4(Value.x + h.x, Value.y + h.y, Value.z, 1);
  ptr_part[2].Position := vec4(Value.x - h.x, Value.y + h.y, Value.z, 2);
  ptr_part[3].Position := vec4(Value.x + h.x, Value.y - h.y, Value.z, 3);
end;

procedure TParticlesMultiUV<I, S>.SetPositionUV(index: int32; const Value: TVec2f);
var
  ptr_part: PParticleArray;
  size: TVec2f;
begin
  if index >= FCountParticle then
    CountParticle := index + 1;
  ptr_part := PParticleArray(FParticles.ShiftData[index*4]);
  size := ptr_part[1].Position.xy - ptr_part[0].Position.xy;
  ptr_part[0].Data := Value;
  ptr_part[1].Data := Value + size;
  ptr_part[2].Data := vec2(Value.x + size.x, Value.y);
  ptr_part[3].Data := vec2(Value.x, Value.y + size.y);
end;

procedure TParticlesMultiUV<I, S>.Change(Index: int32; const Position: TVec3f; const Rect: TTextureRect);
var
  ptr_part: PParticleArray;
  i: int32;
  h: TVec2f;
begin
  if index >= FCountParticle then
    CountParticle := index + 1;
  i := index shl 2; // * 4

  h := Rect.Rect.Size * 0.5;
  ptr_part := FParticles.ShiftData[i];
  ptr_part[0].Position := vec4(Position.x - h.x, Position.y - h.y, Position.z, 0);
  ptr_part[1].Position := vec4(Position.x + h.x, Position.y + h.y, Position.z, 1);
  ptr_part[2].Position := vec4(Position.x - h.x, Position.y + h.y, Position.z, 2);
  ptr_part[3].Position := vec4(Position.x + h.x, Position.y - h.y, Position.z, 3);
  ptr_part[0].Data := vec2(Rect.UV.U, Rect.UV.V + Rect.UV.Height);
  ptr_part[1].Data := vec2(Rect.UV.U + Rect.UV.Width, Rect.UV.V);
  ptr_part[2].Data := Rect.UV.Position;
  ptr_part[3].Data := Rect.UV.Position + Rect.UV.Size;
end;

procedure TParticlesMultiUV<I, S>.SetRect(index: int32; const Value: TRectBSF);
var
  ptr_part: PParticleArray;
  //pos: TVec3f;
begin
  if index >= FCountParticle then
    CountParticle := index + 1;
  //pos := GetPosition(index);
  ptr_part := PParticleArray(FParticles.ShiftData[index*4]);
  {ptr_part[0].Data := Value.Position;
  ptr_part[1].Data := Value.Position + Value.Size;
  ptr_part[2].Data := vec2(Value.Position.x + Value.x, Value.Position.y);
  ptr_part[3].Data := vec2(Value.Position.x, Value.Position.y + Value.y);}
  ptr_part[0].Data := vec2(Value.Position.x, Value.Position.y + Value.y);
  ptr_part[1].Data := vec2(Value.Position.x + Value.x, Value.Position.y);
  ptr_part[2].Data := Value.Position;
  ptr_part[3].Data := Value.Position + Value.Size;
      {
      FUVAreas.Items[off + 0] := vec2(Rect.UV.U, Rect.UV.V + Rect.UV.Height);
      FUVAreas.Items[off + 1] := vec2(Rect.UV.U + Rect.UV.Width, Rect.UV.V);
      FUVAreas.Items[off + 2] := Rect.UV.Position;
      FUVAreas.Items[off + 3] := vec2(Rect.UV.U, Rect.UV.V + Rect.UV.Height);
      FUVAreas.Items[off + 4] := vec2(Rect.UV.U + Rect.UV.Width, Rect.UV.V);
      FUVAreas.Items[off + 5] := vec2(Rect.UV.U + Rect.UV.Width, Rect.UV.V + Rect.UV.Height);
      }
end;

{ TParticlesMultiUVSingleColor }

constructor TParticlesMultiUVSingleColor.Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject);
begin
  inherited;
  FParticlePrototype.DrawInstance := DrawProto;
  HLS := RGBtoHLS(vec3(FColor.x, FColor.y, FColor.z));
end;

procedure TParticlesMultiUVSingleColor.CreateShader;
begin
  DoCreateShader;
  Supports(FParticlePrototype.Shader, IParticlesMultiUVSingleColorShader, Shader);
end;

procedure TParticlesMultiUVSingleColor.DrawProto(Instance: PRendererGraphicInstance);
var
  i, pos_ar, pos_ind: int32;
  step: int32;
begin
  if FCountParticle = 0 then
    exit;

  // define draw method by indexes
  glBindBuffer(GL_ARRAY_BUFFER, 0);
  glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0);

  Shader.UseProgram(true);
  glUniformMatrix4fv(Shader.MVP^.Location, 1, GL_FALSE, @Instance.LastMVP);

  if TranslateColorAsHLS then
    glUniform3fv(Shader.Color^.Location, 1, @HLS)
  else
    glUniform3fv(Shader.Color^.Location, 1, @FColor);

  { show bitmap from texture areas }
  BSTextureManager.UseTexture(FTexture^.Texture);
  i := 0;
  pos_ar := 0;
  pos_ind := 0;
  while i < FCountParticle do
  begin
    if i + MAX_COUNT_PARTICLE_ONE_OF_FOUR > FCountParticle then
      step := FCountParticle - i
    else
      step := MAX_COUNT_PARTICLE_ONE_OF_FOUR;

    glVertexAttribPointer(Shader.Position.Location, 4, GL_FLOAT, GL_FALSE, SizeOf(TParticle), FParticles.ShiftData[pos_ar]);
    glVertexAttribPointer(Shader.UVPosition.Location, 2,
      GL_FLOAT, GL_FALSE, SizeOf(TParticle), @(PParticle(FParticles.ShiftData[pos_ar])^.Data));


    if FIsPoints then
    begin
      { TODO: draw points }
      { show bitmap by points; very slowly glDrawArrays for GL_POINTS, look for
       reasons in sources "libGLESv2.dll" ...}
      //  glUniform3f(TBlackSharkParticlePointShaderSingleColor(Shader).FColor.Location, FDefaultColor.r, FDefaultColor.g, FDefaultColor.b);
      glDrawArrays(GL_POINTS, 0, FParticles.Count);
    end else
    begin
      glDrawElements (GL_TRIANGLES, step * 6, GL_UNSIGNED_SHORT, Indexes.ShiftData[pos_ind]);
    end;

    inc(pos_ar, step shl 2);
    inc(pos_ind, step * 6);
    inc(i, step);
  end;
end;

function TParticlesMultiUVSingleColor.GetColor: TVec4f;
begin
  Result := FColor;
end;

procedure TParticlesMultiUVSingleColor.GetShaderCode(out Vertex, Fragment: string);
begin
  inherited;
  Vertex := TParticlesMultiUVShader.VSH;
  Fragment := TParticlesMultiUVSingleColorShader.FSH_Col;
end;

procedure TParticlesMultiUVSingleColor.SetColor(const Value: TVec4f);
begin
  FColor := Value;
  HLS := RGBtoHLS(vec3(FColor.x, FColor.y, FColor.z));
end;

{ TParticlesMultiUVReplaceSingleColor }

constructor TParticlesMultiUVReplaceSingleColor.Create(ARenderer: TBlackSharkRenderer; AParticleBox: TGraphicObject);
begin
  inherited;
  TranslateColorAsHLS := true;
end;

procedure TParticlesMultiUVReplaceSingleColor.GetShaderCode(out Vertex, Fragment: string);
begin
  inherited;
  Vertex := TParticlesMultiUVShader.VSH;
  Fragment := TParticlesMultiUVSingleColorShader.FSH_COL_REP;
end;

{ TBlackSharkInstancing2d }

constructor TBlackSharkInstancing2d.Create(ARenderer: TBlackSharkRenderer; APrototype: TCanvasObject);
begin
  Assert(APrototype.Data.InheritsFrom(TObjectVertexes));
  inherited Create(ARenderer, TObjectVertexes(APrototype.Data));
  FPrototypeCanvasObject := APrototype;
end;

function TBlackSharkInstancing2d.GetPosition2d(AIndex: int32): TVec2f;
begin
  Result := CPUInstanceAttributes.Items[AIndex].Positions2d;
end;

procedure TBlackSharkInstancing2d.SetPosition2d(AIndex: int32; const AValue: TVec2f);
begin
  PrototypeCanvasObject.Angle := GetAngle(AIndex);
  PrototypeCanvasObject.Position2d := AValue;
  SetPosition(AIndex, PrototypeCanvasObject.Data.Position);
  CPUInstanceAttributes.Items[AIndex].FPositions2d := AValue;
end;

{ TCPUInstanceAttributes }

constructor TCPUInstanceAttributes.Create(AData: Pointer);
begin
  //Pointer(AFacade) := Pointer(AOwner);
  FData := AData;
  FOpacity := 1;
  FScale := 1.0;
end;

destructor TCPUInstanceAttributes.Destroy;
begin
  //Pointer(FOwner) := nil;
  inherited;
end;

end.
