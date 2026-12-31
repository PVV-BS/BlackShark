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


{
  Implements 3d scene with base operations:
    - a pick objects;
    - events of show/hide objects;
    - an order draw objects;

}
unit bs.scene;

{$I BlackSharkCfg.inc}

interface

uses
    Classes
  , SysUtils
  , math

  , bs.geometry.kdtree
  , bs.basetypes
  , bs.math
  , bs.events
  , bs.utils
  , bs.mesh
  , bs.collections
  , bs.shader.intf
  ;

type

  { Forward declarations }

  TBScene             = class;
  TGraphicObject      = class;
  TGraphicObjectClass = class of TGraphicObject;

  TListGraphicObjects = TListVec<TGraphicObject>;

  { GL_CULL_FACE mode options }
  TDrawSide = (dsAll, dsFront, dsBack);

  TBeforeDrawMethod = procedure(Item: TGraphicObject) of object;
  TListBeforeDrawMethods = array of TBeforeDrawMethod;

  TDrawInstanceMethod = procedure(const MVP: TMatrix4f) of object;
  TEventInstanceNotify = procedure(Instance: TGraphicObject) of object;
  IEventInstanceShaderChanged = IBEmptyEvent;
  IEventInstanceShaderChangedObserver = IBEmptyEventObserver;

  TPersistenceVisibility = (
    pvNone,            // object is drawn only when it hit into frustum
    pvAlwaysVisible,   // object is always drawn
    pvAlwaysInvisible  // object is never drawn
  );

  { TGraphicObject
    The base unit for draw in a scene; contains one or more TGraphicObject;
    the each instance defines transformations a property Shape (mesh); in fact,
    the object can displayed many times by way generate instances in function
    AddInstance }

  TGraphicObject = class
  private
    FIndex: int32;
    { BoundingBox = FMesh.FBoundingBox * FProdStackModelMatrix; }
    FBoundingBox: TBox3f;
    { variables below describe current instance conditions }
    { transformations; all transformations to exert influence on children of Owner }
    { position relatively Parent }
    FPosition: TVec3f;
    FScale: TVec3f;
    FProdParentScale: TVec3f;
    FAngle: TVec3f;
    { quaternion for define space orientation }
    FQuaternion: TQuaternion;
    /////////////////////
    { autochange when change Position, Scale and Angle }
    FModelMatrix: TMatrix4f;
    { counter change ModelMatrix }
    //ChangeModelMatrix: int32;
    { product matrices all parents }
    FProdStackModelMatrix: TMatrix4f;
    { allows mouse and keyboard events to be accepted }
    FInteractive: boolean;
    { allows the instance to be dragged }
    FDragResolve: boolean;
    { allows automatic instance selection in the scene; default is true }
    FSelectResolve: boolean;

    FAsStencil: boolean;
    FModalLevel: int32;
    FOpacity: BSFloat;
    FParent: TGraphicObject;
    FChildren: TListGraphicObjects;
    FStencilParent: TGraphicObject;
    FTagPtr: Pointer;
    FDrawInstance: TDrawInstanceMethod;
    FStaticObject: boolean;
    FDrawAsTransparent: boolean;
    FDrawSides: TDrawSide;
    FTagInt: NativeInt;
    FStencilTest: boolean;
    FDepthTest: boolean;
    FDepthTestFunc: uint16;
    FOwner: TObject;
    FServiceScale: BSFloat;
    FServiceScaleInv: BSFloat;
    FSceneSpaceTreeClient: boolean;
    FPositionLimits: TBox3f;
    FHavePositionLimits: boolean;
    FCaption: string;
    FOrthogonalProjection: boolean;
    FPersistenceVisibility: TPersistenceVisibility;
    function GetAbsolutePosition: TVec3f;
    procedure GenerateModelMatrixFromAllTransformations(ASendEvent: boolean); {$ifndef DEBUG_BS} inline; {$endif}
    function GetCountParents: int32;
    function GetDragResolve: boolean;
    function GetQuaternion: TQuaternion;
    function GetScaleSimple: BSFloat;
    procedure SetAsSencil(AValue: boolean);
    procedure SetDragResolve(AValue: boolean);
    procedure SetModalLevel(AValue: int32);
    procedure SetQuaternion(AValue: TQuaternion);
    procedure SetScaleSimple(AValue: BSFloat);
    procedure SetMesh(AValue: TMesh);
    function GetChildrenCount: int32;
    function GetChild(Index: int32): TGraphicObject;
    function GetAngle: TVec3f;
    function GetInteractive: boolean;
    procedure SetInteractive(const Value: boolean);
    procedure SetAngle(AValue: TVec3f);
    procedure RemoveChild(Child: TGraphicObject);
    function GetHidden: boolean;
    procedure SetHidden(AValue: boolean);
    procedure SetScene(const Value: TBScene);
    procedure SetStaticObject(AValue: boolean);
    procedure SetDrawAsTransparent(AValue: boolean);
    function GetAngleX: BSFloat;
    function GetAngleY: BSFloat;
    function GetAngleZ: BSFloat;
    procedure SetAngleX(const AValue: BSFloat);
    procedure SetAngleY(const AValue: BSFloat);
    procedure SetAngleZ(const AValue: BSFloat);
    function GetSelectResolve: boolean;
    procedure SetSelectResolve(AValue: boolean);
    procedure SetStensilTest(AValue: boolean);
    procedure SetDrawSides(const Value: TDrawSide);
    procedure CheckChildrenOnStencil(ParentStencil: TGraphicObject);
    function GetEventDrag: IBDragDropEvent;
    function GetEventDrop: IBDragDropEvent;
    function GetEventKeyDown: IBKeyDownEvent;
    function GetEventKeyPress: IBKeyPressEvent;
    function GetEventKeyUp: IBKeyUpEvent;
    function GetEventMouseDown: IBMouseDownEvent;
    function GetEventMouseEnter: IBMouseEnterEvent;
    function GetEventMouseLeave: IBMouseLeaveEvent;
    function GetEventMouseMove: IBMouseMoveEvent;
    function GetEventMouseUp: IBMouseUpEvent;
    function GetEventChangeMVP: IBChangeMVPEvent;
    function GetEventMouseDblClick: IBMouseDblClickEvent;
    function GetProdScaleInstance: TVec3f;
    function GetEventDropChildren: IBDragDropEvent;
    function GetHasStencilParent: boolean;
    function GetStencilParent: TGraphicObject;
    function GetScaleProd: TVec3f;
    procedure UpdateProdScale;
    procedure SetSceneSpaceTreeClient(const Value: boolean);
    procedure SetPositionLimits(const Value: TBox3f);
    procedure SetLocalTransform(const AValue: TMatrix4f);
    procedure SetPersistenceVisibility(const AValue: TPersistenceVisibility);
    procedure GenerateProdStackMatrix;
  private
    class var FreeIndexes: TListVec<int32>;
    class var EngagedIndexes: int32;
    class function GetFreeIndex: int32;
    class procedure PutFreeIndex(AIndex: int32);
    class constructor Create;
    class destructor Destroy;
    function GetEvenShaderChanged: IEventInstanceShaderChanged;
  protected
    FScene: TBScene;
    FShader: IBlackSharkShader;

    FEventMouseDblClick: IBMouseDblClickEvent;
    FEventMouseDown: IBMouseDownEvent;
    FEventMouseUp: IBMouseUpEvent;
    FEventMouseMove: IBMouseMoveEvent;
    FEventMouseEnter: IBMouseEnterEvent;
    FEventMouseLeave: IBMouseLeaveEvent;
    FEventKeyDown: IBKeyDownEvent;
    FEventKeyUp: IBKeyUpEvent;
    FEventKeyPress: IBKeyPressEvent;

    FEventChangeMVP: IBChangeMVPEvent;
    FEventBeginDrag: IBDragDropEvent;
    FEventDrop: IBDragDropEvent;
    FEventDropChildren: IBDragDropEvent;
    FEventDrag: IBDragDropEvent;

    FEventShaderChanged: IEventInstanceShaderChanged;

    UpdateCount: int32;

    FMesh: TMesh;

    procedure SetShader(const AValue: IBlackSharkShader); virtual;
    procedure SetOpacity(AValue: BSFloat); virtual;
    procedure SetScale(const AValue: TVec3f); virtual;
    procedure SetPosition(AValue: TVec3f); virtual;
    function GetPosition: TVec3f; virtual;
    function GetScale: TVec3f; virtual;
    procedure SetColor(const {%H-}Value: TColor4f); virtual;
    function GetColor: TColor4f; virtual;
    procedure SetParent(const Value: TGraphicObject); virtual;
    procedure SetOwner(const Value: TObject); virtual;
  public
    { - AOwner - any your object }
    constructor Create(AOwner: TObject; AParent: TGraphicObject; AScene: TBScene); virtual;
    { Destructor free also all children }
    destructor Destroy; override;
    procedure BeforeDraw; virtual;
    procedure AfterDraw; virtual;
    function AddChild(Child: TGraphicObject): TGraphicObject; overload;
    function AddChild(AOwner: TObject; BaseType: TGraphicObjectClass; SrcMesh: TMesh): TGraphicObject; overload;
    function AddChild(AOwner: TObject; BaseType: TGraphicObjectClass): TGraphicObject; overload;
    procedure Restore; virtual;
    { every descendant creates its own kind of mesh }
    class function CreateMesh: TMesh; virtual;
    procedure BeginUpdateTransformations;
    procedure EndUpdateTransformations(ASendEvent: boolean = true);
    procedure SetParentAllChildren(NewParent: TGraphicObject);
    { must call after change content of Shape property; the method, if need,
      deletes old VBO, and creates new single VBO for all vertex components
      and one VBO for indexes }
    procedure ChangedMesh; virtual;
    { Adds the same instance }
    function AddInstance(const Pos: TVec3f): TGraphicObject;
    procedure ClearInstances(Recursive: boolean = false; OnlyChildren: boolean = false);
    { Clears the Shape and VBOs if a static object }
    procedure Clear; virtual;
    procedure DeleteChildren; virtual;
    { Setters property instance }
    procedure SetInteractiveRecursive(const Value: boolean); inline;
    procedure Rotate(AAngle: BSFloat; Axel: TRotateSequence); inline;
    procedure SetDragResolveRecursive(AValue: boolean);
    procedure SetStensilTestRecursive(AValue: boolean);
    procedure SetServiceScale(AServiceScale: BSFloat); virtual;
    { Getters property instance }
    function GetAbsolutePositionInstance(Instance: TGraphicObject): TVec3f;
    function IsAncestor(Ancestor: TGraphicObject; SelfInclude: boolean): boolean;
    function Intersects(Instance1, Instance2: TGraphicObject; Exact: boolean): boolean;
    procedure CalcActualBoundingBox;

    procedure MouseDblClick(const AMouseData: BMouseData);
    procedure MouseDown(const AMouseData: BMouseData);
    procedure MouseUp(const AMouseData: BMouseData);
    procedure MouseMove(const AMouseData: BMouseData);
    procedure MouseEnter(const AMouseData: BMouseData);
    procedure MouseLeave(const AMouseData: BMouseData);

    procedure KeyDown(const AKeyData: BKeyData);
    procedure KeyUp(const AKeyData: BKeyData);
    procedure KeyPress(const AKeyData: BKeyData);

    procedure ChangeMVP(IsMeshShapeTransform: boolean);

    function FindObject(const ACaption: string; SelfInclude: boolean): TGraphicObject;
  public
    property Index: int32 read FIndex;
    property AbsolutePosition: TVec3f read GetAbsolutePosition;
    { method/property is drawing one instance; you can to assign an any own method }
    property Draw: TDrawInstanceMethod read FDrawInstance write FDrawInstance;
    property Shader: IBlackSharkShader read FShader write SetShader;
    { Transformations relatively a parent }
    property Position: TVec3f read GetPosition write SetPosition;
    property PositionLimits: TBox3f read FPositionLimits write SetPositionLimits;
    { a value of scaling to every axis }
    property Scale: TVec3f read GetScale write SetScale;
    property ProdParentScale: TVec3f read FProdParentScale;
    { all accumulated scales, including own }
    property ScaleProd: TVec3f read GetScaleProd;
    { Scale for all axis (proportional scaling); change automatically above property Scale }
    property ScaleSimple: BSFloat read GetScaleSimple write SetScaleSimple;
    { Angle define turn around axis, appropriately:
      x - around x-axle, y - around y-axle and z - around z-axle }
    property Angle: TVec3f read GetAngle write SetAngle;
    property AngleX: BSFloat read GetAngleX write SetAngleX;
    property AngleY: BSFloat read GetAngleY write SetAngleY;
    property AngleZ: BSFloat read GetAngleZ write SetAngleZ;
    { Quaternion, as and property Angle, defines a turn around axis, and calculated
      automatically when you change Angle; quaternion translated to transformation
      matrix and help avoid gimble lock which happened if use Euler angles
      translated to matrix transformation }
    property Quaternion: TQuaternion read GetQuaternion write SetQuaternion;
    { Opacity in border [0..1], where: 0 - not visible, 1 - visible }
    property Opacity: BSFloat read FOpacity write SetOpacity;
    { contains itself transformations (model matrix);
      Important: the setter doesn't translate in such properties as Position,
      Quaternion and so on, therefore make it yourself if need }
    property LocalTransform: TMatrix4f read FModelMatrix write SetLocalTransform;
    { product matrices all parents }
    property ProdStackModelMatrix: TMatrix4f read FProdStackModelMatrix write FProdStackModelMatrix;
    property Scene: TBScene read FScene write SetScene;
    property TagPtr: Pointer read FTagPtr write FTagPtr;
    property TagInt: NativeInt read FTagInt write FTagInt;
    { the property allows to hide/show an object which is placed into frustum; wrapper over PersistenceVisibility property }
    property Hidden: boolean read GetHidden write SetHidden;
    property PersistenceVisibility: TPersistenceVisibility read FPersistenceVisibility write SetPersistenceVisibility;
    { resolve to communicate with mouse events }
    property Interactive: boolean read GetInteractive write SetInteractive;
    { resolve to drag by mouse }
    property DragResolve: boolean read GetDragResolve write SetDragResolve;
    property SelectResolve: boolean read GetSelectResolve write SetSelectResolve;
    { a drawn mesh (shape) }
    property Mesh: TMesh read FMesh write SetMesh;
    { it determines whether participate all the object instances in space tree of the scene;
      if equal "false" it gives smaller overhead, but when viewport movies visibility
      of instances of the object doesn't calculate, only when instances moving itself;
      for example, it property can be useful when we know that an object always is visible
      and then we don't want to overload scene by space area detection for the object;
      the property default equal "false" }
    property SceneSpaceTreeClient: boolean read FSceneSpaceTreeClient write SetSceneSpaceTreeClient;
    { service scale for internal use }
    property ServiceScale: BSFloat read FServiceScale write SetServiceScale;
    property ServiceScaleInv: BSFloat read FServiceScaleInv;
    { BoundingBox = FMesh.FBoundingBox * FProdStackModelMatrix; }
    property BoundingBox: TBox3f read FBoundingBox;
    property ChildrenCount: int32 read GetChildrenCount;
    property Child[index: int32]: TGraphicObject read GetChild;
    { if true then object draws after all non-transparent objects, and close to camera
      draws first in order }
    property DrawAsTransparent: boolean read FDrawAsTransparent write SetDrawAsTransparent;
    {  }
    property DrawSides: TDrawSide read FDrawSides write SetDrawSides;
    { for glFrontFace setter — define front- and back-facing polygons GL_CW;
      the initial value is GL_CCW; useful for show inside objects (true); for this
      also DrawingSides need set to dsBack }
    // property ClockWiseCullFace: boolean read FClockWiseCullFace write FClockWiseCullFace;
    property Parent: TGraphicObject read FParent write SetParent;
    property Color: TColor4f read GetColor write SetColor;
    { if StaticObject = true, then automatically create VBOs for mesh (shape)
      vertexes and indexes; else on every draw translate to GPU data vertexes and
      indexes; if the property is even false, then not need to invoke every time call
      ChangedMesh after change mesh through property TGraphicObject.Shape }
    property StaticObject: boolean read FStaticObject write SetStaticObject;
    property ModalLevel: int32 read FModalLevel write SetModalLevel;
    property StencilTest: boolean read FStencilTest write SetStensilTest;
    property AsStencil: boolean read FAsStencil write SetAsSencil;
    property StencilParent: TGraphicObject read FStencilParent write FStencilParent;
    property HasStencilParent: boolean read GetHasStencilParent;
    {
      Depth test switcher;
      A description see on:
      https://www.khronos.org/registry/OpenGL-Refpages/es2.0/xhtml/glDepthFunc.xml
       }
    property DepthTest: boolean read FDepthTest write FDepthTest;
    { property sets function used for depth test;
      accepted values:
        GL_NEVER = $0200;
        GL_LESS = $0201;
        GL_EQUAL = $0202;
        GL_LEQUAL = $0203;
        GL_GREATER = $0204;
        GL_NOTEQUAL = $0205;
        GL_GEQUAL = $0206;
        GL_ALWAYS = $0207;
     }
    property DepthTestFunc: uint16 read FDepthTestFunc write FDepthTestFunc;
    { returns the number of parents or a "depth" of encapsulation }
    property CountParents: int32 read GetCountParents;
    property Owner: TObject read FOwner write SetOwner;
    property Caption: string read FCaption write FCaption;
    { The property is useful for 2d objects in 3d when the property "TBlackSharkFrustum.OrthogonalProjection" is disabled;
     this reduces distortion, for example, when displaying text }
    property OrthogonalProjection: boolean read FOrthogonalProjection write FOrthogonalProjection;
  public
    { events }
    { be careful when use the events and Selected property or release objects
      the same time when this events occurred }
    property EventMouseDblClick: IBMouseDblClickEvent read GetEventMouseDblClick;
    property EventMouseDown: IBMouseDownEvent read GetEventMouseDown;
    property EventMouseUp: IBMouseUpEvent read GetEventMouseUp;
    property EventMouseMove: IBMouseMoveEvent read GetEventMouseMove;
    property EventMouseEnter: IBMouseEnterEvent read GetEventMouseEnter;
    property EventMouseLeave: IBMouseLeaveEvent read GetEventMouseLeave;
    property EventKeyDown: IBKeyDownEvent read GetEventKeyDown;
    property EventKeyUp: IBKeyUpEvent read GetEventKeyUp;
    property EventKeyPress: IBKeyPressEvent read GetEventKeyPress;
    property EventChangeMVP: IBChangeMVPEvent read GetEventChangeMVP;
    property EventBeginDrag: IBDragDropEvent read FEventBeginDrag;
    property EventDrag: IBDragDropEvent read GetEventDrag;
    property EventDrop: IBDragDropEvent read GetEventDrop;
    property EventDropChildren: IBDragDropEvent read GetEventDropChildren;
    property EventShaderChanged: IEventInstanceShaderChanged read GetEvenShaderChanged;
  end;

  THashTableGraphicObjects = THashTable<Pointer, TGraphicObject>;

  IEventInstanceSelect = IBEmptyEvent;
  IEventInstanceCreate = IBEmptyEvent;
  IEventInstanceDelete = IBEmptyEvent;
  IEventInstanceTransform = IBEmptyEvent;
  IEventInstanceBeforeChangeKey = IBEmptyEvent;
  IEventInstanceAfterChangeKey = IBEmptyEvent;
  IEventInstanceBeginDrag = IBDragDropEvent;

  IEventInstanceSelectObserver = IBEmptyEventObserver;
  IEventInstanceCreateObserver = IBEmptyEventObserver;
  IEventInstanceDeleteObserver = IBEmptyEventObserver;
  IEventInstanceTransformObserver = IBEmptyEventObserver;
  IEventInstanceBeforeChangeKeyObserver = IBEmptyEventObserver;
  IEventInstanceAfterChangeKeyObserver = IBEmptyEventObserver;
  IEventInstanceBeginDragObserver = IBEmptyEventObserver;

  { TBScene }

  TBScene = class(T3DTree<TGraphicObject>)
  private
    { all Graphics Items in scene }
    FGraphicObjects: THashTableGraphicObjects;

    FEventObjectChangeOrderDraw: IBEmptyEvent;
    FEventObjectIncStencilUse: IBEmptyEvent;
    FEventObjectDecStencilUse: IBEmptyEvent;

    FEventInstanceCreate: IEventInstanceCreate;
    FEventInstanceDelete: IEventInstanceDelete;
    FEventInstanceSceneSpaceTreeClientChanged: IBEmptyEvent;
    FEventInstanceTransform: IBEmptyEvent;
    FEventInstanceBeginDrag: IBDragDropEvent;
    function GetCountGraphicObjects: int32;
  protected
    procedure ObjectAdd(AItem: TGraphicObject); overload;
    procedure ObjectDelete(AItem: TGraphicObject);
    procedure ObjectIncStencilUse(AObject: TGraphicObject);
    procedure ObjectDecStencilUse(AObject: TGraphicObject);
    procedure ObjectChangeOrderDraw(AObject: TGraphicObject);
    procedure InstanceSceneSpaceTreeClientChanged(Instance: TGraphicObject);
  public
    constructor Create; virtual;
    destructor Destroy; override;
    procedure Clear; override;
    function ObjectAdd(AClassGraphicObject: TGraphicObjectClass; AParent: TGraphicObject; AOwner: TObject): TGraphicObject; overload;
    procedure InstanceTransform(Instance: TGraphicObject; IsMeshShapeTransform: boolean);

    property GraphicObjects: THashTableGraphicObjects read FGraphicObjects;
    property CountGraphicObjects: int32 read GetCountGraphicObjects;

    property EventInstanceTransform: IBEmptyEvent read FEventInstanceTransform;
    property EventInstanceCreate: IEventInstanceCreate read FEventInstanceCreate;
    property EventInstanceDelete: IEventInstanceDelete read FEventInstanceDelete;
    property EventInstanceSceneSpaceTreeClientChanged: IBEmptyEvent read FEventInstanceSceneSpaceTreeClientChanged;

    property EventObjectChangeOrderDraw: IBEmptyEvent read FEventObjectChangeOrderDraw;
    property EventObjectIncStencilUse: IBEmptyEvent read FEventObjectIncStencilUse;
    property EventObjectDecStencilUse: IBEmptyEvent read FEventObjectDecStencilUse;
  end;

implementation

uses
    bs.config
  {$ifdef ultibo}
  , gles20
  {$else}
  , bs.gl.es
  {$endif}
  {$ifdef PRF_ON}
  , bs.profiler
  , bs.thread
  {$endif}
  ;

{ TGraphicObject }

class constructor TGraphicObject.Create;
begin
  FreeIndexes := TListVec<int32>.Create;
end;

class destructor TGraphicObject.Destroy;
begin
  FreeIndexes.Free;
end;

class function TGraphicObject.GetFreeIndex: int32;
begin
  if FreeIndexes.Count > 0 then
    Result := FreeIndexes.Pop
  else
  begin
    Result := EngagedIndexes;
    inc(EngagedIndexes);
  end;
end;

class procedure TGraphicObject.PutFreeIndex(AIndex: int32);
begin
  FreeIndexes.Add(AIndex);
end;

procedure TGraphicObject.SetInteractive(const Value: boolean);
begin
  FInteractive := Value;
end;

procedure TGraphicObject.SetInteractiveRecursive(const Value: boolean);
var
  i: int32;
begin
  SetInteractive(Value);
  for i := 0 to ChildrenCount - 1 do
    Child[i].SetInteractive(Value);
end;

procedure TGraphicObject.SetLocalTransform(const AValue: TMatrix4f);
begin
  FModelMatrix := AValue;
  FScene.InstanceTransform(Self, true);
end;

procedure TGraphicObject.SetSelectResolve(AValue: boolean);
begin
  if (FSelectResolve = AValue) then
    exit;
  FSelectResolve := AValue;
end;

procedure TGraphicObject.SetShader(const AValue: IBlackSharkShader);
var
  ch: TGraphicObject;
  i: int32;
begin
  if FShader = AValue then
    exit;

  for i := 0 to ChildrenCount - 1 do
  begin
    ch := FChildren.Items[i];
    if (ch.Shader = nil) or (ch.Shader = FShader) then
      ch.Shader := AValue;
  end;

  FShader := AValue;
end;

procedure TGraphicObject.SetAngle(AValue: TVec3f);
begin
  FAngle := AngleEulerClamp3d(AValue);
  FQuaternion := VecNormalize(bs.basetypes.Quaternion(FAngle));
  if UpdateCount <= 0 then
    GenerateModelMatrixFromAllTransformations(true);
end;

procedure TGraphicObject.SetAngleX(const AValue: BSFloat);
begin
  Rotate(AValue, rsAxelX);
end;

procedure TGraphicObject.SetAngleY(const AValue: BSFloat);
begin
  Rotate(AValue, rsAxelY);
end;

procedure TGraphicObject.SetAngleZ(const AValue: BSFloat);
begin
  Rotate(AValue, rsAxelZ);
end;

function TGraphicObject.GetColor: TColor4f;
begin
  Result := BS_CL_GREEN;
end;

procedure TGraphicObject.SetColor(const Value: TColor4f);
begin

end;

function TGraphicObject.GetAngle: TVec3f;
begin
  Result := FAngle;
end;

function TGraphicObject.GetAngleX: BSFloat;
begin
  Result := FAngle.x;
end;

function TGraphicObject.GetAngleY: BSFloat;
begin
  Result := FAngle.y;
end;

function TGraphicObject.GetAngleZ: BSFloat;
begin
  Result := FAngle.z;
end;

function TGraphicObject.GetPosition: TVec3f;
begin
  Result := FPosition;
end;

function TGraphicObject.GetScale: TVec3f;
begin
  Result := FScale;
end;

function TGraphicObject.GetScaleProd: TVec3f;
begin
  Result := FProdParentScale;
end;

function TGraphicObject.GetInteractive: boolean;
begin
  Result := FInteractive;
end;

function TGraphicObject.GetSelectResolve: boolean;
begin
  Result := FSelectResolve;
end;

function TGraphicObject.GetStencilParent: TGraphicObject;
begin
  if Assigned(FStencilParent) and FStencilParent.AsStencil then
    exit(FStencilParent);
  Result := FParent;
  while Assigned(Result) and (not Result.AsStencil) do
    Result := Result.Parent;
end;

function TGraphicObject.Intersects(Instance1, Instance2: TGraphicObject; Exact: boolean): boolean;
begin
  Result := Box3Collision(Instance1.BoundingBox, Instance2.BoundingBox);
  if Result and Exact then
  begin
    { TODO: to implement an exact algorithm define intersect }
  end;
end;

function TGraphicObject.IsAncestor(Ancestor: TGraphicObject; SelfInclude: boolean): boolean;
var
  prnt: TGraphicObject;
begin

  if SelfInclude then
    prnt := Self
  else
    prnt := FParent;

  while Assigned(prnt) do
  begin
    if prnt = Ancestor then
      exit(true);
    prnt := prnt.FParent;
  end;
  Result := false;
end;

procedure TGraphicObject.BeforeDraw;
begin

end;

procedure TGraphicObject.BeginUpdateTransformations;
begin
  inc(UpdateCount);
end;

function TGraphicObject.GetChild(Index: int32): TGraphicObject;
begin
  Result := FChildren.Items[index];
end;

function TGraphicObject.GetChildrenCount: int32;
begin
  if Assigned(FChildren) then
    Result := FChildren.Count
  else
    Result := 0;
end;

function TGraphicObject.GetAbsolutePosition: TVec3f;
begin
  Result := TVec3f(FProdStackModelMatrix.M3);
end;

procedure TGraphicObject.SetParent(const Value: TGraphicObject);
var
  ml: int32;
begin
  if Value = FParent then
    exit;

  if Assigned(FParent) then
    FParent.RemoveChild(Self);

  FParent := Value;

  if Assigned(FParent) then
  begin
    FProdParentScale := GetProdScaleInstance;
    ml := FParent.ModalLevel;
    FParent.AddChild(Self);
  end else
  begin
    ml := FModalLevel;
    FProdParentScale := FScale;
  end;

  { when a parent changes then can change its position in space; so as a distance to
    screen is included in the key for sorting visible items, therefore remove it from drawn
    items list, and invoke handler InstanceTransform }
//  if FIsVisible then
  begin
    FModalLevel := ml;
    FScene.InstanceTransform(Self, false);
  end;

  FModalLevel := ml;
  if Assigned(FParent) then
  begin
    if Assigned(FParent.StencilParent) or Assigned(FStencilParent) then
      FParent.CheckChildrenOnStencil(FParent.StencilParent);
  end;
end;

procedure TGraphicObject.SetParentAllChildren(NewParent: TGraphicObject);
begin
  if (NewParent = Self) then
    exit;
  while Assigned(FChildren) and (FChildren.Count > 0) do
    FChildren.Items[FChildren.Count - 1].Parent := NewParent;
end;

procedure TGraphicObject.SetPersistenceVisibility(const AValue: TPersistenceVisibility);
begin
  if FPersistenceVisibility = AValue then
    exit;
  FPersistenceVisibility := AValue;
  if UpdateCount <= 0 then
    Scene.InstanceTransform(Self, false);
end;

procedure TGraphicObject.SetPosition(AValue: TVec3f);
begin
  if FHavePositionLimits then
  begin
    FPosition.x := Clamp(FPositionLimits.x_max, FPositionLimits.x_min, AValue.x);
    FPosition.y := Clamp(FPositionLimits.y_max, FPositionLimits.y_min, AValue.y);
    FPosition.z := Clamp(FPositionLimits.z_max, FPositionLimits.z_min, AValue.z);
  end else
  begin
    FPosition := AValue;
  end;

  FModelMatrix.M3.x := FPosition.x;
  FModelMatrix.M3.y := FPosition.y;
  FModelMatrix.M3.z := FPosition.z;
  if UpdateCount <= 0 then
    GenerateModelMatrixFromAllTransformations(true);
end;

procedure TGraphicObject.SetPositionLimits(const Value: TBox3f);
begin
  FPositionLimits := Value;
  FHavePositionLimits := true;
end;

procedure TGraphicObject.SetScale(const AValue: TVec3f);
var
  i: int32;
begin
  if FScale = AValue then
    Exit;
  FScale := AValue;
  if Assigned(Parent) then
    FProdParentScale := FParent.FProdParentScale*AValue
  else
    FProdParentScale := Scale;
  if Assigned(FChildren) then
  begin
    for i := 0 to FChildren.Count - 1 do
    begin
      FChildren.Items[i].UpdateProdScale;
    end;
  end;
  GenerateModelMatrixFromAllTransformations(true);
end;

procedure TGraphicObject.UpdateProdScale;
var
  i: int32;
begin
  if Assigned(FParent) then
    FProdParentScale := FParent.ProdParentScale*FScale
  else
    FProdParentScale := FScale;

  if Assigned(FChildren) then
    for i := 0 to FChildren.Count - 1 do
      FChildren.Items[i].UpdateProdScale;
end;

procedure TGraphicObject.GenerateModelMatrixFromAllTransformations(ASendEvent: boolean);
begin
  if UpdateCount > 0 then
    exit;

  QuaternionToMatrix(FModelMatrix, FQuaternion);

  if not(Scale = IDENTITY_VEC3) then
  begin
    if ServiceScale <> 1.0 then
      MatrixScale(FModelMatrix, Scale.x*ServiceScale, Scale.y*ServiceScale, Scale.z*ServiceScale)
    else
      MatrixScale(FModelMatrix, Scale.x, Scale.y, Scale.z);
  end else
  if ServiceScale <> 1.0 then
    MatrixScale(FModelMatrix, ServiceScale, ServiceScale, ServiceScale);

  FModelMatrix.M3.x := Position.x;
  FModelMatrix.M3.y := Position.y;
  FModelMatrix.M3.z := Position.z;

  GenerateProdStackMatrix;

  if ASendEvent then
    FScene.InstanceTransform(Self, true);
end;

procedure TGraphicObject.CalcActualBoundingBox;
begin
  if Assigned(FMesh) then
  begin
    FBoundingBox.Max := FMesh.FBoundingBox.Max;
    FBoundingBox.Min := FMesh.FBoundingBox.Min;
    Box3Recalc(FBoundingBox, FProdStackModelMatrix);
    FBoundingBox.IsPoint := FBoundingBox.Max = FBoundingBox.Min;
  end else
    FBoundingBox.IsPoint := true;
end;

procedure TGraphicObject.GenerateProdStackMatrix;
var
  m: TMatrix3f;
begin
  if Assigned(FParent) then
  begin
    if FParent.ServiceScaleInv <> 1.0 then
    begin
      // subtract service scale of parent for mesh
      m.V[0 ] := FParent.FProdStackModelMatrix.V[0 ]*Parent.ServiceScaleInv;
      m.V[1 ] := FParent.ProdStackModelMatrix.V[1 ]*Parent.ServiceScaleInv;
      m.V[2 ] := FParent.ProdStackModelMatrix.V[2 ]*Parent.ServiceScaleInv;

      m.V[3 ] := FParent.ProdStackModelMatrix.V[4 ]*Parent.ServiceScaleInv;
      m.V[4 ] := FParent.ProdStackModelMatrix.V[5 ]*Parent.ServiceScaleInv;
      m.V[5 ] := FParent.ProdStackModelMatrix.V[6 ]*Parent.ServiceScaleInv;

      m.V[6 ] := FParent.ProdStackModelMatrix.V[8 ]*Parent.ServiceScaleInv;
      m.V[7 ] := FParent.ProdStackModelMatrix.V[9 ]*Parent.ServiceScaleInv;
      m.V[8 ] := FParent.ProdStackModelMatrix.V[10]*Parent.ServiceScaleInv;

    end else
    begin
      m.V[0 ] := FParent.ProdStackModelMatrix.V[0 ];
      m.V[1 ] := FParent.ProdStackModelMatrix.V[1 ];
      m.V[2 ] := FParent.ProdStackModelMatrix.V[2 ];

      m.V[3 ] := FParent.ProdStackModelMatrix.V[4 ];
      m.V[4 ] := FParent.ProdStackModelMatrix.V[5 ];
      m.V[5 ] := FParent.ProdStackModelMatrix.V[6 ];

      m.V[6 ] := FParent.ProdStackModelMatrix.V[8 ];
      m.V[7 ] := FParent.ProdStackModelMatrix.V[9 ];
      m.V[8 ] := FParent.ProdStackModelMatrix.V[10];
    end;

    FProdStackModelMatrix.V[0] := FModelMatrix.V[0]*m.V[0] +
                                          FModelMatrix.V[1]*m.V[3] +
                                          FModelMatrix.V[2]*m.V[6];
    FProdStackModelMatrix.V[1] := FModelMatrix.V[0]*m.V[1] +
                                          FModelMatrix.V[1]*m.V[4] +
                                          FModelMatrix.V[2]*m.V[7];
    FProdStackModelMatrix.V[2] := FModelMatrix.V[0]*m.V[2] +
                                          FModelMatrix.V[1]*m.V[5] +
                                          FModelMatrix.V[2]*m.V[8];
    FProdStackModelMatrix.V[3] := 0.0;

    FProdStackModelMatrix.V[4] := FModelMatrix.V[4]*m.V[0] +
                                          FModelMatrix.V[5]*m.V[3] +
                                          FModelMatrix.V[6]*m.V[6];
    FProdStackModelMatrix.V[5] := FModelMatrix.V[4]*m.V[1] +
                                          FModelMatrix.V[5]*m.V[4] +
                                          FModelMatrix.V[6]*m.V[7];
    FProdStackModelMatrix.V[6] := FModelMatrix.V[4]*m.V[2] +
                                          FModelMatrix.V[5]*m.V[5] +
                                          FModelMatrix.V[6]*m.V[8];
    FProdStackModelMatrix.V[7] := 0.0;

    FProdStackModelMatrix.V[8] := FModelMatrix.V[8]*m.V[0] +
                                          FModelMatrix.V[9]*m.V[3] +
                                          FModelMatrix.V[10]*m.V[6];
    FProdStackModelMatrix.V[9] := FModelMatrix.V[8]*m.V[1] +
                                          FModelMatrix.V[9]*m.V[4] +
                                          FModelMatrix.V[10]*m.V[7];
    FProdStackModelMatrix.V[10]:= FModelMatrix.V[8]*m.V[2] +
                                          FModelMatrix.V[9]*m.V[5] +
                                          FModelMatrix.V[10]*m.V[8];
    FProdStackModelMatrix.V[11]:= 0.0;

    FProdStackModelMatrix.V[12] := FModelMatrix.V[12] * m.V[0] +
                                           FModelMatrix.V[13] * m.V[3] +
                                           FModelMatrix.V[14] * m.V[6] + FParent.ProdStackModelMatrix.M3.x;

    FProdStackModelMatrix.V[13] := FModelMatrix.V[12] * m.V[1] +
                                           FModelMatrix.V[13] * m.V[4] +
                                           FModelMatrix.V[14] * m.V[7] + FParent.ProdStackModelMatrix.M3.y;

    FProdStackModelMatrix.V[14] := FModelMatrix.V[12] * m.V[2] +
                                           FModelMatrix.V[13] * m.V[5] +
                                           FModelMatrix.V[14] * m.V[8] + FParent.ProdStackModelMatrix.M3.z;

    FProdStackModelMatrix.M3.w := 1.0;
  end else
   FProdStackModelMatrix := FModelMatrix;
end;

procedure TGraphicObject.SetOpacity(AValue: BSFloat);
begin
  if (FOpacity = AValue) then Exit;

  FOpacity := AValue;
  FScene.InstanceTransform(Self, false);
end;

procedure TGraphicObject.SetOwner(const Value: TObject);
begin
  FOwner := Value;
end;

procedure TGraphicObject.SetDragResolveRecursive(AValue: boolean);

  procedure SetGI(GI: TGraphicObject);
  var
    k: int32;
  begin
    GI.DragResolve := AValue;
    for k := 0 to GI.ChildrenCount - 1 do
      SetGI(GI.Child[k]);
  end;

begin
  SetGI(Self);
end;

procedure TGraphicObject.SetDrawAsTransparent(AValue: boolean);
begin
  if FDrawAsTransparent = AValue then
    exit;
  FDrawAsTransparent := AValue;
  FScene.ObjectChangeOrderDraw(Self);
end;

procedure TGraphicObject.SetDrawSides(const Value: TDrawSide);
begin
  if FDrawSides = Value then
    exit;
  FDrawSides := Value;
  FScene.InstanceTransform(Self, false);
end;

procedure TGraphicObject.CheckChildrenOnStencil(ParentStencil: TGraphicObject);
var
  i: int32;
begin
  if Assigned(FChildren) then
    for i := 0 to FChildren.Count - 1 do
    begin
      if Assigned(ParentStencil) and ParentStencil.AsStencil then
        FChildren.Items[i].FStencilParent := ParentStencil
      else
        FChildren.Items[i].FStencilParent := nil;
      if not FChildren.Items[i].AsStencil then
        FChildren.Items[i].CheckChildrenOnStencil(ParentStencil);
    end;
end;

procedure TGraphicObject.SetHidden(AValue: boolean);

  procedure SetHdn(GraphicObject: TGraphicObject);
  var
    i: int32;
  begin
    if AValue then
      GraphicObject.PersistenceVisibility := pvAlwaysInvisible
    else
      GraphicObject.PersistenceVisibility := pvNone;

    for i := 0 to GraphicObject.ChildrenCount - 1 do
      SetHdn(GraphicObject.Child[i]);
  end;

begin
  SetHdn(Self);
end;

function TGraphicObject.GetAbsolutePositionInstance(Instance: TGraphicObject): TVec3f;
begin
  Result := TVec3f(FProdStackModelMatrix.M3);
end;

procedure TGraphicObject.ChangedMesh;
begin

end;


constructor TGraphicObject.Create(AOwner: TObject; AParent: TGraphicObject; AScene: TBScene);
begin
  Assert(Assigned(AScene), 'Parametr "AScene" is not valid !!!');
  inherited Create;
  FIndex := GetFreeIndex;
  FDrawSides := dsAll;

  FPositionLimits.x_min := MinSingle;
  FPositionLimits.y_min := MinSingle;
  FPositionLimits.z_min := MinSingle;
  FPositionLimits.x_max := MaxSingle;
  FPositionLimits.y_max := MaxSingle;
  FPositionLimits.z_max := MaxSingle;

  FOwner := AOwner;
  FStaticObject := true;
  // object will be rendered to screen only if it is closer than previous
  FDepthTestFunc := GL_LEQUAL;
  // default the depth test On
  FDepthTest := true;
  FOpacity := 1.0;
  FServiceScale := 1.0;
  FServiceScaleInv := 1.0;
  FScale := IDENTITY_VEC3;
  if Assigned(AParent) then
    FProdParentScale := AParent.ProdParentScale
  else
    FProdParentScale := IDENTITY_VEC3;
  FInteractive := true;
  FSelectResolve := true;
  FDragResolve := true;
  FBoundingBox.TagPtr := Self;
  FModelMatrix := IDENTITY_MAT;
  FQuaternion := vec4(0.0, 0.0, 0.0, 1.0);
  FEventBeginDrag := CreateDragDropEvent;
  FParent := AParent;
  FScene := AScene;
  BeginUpdateTransformations;
  FScene.ObjectAdd(Self);
  if Assigned(FParent) then
  begin
    FModalLevel := FParent.ModalLevel;
    FParent.AddChild(Self);
  end;
  EndUpdateTransformations;
end;

procedure TGraphicObject.MouseDblClick(const AMouseData: BMouseData);
begin
  if Assigned(FEventMouseDblClick) then
    FEventMouseDblClick.SendEvent(AMouseData);
end;

procedure TGraphicObject.MouseDown(const AMouseData: BMouseData);
begin
  if Assigned(FEventMouseDown) then
    FEventMouseDown.SendEvent(AMouseData);
end;

procedure TGraphicObject.MouseUp(const AMouseData: BMouseData);
begin
  if Assigned(FEventMouseUp) then
    FEventMouseUp.SendEvent(AMouseData);
end;

procedure TGraphicObject.MouseMove(const AMouseData: BMouseData);
begin
  if Assigned(FEventMouseMove) then
    FEventMouseMove.SendEvent(AMouseData);
end;

procedure TGraphicObject.MouseEnter(const AMouseData: BMouseData);
begin
  if Assigned(FEventMouseEnter) then
    FEventMouseEnter.SendEvent(AMouseData);
end;

procedure TGraphicObject.MouseLeave(const AMouseData: BMouseData);
begin
  if Assigned(FEventMouseLeave) then
    FEventMouseLeave.SendEvent(AMouseData);
end;

procedure TGraphicObject.KeyDown(const AKeyData: BKeyData);
begin
  if Assigned(FEventKeyDown) then
    FEventKeyDown.SendEvent(AKeyData);
end;

procedure TGraphicObject.KeyUp(const AKeyData: BKeyData);
begin
  if Assigned(FEventKeyUp) then
    FEventKeyUp.SendEvent(AKeyData);
end;

procedure TGraphicObject.KeyPress(const AKeyData: BKeyData);
begin
  if Assigned(FEventKeyPress) then
    FEventKeyPress.SendEvent(AKeyData);
end;

procedure TGraphicObject.ChangeMVP(IsMeshShapeTransform: boolean);
begin
  if Assigned(FEventChangeMVP) then
    FEventChangeMVP.Send(Self, IsMeshShapeTransform);
end;

class function TGraphicObject.CreateMesh: TMesh;
begin
  Result := TMeshP.Create;
end;

procedure TGraphicObject.EndUpdateTransformations;
begin
  dec(UpdateCount);
  if UpdateCount <= 0 then
    GenerateModelMatrixFromAllTransformations(ASendEvent);
end;

function TGraphicObject.FindObject(const ACaption: string; SelfInclude: boolean): TGraphicObject;
var
  i: Integer;
begin
  if SelfInclude then
  begin
    if Caption = ACaption then
      exit(Self);
  end;

  if Assigned(FChildren) then
  begin
    for i := 0 to FChildren.Count - 1 do
    begin
      Result := FChildren.Items[i].FindObject(ACaption, true);
      if Assigned(Result) then
        exit;
    end;
  end;

  Result := nil;
end;

destructor TGraphicObject.Destroy;
begin

  Clear;

  if StencilTest then
    StencilTest := false;

  Shader := nil;

  ClearInstances;

  while Assigned(FChildren) and (FChildren.Count > 0) do
    FChildren.Items[FChildren.Count-1].Free;

  if Assigned(FParent) then
  begin
    FParent.RemoveChild(Self);
    FParent := nil;
  end;

  FScene.ObjectDelete(Self);

  FreeAndNil(FMesh);

  FEventMouseDblClick := nil;
  FEventMouseDown := nil;
  FEventMouseUp := nil;
  FEventMouseMove := nil;
  FEventMouseEnter := nil;
  FEventMouseLeave := nil;
  FEventKeyDown := nil;
  FEventKeyUp := nil;
  FEventKeyPress := nil;

  FEventChangeMVP := nil;
  FEventBeginDrag := nil;
  FEventDrag := nil;
  FEventDrop := nil;
  FEventDropChildren := nil;
  PutFreeIndex(FIndex);
  inherited Destroy;
end;

function TGraphicObject.AddChild(AOwner: TObject; BaseType: TGraphicObjectClass; SrcMesh: TMesh): TGraphicObject;
begin
  Result := AddChild(AOwner, BaseType);
  Result.Mesh := SrcMesh;
end;

function TGraphicObject.AddChild(AOwner: TObject; BaseType: TGraphicObjectClass): TGraphicObject;
begin
  Result := BaseType.Create(AOwner, Self, FScene);
  { Assign parent shader if he equal nil }
  if (Result.Shader = nil) then
    Result.Shader := Shader;
end;

procedure TGraphicObject.Restore;
begin
end;

procedure TGraphicObject.Rotate(AAngle: BSFloat; Axel: TRotateSequence);
var
  delta: BSFloat;
begin
  delta := AngleEulerClamp(AAngle - FAngle.p[int8(Axel)]);
  FAngle.p[int8(Axel)] := AAngle;
  Quaternion := QuaternionMult(bs.basetypes.QUATERNION_EULER_METHODS[Axel](delta), Quaternion);
  if UpdateCount <= 0 then
    GenerateModelMatrixFromAllTransformations(true);
end;

procedure TGraphicObject.RemoveChild(Child: TGraphicObject);
begin
  FChildren.Remove(Child, otFromEnd);
  if (FChildren.Count = 0) then
    FreeAndNil(FChildren);
end;

function TGraphicObject.AddInstance(const Pos: TVec3f): TGraphicObject;
begin
  // TODO
//  if FInstances = nil then
//    FInstances := TListInstances.Create;
//  Result := TInstanceManager.InstanceCreate(Self);
//  Result^._ItemList := FInstances.PushToBegin(Result);
//  Scene.InstanceCreate(Result);
//  GenerateModelMatrixFromAllTransformations(Result, false);
//  SetPositionInstance(Result, Pos);
//  SetDragResolveInstance(Result, true);
  Result := nil;
end;

procedure TGraphicObject.AfterDraw;
begin

end;

procedure TGraphicObject.ClearInstances(Recursive: boolean; OnlyChildren: boolean);
var
  i: int32;
begin
  if not OnlyChildren then
  begin
    // todo
  end;

  if Recursive then
    for i := 0 to ChildrenCount - 1 do
      Child[i].ClearInstances(Recursive);
end;

procedure TGraphicObject.Clear;
begin

  if Assigned(FMesh) then
    FMesh.Clear;

end;

procedure TGraphicObject.DeleteChildren;

  procedure Del(Child: TGraphicObject);
  begin
    Child.DeleteChildren;
    Child.Free;
  end;

begin
  while Assigned(FChildren) do
    Del(FChildren.Items[FChildren.Count - 1]);
end;

function TGraphicObject.GetCountParents: int32;
var
  p: TGraphicObject;
begin
  Result := 0;
  p := FParent;
  while Assigned(p) do
  begin
    inc(Result);
    p := p.Parent;
  end;
end;

function TGraphicObject.GetDragResolve: boolean;
begin
  Result := FDragResolve;
end;

function TGraphicObject.GetEvenShaderChanged: IEventInstanceShaderChanged;
begin
  if FEventShaderChanged = nil then
    FEventShaderChanged := CreateEmptyEvent;
  Result := FEventShaderChanged;
end;

function TGraphicObject.GetEventChangeMVP: IBChangeMVPEvent;
begin
  if FEventChangeMVP = nil then
    FEventChangeMVP := CreateChangeMvpEvent;
  Result := FEventChangeMVP;
end;

function TGraphicObject.GetEventDrag: IBDragDropEvent;
begin
  if FEventDrag = nil then
    FEventDrag := CreateDragDropEvent;
  Result := FEventDrag;
end;

function TGraphicObject.GetEventDrop: IBDragDropEvent;
begin
  if FEventDrop = nil then
    FEventDrop := CreateDragDropEvent;
  Result := FEventDrop;
end;

function TGraphicObject.GetEventDropChildren: IBDragDropEvent;
begin
  if FEventDropChildren = nil then
    FEventDropChildren := CreateDragDropEvent;
  Result := FEventDropChildren;
end;

function TGraphicObject.GetEventKeyDown: IBKeyDownEvent;
begin
  if FEventKeyDown = nil then
    FEventKeyDown := CreateKeyEvent;
  Result := FEventKeyDown;
end;

function TGraphicObject.GetEventKeyPress: IBKeyPressEvent;
begin
  if FEventKeyPress = nil then
    FEventKeyPress := CreateKeyEvent;
  Result := FEventKeyPress;
end;

function TGraphicObject.GetEventKeyUp: IBKeyUpEvent;
begin
  if FEventKeyUp = nil then
    FEventKeyUp := CreateKeyEvent;
  Result := FEventKeyUp;
end;

function TGraphicObject.GetEventMouseDblClick: IBMouseDblClickEvent;
begin
  if FEventMouseDblClick = nil then
    FEventMouseDblClick := CreateMouseEvent;
  Result := FEventMouseDblClick;
end;

function TGraphicObject.GetEventMouseDown: IBMouseDownEvent;
begin
  if FEventMouseDown = nil then
    FEventMouseDown := CreateMouseEvent;
  Result := FEventMouseDown;
end;

function TGraphicObject.GetEventMouseEnter: IBMouseEnterEvent;
begin
  if FEventMouseEnter = nil then
    FEventMouseEnter := CreateMouseEvent;
  Result := FEventMouseEnter;
end;

function TGraphicObject.GetEventMouseLeave: IBMouseLeaveEvent;
begin
  if FEventMouseLeave = nil then
    FEventMouseLeave := CreateMouseEvent;
  Result := FEventMouseLeave;
end;

function TGraphicObject.GetEventMouseMove: IBMouseMoveEvent;
begin
  if FEventMouseMove = nil then
    FEventMouseMove := CreateMouseEvent;
  Result := FEventMouseMove;
end;

function TGraphicObject.GetEventMouseUp: IBMouseUpEvent;
begin
  if FEventMouseUp = nil then
    FEventMouseUp := CreateMouseEvent;
  Result := FEventMouseUp;
end;

function TGraphicObject.GetHasStencilParent: boolean;
begin
  Result := GetStencilParent <> nil;
end;

function TGraphicObject.GetHidden: boolean;
begin
  Result := FPersistenceVisibility = pvAlwaysInvisible;
end;

function TGraphicObject.GetQuaternion: TQuaternion;
begin
  Result := FQuaternion;
end;

function TGraphicObject.GetScaleSimple: BSFloat;
begin
  Result := (Self.Scale.x + Self.Scale.y + Self.Scale.z)/3;
end;

function TGraphicObject.GetProdScaleInstance: TVec3f;
var
  p: TGraphicObject;
begin
  Result := FScale;
  p := FParent;
  while Assigned(p) do
  begin
    Result := Result * p.Scale;
    p := p.FParent;
  end;
end;

procedure TGraphicObject.SetAsSencil(AValue: boolean);
begin
  if FAsStencil = AValue then
    Exit;
  FAsStencil := AValue;
  if FAsStencil then
    FScene.ObjectIncStencilUse(Self)
  else
    FScene.ObjectDecStencilUse(Self);
  CheckChildrenOnStencil(Self);
end;

procedure TGraphicObject.SetServiceScale(AServiceScale: BSFloat);
begin
  if FServiceScale = AServiceScale then
    exit;

  FServiceScale := AServiceScale;
  FServiceScaleInv := 1.0/FServiceScale;

  GenerateModelMatrixFromAllTransformations(false);
  ChangedMesh;
end;

procedure TGraphicObject.SetDragResolve(AValue: boolean);
begin
  if (FDragResolve = AValue) then
    exit;
  FDragResolve := AValue;
end;

procedure TGraphicObject.SetModalLevel(AValue: int32);
var
	i: int32;
begin
  if FModalLevel = AValue then
    exit;
  FModalLevel := AValue;
  FScene.InstanceTransform(Self, false);
  if Assigned(FChildren) then
	  for i := 0 to FChildren.Count - 1 do
      FChildren.Items[i].ModalLevel := FModalLevel;
end;

procedure TGraphicObject.SetQuaternion(AValue: TQuaternion);
begin
  FQuaternion := AValue;
  FAngle := QuaternionToAngles(AValue);
  GenerateModelMatrixFromAllTransformations(true);
end;

procedure TGraphicObject.SetScaleSimple(AValue: BSFloat);
begin
  Scale := vec3(AValue, AValue, AValue);
end;

procedure TGraphicObject.SetScene(const Value: TBScene);
var
  j: Integer;
begin
  if Value = nil then
    raise Exception.Create('Property TGraphicObject.Scene cannot be nil!');

  if FScene = Value then
    exit;

  if Assigned(FScene) then
  begin
    // TODO: notify about remove all copy instances?

    // also notify about remove base instance
    FScene.ObjectDelete(Self);
  end;

  FScene := Value;

  if Assigned(FScene) then
  begin
    FScene.ObjectAdd(Self);
    FScene.InstanceTransform(Self, false);
  end;
  for j := 0 to ChildrenCount - 1 do
    Child[j].Scene := Value;
end;

procedure TGraphicObject.SetSceneSpaceTreeClient(const Value: boolean);
var
  j: Integer;
begin
  if FSceneSpaceTreeClient = Value then
    exit;
  FSceneSpaceTreeClient := Value;
  if FSceneSpaceTreeClient then
  begin
    // TODO: update location in KD-tree for all instances?
    Scene.InstanceTransform(Self, false); // update location in KD-tree
    Scene.InstanceSceneSpaceTreeClientChanged(Self);
  end else
  begin
    // TODO: update location in KD-tree for all instances?
    Scene.Delete(Self, FBoundingBox); // remove from KD-tree
    Scene.InstanceSceneSpaceTreeClientChanged(Self);
  end;

  for j := 0 to ChildrenCount - 1 do
  begin
    Child[j].SceneSpaceTreeClient := Value;
  end;
end;

procedure TGraphicObject.SetMesh(AValue: TMesh);
begin
  if FMesh = AValue then
    exit;
  FMesh := AValue;
  if Assigned(FMesh) then
    ChangedMesh;
end;

procedure TGraphicObject.SetStaticObject(AValue: boolean);
begin
  if FStaticObject = AValue then
    exit;
  FStaticObject := AValue;
  if Assigned(FMesh) then
    ChangedMesh;
end;

procedure TGraphicObject.SetStensilTest(AValue: boolean);
begin
  if FStencilTest = AValue then
    exit;
  FStencilTest := AValue;
  if FStencilTest then
  begin
    FStencilParent := GetStencilParent;
    if FStencilParent = nil then
      raise Exception.Create('Cannot be used in a stencil test without Parent-stencil!');
  end else
    FStencilParent := nil;
end;

procedure TGraphicObject.SetStensilTestRecursive(AValue: boolean);
var
  i: int32;
begin
  SetStensilTest(AValue);
  for i := 0 to ChildrenCount - 1 do
    Child[i].SetStensilTestRecursive(AValue);
end;

function TGraphicObject.AddChild(Child: TGraphicObject): TGraphicObject;
begin
  if FChildren = nil then
    FChildren := TListGraphicObjects.Create(@PtrCmp);
  FChildren.Add(Child);
  Result := Child;
  Child.ModalLevel := FModalLevel;
end;

{ TBScene }

constructor TBScene.Create;
begin
  inherited Create;
  FGraphicObjects := THashTableGraphicObjects.Create(@GetHashBlackSharkPointer, @PtrCmpBool, 10000);

  FEventInstanceTransform := CreateEmptyEvent;
  FEventInstanceCreate := CreateEmptyEvent;
  FEventInstanceDelete := CreateEmptyEvent;
  FEventInstanceBeginDrag := CreateDragDropEvent;
  FEventObjectChangeOrderDraw := CreateEmptyEvent;
  FEventObjectIncStencilUse := CreateEmptyEvent;
  FEventObjectDecStencilUse := CreateEmptyEvent;
  FEventInstanceSceneSpaceTreeClientChanged := CreateEmptyEvent;

end;

procedure TBScene.InstanceSceneSpaceTreeClientChanged(Instance: TGraphicObject);
begin
  FEventInstanceSceneSpaceTreeClientChanged.Send(Instance);
end;

procedure TBScene.ObjectIncStencilUse(AObject: TGraphicObject);
begin
  FEventObjectIncStencilUse.Send(AObject);
end;

procedure TBScene.ObjectDecStencilUse(AObject: TGraphicObject);
begin
  FEventObjectDecStencilUse.Send(AObject);
end;

function TBScene.ObjectAdd(AClassGraphicObject: TGraphicObjectClass; AParent: TGraphicObject; AOwner: TObject): TGraphicObject;
begin
  Result := AClassGraphicObject.Create(AOwner, AParent, Self);
end;

procedure TBScene.ObjectChangeOrderDraw(AObject: TGraphicObject);
begin
  FEventObjectChangeOrderDraw.Send(AObject);
end;

destructor TBScene.Destroy;
begin
  Clear;
  FGraphicObjects.Free;
  inherited Destroy;
end;

function TBScene.GetCountGraphicObjects: int32;
begin
  Result := FGraphicObjects.Count;
end;

procedure TBScene.Clear;
var
  bucket: THashTable<Pointer, TGraphicObject>.TBucket;
begin

  if FGraphicObjects.GetFirst(bucket) then
  repeat
    FreeAndNil(bucket.Value);
  until not FGraphicObjects.GetNext(bucket);

  inherited Clear;
end;

procedure TBScene.ObjectAdd(AItem: TGraphicObject);
begin
  FGraphicObjects.Items[AItem] := AItem;
  EventInstanceCreate.Send(AItem);
end;

procedure TBScene.ObjectDelete(AItem: TGraphicObject);
begin
  FGraphicObjects.Delete(AItem);
  if AItem.SceneSpaceTreeClient then
    Delete(AItem, AItem.BoundingBox);
  FEventInstanceDelete.Send(AItem);
end;

procedure TBScene.InstanceTransform(Instance: TGraphicObject; IsMeshShapeTransform: boolean);
var
  i: Integer;
  oldBB: TBox3f;
  {$ifdef PRF_ON}
  tcounter: uint64;
  {$endif}
begin
  {$ifdef PRF_ON}
  tcounter := TBTimer.CurrentTime.Counter;
  {$endif}
  oldBB := Instance.BoundingBox;
  Instance.CalcActualBoundingBox;
  if Instance.SceneSpaceTreeClient then
    Update(Instance, oldBB, Instance.BoundingBox);
  FEventInstanceTransform.Send(Instance);
  Instance.ChangeMVP(IsMeshShapeTransform);
  for i := 0 to Instance.ChildrenCount - 1 do
  begin
    Instance.Child[i].GenerateProdStackMatrix;
    InstanceTransform(Instance.Child[i], false);
  end;
  {$ifdef PRF_ON}
  SendMetric('TBScene.InstanceTransform', TBTimer.CurrentTime.Counter - tcounter);
  {$endif}
end;

end.

