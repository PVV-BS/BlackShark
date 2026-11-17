{
-- Begin License block --
  
  Copyright (C) 2019-2022 Pavlov V.V. (PVV)

  "Black Shark Graphics Engine" for Delphi and Lazarus (named 
"Library" in the file "License(LGPL).txt" included in this distribution). 
The Library is free software.

  Last revised June, 2022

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

unit bs.renderer;

{$I BlackSharkCfg.inc}

interface

uses
    Classes
  , Math
  , bs.basetypes
  , bs.math
  , bs.collections
  , bs.events
  , bs.scene
  {$ifdef ultibo}
  , gles20
  {$else}
  , bs.gl.es
  {$endif}
  , bs.frustum
  , bs.fbo
  , bs.shader
  , bs.texture
  , bs.graphics
  ;

type

  PRenderPass = ^TRenderPass;

  TRendererFunc = procedure (Pass: PRenderPass) of object;

  { TRenderPass }

  TRenderPass = record
    // if even nil then direct out to screen
    FrameBuffer: TBlackSharkFBO;
    ViewportClient: boolean;
    Renderer: TRendererFunc;
    Attachments: TAttachmentsFBO;
    PrevPass: PRenderPass;
    NextPass: PRenderPass;
    Shader: TBlackSharkShader;
    Left: int32;
    Top: int32;
    Width: int32;
    Height: int32;
    class operator Equal(const p1, p2: TRenderPass): boolean;
  end;

  TListRendererPasses = TSingleList<PRenderPass>;
  TListRendererPassesHead = TListRendererPasses.TSingleListHead;
  TFrameBufferKind = (fbFront, fbBack);

  TVBO = (vVertexes, vIndexes, vTexture);

  TKeySortInstance = record
    Distance: BSFloat;
    DrawOnlyFront: boolean;
    ModalLevel: int8;
  end;

  TMultiTreeGI = class(TAvlMultiTree<TKeySortInstance, PRendererGraphicInstance>)
  end;

  TMultiTreeGIFarToNear = class(TMultiTreeGI)
  protected
    class function ComparatorKey(const V1, V2: TKeySortInstance): int8; static; inline;
  public
    constructor Create;
  end;

  TMultiTreeGINearToFar = class(TMultiTreeGI)
  protected
    class function ComparatorKey(const V1, V2: TKeySortInstance): int8; static;
  public
    constructor Create;
  end;

  { It is mode blending }

  TBlendMode = (
    { without blend }
    bmNone,
    { result = texture.color * texture.color.alpha + buffer.color * (1 - texture.color.alpha),
      that is glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA) }
    bmAlpha,
    { result = texture.color + buffer.color, that is glBlendFunc(GL_ONE, GL_ONE) }
    bmAdd,
    { result = texture.color + buffer.color * (1 - texture.color.alpha),
      that is glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA); this is mode allow
      draw clear texture color without blend with a background  }
    bmAddAndBlend
  );

  { TBlackSharkRenderer;
    render into viewport a scene; receives mouse events for check of hit to objects }

  TBlackSharkRenderer = class
  private
    FScene: TBScene;
    FOwnScene: boolean;

    FMouseLastPos: TVec2i;
    FMouseNowPos: TVec2i;
    FMouseBeginDragPos: TVec2i;
    FMouseButtonKeep: TBSMouseButton;
    FSmoothMSAA: boolean;
    //FSmoothByKernelMSAA: boolean;
    //FSmoothFXAA: boolean;
    //FSmoothSharkSSAA: boolean;
    PassMSAA: PRenderPass;
    //PassSSAA: PRenderPass;
    //PassSharkSSAA: PRenderPass;
    //PassFXAA: PRenderPass;
    //FColorShader: TBlackSharkSingleColorToStencil;
    { B-tree Graphics Instances hitted into Frustum; the tree auto-ordered }
    FListGIinFrustum: array[boolean] of TMultiTreeGI;
    FWindowWidth: int32;
    FWindowHeight: int32;
    FPercentHeightInv: BSFloat;
    FPercentWidthInv: BSFloat;
    FVisibleGI: TListRendererInstances;
    LastDrawGI: TGraphicObject;
    LastCullFaceOption: TDrawSide;
    FCurrentUnderMouseInstance: PRendererGraphicInstance;
    FSelectedInstances: TListRendererInstances;
    FDragInstances: TListDual<PDragInstanceData>;
    FPasses: TListRendererPassesHead;
    FScaleScreen: TVec2f;
    FScalePerimeterScreen: BSFloat;
    FScalePerimeterScreenInv: BSFloat;
    FScaleScreenLastDelta: TVec2f;
    FScreenRatio: BSFloat;
    FirstSize: TVec2f;
    FColor: TColor4f;
    FExactSelectObjects: boolean;
    FInstances: TListVec<PRendererGraphicInstance>;
    { for FPS count }
    FFPS: uint16;
    FLastUpdate: uint32;
    FCountFrame: uint16;

    {$region scene observers}
    ObsrvInstanceTransform: IEventInstanceTransformObserver;
    ObsrvInstanceSelect: IEventInstanceSelectObserver;
    ObsrvInstanceBeforChangeKey: IEventInstanceBeforeChangeKeyObserver;
    ObsrvInstanceAfterChangeKey: IEventInstanceAfterChangeKeyObserver;
    ObsrvInstanceCreate: IEventInstanceCreateObserver;
    ObsrvInstanceDelete: IEventInstanceDeleteObserver;
    ObsrvObjectChangeOrderDraw: IBEmptyEventObserver;
    ObsrvObjectIncStencilUse: IBEmptyEventObserver;
    ObsrvObjectDecStencilUse: IBEmptyEventObserver;
    ObsrvInstanceSceneSpaceTreeClientChanged: IBEmptyEventObserver;
    {$endregion}
  private
    { self events }
    FEventEventFocus: IBEmptyEvent;
    FEventResize: IBResizeWindowEvent;
    FEventMoveFrustum: IBEmptyEvent;
    FEventAfterEventMoveFrustum: IBEmptyEvent;
    { this mouse events to happen when the mouse cursor not hit to any of
    	PGraphicInstance, else call event for item under cursor }
    FEventMouseDown: IBMouseDownEvent;
    FEventMouseUp: IBMouseUpEvent;
    FEventMouseDblClick: IBMouseDblClickEvent;
    FEventMouseDblClickInEmptySite: IBMouseDblClickEvent;
    FEventMouseMove: IBMouseMoveEvent;
    FEventMouseWeel: IBMouseWeelEvent;

    FEventKeyDown: IBKeyDownEvent;
    FEventKeyUp: IBKeyUpEvent;
    FEventKeyPress: IBKeyPressEvent;

    FEventBeginDrag: IBDragDropEvent;
    FEventEndDrag: IBDragDropEvent;

    FEventBeforeDraw: IBeforeSceneDrawEvent;

    FMouseIsOver: boolean;
    FMouseIsDown: boolean;
    FDragsObjects: boolean;
    FMouseDownInstance: PRendererGraphicInstance;
    //ScreenShortRenderer: PRenderPass;
    FModalLevel: int32;
    StensilTestOn: boolean;
    DepthTestOn: boolean;
    DepthTestFunc: uint16;
    FCountStencilUse: int32;
    FLastRayTrans: TRay3f;
    LastRayHit: TRay3f;

    FAutoSelect: boolean;
    FBlendMode: TBlendMode;
    FKernelSSAA: TSamplingKernel;
    FExactMesureDistanceToBB: boolean;
    { Scene does realeases }
    FReleases: boolean;
    FBanResetSelected: boolean;
    FKeyMultiSelectAllows: byte;
    FLastCountSelectedByTree: uint32;
    FCountVisibleInstancesInSpaceTree: int32;
    FSelectorConsumer: TValueConsumer<PGraphicInstance>;
    FCurrentRenderInstanceDragOp: PRendererGraphicInstance;
    procedure DoEventInstanceBeforeKeyChange(Instance: PRendererGraphicInstance); inline;
    procedure DoEventInstanceAfterKeyChange(Instance: PRendererGraphicInstance); inline;
    function DoEventInstanceCreate(Instance: PGraphicInstance): PRendererGraphicInstance;
    procedure DoEventInstanceDelete(Instance: PGraphicInstance);
    procedure DoEventInstanceTransform(AData: PRendererGraphicInstance); inline;

    {$region scene events }
    procedure EventInstanceTransform(const AData: BData);
    procedure EventInstanceSelect(const AData: BData);
    procedure EventInstanceBeforChangeKey(const AData: BData);
    procedure EventInstanceAfterChangeKey(const AData: BData);
    procedure EventInstanceCreate(const AData: BData);
    procedure EventInstanceDelete(const AData: BData);
    procedure EventInstanceSceneSpaceTreeClientChanged(const AData: BData);
    procedure EventObjectChangeOrderDraw(const AData: BData);
    procedure EventObjectIncStencilUse(const AData: BData);
    procedure EventObjectDecStencilUse(const AData: BData);
    procedure LinkSceneEvents;
    procedure UnlinkSceneEvents;
    {$endregion scene events}
    procedure UpdateAllLastMVP;
    procedure UpdateLastMVP(AInstance: PRendererGraphicInstance); //inline;
    procedure CalcFPS; inline;
    procedure CheckUnderMouseInstance(ANewInstance: PRendererGraphicInstance; X, Y: int32; Shift: TBSShiftState; Buttons: TBSMouseButtons);
    procedure StrictHitTest(const AData: PGraphicInstance);
  private
    { common method for a pass rendering; invoke from public method
    	TBlackSharkRenderer.Render }
    procedure DrawAnyPass(APass: PRenderPass); inline;
    { draw all visible in scene geometry through DrawAllInstances }
    procedure DrawScene({%H-}APass: PRenderPass); {$ifndef DEBUG_BS} inline; {$endif}
    { passes for Full Screen Anti Aliasing }
    procedure DrawPassMSAA(Pass: PRenderPass); {$ifndef DEBUG_BS} inline; {$endif}
//    procedure DrawPassFXAA(Pass: PRenderPass; AClearBuffers: boolean); {$ifndef DEBUG_BS} inline; {$endif}
//    procedure DrawPassSSAA(Pass: PRenderPass; AClearBuffers: boolean); {$ifndef DEBUG_BS} inline; {$endif}
    { draw a geometry single an instance TGraphicObject }
    procedure DrawInstance(Instance: PRendererGraphicInstance); {$ifndef DEBUG_BS} inline; {$endif}
    procedure DoBlendMode;
    procedure RecreateFrameBuffers;
  private
    FCaption: string;
    function GetSelectedItemsCount: uint32;
    function GetScreenSize: TVec2i;
    function GetCountVisibleGI: int32;
    function GetScreen2dCentre: TVec2i;
    procedure SetSmoothMSAA(AValue: boolean);
 {$ifndef DEBUG_BS} inline; {$endif}
    procedure SetVisibleInstance(Instance: PRendererGraphicInstance; AValue: boolean); {$ifndef DEBUG_BS} inline; {$endif}
    procedure OnChangeFrustum;
    procedure OnAdjustFrustum;
    procedure SetBlendMode(AValue: TBlendMode); // inline;
//    procedure CreateFBOSharkSSAA;
    //function GetNextFBO(Width, Height: int32; Attachments: TAttachmentsFBO; ColorFormat: int32): TBlackSharkFBO;
    procedure DoMouseMove(X, Y: int32; Shift: TBSShiftState; SendEvent: boolean);
    procedure SetSelectedInstance(Instance: PRendererGraphicInstance; AValue: boolean);
    function GetEventBeforeDraw: IBeforeSceneDrawEvent;
  protected
    { Frustum, also called virtual Camera; you can change a position and an orientation
      in scene through apropriate properties this variable }
    FFrustum: TBlackSharkFrustum;
    { draw all instances hit into frustum; may used descendants for ralized self
      render pass }
    procedure DrawAllInstances;
    procedure SetScene(const AScene: TBScene); virtual;
    procedure RendererInit; virtual;
    procedure RenderBefore(Pass: PRenderPass);
    procedure Render(APass: PRenderPass); overload;
  public

    Keyboard: array[byte] of boolean;
    ShiftState: TBSShiftState;

    { can used any a render pass for draw a quad }
    procedure DrawQUAD(APass: PRenderPass);
  public
    constructor Create;
    destructor Destroy; override;
    procedure BeforeDestruction; override;
    { accomplishes all passes of the renderer; one or more of the passes draws graphics items of the scene are containing in the frustum; }
    procedure Render; overload;

    procedure ModalLevelInc;
    procedure ModalLevelDec;

    procedure ResizeViewPort(NewWidth, NewHeight: int32); virtual;
    procedure MouseDblClick(X, Y: int32); virtual;
    procedure MouseDown({%H-}MouseButton: TBSMouseButton; X, Y: int32; Shift: TBSShiftState); virtual;
    procedure MouseUp({%H-}MouseButton: TBSMouseButton; X, Y: int32; Shift: TBSShiftState); virtual;
    procedure MouseMove(X, Y: int32; Shift: TBSShiftState); virtual;
    procedure MouseEnter({%H-}X, {%H-}Y: int32); virtual;
    procedure MouseLeave; virtual;
    procedure MouseWheel(WheelDelta: int32; X, Y: int32; {%H-}Shift: TBSShiftState); virtual;
    procedure KeyPress(var Key: WideChar; Shift: TBSShiftState); virtual;
    procedure KeyDown(var Key: Word; Shift: TBSShiftState); virtual;
    procedure KeyUp(var Key: Word; Shift: TBSShiftState); virtual;

    function AddPass(AShader: TBlackSharkShader; ARenderer: TRendererFunc; ALeft, ATop, AViewPortWidth, AViewPortHeight: int32;
      AViewportClient: boolean; AAttachments: TAttachmentsFBO = [atColor, atDepth]; AColorFormat: int32 = GL_RGBA): PRenderPass;

    procedure DeletePass(APass: PRenderPass);

    function CheckInstanceHitIntoFrustum(Instance: PRendererGraphicInstance): boolean; {$ifndef DEBUG_BS} inline; {$endif}

    function GetObject(X, Y: int32): PRendererGraphicInstance; overload;
    function GetObject(const Ray: TRay3f; out Distance: BSFloat): PRendererGraphicInstance; overload;
    function HitTestInstance(const Ray: TRay3f; Instance: PGraphicInstance; out Distance: BSFloat): boolean; overload;
    function HitTestInstance(X, Y: int32; Instance: PGraphicInstance; out Distance: BSFloat): boolean; overload;
    function HitTestInstance(X, Y: int32; Instance: PGraphicInstance; out Point: TVec3f): boolean; overload;
    procedure ResetSelected(Exclude: PGraphicInstance = nil);
    procedure Restore; virtual;
    function Intersects(Instance: PGraphicInstance; const ScreenRect: TRectBSf; Exact: boolean): boolean;

    procedure BeginDragInstance(X, Y: int32; Instance: PRendererGraphicInstance; CheckDragParent: boolean);
    procedure DragSelected(const NewMousePos: TVec2i);
    procedure DropDragInstance(Instance: PRendererGraphicInstance);

    function IsVisible(Instance: PGraphicInstance): boolean; overload;
    function IsVisible(GraphicObject: TGraphicObject): boolean; overload;
    function SceneInstanceToRenderInstance(Instance: PGraphicInstance): PRendererGraphicInstance;
    { Create Ray at "ZERO" camera position to near frustum plane projection }
    function MakeRay(X, Y: int32): TRay3f; inline;
    { Resolution converters; although you can use TBlackSharkRenderer.SizePixelIn3D
    	for convert from 2D dimention to 3D }
    function SceneSizeToScreen(const Size: TVec2f): TVec2f;  overload;
    function SceneSizeToScreen(const Size: TVec3f): TVec2f;  overload;
    function SceneSizeToScreen(Size: BSFloat): BSFloat;  overload;

    function ScreenSizeToScene(const Size: TVec2i): TVec2f; overload;
    function ScreenSizeToScene(const Size: TVec2f): TVec2f; overload;
    function ScreenSizeToScene(Size: BSInt): BSFloat; overload;
    { converter 2d position to 3d with take into account position Frustum }
    function ScreenPositionToScene(const Pos: TVec2i; Layer: int32 = 0): TVec3f; overload;
    function ScreenPositionToScene(const Pos: TVec2f; Layer: int32 = 0): TVec3f; overload;
    function ScreenPositionToScene(X, Y: BSFloat; Layer: int32 = 0): TVec3f; overload;
    { return a point projection on screen }
    function ScenePositionToScreenf(const V: TVec3f): TVec2f; overload;
    function ScenePositionToScreenf(const AInstance: PGraphicInstance): TVec2f; overload;
    { return a point projection on screen in 3d }
    function ScenePositionToScreen3D(const v: TVec3f): TVec3f;
    { screen position (Near Plane Frustum) to dependency frustum position }
    function ScreenPosition: TVec3f; overload;
    { screen position (Near Plane Frustum) to dependency frustum position;
      layer allow set "distance over screen" }
    function ScreenPosition(Layer: int32): TVec3f; overload;
    { read screen picture in area Rect and RGBA format; result write to Buffer;
      Buffer must contains enough amount memory for write Rect.Width * Rect.Height * 4
      bytes; X, Y - higher left corner }
    procedure Screenshot(const Rect: TRectBSi; const Buffer: Pointer); overload;
    procedure Screenshot(const X, Y, Width, Height: int32; const Buffer: Pointer); overload;

    property Frustum: TBlackSharkFrustum read FFrustum;

    { if Renderers.Count > 0 then first pass always contains FBO
    	for translate result draw geometry to next passes as texture;
    	if Renderers.Count = 1 then first pass don't contains
    	FBO and need create new pass by TBlackSharkRenderer.AddRenderer if you
      want draw to texture }
    property Renderers: TListRendererPassesHead read FPasses;

    property Scene: TBScene read FScene write SetScene;
    property OwnScene: boolean read FOwnScene write FOwnScene;

    property CountVisibleGI: int32 read GetCountVisibleGI;
    property CountVisibleInstancesInSpaceTree: int32 read FCountVisibleInstancesInSpaceTree;

    property SelectedItemsCount: uint32 read GetSelectedItemsCount;
    { after change Frustum will be empty until a new pass of the rendering;
      it is required for find out which objects don't hit into Frustum }
    property VisibleGI: TListRendererInstances read FVisibleGI;
    { if set true then select objects use strict geometric approach, else only hit to bounding box }
    property ExactSelectObjects: boolean read FExactSelectObjects write FExactSelectObjects;
    { method calculate distance from near the plane frustum to AABB objects;
      if setted in true then for evry point limited object calculate distance and
      select least value; else calculate distance only to middle AABB }
    property ExactMesureDistanceToBB: boolean read FExactMesureDistanceToBB write FExactMesureDistanceToBB;
    { change properties by call public procedure Resize() }
    property WindowWidth: int32 read FWindowWidth;
    property WindowHeight: int32 read FWindowHeight;
    property PercentWidthInv: BSFloat read FPercentWidthInv;
    property PercentHeightInv: BSFloat read FPercentHeightInv;
    property ScreenSize: TVec2i read GetScreenSize;
    property Screen2dCentre: TVec2i read GetScreen2dCentre;
    property ScalePerimeterScreen: BSFloat read FScalePerimeterScreen;
    property ScalePerimeterScreenInv: BSFloat read FScalePerimeterScreenInv;
    property ScaleScreen: TVec2f read FScaleScreen;
    //property SmoothByKernelMSAA: boolean read FSmoothByKernelMSAA write SetSmoothByKernelMSAA;
    property KernelSSAA: TSamplingKernel read FKernelSSAA write FKernelSSAA;
    { multi sampling anti aliasing smooth }
    property SmoothMSAA: boolean read FSmoothMSAA write SetSmoothMSAA;
    //property SmoothFXAA: boolean read FSmoothFXAA write SetSmoothFXAA;
    { smooth by draw to big Frame Buffer (more on 50 percent) and out to viewport size }
    //property SmoothSharkSSAA: boolean read FSmoothSharkSSAA write SetSmoothSharkSSAA;
    property MouseLastPos: TVec2i read FMouseLastPos;
    property MouseNowPos: TVec2i read FMouseNowPos;
    property MouseBeginDragPos: TVec2i read FMouseBeginDragPos;
    property MouseButtonKeep: TBSMouseButton read FMouseButtonKeep;
    property MouseIsDown: boolean read FMouseIsDown;
    //property DrawToColorBuffer: boolean read FDrawToColorBuffer write SetDrawToColorBuffer;

    { background color }
    property Color: TColor4f read FColor write FColor;
    property CurrentUnderMouseInstance: PRendererGraphicInstance read FCurrentUnderMouseInstance;

    { Automatical select and drag/drop graphic object }
    property AutoSelect: boolean read FAutoSelect write FAutoSelect;
    property BlendMode: TBlendMode read FBlendMode write SetBlendMode;
    property ModalLevel: int32 read FModalLevel;
    property BanResetSelected: boolean read FBanResetSelected write FBanResetSelected;
    property KeyMultiSelectAllows: byte read FKeyMultiSelectAllows write FKeyMultiSelectAllows;
    property MouseDownInstance: PRendererGraphicInstance read FMouseDownInstance;
    property Instances: TListVec<PRendererGraphicInstance> read FInstances;
    ////////////////////////////////////////////////////////////////////////////
    ///  events
    property EventEventFocus: IBEmptyEvent read FEventEventFocus;
    property EventResize: IBResizeWindowEvent read FEventResize;
    property EventMoveFrustum: IBEmptyEvent read FEventMoveFrustum;
    property EventAfterEventMoveFrustum: IBEmptyEvent read FEventAfterEventMoveFrustum;
    { this mouse events to happen when the mouse cursor no hit to any of
    	PGraphicInstance, else call event for item under cursor }
    property EventMouseDblClick: IBMouseDblClickEvent read FEventMouseDblClick;
    property EventMouseDblClickInEmptySite: IBMouseDblClickEvent read FEventMouseDblClickInEmptySite;
    property EventMouseDown: IBMouseDownEvent read FEventMouseDown;
    property EventMouseUp: IBMouseUpEvent read FEventMouseUp;
    property EventMouseMove: IBMouseMoveEvent read FEventMouseMove;
    property EventMouseWeel: IBMouseWeelEvent read FEventMouseWeel;

    property EventKeyDown: IBKeyDownEvent read FEventKeyDown;
    property EventKeyUp: IBKeyUpEvent read FEventKeyUp;
    property EventKeyPress: IBKeyPressEvent read FEventKeyPress;

    property EventBeginDrag: IBDragDropEvent read FEventBeginDrag;
    property EventEndDrag: IBDragDropEvent read FEventEndDrag;

    property EventBeforeDraw: IBeforeSceneDrawEvent read GetEventBeforeDraw;

    property FPS: uint16 read FFPS;
    property Caption: string read FCaption write FCaption;
    property LastCountSelectedByTree: uint32 read FLastCountSelectedByTree;

  end;

implementation

uses
    SysUtils
  {$ifdef DEBUG_BS}
  , bs.exceptions
  , bs.log
  {$endif}
  , bs.events.keyboard
  , bs.thread
  , bs.utils
  , bs.config
  , bs.geometry
  , bs.mesh
  ;

function InstanceKey(Instance: PRendererGraphicInstance): TKeySortInstance; inline;
begin
  Result.Distance := Instance.DistanceToScreen;
  Result.DrawOnlyFront := Instance.Instance.Owner.DrawSides = TDrawSide.dsFront;
  Result.ModalLevel := Instance.Instance.Owner.ModalLevel;
end;

{ TRenderPass }

class operator TRenderPass.Equal(const p1, p2: TRenderPass): boolean;
begin
  Result := (p1.Left = p2.Left) and (p1.Top = p2.Top) and (p1.Attachments = p2.Attachments) and (p1.ViewportClient = p2.ViewportClient) and
            (p1.Height = p2.Height) and (p1.Width = p2.Width) and (p1.Shader.ClassType = p2.Shader.ClassType) and (p1.FrameBuffer = p2.FrameBuffer);
end;

{ TMultiTreeGINearToFar }

class function TMultiTreeGINearToFar.ComparatorKey(const V1, V2: TKeySortInstance): int8;
begin
  if V1.ModalLevel = V2.ModalLevel then
  begin
    if V1.DrawOnlyFront <> V2.DrawOnlyFront then
    begin
      if V1.DrawOnlyFront then
        Result := -1
      else
        Result := 1;
    end else
    begin
      if V1.Distance > V2.Distance then
        Result := -1
    else
    if V1.Distance < V2.Distance then
      Result := 1
    else
      Result :=  0;
    end;
  end else
  if V1.ModalLevel > V2.ModalLevel then
    Result := 1
  else
    Result := -1;
end;

constructor TMultiTreeGINearToFar.Create;
begin
  inherited Create(ComparatorKey);
end;

{ TMultiTreeGIFarToNear }

class function TMultiTreeGIFarToNear.ComparatorKey(const V1, V2: TKeySortInstance): int8;
begin
  if V1.ModalLevel = V2.ModalLevel then
  begin
    if V1.DrawOnlyFront <> V2.DrawOnlyFront then
    begin
      if V1.DrawOnlyFront then
        Result := 1
      else
        Result := -1;
    end else
    begin
      if V1.Distance > V2.Distance then
        Result := 1
      else
      if V1.Distance < V2.Distance then
        Result := -1
      else
        Result := 0;
    end;
  end else
  if V1.ModalLevel > V2.ModalLevel then
    Result := -1
  else
    Result := 1;
end;

constructor TMultiTreeGIFarToNear.Create;
begin
  inherited Create(ComparatorKey);
end;

{ TBlackSharkRenderer }

constructor TBlackSharkRenderer.Create;
begin
  FLastUpdate := TBTimer.CurrentTime.Low;
  FInstances := TListVec<PRendererGraphicInstance>.Create;
  FExactMesureDistanceToBB := false;
  FAutoSelect := true;
  FKeyMultiSelectAllows := VK_BS_CONTROL;
  LastCullFaceOption := dsAll;
  //FrameBuffers := TListVec<TBlackSharkFBO>.Create;
  FScaleScreen := vec2(1.0, 1.0);
  FScalePerimeterScreen := 1.0;
  FScalePerimeterScreenInv := 1.0;
  FirstSize := vec2(BSConfig.ResolutionWidth, BSConfig.ResolutionHeight);
  TListRendererPasses.Create(FPasses);
  FListGIinFrustum[false]  := TMultiTreeGIFarToNear.Create;
  FListGIinFrustum[true ]  := TMultiTreeGINearToFar.Create;
  FListGIinFrustum[true ].RaiseExeptionOnRepeatedValueInsert := false;
  FListGIinFrustum[false].RaiseExeptionOnRepeatedValueInsert := false;
  FSelectedInstances       := TListRendererInstances.Create;
  FDragInstances           := TListDual<PDragInstanceData>.Create;
  FVisibleGI               := TListRendererInstances.Create;
  FFrustum                 := TBlackSharkFrustum.Create;
  FFrustum.OnChangeFrustum := OnChangeFrustum;
  FFrustum.OnAdjustFrustum := OnAdjustFrustum;

  FEventEventFocus    := CreateEmptyEvent;

  FEventMoveFrustum   := CreateEmptyEvent;
  FEventAfterEventMoveFrustum := CreateEmptyEvent;
  FEventResize        := CreateResizeWindowEvent;

  FEventMouseDblClick := CreateMouseEvent;
  FEventMouseDown     := CreateMouseEvent;
  FEventMouseUp       := CreateMouseEvent;
  FEventMouseMove     := CreateMouseEvent;
  FEventMouseWeel     := CreateMouseEvent;
  FEventMouseDblClickInEmptySite := CreateMouseEvent;

  FEventKeyDown       := CreateKeyEvent;
  FEventKeyUp         := CreateKeyEvent;
  FEventKeyPress      := CreateKeyEvent;

  FEventBeginDrag     := CreateDragDropEvent;
  FEventEndDrag       := CreateDragDropEvent;

  FColor := vec4(0.1764, 0.1764, 0.1764, 0.598);
  FKernelSSAA := skOutLine;
  FBlendMode := bmAlpha;
  FScene := TBScene.Create;
  FOwnScene := True;
  FSelectorConsumer := StrictHitTest;
  LinkSceneEvents;
  RendererInit;
  {$ifdef DEBUG_BS}
  BSWriteMsg('OnCreateGlContextEvent', '');
  {$endif}
end;

//procedure TBlackSharkRenderer.CreateFBOSharkSSAA;
//begin
//  if FPasses.Count = 1 then
//  begin
//    PassSharkSSAA := AddRenderer(BSShaderManager.Load('QUAD', TBlackSharkQUADShader),
//      DrawQUAD, FWindowWidth*2, FWindowHeight*2, nil, false, [atColor, atDepth], GL_RGB);
//  end;
//
//  if FPasses.Items[0].FrameBuffer = nil then
//  begin
//    FPasses.Items[0].FrameBuffer := GetNextFBO(round(FWindowWidth)*2, round(FWindowHeight)*2, FPasses.Items[0].Attachments, GL_RGBA);
//  end else
//  begin
//    FPasses.Items[0].FrameBuffer.ReCreate(round(FWindowWidth)*2, round(FWindowHeight)*2, FPasses.Items[0].Attachments, GL_RGBA);
//  end;
//end;
//
destructor TBlackSharkRenderer.Destroy;
begin
  FReleases := true;
  FEventEventFocus := nil;

  FEventMoveFrustum := nil;
  FEventAfterEventMoveFrustum := nil;
  FEventResize := nil;

  FEventMouseDblClick := nil;
  FEventMouseDblClickInEmptySite := nil;
  FEventMouseDown := nil;
  FEventMouseUp := nil;
  FEventMouseMove := nil;
  FEventMouseWeel := nil;

  FEventKeyDown := nil;
  FEventKeyUp := nil;
  FEventKeyPress := nil;

  //FSmoothSharkSSAA := false;

  if FOwnScene then
    FScene.Free;

  while (FPasses.Count > 0) do
    DeletePass(FPasses.Items[FPasses.Count - 1]);

  TListRendererPasses.Free(FPasses);

  FFrustum.Free;
  FListGIinFrustum[false].Free;
  FListGIinFrustum[true].Free;
  FVisibleGI.Free;
  FSelectedInstances.Free;
  while FDragInstances.Count > 0 do
    Dispose(FDragInstances.Pop);
  FDragInstances.Free;
  FInstances.Free;
  inherited;
end;

procedure TBlackSharkRenderer.DragSelected(const NewMousePos: TVec2i);
var
  inst: PGraphicInstance;
  v01, v02, delta, pos: TVec3f;
  d: BSFloat;
  dd: PDragInstanceData;
  r: TRay3f;
  pln: TVec4f;
  m3parent: TMatrix3f;
  intersect: boolean;
  m: TMatrix3f;
  cur: int32;
begin
  if NewMousePos = FMouseLastPos then
    exit;
  r := MakeRay(NewMousePos.x, NewMousePos.y);
  m := FFrustum.ViewMatrixInv;
  r.Position := FFrustum.ViewMatrixInv * r.Position;
  r.Direction := m * r.Direction;
  cur := FDragInstances.Count - 1;
  { so, FDragInstances.Cursor never position >= FDragInstances.Count - 1 do it
    through var cur }
  while (cur >= 0) do
  begin
    FDragInstances.Cursor := cur;
    dd := FDragInstances.UnderCursorItem.Item;
    dec(cur);

    if dd^.ParentDrag then
      continue;

    FCurrentRenderInstanceDragOp := dd.Instance;
    inst := FCurrentRenderInstanceDragOp.Instance;
    pln := FFrustum.Frustum.P[TBoxPlanes.bpNear];
    pln.w := pln.w - dd^.BeginDragDistance;
    v01 := PlaneCrossProduct(pln, dd^.Ray.Position, dd^.Ray.Direction, d, intersect);
    v02 := PlaneCrossProduct(pln, r.Position, r.Direction, d, intersect);

    delta := v02 - v01;
    if delta = vec3(0.0, 0.0, 0.0) then
      continue;

    if Assigned(inst.Owner.Parent) then
    begin

      if (inst^.Owner.Parent.ServiceScaleInv <> 1.0) then
        m3parent := TMatrix3f(inst^.Owner.Parent.BaseInstance.ProdStackModelMatrix)*inst^.Owner.Parent.ServiceScaleInv
      else
        m3parent := inst^.Owner.Parent.BaseInstance.ProdStackModelMatrix;

      MatrixInvert(m3parent);
       { if multiply back into "delta" then in FPC accept bad value (bug of inline operators),
         therefor write to v01 }
      v01 := m3parent * delta;
    end else
      v01 := delta;

    pos := dd^.BeginDragPos + v01;
    inst^.Owner.SetPositionInstance(inst, pos);
    // the object can be deleted when its position changes due to any application code with high-level logic;
    // check it
    if (FCurrentRenderInstanceDragOp = nil) then
      continue;

    inst^.Owner.DoDrag(inst, false);

    if cur >= FDragInstances.Count then
      cur := FDragInstances.Count - 1;
  end;
  FCurrentRenderInstanceDragOp := nil;
end;

procedure TBlackSharkRenderer.DoBlendMode;
begin
  case FBlendMode of
    { without blend }
    bmNone: begin
      glDisable(GL_BLEND);
    end;
    { result = texture.color * texture.color.alpha + buffer.color * (1 - texture.color.alpha),
      that is glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA) }
    bmAlpha: begin
      glEnable(GL_BLEND);
      glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    end;
    { result = texture.color + buffer.color, that is glBlendFunc(GL_ONE, GL_ONE) }
    bmAdd: begin
      glEnable(GL_BLEND);
      glBlendFunc(GL_ONE, GL_ONE);
    end;
    { result = texture.color + buffer.color * (1 - texture.color.alpha),
      that is glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA); this is mode allow
      draw texture  }
    bmAddAndBlend: begin
      glEnable(GL_BLEND);
      glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    end;
  end;
  //glEnable(GL_BLEND);
  //glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  //glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

  //!!!glBlendFunc(GL_ONE, GL_ZERO);

  //glBlendFuncSeparate(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  //glBlendFuncSeparate(GL_ONE, GL_ONE_MINUS_SRC_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  //glBlendFuncSeparate(GL_ONE, GL_DST_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  // !!!glBlendFuncSeparate(GL_SRC_COLOR, GL_DST_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
  //glBlendEquation(GL_FUNC_ADD);
end;

procedure TBlackSharkRenderer.DoEventInstanceAfterKeyChange(Instance: PRendererGraphicInstance);
begin
  if Instance.Visible then
    FListGIinFrustum[Instance.Instance.Owner.DrawAsTransparent].Add(InstanceKey(Instance), Instance);
end;

procedure TBlackSharkRenderer.DoEventInstanceBeforeKeyChange(Instance: PRendererGraphicInstance);
begin
  FListGIinFrustum[Instance.Instance.Owner.DrawAsTransparent].Delete(InstanceKey(Instance), Instance);
end;

function TBlackSharkRenderer.DoEventInstanceCreate(Instance: PGraphicInstance): PRendererGraphicInstance;
begin
  {$ifdef DEBUG_BS}
    if Assigned(FInstances.Items[Instance.Index]) then
      raise ERendererDebugError.Create('An instance with index ' + IntToStr(Instance.Index) + ' already exists!');
  {$endif}
  new(Result);
  FillChar(Result^, SizeOf(TRendererGraphicInstance), 0);
  Result.Instance := Instance;
  FInstances.Items[Instance.Index] := Result;
end;

procedure TBlackSharkRenderer.DoEventInstanceDelete(Instance: PGraphicInstance);
var
  data: PRendererGraphicInstance;
begin
  data := FInstances.Items[Instance.Index];

  if data = nil then
    Exit;

  if (FCurrentUnderMouseInstance = data) then
    FCurrentUnderMouseInstance := nil;

  if (FCurrentRenderInstanceDragOp = data) then
    FCurrentRenderInstanceDragOp := nil;

  if FMouseDownInstance = data then
    FMouseDownInstance := nil;

  if Assigned(data.Selected) then
    Scene.InstanceSetSelected(Instance, false);

  if Assigned(data.Drag) then
    DropDragInstance(data);

  if data.Visible then
    SetVisibleInstance(data, false);

  FInstances.Items[Instance.Index] := nil;
  dispose(data);
end;

procedure TBlackSharkRenderer.DoEventInstanceTransform(AData: PRendererGraphicInstance);
begin

  AData.ChangeLastMVP := AData.Instance.ChangeModelMatrix;

  UpdateLastMVP(AData);

  CheckInstanceHitIntoFrustum(AData);
end;

procedure TBlackSharkRenderer.DoMouseMove(X, Y: int32; Shift: TBSShiftState; SendEvent: boolean);
var
  inst: PRendererGraphicInstance;
  dd: PDragInstanceData;
  prnt: TGraphicObject;
  it: TListDual<PDragInstanceData>.PListItem;
  m_btns: TBSMouseButtons;
  item, next: TListRendererInstances.PListItem;
begin

  if ssLeft in Shift then
    m_btns := [TBSMouseButton.mbBsLeft]
  else
    m_btns := [];

  if ssRight in Shift then
    m_btns := m_btns + [TBSMouseButton.mbBsRight];

  if ssMiddle in Shift then
    m_btns := m_btns + [TBSMouseButton.mbBsMiddle];

  if (m_btns = []) and (FMouseIsDown) then
    MouseUp(FMouseButtonKeep, X, Y, Shift);

  FMouseNowPos := vec2(X, Y);
  ShiftState := Shift;
  if FMouseIsDown and not FDragsObjects and (FSelectedInstances.Count > 0) and
    Assigned(MouseDownInstance) and (FMouseButtonKeep = TBSMouseButton.mbBsLeft) and
      not (FMouseNowPos = FMouseLastPos) then
  begin
    FDragsObjects := true;
    if FAutoSelect then
    begin
      FMouseBeginDragPos := vec2(X, Y);
      item := FSelectedInstances.ItemListFirst;
      while Assigned(item) do
      begin
        next := item.Next;
        if item.Item.Instance.DragResolve then
          BeginDragInstance(X, Y, item.Item, false);
        item := next;
      end;

      { defines, dragged whether a parent }
      it := FDragInstances.ItemListFirst;
      while Assigned(it) do
      begin
        dd := it.Item;
        it := it.Next;
        prnt := dd.Instance.Instance.Owner.Parent;
        while Assigned(prnt) do
        begin
          if prnt.BaseInstance.IsDrag then
          begin
            dd^.ParentDrag := true;
            break;
          end;
          prnt := prnt.Parent;
        end;
      end;
    end;
    FEventBeginDrag.Send(nil, false);
  end;
  inst := GetObject(x, y);

  CheckUnderMouseInstance(inst, X, Y, Shift, m_btns);

  if SendEvent then
  begin
    if Assigned(inst) then
      inst.Instance.Owner.DoMouseMove(MouseData(inst, X, Y, 0, m_btns, Shift));
    EventMouseMove.Send(inst, X, Y, 0, m_btns, Shift);
  end;

  if FMouseIsDown and (FDragInstances.Count > 0) then
    DragSelected(vec2(X, Y));
  FMouseLastPos := vec2(X, Y);
end;

function TBlackSharkRenderer.GetCountVisibleGI: int32;
begin
  Result := FListGIinFrustum[false].Count + FListGIinFrustum[true].Count;
end;

function TBlackSharkRenderer.GetEventBeforeDraw: IBeforeSceneDrawEvent;
begin
  if not Assigned(FEventBeforeDraw) then
    FEventBeforeDraw := CreateBeforeDrawEvent;

  Result := FEventBeforeDraw;
end;

//function TBlackSharkRenderer.GetNextFBO(Width, Height: int32; Attachments: TAttachmentsFBO; ColorFormat: int32): TBlackSharkFBO;
//var
//  fbo: TBlackSharkFBO;
//  i: int32;
//begin
//  Result := nil;
//  i := CurrentFrameBuffer;
//  if not (atStencil in Attachments) and (FCountStencilUse > 0) then
//    Attachments := Attachments + [atStencil];
//
//  if FrameBuffers.Count > 0 then
//  repeat
//    fbo := FrameBuffers.items[i];
//    if (fbo.Width = Width) and (fbo.Height = Height)
//      and (Attachments = fbo.Attachments) and (ColorFormat = fbo.Format) and
//        ((FPasses.Count < 2) or (FPasses.Items[FPasses.Count - 2].FrameBuffer <> fbo)) then
//    begin
//      Result := fbo;
//      break;
//    end;
//    inc(i);
//    i := i mod FrameBuffers.Count;
//  until (i = CurrentFrameBuffer);
//
//  if FrameBuffers.Count > 0 then
//    CurrentFrameBuffer := (i + 1) mod FrameBuffers.Count;
//
//  if Result = nil then
//  begin
//    Result := TBlackSharkFBO.Create(Width, Height, Attachments, ColorFormat);
//    FrameBuffers.Add(Result);
//  end;
//  Result.IncUsers;
//end;

function TBlackSharkRenderer.GetScreen2dCentre: TVec2i;
begin
  Result := vec2(FWindowWidth shr 1, FWindowHeight shr 1);
end;

function TBlackSharkRenderer.GetSelectedItemsCount: uint32;
begin
  Result := FSelectedInstances.Count;
end;

function TBlackSharkRenderer.GetScreenSize: TVec2i;
begin
  Result := vec2(WindowWidth, WindowHeight);
end;

procedure TBlackSharkRenderer.SetScene(const AScene: TBScene);
var
  i: int32;
  bucket: THashTableGraphicObjects.TBucket;
  inst: TListInstances.PListItem;
begin
  if FScene = AScene then
    exit;

  if Assigned(FScene) then
  begin
    if FOwnScene then
      FScene.Free
    else
    begin
      for i := FInstances.Count -1 downto 0 do
      begin
        if FInstances.Items[i] = nil then
          continue;
        DoEventInstanceDelete(FInstances.Items[i].Instance);
      end;
      FInstances.Count := 0;
      UnlinkSceneEvents;
    end;
  end;

  FOwnScene := false;
  FScene := AScene;

  if Assigned(FScene) then
  begin
    // TODO:
    // FScene.StrictHitTest := StrictHitTest;
    OnAdjustFrustum;
    LinkSceneEvents;
  end;

  if FScene.GraphicObjects.GetFirst(bucket) then
  repeat
    DoEventInstanceTransform(DoEventInstanceCreate(bucket.Value.BaseInstance));
    if Assigned(bucket.Value.Instances) then
    begin
      inst := bucket.Value.Instances.ItemListFirst;
      while Assigned(inst) do
      begin
        DoEventInstanceTransform(DoEventInstanceCreate(inst.Item));
        inst := inst.Next;
      end;
    end;
  until not FScene.GraphicObjects.GetNext(bucket);
end;

function TBlackSharkRenderer.SceneInstanceToRenderInstance(Instance: PGraphicInstance): PRendererGraphicInstance;
begin
  Result := FInstances.Items[Instance.Index];
end;

procedure TBlackSharkRenderer.SetBlendMode(AValue: TBlendMode);
begin
  //if FBlendMode = AValue then Exit;
  FBlendMode := AValue;
  DoBlendMode;
end;

//procedure TBlackSharkRenderer.SetSmoothFXAA(const Value: boolean);
//var
//  at: TAttachmentsFBO;
//begin
//  if FSmoothFXAA = Value then
//    exit;
//  FSmoothFXAA := Value;
//  if FSmoothFXAA then
//  begin
//    if FPasses.Count = 1 then
//      at := [atColor, atDepth]
//    else
//      at := [atColor];
//    PassFXAA := AddRenderer(BSShaderManager.Load('SmoothFXAA2', TBlackSharkSmoothFXAA),
//      DrawPassFXAA, FWindowWidth, FWindowHeight, nil, true, at, GL_RGB);
//  end else
//  begin
//    DelRenderer(PassFXAA);
//    //CheckOrderSwapBuffers;
//  end;
//end;
//
procedure TBlackSharkRenderer.SetSmoothMSAA(AValue: boolean);
var
  at: TAttachmentsFBO;
begin
  if FSmoothMSAA = AValue then
    exit;
  FSmoothMSAA := AValue;
  if FSmoothMSAA then
  begin
    if FPasses.Count = 1 then
      at := [atColor, atDepth]
    else
      at := [atColor];
    PassMSAA := AddPass(BSShaderManager.Load('SmoothMSAA', TBlackSharkSmoothMSAA),
      DrawPassMSAA, 0, 0, FWindowWidth, FWindowHeight, true, at, GL_RGB);
  end else
  begin
    DeletePass(PassMSAA);
  end;
end;

//procedure TBlackSharkRenderer.SetSmoothSharkSSAA(const Value: boolean);
//begin
//  if FSmoothSharkSSAA = Value then
//    exit;
//  FSmoothSharkSSAA := Value;
//  if FSmoothSharkSSAA then
//  begin
//    CreateFBOSharkSSAA;
//  end else
//  if PassSharkSSAA <> nil then
//  begin
//    DelRenderer(PassSharkSSAA);
//    PassSharkSSAA := nil;
//    if (FPasses.Count > 1) and (FPasses.Items[0].FrameBuffer <> nil) then
//      FPasses.Items[0].FrameBuffer.ReCreate(round(FWindowWidth), round(FWindowHeight),
//        FPasses.Items[0].Attachments, FPasses.Items[0].FrameBuffer.Format) else
//    //CheckOrderSwapBuffers;
//  end else
//  if (FPasses.Items[0].FrameBuffer <> nil) then
//  begin
//    if FPasses.Count > 1 then
//      FPasses.Items[0].FrameBuffer.ReCreate(round(FWindowWidth), round(FWindowHeight),
//        FPasses.Items[0].Attachments, FPasses.Items[0].FrameBuffer.Format) else
//    begin
//      DecUsersFBO(FPasses.Items[0].FrameBuffer);
//      FPasses.Items[0].FrameBuffer := nil;
//    end;
//    //CheckOrderSwapBuffers;
//  end;
//end;
//
//procedure TBlackSharkRenderer.SetSmoothByKernelMSAA(const Value: boolean);
//var
//  at: TAttachmentsFBO;
//begin
//  if FSmoothByKernelMSAA = Value then
//    exit;
//  FSmoothByKernelMSAA := Value;
//  if FSmoothByKernelMSAA then
//  begin
//    if FPasses.Count = 1 then
//      at := [atColor, atDepth]
//    else
//      at := [atColor];
//    PassSSAA := AddRenderer(BSShaderManager.Load('SmoothByKernelMSAA', TBlackSharkSmoothByKernelMSAA),
//      DrawPassSSAA, FWindowWidth, FWindowHeight, nil, true, at, GL_RGB);
//  end else
//  begin
//    DelRenderer(PassSSAA);
//    //CheckOrderSwapBuffers;
//  end;
//end;
//
procedure TBlackSharkRenderer.EventInstanceTransform(const AData: BData);
begin
  DoEventInstanceTransform(FInstances.Items[PGraphicInstance(AData.Instance).Index]);
end;

procedure TBlackSharkRenderer.EventInstanceSceneSpaceTreeClientChanged(const AData: BData);
begin
end;

procedure TBlackSharkRenderer.EventInstanceSelect(const AData: BData);
begin
  SetSelectedInstance(FInstances.Items[PGraphicInstance(AData.Instance).Index], PGraphicInstance(AData.Instance).IsSelected);
end;

procedure TBlackSharkRenderer.EventInstanceCreate(const AData: BData);
begin
  DoEventInstanceCreate(PGraphicInstance(AData.Instance));
end;

procedure TBlackSharkRenderer.EventInstanceDelete(const AData: BData);
begin
  DoEventInstanceDelete(PGraphicInstance(AData.Instance));
end;

procedure TBlackSharkRenderer.EventInstanceBeforChangeKey(const AData: BData);
begin
  DoEventInstanceBeforeKeyChange(FInstances.Items[PGraphicInstance(AData.Instance).Index]);
end;

procedure TBlackSharkRenderer.EventInstanceAfterChangeKey(const AData: BData);
begin
  DoEventInstanceAfterKeyChange(FInstances.Items[PGraphicInstance(AData.Instance).Index]);
end;

procedure TBlackSharkRenderer.EventObjectChangeOrderDraw(const AData: BData);
var
  it: TListInstances.PListItem;
  k: TKeySortInstance;
  graphicObject: TGraphicObject;
  data: PRendererGraphicInstance;
begin
  graphicObject := AData.Instance;
  if Assigned(graphicObject.Instances) then
  begin
    it := graphicObject.Instances.ItemListFirst;
    while Assigned(it) do
    begin
      data := FInstances.Items[it.Item.Index];
      k := InstanceKey(data);
      FListGIinFrustum[not graphicObject.DrawAsTransparent].Delete(k, data);
      FListGIinFrustum[graphicObject.DrawAsTransparent].Add(k, data);
      it := it.Next;
    end;
  end;
  data := FInstances.Items[graphicObject.BaseInstance.Index];
  FListGIinFrustum[not graphicObject.DrawAsTransparent].Delete(InstanceKey(data), data);
  if data.Visible then
    FListGIinFrustum[graphicObject.DrawAsTransparent].Add(InstanceKey(data), data);
end;

procedure TBlackSharkRenderer.Render;
var
  i: int32;
begin
  CalcFPS;
  if Assigned(FEventBeforeDraw) then
    FEventBeforeDraw.Send(Self);

  BSShaderManager.UseShader(nil, false);
  BSTextureManager.UseTexture(nil);
  LastDrawGI := nil;
  for i := 0 to FPasses.Count - 1 do
    DrawAnyPass(FPasses.Items[i]);

end;

procedure TBlackSharkRenderer.Render(APass: PRenderPass);
begin
  LastDrawGI := nil;
  DrawAnyPass(APass);
end;

procedure TBlackSharkRenderer.RenderBefore(Pass: PRenderPass);
var
  render: PRenderPass;
  i: int32;
begin
  LastDrawGI := nil;
  for i := 0 to FPasses.Count - 1 do
  begin
    render := FPasses.Items[i];
    if render = Pass then
      break;
    DrawAnyPass(render);
  end;
end;

procedure TBlackSharkRenderer.RendererInit;
begin
  if FPasses.Count = 0 then
    AddPass(nil, DrawScene, 0, 0, FWindowWidth, FWindowHeight, true);
  RecreateFrameBuffers;
  DoBlendMode;
end;

procedure TBlackSharkRenderer.ModalLevelInc;
begin
  inc(FModalLevel);
end;

procedure TBlackSharkRenderer.ModalLevelDec;
begin
  dec(FModalLevel);
end;

procedure TBlackSharkRenderer.ResizeViewPort(NewWidth, NewHeight: int32);
var
  s: TVec2d;
begin
  if ((NewWidth < 5) or (NewHeight < 5)) then
    exit;
  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.ResizeViewPort.' + Caption, 'NewWidth: ' + IntToStr(NewWidth) + '; NewHeight: ' + IntToStr(NewHeight));
  {$endif}
  //EventsManager.SendMessage('TBlackSharkRenderer.ResizeWindow', 'Width: '+IntToStr(NewWidth)+'; Height: ' + IntToStr(NewHeight));
  s.x := NewWidth / FirstSize.x;
  s.y := NewHeight / FirstSize.y;
  FScaleScreenLastDelta := s - FScaleScreen;
  FScaleScreen := s;
  FScreenRatio := NewWidth / NewHeight;
  FWindowWidth := NewWidth;
  FWindowHeight := NewHeight;
  FPercentWidthInv := 100/FWindowWidth;
  FPercentHeightInv := 100/FWindowHeight;
  FFrustum.BeginUpdate;
  FFrustum.ScaleRatio := FScaleScreen;
  FFrustum.EndUpdate;
  FScalePerimeterScreen := (FWindowWidth+FWindowHeight) / (FirstSize.x+FirstSize.y);
  FScalePerimeterScreenInv := 1/FScalePerimeterScreen;
  RendererInit;
  UpdateAllLastMVP;
  FEventResize.Send(Self, FWindowWidth, FWindowHeight, s.x, s.y);
  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.ResizeViewPort.end', '');
  {$endif}
end;

procedure TBlackSharkRenderer.RecreateFrameBuffers;
var
  i: int32;
  pass: PRenderPass;
begin

  //if FPasses.Items[0].FrameBuffer <> nil then
  //begin
  //  if FSmoothSharkSSAA then
  //    FPasses.Items[0].FrameBuffer.ReCreate(round(FWindowWidth)*2, round(FWindowHeight)*2, FPasses.Items[0].FrameBuffer.Attachments)
  //  else
  //    FPasses.Items[0].FrameBuffer.ReCreate(round(FWindowWidth), round(FWindowHeight), FPasses.Items[0].FrameBuffer.Attachments);
  //end;
  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.RecreateFrameBuffers.' + Caption, 'Count: ' + IntToStr(FPasses.Count));
  {$endif}

  for i := 0 to FPasses.Count - 1 do
  begin
    pass := FPasses.Items[i];
    if pass.ViewportClient then
    begin
      pass.Width := FWindowWidth;
      pass.Height := FWindowHeight;
      if Assigned(pass.FrameBuffer) then
        pass.FrameBuffer.ReCreate(FWindowWidth, FWindowHeight, pass.FrameBuffer.Attachments);
    end else
    if Assigned(pass.FrameBuffer) then
    begin
      pass.FrameBuffer.ReCreate(pass.Width, pass.Height, pass.FrameBuffer.Attachments);
    end;
  end;
end;

procedure TBlackSharkRenderer.CalcFPS;
var
  delta, t: uint32;
begin
  inc(FCountFrame);
  t := TBTimer.CurrentTime.Low;
  delta := t - FLastUpdate;
  if (delta > 999) then
  begin
    DivMod(FCountFrame, (delta div 1000), FFPS, FCountFrame);
    FLastUpdate := t;
  end;
end;

procedure TBlackSharkRenderer.CheckUnderMouseInstance(ANewInstance: PRendererGraphicInstance; X, Y: int32; Shift: TBSShiftState; Buttons: TBSMouseButtons);
begin
  if FCurrentUnderMouseInstance <> ANewInstance then
  begin
    if Assigned(FCurrentUnderMouseInstance) then
      FCurrentUnderMouseInstance.Instance.Owner.DoMouseLeave(MouseData(FCurrentUnderMouseInstance, X, Y, 0, Buttons, Shift));

    if Assigned(ANewInstance) then
    begin
      ANewInstance.Instance.Owner.DoMouseEnter(MouseData(ANewInstance, X, Y, 0, Buttons, Shift));
    end;

    FCurrentUnderMouseInstance := ANewInstance;
  end;
end;

function TBlackSharkRenderer.CheckInstanceHitIntoFrustum(Instance: PRendererGraphicInstance): boolean;
begin
  if Assigned(Instance.Instance.Owner.Mesh) then
  begin
    if Instance.Visible then
      DoEventInstanceBeforeKeyChange(Instance);
    // check intersect with frustum
    if (Instance.Instance.Hidden) or (FFrustum.BoxCollision(Instance.Instance.BoundingBox, Instance.Instance.Owner.Mesh,
      Instance.Instance.ProdStackModelMatrix, Instance.DistanceToScreen) = coOutside) then
    begin
      Result := false;
      if Instance.Visible then
        SetVisibleInstance(Instance, false);
    end else
    begin
      Result := true;
      if Instance.Visible then
        DoEventInstanceAfterKeyChange(Instance)
      else
        SetVisibleInstance(Instance, true);
    end;
    {$ifdef debug}
    if IsNan(Instance^.DistanceToScreen) then
      raise Exception.Create('Instance.DistanceToScreen is equal NAN! Check algorithm for calculate an object''s position!');
    {$endif}
  end else
    Result := false;
end;

function TBlackSharkRenderer.AddPass(AShader: TBlackSharkShader;
  ARenderer: TRendererFunc; ALeft, ATop, AViewPortWidth,
  AViewPortHeight: int32; AViewportClient: boolean;
  AAttachments: TAttachmentsFBO; AColorFormat: int32): PRenderPass;
begin
  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.AddPass begin', 'Left: ' + IntToStr(ALeft) + '; Top: ' + IntToStr(ATop) + '; ViewPortWidth: ' + IntToStr(AViewPortWidth) + '; AViewPortHeight: ' + IntToStr(AViewPortHeight));
  {$endif}

  new(Result);
  FillChar(Result^, SizeOf(TRenderPass), 0);
  Result^.Renderer := ARenderer;
  Result^.Attachments := AAttachments;
  Result^.Left := ALeft;
  Result^.Top := ATop;
  Result^.Width := AViewPortWidth;
  Result^.Height := AViewPortHeight;
  Result^.ViewportClient := AViewportClient;
  Result^.Shader := AShader;

  // for the shader necessary frame buffer
  if Assigned(AShader) then
    // this looks like a funny crutch, but I dont want to use managed type if it possible
    AShader._AddRef;

  if FPasses.Count > 0 then
    begin
    Result.FrameBuffer := TBlackSharkFBO.Create(AViewPortWidth, AViewPortHeight, AAttachments, AColorFormat);
    Result.PrevPass := FPasses.Items[FPasses.Count-1];
    Result.PrevPass.NextPass := Result;
    end;

  TListRendererPasses.Add(FPasses, Result);

  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.AddPass end', 'Count passes: ' + IntToStr(FPasses.Count));
  {$endif}
end;

procedure TBlackSharkRenderer.EventObjectDecStencilUse(const AData: BData);
var
  main_pass: PRenderPass;
begin
  if FReleases then
    exit;
  dec(FCountStencilUse);
  if (FCountStencilUse <= 0) then
  begin
    main_pass := FPasses.Items[0];
    if Assigned(main_pass.FrameBuffer) and (atStencil in main_pass.FrameBuffer.Attachments) then
      main_pass.FrameBuffer.Attachments := main_pass.FrameBuffer.Attachments - [atStencil];
  end;
end;

procedure TBlackSharkRenderer.DeletePass(APass: PRenderPass);
var
  i: int32;
begin
  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.AddRenderer begin', '');
  {$endif}
  TListRendererPasses.Delete(FPasses, APass);
  FreeAndNil(APass.FrameBuffer);
  if Assigned(APass.Shader) then
    BSShaderManager.FreeShader(APass.Shader);
  dispose(APass);
  for i := FPasses.Count - 1 downto 1 do
  begin
    FPasses.Items[i].PrevPass := FPasses.Items[i-1];
    if i < FPasses.Count - 1 then
    FPasses.Items[i].NextPass := FPasses.Items[i+1];
      end;

  if (FPasses.Count > 0) then
      begin
    FPasses.Items[0].PrevPass := nil;
    if FPasses.Count < 2 then
      FPasses.Items[0].NextPass := nil;
end;

  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.DelRenderer end', 'count renderers = ' + IntToStr(FPasses.Count));
  {$endif}
end;

procedure TBlackSharkRenderer.MouseDblClick(X, Y: int32);
var
  emp: boolean;
begin
  //if not FEnabled then
  //  exit;
  //FMouseIsDown := false;
  { so, FCurrentUnderMouseInstance can to become equal nil after send event below }
  emp := FCurrentUnderMouseInstance = nil;
  if (not emp) then
    FCurrentUnderMouseInstance.Instance.Owner.DoMouseDblClick(MouseData(FCurrentUnderMouseInstance, X, Y, 0, [FMouseButtonKeep], ShiftState));
  { now, if clicked on an empty point on the screen we send such event }
  if emp then
    FEventMouseDblClickInEmptySite.Send(FCurrentUnderMouseInstance, X, Y, 0, [FMouseButtonKeep], ShiftState);
  { and do not forget to send the common event about the double click }
  FEventMouseDblClick.Send(FCurrentUnderMouseInstance, X, Y, 0, [FMouseButtonKeep], ShiftState);
end;

procedure TBlackSharkRenderer.MouseDown(MouseButton: TBSMouseButton; X, Y: int32; Shift: TBSShiftState);
var
  inst: PRendererGraphicInstance;
begin
  ShiftState := Shift;
  FMouseNowPos := vec2(X, Y);
  if FMouseIsDown then
    MouseUp(MouseButton, X, Y, Shift);
  FMouseButtonKeep := MouseButton;
  FMouseIsDown := true;
  inst := GetObject(x, y);
  if Assigned(inst) then
  begin
    if (inst.Instance.Interactive) then
    begin
      if not Assigned(inst^.Selected) and FAutoSelect then //  and inst^.SelectResolve
      begin
        if not FBanResetSelected and not (Keyboard[FKeyMultiSelectAllows]) then
          ResetSelected;
        Scene.InstanceSetSelected(inst.Instance, true);
      end;
    FMouseDownInstance := inst;
    inst.Instance.Owner.DoMouseDown(MouseData(inst, X, Y, 0, [MouseButton], Shift));
    FEventMouseDown.Send(inst, X, Y, 0, [MouseButton], Shift);
    end;
  end else
  begin
    if not FBanResetSelected then
      ResetSelected;
    FEventMouseDown.Send(nil, X, Y, 0, [MouseButton], Shift);
  end;
  FMouseLastPos := vec2(X, Y);
  CheckUnderMouseInstance(inst, X, Y, Shift, [MouseButton]);
end;

procedure TBlackSharkRenderer.MouseEnter(X, Y: int32);
begin
  FMouseIsOver := true;
end;

procedure TBlackSharkRenderer.MouseLeave;
begin
  FMouseIsOver := false;
  if Assigned(FCurrentUnderMouseInstance) then
  begin
    FCurrentUnderMouseInstance.Instance.Owner.DoMouseLeave(MouseData(FCurrentUnderMouseInstance, FMouseNowPos.X, FMouseNowPos.Y, 0, [], ShiftState));
    FCurrentUnderMouseInstance := nil;
  end;
end;

procedure TBlackSharkRenderer.MouseUp(MouseButton: TBSMouseButton; X, Y: int32; Shift: TBSShiftState);
begin
  ShiftState := Shift;
  FMouseIsDown := false;
  FMouseNowPos := vec2(X, Y);

  if Assigned(MouseDownInstance) then
  begin
    MouseDownInstance.Instance.Owner.DoMouseUp(MouseData(MouseDownInstance, X, Y, 0, [MouseButton], Shift));
    EventMouseUp.Send(MouseDownInstance, X, Y, 0, [MouseButton], Shift);
    FMouseDownInstance := nil;
  end else
    EventMouseUp.Send(nil, X, Y, 0, [MouseButton], Shift);

  FMouseLastPos := vec2(X, Y);
  FMouseButtonKeep := TBSMouseButton.mbBsLeft;
  if FDragsObjects then
  begin
    FDragsObjects := false;
    while FDragInstances.Count > 0 do
      DropDragInstance(FDragInstances.ItemListFirst^.Item.Instance);
    FEventEndDrag.Send(nil, false);
  end;
end;

procedure TBlackSharkRenderer.MouseWheel(WheelDelta: int32; X, Y: int32; Shift: TBSShiftState);
begin
  EventMouseWeel.Send(nil, X, Y, WheelDelta, [], Shift);
  DoMouseMove(X, Y, Shift, false);
end;

procedure TBlackSharkRenderer.MouseMove(X, Y: int32; Shift: TBSShiftState);
begin
  DoMouseMove(X, Y, Shift, true);
end;

procedure TBlackSharkRenderer.KeyPress(var Key: WideChar; Shift: TBSShiftState);
var
  item, next: TListRendererInstances.PListItem;
begin
  ShiftState := Shift;
  if FSelectedInstances.Count > 0 then
  begin
    item := FSelectedInstances.ItemListFirst;
    while Assigned(item) do
    begin
      next := item.Next;
      if (item.Item.Instance.Interactive) then
        item.Item.Instance.Owner.DoKeyPress(KeyData(item.Item, word(Key), Shift));
      item := next;
    end;
  end;
  EventKeyPress.Send(nil, word(Key), Shift);
end;

procedure TBlackSharkRenderer.KeyDown(var Key: Word; Shift: TBSShiftState);
var
  item, next: TListRendererInstances.PListItem;
begin
  //if not FEnabled then
  //  exit;
  ShiftState := Shift;
  if Key < 256 then
    Keyboard[byte(Key)] := true;
  if FSelectedInstances.Count > 0 then
  begin
    item := FSelectedInstances.ItemListFirst;
    while Assigned(item) do
    begin
      next := item.Next;
      if (item.Item.Instance.Interactive) then
        item.Item.Instance.Owner.DoKeyDown(KeyData(item.Item, Key, Shift));
      item := next;
    end;
  end;
  EventKeyDown.Send(nil, Key, Shift);
end;

procedure TBlackSharkRenderer.KeyUp(var Key: Word; Shift: TBSShiftState);
var
  item, next: TListRendererInstances.PListItem;
begin
  //if not FEnabled then
  //  exit;
  ShiftState := Shift;
  if Key < 256 then
    Keyboard[byte(Key)] := false;
  if FSelectedInstances.Count > 0 then
  begin
    item := FSelectedInstances.ItemListFirst;
    while Assigned(item) do
    begin
      next := item.Next;
      if (item.Item.Instance.Interactive) then
        item.Item.Instance.Owner.DoKeyUp(KeyData(item.Item, Key, Shift));
      item := next;
    end;
  end;
  EventKeyUp.Send(nil, Key, Shift);
end;

procedure TBlackSharkRenderer.LinkSceneEvents;
begin
  ObsrvInstanceTransform := FScene.EventInstanceTransform.CreateObserver(GuiThread, EventInstanceTransform);
  ObsrvInstanceSelect := FScene.EventInstanceSelect.CreateObserver(GuiThread, EventInstanceSelect);
  ObsrvInstanceBeforChangeKey := FScene.EventInstanceBeforeChangeKey.CreateObserver(GuiThread, EventInstanceBeforChangeKey);
  ObsrvInstanceAfterChangeKey := FScene.EventInstanceAfterChangeKey.CreateObserver(GuiThread, EventInstanceAfterChangeKey);
  ObsrvInstanceCreate := FScene.EventInstanceCreate.CreateObserver(GuiThread, EventInstanceCreate);
  ObsrvInstanceDelete := FScene.EventInstanceDelete.CreateObserver(GuiThread, EventInstanceDelete);
  ObsrvInstanceSceneSpaceTreeClientChanged := FScene.EventInstanceSceneSpaceTreeClientChanged.CreateObserver(GuiThread, EventInstanceSceneSpaceTreeClientChanged);

  ObsrvObjectChangeOrderDraw := FScene.EventObjectChangeOrderDraw.CreateObserver(GuiThread, EventObjectChangeOrderDraw);
  ObsrvObjectIncStencilUse := FScene.EventObjectIncStencilUse.CreateObserver(GuiThread, EventObjectIncStencilUse);
  ObsrvObjectDecStencilUse := FScene.EventObjectDecStencilUse.CreateObserver(GuiThread, EventObjectDecStencilUse);
end;

function TBlackSharkRenderer.GetObject(X, Y: int32): PRendererGraphicInstance;
var
  Ray: TRay3f;
  Distance: BSFloat;
begin
  Ray := MakeRay(X, Y);
  Result := GetObject(Ray, Distance);
end;

function TBlackSharkRenderer.GetObject(const Ray: TRay3f; out Distance: BSFloat): PRendererGraphicInstance;
var
  min_dist: BSFloat;
  modal_lev: int32;
  Selected: PRendererGraphicInstance;
  it: TListRendererInstances.PListItem;
  tmp_dst: BSFloat;
begin
  min_dist := MaxSingle;
  modal_lev := 0;
  Selected := nil;
  // TODO: select area by descent in KD-tree
  it := FVisibleGI.ItemListLast;
  while Assigned(it) do
  begin
    Result := it.Item;
    it := it.Prev;
    if not Result.Instance.Interactive or (Result.Instance.Owner.ModalLevel < FModalLevel) then
      continue;
    if HitTestInstance(Ray, Result.Instance, Distance) and (min_dist > Distance) and (modal_lev <= Result.Instance.Owner.ModalLevel) then
    begin
      if Result.Instance.Owner.StencilTest and (Result.Instance.Owner.StencilParent <> nil) then
      begin
        if not HitTestInstance(Ray, Result.Instance.Owner.StencilParent.BaseInstance, tmp_dst) then
        begin
          if Assigned(Result.Drag) then
            DropDragInstance(Result);
          if Assigned(Result.Selected) then
            Scene.InstanceSetSelected(Result.Instance, false);
          continue;
        end;
      end;
      min_dist := Distance;
      Selected := Result;
      modal_lev := Result.Instance.Owner.ModalLevel;
    end;
  end;
  Result := Selected;
end;

function TBlackSharkRenderer.HitTestInstance(X, Y: int32; Instance: PGraphicInstance; out Distance: BSFloat): boolean;
var
  Ray: TRay3f;
begin
  Ray := MakeRay(X, Y);
  Result := HitTestInstance(Ray, Instance, Distance);
end;

procedure TBlackSharkRenderer.EventObjectIncStencilUse(const AData: BData);
var
  main_pass: PRenderPass;
begin
  if FReleases then
    exit;
  if (FCountStencilUse = 0) then
  begin
    main_pass := FPasses.Items[0];
    if (main_pass.FrameBuffer <> nil) and not (atStencil in main_pass.FrameBuffer.Attachments) then
      main_pass.FrameBuffer.Attachments := main_pass.FrameBuffer.Attachments + [atStencil];
  end;
  inc(FCountStencilUse);
end;

function TBlackSharkRenderer.HitTestInstance(const Ray: TRay3f; Instance: PGraphicInstance; out Distance: BSFloat): boolean;
var
  k: int32;
  mvp: TMatrix4f;
  Shape: TMesh;
  Indexes: TListIndexes;
  v: TVec3f;
begin
  if not Assigned(Instance^.Owner.Mesh) then
  begin
    raise Exception.Create('Error Message');
    exit(false);
  end;
  Indexes := Instance^.Owner.Mesh.Indexes;
  if (Indexes.Count < 3) then
    exit(false);
  {if (Instance.Owner.ServiceScale <> 1.0) and (FScalePerimeterScreen <> 1.0) then
  begin
    s := IDENTITY_MAT;
    s.M[0, 0] := FScalePerimeterScreen;
    s.M[1, 1] := FScalePerimeterScreen;
    s.M[2, 2] := FScalePerimeterScreen;
    mvp := s * Instance.ProdStackModelMatrix;
    mvp := mvp * FFrustum.ViewMatrix;
  end else }
    mvp := Instance.ProdStackModelMatrix * FFrustum.ViewMatrix;
  // mvp := FFrustum.FTranslateMatrix * FFrustum.FRotateMatrix * Result.ProdStackModelMatrix;
  {%H-}MatrixInvert(mvp);
  //
  mvp.V[15] := 1.0;
  FLastRayTrans.Position := mvp * Ray.Position;
  mvp.V4[3] := vec4(0.0, 0, 0, 0);
  FLastRayTrans.Direction := mvp * Ray.Direction;
  LastRayHit := Ray;
  // hit into the BB object
  if not RayIntersectBox(FLastRayTrans, @Instance^.Owner.Mesh.FBoundingBox, Distance) then
    exit(false);

  Shape := Instance^.Owner.Mesh;

  if not FExactSelectObjects or (Shape.DrawingPrimitive = GL_LINES) then
    exit(true);

  k := 0;
  //ptr := Shape.ShiftData[0];
  if Shape.DrawingPrimitive = GL_TRIANGLES then
  begin
    while k < Indexes.Count - 2 do
    begin
      if RayIntersectTriangle(FLastRayTrans, Shape.ReadPoint(Indexes.Items[k]),
        Shape.ReadPoint(Indexes.Items[k+1]), Shape.ReadPoint(Indexes.Items[k+2]), Distance) then
          exit(true);
      inc(k, 3);
    end;
  end else
  if Instance^.Owner.Mesh.DrawingPrimitive = GL_TRIANGLE_STRIP then
  begin
    for k := 0 to Indexes.Count - 3 do
    begin
      if RayIntersectTriangle(FLastRayTrans, Shape.ReadPoint(Indexes.Items[k]),
        Shape.ReadPoint(Indexes.Items[k+1]), Shape.ReadPoint(Indexes.Items[k+2]), Distance) then
          exit(true);
    end;
  end else
  begin  // GL_TRIANGLE_FAN
    v := Shape.ReadPoint(Indexes.Items[0]);
    for k := 1 to Indexes.Count - 2 do
    begin
      if RayIntersectTriangle(FLastRayTrans, v, Shape.ReadPoint(Indexes.Items[k]),
        Shape.ReadPoint(Indexes.Items[k+1]), Distance) then
          exit(true);
    end;
  end;
  { TODO: LINES }
  Result := false;
end;

function TBlackSharkRenderer.HitTestInstance(X, Y: int32; Instance: PGraphicInstance; out Point: TVec3f): boolean;
var
  dist: BSFloat;
begin
  Result := HitTestInstance(X, Y, Instance, dist);
  if Result then
    Point := FFrustum.Position + FFrustum.RotateMatrixInv * (LastRayHit.Direction*dist);
end;

function TBlackSharkRenderer.MakeRay(X, Y: int32): TRay3f;
begin
  Result.Direction := VecNormalize( TVec3f(vec3(
    (FFrustum.NearPlaneWidth * ( (x / FWindowWidth) - 0.5 )),
    (FFrustum.NearPlaneHeight * ( 0.5 - (y / FWindowHeight))),
    -FFrustum.DistanceNearPlane)) );
  Result.Position := vec3(0.0, 0.0, 0.0);
end;

procedure TBlackSharkRenderer.ResetSelected(Exclude: PGraphicInstance = nil);
var
  data: PRendererGraphicInstance;
begin

  if Assigned(Exclude) then
  begin
    data := FInstances.Items[Exclude.Index];
    FSelectedInstances.Remove(data.Selected);
  end else
    data := nil;

  while Assigned(FSelectedInstances.ItemListLast) do
  begin
    if Assigned(FSelectedInstances.ItemListLast.Item.Drag) then
      DropDragInstance(FSelectedInstances.ItemListLast.Item);

    Scene.InstanceSetSelected(FSelectedInstances.ItemListLast.Item.Instance, false);
  end;
  if Assigned(Exclude) then
    data.Selected := FSelectedInstances.PushToEnd(data);
end;

procedure TBlackSharkRenderer.Restore;
var
  it: TGraphicObject;
  bucket: THashTable<Pointer, TGraphicObject>.TBucket;
begin
  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.Restore', '');
  {$endif}
  BSShaderManager.Restore;
  BSTextureManager.Restore;
  if FScene.GraphicObjects.GetFirst(bucket) then
  begin
    it := bucket.Value;
    while Assigned(it) do
    begin
      it.Restore;
      if FScene.GraphicObjects.GetNext(bucket) then
        it := bucket.Value
      else
        break;
    end;
  end;
  RendererInit;
end;

{
procedure TBlackSharkRenderer.SetDrawToColorBuffer(const Value: boolean);
begin
  FDrawToColorBuffer := Value;
  if FDrawToColorBuffer then
    begin
    if FColorShader = nil then
      FColorShader := TBlackSharkSingleColorToStencil(FShaderManager.Load('OSingleColor', TBlackSharkSingleColorToStencil));
    //if FColorBuffer = nil then
    //  FColorBuffer := CreateFrameBuffer(FWindowWidth, FWindowHeight);
    end else
    begin
    FShaderManager.FreeShader(FColorShader);
    FColorShader := nil;
    //FreeFrameBuffer(FColorBuffer);
    end;
end;}

procedure TBlackSharkRenderer.SetSelectedInstance(Instance: PRendererGraphicInstance; AValue: boolean);
begin
  if Assigned(Instance^.Selected) = AValue then
    exit;

  {$ifdef DEBUG_BS}
  BSWriteMsg('TBlackSharkRenderer.SetSelectedInstance: ' + BoolToStr(AValue, true), 'Max.x: ' + FloatToStr(Instance.Instance.Owner.Mesh.FBoundingBox.Max.x) + '; Max.y: ' + FloatToStr(Instance.Instance.Owner.Mesh.FBoundingBox.Max.x));
  {$endif}

  if AValue then
    Instance.Selected := FSelectedInstances.PushToEnd(Instance)
  else
    FSelectedInstances.Remove(Instance.Selected);
end;

procedure TBlackSharkRenderer.BeforeDestruction;
begin
  inherited;

end;

procedure TBlackSharkRenderer.BeginDragInstance(X, Y: int32; Instance: PRendererGraphicInstance; CheckDragParent: boolean);
var
  prnt: TGraphicObject;
  m: TMatrix3f;
begin
  if not Instance.Instance.DragResolve or Assigned(Instance^.Drag) then
    exit;

  if (not Assigned(Instance.Selected)) then
  begin
    if not Instance.Instance.SelectResolve then
      raise Exception.Create('SelectResolve disabled!');
    Scene.InstanceSetSelected(Instance.Instance, true);
  end;

  new(Instance^.Drag);
  Instance^.Drag^.Instance := Instance;
  Instance^.Drag^.BeginDragPos := Instance.Instance.Position;
  Instance^.Drag^.BeginDragMousePos := vec2(X, Y);
  PlanePointProjection(FFrustum.Frustum.P[TBoxPlanes.bpNear], TVec3f(Instance.Instance.ProdStackModelMatrix.M3), Instance^.Drag^.BeginDragDistance);
  Instance^.Drag^._list_item := FDragInstances.PushToEnd(Instance^.Drag);
  Instance^.Drag^.ParentDrag := false;
  Instance^.Drag^.Ray := MakeRay(Instance^.Drag^.BeginDragMousePos.x, Instance^.Drag^.BeginDragMousePos.y);
  Instance^.Drag^.Ray.Position := FFrustum.ViewMatrixInv * Instance^.Drag^.Ray.Position;
  { for define a direction take 3x3 matrix }
  m := FFrustum.ViewMatrixInv;
  Instance^.Drag^.Ray.Direction := m * Instance^.Drag^.Ray.Direction;
  { defines, dragged whether a parent }
  if CheckDragParent then
  begin
    prnt := Instance.Instance.Owner.Parent;
    while prnt <> nil do
    begin
      if Assigned(FInstances.Items[prnt.BaseInstance.Index].Drag) then
      begin
        Instance^.Drag^.ParentDrag := true;
        break;
      end;
      prnt := prnt.Parent;
    end;
  end;

  Instance.Instance.Owner.DoBeginDrag(Instance.Instance, false);

end;

procedure TBlackSharkRenderer.DropDragInstance(Instance: PRendererGraphicInstance);
var
  drag_parent: boolean;
  go: TGraphicObject;
begin
  if not Assigned(Instance.Drag) then
    exit;

  {$ifdef DEBUG_BS}
  //BSWriteMsg('TBlackSharkRenderer.DropDragInstance', 'Max.x: ' + FloatToStr(Instance.Instance.Owner.Mesh.FBoundingBox.Max.x) + '; Max.y: ' + FloatToStr(Instance.Instance.Owner.Mesh.FBoundingBox.Max.x));
  {$endif}

  FDragInstances.Remove(Instance^.Drag^._list_item);
  drag_parent := Instance^.Drag.ParentDrag;
  dispose(Instance^.Drag);
  Instance.Drag := nil;
  if Instance.Instance.Owner.DoDrop(Instance.Instance) and (not drag_parent) then
  begin
    go := Instance.Instance.Owner.Parent;
    while Assigned(go) do
    begin
      if go.DoDropChildren(Instance.Instance) then
        break;
      go := go.Parent;
    end;
  end;
end;

procedure TBlackSharkRenderer.SetVisibleInstance(Instance: PRendererGraphicInstance; AValue: boolean);
begin
  if (Instance.Visible = AValue) then // or (Instance.Instance.Owner.Mesh = nil)
    exit;
  Instance.Visible := AValue;
  if AValue then
  begin
    FListGIinFrustum[Instance.Instance.Owner.DrawAsTransparent].Add(InstanceKey(Instance), Instance);
    if Instance.Instance.Owner.SceneSpaceTreeClient then
      inc(FCountVisibleInstancesInSpaceTree);
  end else
  begin
    FListGIinFrustum[Instance.Instance.Owner.DrawAsTransparent].Delete(InstanceKey(Instance), Instance);
    FVisibleGI.Remove(Instance._VisibleNode);
    if Instance.Instance.Owner.SceneSpaceTreeClient then
      dec(FCountVisibleInstancesInSpaceTree);
  end;
end;

procedure TBlackSharkRenderer.StrictHitTest(const AData: PGraphicInstance);
var
  d: BSFloat;
  inst: PRendererGraphicInstance;
begin
  inc(FLastCountSelectedByTree);
  if FExactMesureDistanceToBB then
    { more exact }
    d := PlaneMaxDistanceToBB(FFrustum.Frustum.P[TBoxPlanes.bpNear], @AData.BoundingBox)
  else
    d := PlaneDotProduct(FFrustum.Frustum.P[TBoxPlanes.bpNear], TVec3f(AData.BoundingBox.Middle));

  inst := FInstances.Items[AData.Index];
  // update ProdStackModelMatrix and LastMVP
  UpdateLastMVP(inst);
  inc(inst^.ChangeLastMVP);
  if inst^.Visible then
  begin
    DoEventInstanceBeforeKeyChange(inst);
    inst.DistanceToScreen := d;
    DoEventInstanceAfterKeyChange(inst);
    // remove from FVisibleGI container; need for detect Hidden objects
    FVisibleGI.Remove(inst^._VisibleNode);
  end else
  begin
    inst.DistanceToScreen := d;
    // new visible unit
    if not inst.Instance.Hidden then
      SetVisibleInstance(inst, true);
  end;

end;

procedure TBlackSharkRenderer.UnlinkSceneEvents;
begin
  ObsrvInstanceTransform := nil;
  ObsrvInstanceSelect := nil;
  ObsrvInstanceBeforChangeKey := nil;
  ObsrvInstanceAfterChangeKey := nil;
  ObsrvInstanceCreate := nil;
  ObsrvInstanceDelete := nil;
  ObsrvInstanceSceneSpaceTreeClientChanged := nil;

  ObsrvObjectChangeOrderDraw := nil;
  ObsrvObjectIncStencilUse := nil;
  ObsrvObjectDecStencilUse := nil;
end;

procedure TBlackSharkRenderer.UpdateAllLastMVP;
var
  i: int32;
  inst: PRendererGraphicInstance;
begin
  for i := 0 to FInstances.Count - 1 do
  begin
    inst := FInstances.Items[i];
    if Assigned(inst) then
    begin
      inc(inst.ChangeLastMVP);
      UpdateLastMVP(inst);
    end;
  end;
end;

procedure TBlackSharkRenderer.UpdateLastMVP(AInstance: PRendererGraphicInstance);
{var
  mvp: TMatrix4f;     }
begin
  {if (FScalePerimeterScreen <> 1.0) and (AInstance.Instance.Owner.ServiceScale <> 1.0) then
  begin
    mvp.V[0] := AInstance.Instance.ProdStackModelMatrix.V[0]*FScalePerimeterScreen;
    mvp.V[1] := AInstance.Instance.ProdStackModelMatrix.V[1]*FScalePerimeterScreen;
    mvp.V[2] := AInstance.Instance.ProdStackModelMatrix.V[2]*FScalePerimeterScreen;
    mvp.V[3] := AInstance.Instance.ProdStackModelMatrix.V[3];

    mvp.V[4] := AInstance.Instance.ProdStackModelMatrix.V[4]*FScalePerimeterScreen;
    mvp.V[5] := AInstance.Instance.ProdStackModelMatrix.V[5]*FScalePerimeterScreen;
    mvp.V[6] := AInstance.Instance.ProdStackModelMatrix.V[6]*FScalePerimeterScreen;
    mvp.V[7] := AInstance.Instance.ProdStackModelMatrix.V[7];

    mvp.V[8] := AInstance.Instance.ProdStackModelMatrix.V[8]*FScalePerimeterScreen;
    mvp.V[9] := AInstance.Instance.ProdStackModelMatrix.V[9]*FScalePerimeterScreen;
    mvp.V[10] := AInstance.Instance.ProdStackModelMatrix.V[10]*FScalePerimeterScreen;
    mvp.V[11] := AInstance.Instance.ProdStackModelMatrix.V[11];
    mvp.M3 := AInstance.Instance.ProdStackModelMatrix.M3;
    AInstance.LastMVP := mvp * FFrustum.LastViewProjMat;
  end else  }
  if AInstance.Instance.Owner.OrthogonalProjection then
    AInstance.LastMVP := AInstance.Instance.ProdStackModelMatrix * FFrustum.LastOrthoViewProjMat
  else
    AInstance.LastMVP := AInstance.Instance.ProdStackModelMatrix * FFrustum.LastViewProjMat;
end;

function TBlackSharkRenderer.Intersects(Instance: PGraphicInstance; const ScreenRect: TRectBSf; Exact: boolean): boolean;
var
  p: TBBPoints;
  v: TVec2f;
  right, bottom: BSFloat;
  k: int32;
  Indexes: TListIndexes;
  pos_max, pos_min: TVec2f;
  a, b, c, d: TVec2f;
  tri: TTriangle2f;
begin
  right := ScreenRect.X + ScreenRect.Width;
  bottom := ScreenRect.Y + ScreenRect.Height;
  Result := false;

  for p := Low(TBBPoints) to High(TBBPoints) do
  begin

    v := ScenePositionToScreenf(
      Instance.ProdStackModelMatrix * vec3(
        Instance.Owner.Mesh.FBoundingBox.Named[APROPRIATE_BB_POINTS[p, 0]],
        Instance.Owner.Mesh.FBoundingBox.Named[APROPRIATE_BB_POINTS[p, 1]],
        Instance.Owner.Mesh.FBoundingBox.Named[APROPRIATE_BB_POINTS[p, 2]]));

    if (v.x > ScreenRect.X) and (v.x < right) and (v.y > ScreenRect.Y) and (v.y < bottom) then
    begin
      Result := true;
      break;
    end;

    if p = Low(TBBPoints) then
    begin
      pos_max.x := v.x;
      pos_max.y := v.y;
      pos_min.x := v.x;
      pos_min.y := v.y;
    end else
    begin
      if pos_max.x < v.x then
        pos_max.x := v.x;
      if pos_max.y < v.y then
        pos_max.y := v.y;
      if pos_min.x > v.x then
        pos_min.x := v.x;
      if pos_min.y > v.y then
        pos_min.y := v.y;
    end;
  end;

  a := ScreenRect.Position;
  b := vec2(right, a.y);
  c := vec2(right, bottom);
  d := vec2(a.x, bottom);

  if not Result then
  begin
    Result :=
      {%H-}LinesIntersectExclude(pos_min{%H-}, vec2({%H-}pos_max.x, {%H-}pos_min.y), a, b) or
      LinesIntersectExclude(pos_min, vec2(pos_max.x, pos_min.y), b, c) or
      LinesIntersectExclude(pos_min, vec2(pos_max.x, pos_min.y), c, d) or
      LinesIntersectExclude(pos_min, vec2(pos_max.x, pos_min.y), d, a) or

      LinesIntersectExclude(vec2(pos_max.x, pos_min.y), pos_max, a, b) or
      LinesIntersectExclude(vec2(pos_max.x, pos_min.y), pos_max, b, c) or
      LinesIntersectExclude(vec2(pos_max.x, pos_min.y), pos_max, c, d) or
      LinesIntersectExclude(vec2(pos_max.x, pos_min.y), pos_max, d, a) or

      LinesIntersectExclude(vec2(pos_min.x, pos_max.y), pos_max, d, a) or
      LinesIntersectExclude(vec2(pos_min.x, pos_max.y), pos_max, b, c) or
      LinesIntersectExclude(vec2(pos_min.x, pos_max.y), pos_max, c, d) or
      LinesIntersectExclude(vec2(pos_min.x, pos_max.y), pos_max, d, a) or

      LinesIntersectExclude(pos_min, vec2(pos_min.x, pos_max.y), a, b) or
      LinesIntersectExclude(pos_min, vec2(pos_min.x, pos_max.y), b, c) or
      LinesIntersectExclude(pos_min, vec2(pos_min.x, pos_max.y), c, d) or
      LinesIntersectExclude(pos_min, vec2(pos_min.x, pos_max.y), d, a)

      or

      RectContains(pos_min, pos_max, ScreenRect.Position) or
      RectContains(pos_min, pos_max, vec2(right, bottom)) or
      RectContains(pos_min, pos_max, vec2(right, ScreenRect.Position.y)) or
      RectContains(pos_min, pos_max, vec2(ScreenRect.Position.x, bottom));
  end;


  Indexes := Instance.Owner.Mesh.Indexes;
  if Result and Exact and (Indexes.Count > 2) then
  begin
    Result := false;
    k := 0;
    case Instance.Owner.Mesh.DrawingPrimitive of

      GL_TRIANGLES:
      while k < Indexes.Count - 2 do
      begin
        tri.A := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Owner.Mesh.ReadPoint(Indexes.Items[k]));
        tri.B := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Owner.Mesh.ReadPoint(Indexes.Items[k+1]));
        tri.C := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Owner.Mesh.ReadPoint(Indexes.Items[k+2]));

        { the any triangle point inside the ScreenRect? }
        if ((tri.A.x > ScreenRect.X) and (tri.A.x < right) and (tri.A.y > ScreenRect.Y) and (tri.A.y < bottom)) or
            ((tri.B.x > ScreenRect.X) and (tri.B.x < right) and (tri.B.y > ScreenRect.Y) and (tri.B.y < bottom)) or
            ((tri.C.x > ScreenRect.X) and (tri.C.x < right) and (tri.C.y > ScreenRect.Y) and (tri.C.y < bottom)) then
              exit(true);

        { the any ScreenRect point inside the triangle? }
        if PointInsideTriangle(tri, a) or PointInsideTriangle(tri, b) or PointInsideTriangle(tri, c) or PointInsideTriangle(tri, d) then
          exit(true);

        { edges intersects? }
        if LinesIntersectExclude(tri.A, tri.B, a, b) or LinesIntersectExclude(tri.B, tri.C, a, b) or
           LinesIntersectExclude(tri.A, tri.B, b, c) or LinesIntersectExclude(tri.B, tri.C, b, c) or
           LinesIntersectExclude(tri.A, tri.B, c, d) or LinesIntersectExclude(tri.B, tri.C, c, d) or
           LinesIntersectExclude(tri.A, tri.B, d, a) or LinesIntersectExclude(tri.B, tri.C, d, a) then
              exit(true);

        inc(k, 3);
      end;

      GL_TRIANGLE_STRIP:
      while k < Indexes.Count do
      begin
        tri.A := {%H-}tri.B;
        tri.B := tri.C;
        tri.C := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Owner.Mesh.ReadPoint(Indexes.Items[k]));
        { the triangle of point C inside the ScreenRect? }
        if ((tri.C.x > ScreenRect.X) and (tri.C.x < right) and (tri.C.y > ScreenRect.Y) and (tri.C.y < bottom)) then
          exit(true);
        if k < 1 then
        begin
          inc(k);
          continue;
        end;

        { edges intersects? }
        if LinesIntersectExclude(tri.B, tri.C, a, b) or
           LinesIntersectExclude(tri.B, tri.C, b, c) or
           LinesIntersectExclude(tri.B, tri.C, c, d) or
           LinesIntersectExclude(tri.B, tri.C, d, a) then
            exit(true);

        if k < 2 then
        begin
          inc(k);
          continue;
        end;
        { the any ScreenRect point inside the triangle? }
        if PointInsideTriangle(tri, a) or PointInsideTriangle(tri, b) or PointInsideTriangle(tri, c) or PointInsideTriangle(tri, d) then
          exit(true);
        inc(k);
      end;

      GL_LINES, GL_LINE_STRIP, GL_LINE_LOOP: begin

        raise Exception.Create('TODO: TGraphicObject.Intersects - GL_LINES!!!');

        while k < Indexes.Count - 1 do
        begin

          inc(k, 2);
        end;

      end else
      begin // GL_TRIANGLE_FAN
        tri.A := ScenePositionToScreenf(Instance.ProdStackModelMatrix*Instance.Owner.Mesh.ReadPoint(Indexes.Items[0]));
        tri.B := ScenePositionToScreenf(Instance.ProdStackModelMatrix*Instance.Owner.Mesh.ReadPoint(Indexes.Items[1]));
        if ((tri.A.x > ScreenRect.X) and (tri.A.x < right) and (tri.A.y > ScreenRect.Y) and (tri.A.y < bottom)) or
            ((tri.B.x > ScreenRect.X) and (tri.B.x < right) and (tri.B.y > ScreenRect.Y) and (tri.B.y < bottom)) then
          exit(true);

        { edges intersects? }
        if LinesIntersectExclude(tri.A, tri.B, a, b) or
           LinesIntersectExclude(tri.A, tri.B, b, c) or
           LinesIntersectExclude(tri.A, tri.B, c, d) or
           LinesIntersectExclude(tri.A, tri.B, d, a) then
            exit(true);

        k := 2;
        while k < Indexes.Count - 1 do
        begin
          tri.B := tri.C;
          tri.C := ScenePositionToScreenf(Instance.ProdStackModelMatrix*Instance.Owner.Mesh.ReadPoint(Indexes.Items[k]));
          { the any triangle point inside the ScreenRect? }
          if ((tri.C.x > ScreenRect.X) and (tri.C.x < right) and (tri.C.y > ScreenRect.Y) and (tri.C.y < bottom)) then
            exit(true);
          { edges intersects? }
          if
             LinesIntersectExclude(tri.B, tri.C, a, b) or LinesIntersectExclude(tri.B, tri.C, b, c) or
             LinesIntersectExclude(tri.B, tri.C, c, d) or LinesIntersectExclude(tri.B, tri.C, d, a) or
             LinesIntersectExclude(tri.A, tri.C, a, b) or LinesIntersectExclude(tri.A, tri.C, b, c) or
             LinesIntersectExclude(tri.A, tri.C, c, d) or LinesIntersectExclude(tri.A, tri.C, d, a) then
            exit(true);
          { the any ScreenRect point inside the triangle? }
          if PointInsideTriangle(tri, a) or PointInsideTriangle(tri, b) or PointInsideTriangle(tri, c) or PointInsideTriangle(tri, d) then
            exit(true);
          inc(k);
        end;
      end;
    end;
  end;
end;

function TBlackSharkRenderer.IsVisible(GraphicObject: TGraphicObject): boolean;
begin
  Result := FInstances.Items[GraphicObject.BaseInstance.Index].Visible;
end;

function TBlackSharkRenderer.IsVisible(Instance: PGraphicInstance): boolean;
begin
  Result := FInstances.Items[Instance.Index].Visible;
end;

procedure TBlackSharkRenderer.DrawAllInstances;
var
  it: TArray<PRendererGraphicInstance>;
  z: boolean;
  i: int32;
begin
  for z := High(boolean) downto Low(boolean) do
  begin
    if FListGIinFrustum[z].IterateFirst(it) then
      repeat
        for i := 0 to Length(it) - 1 do
          DrawInstance(it[i]);
      until not FListGIinFrustum[z].IterateNext(it);
  end;
end;

procedure TBlackSharkRenderer.DrawInstance(Instance: PRendererGraphicInstance);
begin
  if (Instance.Instance.Owner.Mesh = nil) or not Assigned(Instance.Instance.Owner.DrawInstance)
  	or (Instance.Instance.Owner.Mesh.Indexes.Count = 0) or (Instance.Instance.Owner.Shader = nil)
      then
    	  exit;

  if not Assigned(Instance^._VisibleNode) then
    Instance^._VisibleNode := FVisibleGI.PushToEnd(Instance);

  if Instance.Instance.Owner.BanDraw then
    exit;

  { doesn't draw a transparent object }
  //if (Instance.Instance.Owner.Opacity = 0) then
  //  exit;

  if LastDrawGI <> Instance.Instance.Owner then
  begin
    {$ifndef ultibo}
    if SupportsVAO then
      glBindVertexArray(GL_NONE);
    {$endif}

    BSShaderManager.UseShader(Instance.Instance.Owner.Shader, not SupportsVAO or not Instance.Instance.Owner.StaticObject);
    if LastCullFaceOption <> Instance.Instance.Owner.DrawSides then
    begin
      LastCullFaceOption := Instance.Instance.Owner.DrawSides;
      case Instance.Instance.Owner.DrawSides of
        dsAll: begin
          glDisable(GL_CULL_FACE);
        end;

        dsFront: begin
          //glDisable(GL_DEPTH_TEST);
          glEnable(GL_CULL_FACE);
          glCullFace(GL_BACK);
          {if Instance^.Owner.ClockWiseCullFace then
            glFrontFace(GL_CW)
          else
            glFrontFace(GL_CCW);}
          //glCullFace(GL_FRONT_AND_BACK);
        end;

        dsBack: begin
          //glDisable(GL_DEPTH_TEST);
          glEnable(GL_CULL_FACE);
          glCullFace(GL_FRONT);
          {if Instance^.Owner.ClockWiseCullFace then
            glFrontFace(GL_CW)
          else
            glFrontFace(GL_CCW);}
          //glFrontFace(GL_CW);
          //glCullFace(GL_FRONT_AND_BACK);
        end;
      end;
    end;

    LastDrawGI := Instance.Instance.Owner;
    if LastDrawGI.AsStencil or LastDrawGI.StencilTest then
    begin
      // Enable the stencil tests
      if not StensilTestOn then
      begin
        glEnable( GL_STENCIL_TEST );
        //glClearStencil ( 0 );
        StensilTestOn := true;
      end;
    end else
    if StensilTestOn then
    begin
      StensilTestOn := false;
      glDisable( GL_STENCIL_TEST );
    end;

    if LastDrawGI.DepthTest then
    begin
      if not DepthTestOn then
      begin
        DepthTestOn := true;
        // On depth test
        glEnable(GL_DEPTH_TEST);
      end;

      if LastDrawGI.DepthTestFunc <> DepthTestFunc then
      begin
        glDepthFunc(LastDrawGI.DepthTestFunc);
        DepthTestFunc := LastDrawGI.DepthTestFunc;
      end;
    end else
    if DepthTestOn then
    begin
      DepthTestOn := false;
      // Off depth test
      glDisable(GL_DEPTH_TEST);
    end;

    LastDrawGI.BeforeDraw(LastDrawGI);
  end;

  LastDrawGI.DrawInstance(Instance);
  LastDrawGI.AfterDraw(LastDrawGI);

  {$ifdef DEBUG_BS}
    CheckErrorGL('TBlackSharkRenderer.DrawInstance - Programm.UseProgram', TTypeCheckError.tcProgramm,
      Instance.Instance.Owner.Shader.ProgramID);
  {$endif}
end;

procedure TBlackSharkRenderer.DrawAnyPass(APass: PRenderPass);
begin
  glBindBuffer(GL_ARRAY_BUFFER, 0);
  glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, 0);
  if StensilTestOn then
  begin
    glDisable( GL_STENCIL_TEST );
    StensilTestOn := false;
  end;

  glViewport(APass.Left, APass.Top, APass.Width, APass.Height);

  if Assigned(APass.NextPass) then
  begin
    // draw to FBO next pass
    APass.NextPass.FrameBuffer.Bind;
  end else
  begin
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    if Assigned(APass.FrameBuffer) and (APass.FrameBuffer.Texture > 0) then
    begin
      // for an out from texture to screen
      glActiveTexture(GL_TEXTURE0);
      glBindTexture(GL_TEXTURE_2D, APass.FrameBuffer.Texture);
    end;
  end;

  APass^.Renderer(APass);
end;

procedure TBlackSharkRenderer.DrawScene(APass: PRenderPass);
begin
  glClearColor(FColor.r, FColor.g, FColor.b, 0.0);

  if FCountStencilUse > 0 then
    glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT or GL_STENCIL_BUFFER_BIT)
  else
    glClear(GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT);

  DrawAllInstances;
end;

(*procedure TBlackSharkRenderer.DrawToColorBufferDo;
{var
  inst: PGraphicInstance;
  i: int32;
  guid_parent: TVec4f;}
begin
  LastUsedShader := nil;
  //glBindFramebuffer( GL_FRAMEBUFFER, FColorBuffer^.FrameBufferName );

  //glViewport(0, 0, FColorBuffer^.Width, FColorBuffer^.Height);
  glEnable(GL_STENCIL_TEST);
  glStencilFunc(GL_NEVER, 1, 0); // значение mask не используется
  glStencilOp(GL_REPLACE, GL_KEEP, GL_KEEP);
  glClear( GL_STENCIL_BUFFER_BIT );
	//glClearColor( FColor.r, FColor.g, FColor.b, FColor.a );

  //glDisable( GL_BLEND );
  //glDisable( GL_TEXTURE_2D );

	//FColorShader.UseProgram;
  //{$ifdef DEBUG_BS}
  //if CheckErrorGL('TBlackSharkRenderer.DrawToColorBufferDo - FColorShader.UseProgram', TTypeCheckError.tcProgramm,  FColorShader.ProgramID) then
  //  exit;
  //{$endif}
  {
  for i := 0 to FListGIinFrustum[odFarToNear].Count - 1 do
    begin
    inst := FListGIinFrustum[odFarToNear].Items[i];
    if (inst^.Owner.Parent = nil) or (inst^.Owner.Parent.Shape = nil) or (inst^.Owner.Parent.Shape.FBoundingBox.IsPoint) then
      begin
      guid_parent.a := 0;
      end else
      guid_parent := inst^.Owner.Parent.FGUID;

    glUniform4fv(FColorShader.ColorParent^.Location, 1, @guid_parent );
    glUniform4fv(FColorShader.Color^.Location, 1, @inst^.Owner.FGUID );
    inst^.Owner.DrawInstance(inst);
    end;
  for i := 0 to FListGIinFrustum[odNearToFar].Count - 1 do
    begin
    inst := FListGIinFrustum[odNearToFar].Items[i];
    if (inst^.Owner.Parent = nil) or (inst^.Owner.Parent.Shape = nil) or (inst^.Owner.Parent.Shape.FBoundingBox.IsPoint) then
      begin
      guid_parent.a := 0;
      end else
      guid_parent := inst^.Owner.Parent.FGUID;

    glUniform4fv(FColorShader.ColorParent^.Location, 1, @guid_parent );
    glUniform4fv(FColorShader.Color^.Location, 1, @inst^.Owner.FGUID );
    inst^.Owner.DrawInstance(inst);
    end;
    }
end;*)

procedure TBlackSharkRenderer.DrawPassMSAA(Pass: PRenderPass);
var
  bm: TBlendMode;
begin
  bm := FBlendMode;
  SetBlendMode(TBlendMode.bmNone);
  glDisable(GL_DEPTH_TEST);
  DepthTestOn := false;
  Pass^.Shader.UseProgram(true);
  glUniform1fv(TBlackSharkSmoothMSAA(Pass^.Shader).RatioResolutions^.Location, 1, @BSConfig.VoxelSize);
  glVertexAttribPointer(
    TBlackSharkSmoothMSAA(Pass^.Shader).Position^.Location,     // attribute. No particular reason for 1, but must match the layout in the shader.
    3,                                    // size
    GL_FLOAT,                             // type
    GLboolean(GL_FALSE),                  // normalized?
    sizeof(TVec3f), // stride
    @QUAD_VERTEXES[0]                  // array buffer offset
  );
  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
  //glDrawElements(GL_TRIANGLES, 0, GL_UNSIGNED_SHORT, @QUAD_INDEXES[0]);
  glDisableVertexAttribArray(0);
  SetBlendMode(bm);
  {$ifdef DEBUG_BS}
  CheckErrorGL('TBlackSharkRenderer.DrawPassMSAA', TTypeCheckError.tcNone, -1);
  {$endif}
end;

procedure TBlackSharkRenderer.DrawQUAD(APass: PRenderPass);
var
  bm: TBlendMode;
begin
  //glEnable(GL_BLEND);
  //glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glDisable(GL_DEPTH_TEST);
  DepthTestOn := false;
  bm := FBlendMode;
  if FBlendMode <> TBlendMode.bmNone then
    SetBlendMode(TBlendMode.bmNone);
  glDisable(GL_BLEND);
  glDisable( GL_STENCIL_TEST );
  StensilTestOn := false;

  //glClearColor(FColor.r, FColor.g, FColor.b, 0.0);
  //glClearColor(0.0, 0.0, 0.0, 0.0);
  glClear(GL_COLOR_BUFFER_BIT);

  BSShaderManager.UseShader(APass.Shader, true);

  glVertexAttribPointer(
    TBlackSharkQUADShader(APass.Shader).Position^.Location,     // attribute. No particular reason for 1, but must match the layout in the shader.
    3,                                    // size
    GL_FLOAT,                             // type
    GLboolean(GL_FALSE),                  // normalized?
    sizeof(TVec3f),
    @QUAD_VERTEXES[0]
  );
  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
  glDisableVertexAttribArray(0);
  if bm <> TBlendMode.bmNone then
    SetBlendMode(bm);
  {$ifdef DEBUG_BS}
  //CheckErrorGL('TBlackSharkRenderer.DrawQUAD', TTypeCheckError.tcNone, -1);
  {$endif}
end;

//procedure TBlackSharkRenderer.DrawPassFXAA(Pass: PRenderPass;
//  AClearBuffers: boolean);
//var
//  bm: TBlendMode;
//begin
//  bm := FBlendMode;
//  SetBlendMode(TBlendMode.bmNone);
//  glDisable(GL_DEPTH_TEST);
//  DepthTestOn := false;
//  //glClear(GL_COLOR_BUFFER_BIT);
//  Pass^.Shader.UseProgram;
//  glUniform2f(TBlackSharkSmoothFXAA(Pass^.Shader).Resolution^.Location, FWindowWidth, FWindowHeight);
//  glUniform2f(TBlackSharkSmoothFXAA(Pass^.Shader).ResolutionInv^.Location, 1/FWindowWidth, 1/FWindowHeight);
//  glVertexAttribPointer(
//    TBlackSharkSmoothFXAA(Pass^.Shader).Position^.Location,     // attribute. No particular reason for 1, but must match the layout in the shader.
//    3,                                    // size
//    GL_FLOAT,                             // type
//    GLboolean(GL_FALSE),                  // normalized?
//    sizeof(TVec3f), // stride
//    @QUAD_VERTEXES[0]                  // array buffer offset
//  );
//  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
//  glDisableVertexAttribArray(0);
//  SetBlendMode(bm);
//  {$ifdef DEBUG_BS}
//  CheckErrorGL('TBlackSharkRenderer.DrawPassFXAA', TTypeCheckError.tcNone, -1);
//  {$endif}
//end;
//
//procedure TBlackSharkRenderer.DrawPassSSAA(Pass: PRenderPass;
//  AClearBuffers: boolean);
//var
//  sx: BSFloat;
//  bm: TBlendMode;
//begin
//  bm := FBlendMode;
//  SetBlendMode(TBlendMode.bmNone);
//  glDisable(GL_DEPTH_TEST);
//  DepthTestOn := false;
//  //glClear(GL_COLOR_BUFFER_BIT);
//  sx := BSConfig.VoxelSize/3;
//  Pass^.Shader.UseProgram;
//  glUniform1fv(TBlackSharkSmoothByKernelMSAA(Pass^.Shader).Kernel^.Location, 9, @SAMPLING_KERNELS_SET[FKernelSSAA]);
//  glUniform1fv(TBlackSharkSmoothByKernelMSAA(Pass^.Shader).RatioResolutions^.Location, 1, @sx);
//  glVertexAttribPointer(
//    TBlackSharkSmoothByKernelMSAA(Pass^.Shader).Position^.Location,     // attribute. No particular reason for 1, but must match the layout in the shader.
//    3,                                    // size
//    GL_FLOAT,                             // type
//    GLboolean(GL_FALSE),                  // normalized?
//    sizeof(TVec3f),         // stride
//    @QUAD_VERTEXES[0]                  // array buffer offset
//  );
//  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
//  glDisableVertexAttribArray(0);
//  SetBlendMode(bm);
//  {$ifdef DEBUG_BS}
//  CheckErrorGL('TBlackSharkRenderer.DrawPassSSAA', TTypeCheckError.tcNone, -1);
//  {$endif}
//end;

procedure TBlackSharkRenderer.OnAdjustFrustum;
begin

end;

procedure TBlackSharkRenderer.OnChangeFrustum;
begin
  //if Drawing then
  //  raise Exception.Create('Call OnChangeFrustum and Draw simultaneously');

  { query all objects to hited into frustum; when generated event EnumListVisibleObjectsByOctTree or
    EnumSingleVisibleObjectsByOctTree, already visible objects remove from FVisibleGI }

  FLastCountSelectedByTree := 0;
  FScene.Select(Frustum.BB, FSelectorConsumer);

  { now remained only objects which not hit into Frustum and to have property Visible = true;
    set Visible = false }
  while FVisibleGI.Count > 0 do
  begin
    if FVisibleGI.ItemListFirst.Item.Instance.Owner.SceneSpaceTreeClient then
    begin
      SetVisibleInstance(FVisibleGI.ItemListFirst.Item, false);
    end else
    begin
      UpdateLastMVP(FVisibleGI.ItemListFirst.Item);
      inc(FVisibleGI.ItemListFirst.Item.ChangeLastMVP);
      FVisibleGI.Remove(FVisibleGI.ItemListFirst.Item._VisibleNode);
    end;
  end;

  FEventMoveFrustum.Send(Self);
  FEventAfterEventMoveFrustum.Send(Self);
end;

function TBlackSharkRenderer.ScenePositionToScreen3D(const v: TVec3f): TVec3f;
var
  dir: TVec3f;
  b: boolean;
  d: BSFloat;
begin
  dir := VecNormalize(v - FFrustum.Position);
  Result := PlaneCrossProduct(FFrustum.Frustum.P[TBoxPlanes.bpNear], FFrustum.Position, dir, b, d);   // ,
end;

function TBlackSharkRenderer.ScenePositionToScreenf(const AInstance: PGraphicInstance): TVec2f;
var
  bb: TBox3f;
  vp: TVec3f;
  d: BSFloat;
begin
  bb := AInstance.BoundingBox;
  Box3Recalc(bb, Frustum.ViewMatrix);
  vp := PlanePointProjection(FFrustum.DEFAULT_NEAR_PLANE, vec3(bb.x_min, bb.y_max, FFrustum.DEFAULT_POSITION.z - FFrustum.DistanceNearPlane), d);
  Result.x := round(((0.5*FScaleScreen.x + vp.x) / FFrustum.NearPlaneWidth)*FWindowWidth);
  Result.y := round(((0.5*FScaleScreen.y - vp.y) / FFrustum.NearPlaneHeight)*FWindowHeight);
end;

function TBlackSharkRenderer.ScenePositionToScreenf(const V: TVec3f): TVec2f;
var
  vp, dir: TVec3f;
  b: boolean;
  d: BSFloat;
begin
  //vp := PlaneCrossProduct(FFrustum.FFrustum.P[TFrustumPlane.fpNear], v, FFrustum.Direction, b, d);
  dir := VecNormalize(v - FFrustum.Position);
  //vp := PlaneCrossProduct(FFrustum.FFrustum.P[TFrustumPlane.fpNear], v,  FFrustum.Direction, b, d);   // ,
  vp := PlaneCrossProduct(FFrustum.Frustum.P[TBoxPlanes.bpNear], Frustum.Position, dir, b, d);   // ,
  if b then
  begin
    //GetProjectionPoint(FFrustum.FPoints[TPointsFrustum.pfLTN],
    //pr := vp;
    GetProjectionPoint(FFrustum.EdgeNearTopNormalize, FFrustum.FPoints[TPointsFrustum.pfRTN], d, vp);
    //d := VecLen(pr - vp);
    Result.x := (1.0 - d / FFrustum.NearPlaneWidth) * FWindowWidth;
    //pr := vp;
    //d := VecLen(pr - vp);
    GetProjectionPoint(FFrustum.EdgeNearLeftNormalize, FFrustum.FPoints[TPointsFrustum.pfLTN], d, vp);
    Result.y := (d / FFrustum.NearPlaneHeight) * FWindowHeight;
  end else
  begin
    Result := vec2(0.0, 0.0);
  end;
  //PlaneCrossProduct(FFrustum.FFrustum.P[TFrustumPlane.fpNear], v, FFrustum.Direction, b, d);
end;

function TBlackSharkRenderer.ScreenPosition: TVec3f;
begin
  Result := FFrustum.CentreNearPlane + FFrustum.Direction * FFrustum.DISTANCE_2D_SCREEN;
end;

function TBlackSharkRenderer.ScreenPosition(Layer: int32): TVec3f;
var
  d: BSFloat;
begin
  if Layer > 0 then
  begin
    d := FFrustum.DISTANCE_2D_SCREEN + Layer*FFrustum.DISTANCE_2D_BW_LAYERS;
    Result := FFrustum.CentreNearPlane + FFrustum.Direction * vec3(d, d, d);
  end else
    Result := FFrustum.CentreNearPlane + FFrustum.Direction * vec3(FFrustum.DISTANCE_2D_SCREEN, FFrustum.DISTANCE_2D_SCREEN, FFrustum.DISTANCE_2D_SCREEN);
end;

procedure TBlackSharkRenderer.Screenshot(const Rect: TRectBSi; const Buffer: Pointer);
begin
    glReadPixels(Rect.X, Rect.Y, Rect.Width, Rect.Height, GL_RGBA, GL_UNSIGNED_BYTE, Buffer);
end;

procedure TBlackSharkRenderer.Screenshot(const X, Y, Width, Height: int32; const Buffer: Pointer);
var
  rect: TRectBSi;
begin
  rect := RectBS(X, int32(FWindowHeight - Y - Height), Width, Height);
  Screenshot(rect, Buffer);
end;

function TBlackSharkRenderer.ScreenSizeToScene(const Size: TVec2f): TVec2f;
begin
  Result := vec2(BSConfig.VoxelSize * Size.x*FScaleScreen.x, BSConfig.VoxelSize * Size.y);
end;

function TBlackSharkRenderer.ScreenPositionToScene(const Pos: TVec2i; Layer: int32): TVec3f;
var
  p: TVec2f;
begin
  p.x := Pos.x;
  p.y := Pos.y;
  Result := ScreenPositionToScene(p, Layer);
end;

function TBlackSharkRenderer.ScreenPositionToScene(const Pos: TVec2f; Layer: int32): TVec3f;
begin
  Result := ScreenPositionToScene(Pos.x, Pos.y, Layer);
end;

function TBlackSharkRenderer.ScreenPositionToScene(X, Y: BSFloat; Layer: int32): TVec3f;
begin
  Result.x := - FWindowWidth * 0.5 + X;
  Result.y :=   FWindowHeight * 0.5 - Y;
  {if Layer > 0 then
  begin }
    Result.z := 0; //FFrustum.DISTANCE_2D_BW_LAYERS;
  {end else
  begin
    Result.z := - FFrustum.DistanceNearPlane;// - FFrustum.DISTANCE_2D_SCREEN
    Result := FFrustum.ViewMatrixInv * Result;
  end;  }
end;

{function TBlackSharkRenderer.ScreenPositionToSceneAbsolute(const Pos: TVec2i): TVec3f;
begin
  Result.x := FFrustum.FNearPlaneWidth * (Pos.x / FWindowWidth - 0.5);
  Result.y := FFrustum.FNearPlaneHeight * (0.5 - Pos.y / FWindowHeight);
  Result.z := FFrustum.DISTANCE_2D_BW_LAYERS;
end;

function TBlackSharkRenderer.ScreenPositionToSceneAbsolute(const Pos: TVec2f): TVec3f;
begin
  Result.x := FFrustum.FNearPlaneWidth * (Pos.x / FWindowWidth - 0.5);
  Result.y := FFrustum.FNearPlaneHeight * (0.5 - Pos.y / FWindowHeight);
  Result.z := FFrustum.DISTANCE_2D_BW_LAYERS;
end;   }

function TBlackSharkRenderer.ScreenSizeToScene(const Size: TVec2i): TVec2f;
begin
  Result := vec2(Size.x * BSConfig.VoxelSize, Size.y * BSConfig.VoxelSize);

end;

function TBlackSharkRenderer.ScreenSizeToScene(Size: BSInt): BSFloat;
begin
  Result := (Size * BSConfig.VoxelSize);
end;

function TBlackSharkRenderer.SceneSizeToScreen(const Size: TVec2f): TVec2f;
begin
  Result := Size * BSConfig.VoxelSizeInv;
end;

function TBlackSharkRenderer.SceneSizeToScreen(const Size: TVec3f): TVec2f;
begin
  Result := TVec2f(Size * BSConfig.VoxelSizeInv);
end;

function TBlackSharkRenderer.SceneSizeToScreen(Size: BSFloat): BSFloat;
begin
  Result := Size * BSConfig.VoxelSizeInv;
end;

end.
