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
  , bs.shader.intf
  , bs.texture
  , bs.graphics
  ;

type

  TKeySortInstance = record
    case boolean of
      true: (
        Distance: single;
        DrawOnlyFront: byte;
        ModalLevel: byte;
        Pad1, Pad2: byte;
      );
      false: (
        Key: double
      );
  end;

  PDragInstanceData = ^TDragInstanceData;

  TRendererWrapperGraphicObject = class;
  TBlackSharkRenderer = class;

  TDragInstanceData = record
    Instance: TRendererWrapperGraphicObject;
    BeginDragMousePos: TVec2i;
    BeginDragPos: TVec3f;
    BeginDragDistance: BSFloat;
    Ray: TRay3f;
    ParentDrag: boolean;
    _list_item: TListDual<PDragInstanceData>.PListItem;
  end;

  TListDualGraphicObjects = TListDual<TRendererWrapperGraphicObject>;
  TFrameBufferKind = (fbFront, fbBack);

  TRendererWrapperGraphicObject = class
  private
    FGraphicObject: TGraphicObject;
    FRenderer: TBlackSharkRenderer;

    { data of the renderer }

    { if assigned, the instance can be dragged }
    FDragData: PDragInstanceData;

    FLastMVP: TMatrix4f;
    FMVPUniform: PShaderParametr;
    ObsrvShaderChanged: IEventInstanceShaderChangedObserver;

    { if Visible - property is setted automatically; if you want to hide
      visible instance, then use TGraphicObject.Hidden := true }
    FVisibilityHolder: TListDualGraphicObjects.PListItem;
    { if assigned, the instance is selected }
    FSelectionHoler: TListDualGraphicObjects.PListItem;

    { a distance from instance to screen; if set accuracy calculate then
      select nearest point from BB, else from middle BB }
    FKeyForSort: TKeySortInstance;

    FAvlNode: Pointer;

    procedure SetDistanceToScreen(const Value: BSFloat);
    function GetIsSelected: boolean;
    procedure SetIsSelected(const Value: boolean);
    function GetDistanceToScreen: BSFloat;
    function GetIsVisible: boolean;
    function GetIsDrag: boolean;
    procedure UpdateMvpUniform;
    procedure OnShaderChanged(const AData: BData);
  public
    constructor Create(AGraphicObject: TGraphicObject; ARenderer: TBlackSharkRenderer);
    function BeginDrag: PDragInstanceData;
    function Drag(CheckDragParent: boolean): boolean;
    function Drop: boolean;
    function DropChildren(AInstance: TGraphicObject): boolean;

    property GraphicObject: TGraphicObject read FGraphicObject;

    { data of the renderer }

    { if assigned, the instance can be dragged }
    property DragData: PDragInstanceData read FDragData;

    property LastMVP: TMatrix4f read FLastMVP;
    property MVPUniform: PShaderParametr read FMVPUniform;

    { if Visible - property is setted automatically; if you want to hide
      visible instance, then use TGraphicObject.Hidden := true }
    property VisibilityHolder: TListDualGraphicObjects.PListItem read FVisibilityHolder;
    { if assigned, the instance is selected }
    property SelectionHoler: TListDualGraphicObjects.PListItem read FSelectionHoler;

    { a distance from instance to screen; if set accuracy calculate then
      select nearest point from BB, else from middle BB }
    property DistanceToScreen: BSFloat read GetDistanceToScreen write SetDistanceToScreen;
    { is the object dragging now ? }
    property IsDrag: boolean read GetIsDrag;
    property IsVisible: boolean read GetIsVisible;
    property IsSelected: boolean read GetIsSelected write SetIsSelected;
  end;

  PRenderPass = ^TRenderPass;

  TRendererFunc = procedure (Pass: PRenderPass) of object;
  TListRendererPasses = TSingleList<PRenderPass>;
  TListRendererPassesHead = TListRendererPasses.TSingleListHead;

  { TRenderPass }

  TRenderPass = record
    // if even nil then direct out to screen
    FrameBuffer: TBlackSharkFBO;
    ViewportClient: boolean;
    Renderer: TRendererFunc;
    Attachments: TAttachmentsFBO;
    PrevPass: PRenderPass;
    NextPass: PRenderPass;
    Shader: IBlackSharkShader;
    RatioResolutions: PShaderParametr;
    Position: PShaderParametr;
    Left: int32;
    Top: int32;
    Width: int32;
    Height: int32;
    class operator Equal(const p1, p2: TRenderPass): boolean;
  end;

  TVBO = (vVertexes, vIndexes, vTexture);

  TMultiTreeGI = class(TAvlMultiTree<double, TRendererWrapperGraphicObject>)
  end;

  TMultiTreeGIFarToNear = class(TMultiTreeGI)
  protected
    class function ComparatorKey(const K1, K2: double): int8; static; inline;
  public
    constructor Create;
  end;

  TMultiTreeGINearToFar = class(TMultiTreeGI)
  protected
    class function ComparatorKey(const K1, K2: double): int8; static; inline;
  public
    constructor Create;
  end;

  { This is the blending mode }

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
    PassMSAA: PRenderPass;
    { B-tree Graphics Instances hit into Frustum; the tree auto-ordered }
    FListGIinFrustum: array[boolean] of TMultiTreeGI;
    FWindowWidth: int32;
    FWindowHeight: int32;
    FPercentHeightInv: BSFloat;
    FPercentWidthInv: BSFloat;
    FVisibleGI: TListDualGraphicObjects;
    LastDrawGI: TGraphicObject;
    LastCullFaceOption: TDrawSide;
    FCurrentUnderMouseInstance: TRendererWrapperGraphicObject;
    FListWrappers: TListVec<TRendererWrapperGraphicObject>;
    FSelectedInstances: TListDualGraphicObjects;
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
    { for FPS count }
    FFPS: uint16;
    FLastUpdate: uint32;
    FCountFrame: uint16;

    {$region scene observers}
    ObsrvInstanceTransform: IEventInstanceTransformObserver;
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
    	TGraphicObject, else call event for item under cursor }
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
    FEventInstanceSelect: IEventInstanceSelect;

    FMouseIsOver: boolean;
    FMouseIsDown: boolean;
    FDragsObjects: boolean;
    FMouseDownInstance: TGraphicObject;
    FModalLevel: int32;
    StensilTestOn: boolean;
    DepthTestOn: boolean;
    DepthTestFunc: uint16;
    FCountStencilUse: int32;
    FLastRayTrans: TRay3f;
    LastRayHit: TRay3f;

    FAutoSelect: boolean;
    FBlendMode: TBlendMode;
    FExactMesureDistanceToBB: boolean;
    { Scene does releases }
    FReleases: boolean;
    FBanResetSelected: boolean;
    FKeyMultiSelectAllows: byte;
    FLastCountSelectedByTree: uint32;
    FSelectorConsumer: TValueConsumer<TGraphicObject>;
    FCurrentRenderInstanceDragOp: TRendererWrapperGraphicObject;
    procedure DoEventInstanceCreate(AWrapper: TRendererWrapperGraphicObject);
    procedure DoEventInstanceDelete(AWrapper: TRendererWrapperGraphicObject);
    procedure DoEventInstanceTransform(AData: TGraphicObject); inline;

    {$region scene events }
    procedure EventInstanceTransform(const AData: BData);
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
    procedure CalcFPS; inline;
    procedure CheckUnderMouseInstance(ANewInstance: TGraphicObject; X, Y: int32; Shift: TBSShiftState; Buttons: TBSMouseButtons);
    procedure StrictHitTest(const AData: TGraphicObject);
    procedure DragSelected(const NewMousePos: TVec2i);
    procedure DropDragInstance(Instance: TGraphicObject);
  private
    { common method for a pass rendering; invoke from public method
    	TBlackSharkRenderer.Render }
    procedure DrawAnyPass(APass: PRenderPass); inline;
    { draw all visible in scene geometry through DrawAllInstances }
    procedure DrawScene({%H-}APass: PRenderPass); {$ifndef DEBUG_BS} inline; {$endif}
    { passes for Full Screen Anti Aliasing }
    procedure DrawPassMSAA(Pass: PRenderPass); {$ifndef DEBUG_BS} inline; {$endif}
    { draw a geometry single an instance TGraphicObject }
    procedure DrawInstance(AWrapper: TRendererWrapperGraphicObject); {$ifndef DEBUG_BS} inline; {$endif}
    procedure DoBlendMode;
    procedure RecreateFrameBuffers;
  private
    FCaption: string;
    function GetSelectedItemsCount: uint32;
    function GetScreenSize: TVec2i;
    function GetCountVisibleGI: int32;
    function GetScreen2dCentre: TVec2i;
    procedure SetSmoothMSAA(AValue: boolean); {$ifndef DEBUG_BS} inline; {$endif}
    procedure SetVisibleInstance(AWrapper: TRendererWrapperGraphicObject; AValue: boolean); {$ifndef DEBUG_BS} inline; {$endif}
    procedure UpdatePosInAvlTree(AWrapper: TRendererWrapperGraphicObject);
    procedure OnChangeFrustum;
    procedure OnAdjustFrustum;
    procedure SetBlendMode(AValue: TBlendMode); inline;
    procedure DoMouseMove(X, Y: int32; Shift: TBSShiftState; SendEvent: boolean);
    function GetEventBeforeDraw: IBeforeSceneDrawEvent;
  protected
    { Frustum, also called virtual Camera; you can change a position and an orientation
      in scene through appropriate properties this variable }
    FFrustum: TBlackSharkFrustum;
    { draw all instances hit into frustum; may used descendants for realized self
      render pass }
    procedure DrawAllInstances;
    procedure SetScene(const AScene: TBScene); virtual;
    procedure RendererInit; virtual;
    procedure RenderBefore(Pass: PRenderPass);
    procedure Render(APass: PRenderPass); overload;
  public

    Keyboard: array[byte] of boolean;
    ShiftState: TBSShiftState;

    { Any render pass can be used to draw a quad }
    procedure DrawQUAD(APass: PRenderPass);
  public
    constructor Create;
    destructor Destroy; override;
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

    function AddPass(AShader: IBlackSharkShader; ARenderer: TRendererFunc; ALeft, ATop, AViewPortWidth, AViewPortHeight: int32;
      AViewportClient: boolean; AAttachments: TAttachmentsFBO = [atColor, atDepth]; AColorFormat: int32 = GL_RGBA): PRenderPass;

    procedure DeletePass(APass: PRenderPass);

    function CheckInstanceHitIntoFrustum(Instance: TGraphicObject): boolean; {$ifndef DEBUG_BS} inline; {$endif}
    function IsInstanceVisible(Instance: TGraphicObject): boolean;
    function IsInstanceDrag(Instance: TGraphicObject): boolean;
    procedure BeginDragInstance(X, Y: int32; Instance: TGraphicObject{; CheckDragParent: boolean});
    procedure DropInstance(Instance: TGraphicObject);
    function IsInstanceSelected(Instance: TGraphicObject): boolean;

    function GetObject(X, Y: int32): TGraphicObject; overload;
    function GetObject(const Ray: TRay3f; out Distance: BSFloat): TGraphicObject; overload;
    function HitTestInstance(const Ray: TRay3f; Instance: TGraphicObject; out Distance: BSFloat): boolean; overload;
    function HitTestInstance(X, Y: int32; Instance: TGraphicObject; out Distance: BSFloat): boolean; overload;
    function HitTestInstance(X, Y: int32; Instance: TGraphicObject; out Point: TVec3f): boolean; overload;
    procedure ResetSelected(Exclude: TGraphicObject = nil);
    procedure SetSelectedInstance(AInstance: TGraphicObject; AValue: boolean);
    procedure Restore; virtual;
    function Intersects(Instance: TGraphicObject; const ScreenRect: TRectBSf; Exact: boolean): boolean;

    procedure UpdateInstanceLastMVP(AInstance: TRendererWrapperGraphicObject); inline;
    function CalculateMVP(const AInstance: TGraphicObject): TMatrix4f; inline;

    { Create Ray at "ZERO" camera position to near frustum plane projection }
    function MakeRay(X, Y: int32): TRay3f; inline;
    { Resolution converters; although you can use TBlackSharkRenderer.SizePixelIn3D
    	for convert from 2D dimension to 3D }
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
    { Return the projection of a point onto the screen relative to the top-left corner }
    function ScenePositionToScreenf(const V: TVec3f): TVec2f; overload;
    function ScenePositionToScreenf(const AInstance: TGraphicObject): TVec2f; overload;
    function ScenePositionToAbsolute2d(const Position: TVec3f): TVec2f; overload;
    { Return the projection of a 3D point onto the screen }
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

    property SelectedItemsCount: uint32 read GetSelectedItemsCount;
    { after change Frustum will be empty until a new pass of the rendering;
      it is required to determine which objects don't hit into Frustum }
    property VisibleGI: TListDualGraphicObjects read FVisibleGI;
    { if set true then select objects use strict geometric approach, else only hit to bounding box }
    property ExactSelectObjects: boolean read FExactSelectObjects write FExactSelectObjects;
    { method calculate distance from near the plane frustum to AABB objects;
      if set in true then for every point limited object calculate distance and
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
    { multi sampling anti aliasing smooth }
    property SmoothMSAA: boolean read FSmoothMSAA write SetSmoothMSAA;
    property MouseLastPos: TVec2i read FMouseLastPos;
    property MouseNowPos: TVec2i read FMouseNowPos;
    property MouseBeginDragPos: TVec2i read FMouseBeginDragPos;
    property MouseButtonKeep: TBSMouseButton read FMouseButtonKeep;
    property MouseIsDown: boolean read FMouseIsDown;
    //property DrawToColorBuffer: boolean read FDrawToColorBuffer write SetDrawToColorBuffer;

    { background color }
    property Color: TColor4f read FColor write FColor;
    property CurrentUnderMouseInstance: TRendererWrapperGraphicObject read FCurrentUnderMouseInstance;

    { Automatic select and drag/drop graphic object }
    property AutoSelect: boolean read FAutoSelect write FAutoSelect;
    property BlendMode: TBlendMode read FBlendMode write SetBlendMode;
    property ModalLevel: int32 read FModalLevel;
    property BanResetSelected: boolean read FBanResetSelected write FBanResetSelected;
    property KeyMultiSelectAllows: byte read FKeyMultiSelectAllows write FKeyMultiSelectAllows;
    property MouseDownInstance: TGraphicObject read FMouseDownInstance;
    ////////////////////////////////////////////////////////////////////////////
    ///  events
    property EventEventFocus: IBEmptyEvent read FEventEventFocus;
    property EventResize: IBResizeWindowEvent read FEventResize;
    property EventMoveFrustum: IBEmptyEvent read FEventMoveFrustum;
    property EventAfterEventMoveFrustum: IBEmptyEvent read FEventAfterEventMoveFrustum;
    { this mouse events to happen when the mouse cursor no hit to any of
    	TGraphicObject, else call event for item under cursor }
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

    property EventInstanceSelect: IEventInstanceSelect read FEventInstanceSelect;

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
  , bs.shader.manager
  {$ifdef PRF_ON}
  , bs.profiler
  {$endif}
  ;

{ TRenderPass }

class operator TRenderPass.Equal(const p1, p2: TRenderPass): boolean;
begin
  Result := (p1.Left = p2.Left) and (p1.Top = p2.Top) and (p1.Attachments = p2.Attachments) and (p1.ViewportClient = p2.ViewportClient) and
            (p1.Height = p2.Height) and (p1.Width = p2.Width) and (p1.Shader.ClassType = p2.Shader.ClassType) and (p1.FrameBuffer = p2.FrameBuffer);
end;

{ TMultiTreeGINearToFar }

class function TMultiTreeGINearToFar.ComparatorKey(const K1, K2: double): int8;
begin
  if K1 < K2 then
    Result := 1
  else
  if K1 > K2 then
    Result := -1
  else
    Result := 0;
end;

constructor TMultiTreeGINearToFar.Create;
begin
  inherited Create(ComparatorKey);
end;

{ TMultiTreeGIFarToNear }

class function TMultiTreeGIFarToNear.ComparatorKey(const K1, K2: double): int8;
begin
  if K1 < K2 then
    Result := -1
  else
  if K1 > K2 then
    Result := 1
  else
    Result := 0;
end;

constructor TMultiTreeGIFarToNear.Create;
begin
  inherited Create(ComparatorKey);
end;

{ TBlackSharkRenderer }

constructor TBlackSharkRenderer.Create;
begin
  FLastUpdate := TBTimer.CurrentTime.Low;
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
  FListGIinFrustum[true ].RaiseExeptionOnRepeatedValueInsert := true;
  FListGIinFrustum[false].RaiseExeptionOnRepeatedValueInsert := true;
  FSelectedInstances       := TListDual<TRendererWrapperGraphicObject>.Create;
  FDragInstances           := TListDual<PDragInstanceData>.Create;
  FVisibleGI               := TListDual<TRendererWrapperGraphicObject>.Create;
  FListWrappers            := TListVec<TRendererWrapperGraphicObject>.Create;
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
  FEventInstanceSelect := CreateEmptyEvent;

  FColor := vec4(0.1764, 0.1764, 0.1764, 0.598);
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
  FListWrappers.Free;
  inherited;
end;

procedure TBlackSharkRenderer.DragSelected(const NewMousePos: TVec2i);
var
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
    pln := FFrustum.Frustum.P[TBoxPlanes.bpNear];
    pln.w := pln.w - dd^.BeginDragDistance;
    v01 := PlaneCrossProduct(pln, dd^.Ray.Position, dd^.Ray.Direction, d, intersect);
    v02 := PlaneCrossProduct(pln, r.Position, r.Direction, d, intersect);

    delta := v02 - v01;
    if delta = vec3(0.0, 0.0, 0.0) then
      continue;

    if Assigned(FCurrentRenderInstanceDragOp.GraphicObject.Parent) then
    begin

      if (FCurrentRenderInstanceDragOp.GraphicObject.Parent.ServiceScaleInv <> 1.0) then
        m3parent := TMatrix3f(FCurrentRenderInstanceDragOp.GraphicObject.Parent.ProdStackModelMatrix)*FCurrentRenderInstanceDragOp.GraphicObject.Parent.ServiceScaleInv
      else
        m3parent := FCurrentRenderInstanceDragOp.GraphicObject.Parent.ProdStackModelMatrix;

      MatrixInvert(m3parent);
       { if multiply back into "delta" then in FPC accept bad value (bug of inline operators),
         therefore write to v01 }
      v01 := m3parent * delta;
    end else
      v01 := delta;

    pos := dd^.BeginDragPos + v01;
    FCurrentRenderInstanceDragOp.GraphicObject.Position := pos;
    // the object can be deleted when its position changes due to any application code with high-level logic;
    // check it
    if (FCurrentRenderInstanceDragOp = nil) then
      continue;

    FCurrentRenderInstanceDragOp.Drag(false);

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
end;

procedure TBlackSharkRenderer.DoEventInstanceCreate(AWrapper: TRendererWrapperGraphicObject);
begin
  FListWrappers.Items[AWrapper.GraphicObject.Index] := AWrapper;
end;

procedure TBlackSharkRenderer.DoEventInstanceDelete(AWrapper: TRendererWrapperGraphicObject);
begin
  if (FCurrentUnderMouseInstance = AWrapper) then
    FCurrentUnderMouseInstance := nil;

  if (FCurrentRenderInstanceDragOp = AWrapper) then
    FCurrentRenderInstanceDragOp := nil;

  if FMouseDownInstance = AWrapper.GraphicObject then
    FMouseDownInstance := nil;

  if AWrapper.IsSelected then
    AWrapper.IsSelected := false;

  if Assigned(AWrapper.DragData) then
    DropDragInstance(AWrapper.GraphicObject);

  if AWrapper.IsVisible then
    SetVisibleInstance(AWrapper, false);

  FListWrappers.Items[AWrapper.GraphicObject.Index] := nil;
  AWrapper.Free;
end;

procedure TBlackSharkRenderer.DoEventInstanceTransform(AData: TGraphicObject);
begin
  UpdateInstanceLastMVP(FListWrappers.Items[AData.Index]);
  CheckInstanceHitIntoFrustum(AData);
end;

procedure TBlackSharkRenderer.DoMouseMove(X, Y: int32; Shift: TBSShiftState; SendEvent: boolean);
var
  wrp: TRendererWrapperGraphicObject;
  inst: TGraphicObject;
  dd: PDragInstanceData;
  prnt: TGraphicObject;
  it: TListDual<PDragInstanceData>.PListItem;
  m_btns: TBSMouseButtons;
  item, next: TListDualGraphicObjects.PListItem;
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
        if item.Item.GraphicObject.DragResolve then
          BeginDragInstance(X, Y, item.Item.GraphicObject);
        item := next;
      end;

      { defines, dragged whether a parent }
      it := FDragInstances.ItemListFirst;
      while Assigned(it) do
      begin
        dd := it.Item;
        it := it.Next;
        prnt := dd.Instance.GraphicObject.Parent;
        while Assigned(prnt) do
        begin
          wrp := FListWrappers.Items[prnt.Index];
          if Assigned(wrp.DragData) then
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
      inst.MouseMove(MouseData(inst, X, Y, 0, m_btns, Shift));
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
  bucket: THashTableGraphicObjects.TBucket;
begin
  if FScene = AScene then
    exit;

  if Assigned(FScene) then
  begin
    if FOwnScene then
      FScene.Free
    else
    begin
      if FScene.GraphicObjects.GetFirst(bucket) then
      repeat
        DoEventInstanceDelete(FListWrappers.Items[bucket.Value.Index]);
      until not FScene.GraphicObjects.GetNext(bucket);
      UnlinkSceneEvents;
    end;
  end;

  FOwnScene := false;
  FScene := AScene;

  if Assigned(FScene) then
  begin
    OnAdjustFrustum;
    LinkSceneEvents;
    if FScene.GraphicObjects.GetFirst(bucket) then
    repeat
      DoEventInstanceTransform(bucket.Value);
    until not FScene.GraphicObjects.GetNext(bucket);
  end;

end;

procedure TBlackSharkRenderer.SetBlendMode(AValue: TBlendMode);
begin
  FBlendMode := AValue;
  DoBlendMode;
end;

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
    PassMSAA := AddPass(BSShaderManager.Load(SHADER_SmoothMSAA),
      DrawPassMSAA, 0, 0, FWindowWidth, FWindowHeight, true, at, GL_RGB);
    PassMSAA.RatioResolutions := PassMSAA.Shader.Uniform['RatioResol'];
    PassMSAA.Position := PassMSAA.Shader.Attribute['Position'];
  end else
  begin
    DeletePass(PassMSAA);
  end;
end;

procedure TBlackSharkRenderer.EventInstanceTransform(const AData: BData);
begin
  DoEventInstanceTransform(TGraphicObject(AData.Instance));
end;

procedure TBlackSharkRenderer.EventInstanceSceneSpaceTreeClientChanged(const AData: BData);
begin
end;

procedure TBlackSharkRenderer.EventInstanceCreate(const AData: BData);
begin
  DoEventInstanceCreate(TRendererWrapperGraphicObject.Create(TGraphicObject(AData.Instance), Self));
end;

procedure TBlackSharkRenderer.EventInstanceDelete(const AData: BData);
begin
  DoEventInstanceDelete(FListWrappers.Items[TGraphicObject(AData.Instance).Index]);
end;

procedure TBlackSharkRenderer.EventObjectChangeOrderDraw(const AData: BData);
var
  wrapper: TRendererWrapperGraphicObject;
  key: double;
begin
  wrapper := FListWrappers.Items[TGraphicObject(AData.Instance).Index];
  if Assigned(wrapper.FAvlNode) then
  begin
    FListGIinFrustum[not wrapper.GraphicObject.DrawAsTransparent].Select(wrapper.FAvlNode, key);
    FListGIinFrustum[not wrapper.GraphicObject.DrawAsTransparent].Delete(key, wrapper);
    wrapper.FAvlNode := FListGIinFrustum[wrapper.GraphicObject.DrawAsTransparent].Add(wrapper.FKeyForSort.Key, wrapper);
  end;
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

procedure TBlackSharkRenderer.CheckUnderMouseInstance(ANewInstance: TGraphicObject; X, Y: int32; Shift: TBSShiftState; Buttons: TBSMouseButtons);
begin
  if (FCurrentUnderMouseInstance = nil) or (FCurrentUnderMouseInstance.GraphicObject <> ANewInstance) then
  begin
    if Assigned(FCurrentUnderMouseInstance) then
      FCurrentUnderMouseInstance.GraphicObject.MouseLeave(MouseData(FCurrentUnderMouseInstance.GraphicObject, X, Y, 0, Buttons, Shift));

    if Assigned(ANewInstance) then
    begin
      ANewInstance.MouseEnter(MouseData(ANewInstance, X, Y, 0, Buttons, Shift));
      FCurrentUnderMouseInstance := FListWrappers.Items[ANewInstance.Index];
    end else
      FCurrentUnderMouseInstance := nil;

  end;
end;

function TBlackSharkRenderer.CheckInstanceHitIntoFrustum(Instance: TGraphicObject): boolean;
var
  d: BSFloat;
  wrapper: TRendererWrapperGraphicObject;
begin
  wrapper := FListWrappers.Items[Instance.Index];
  if Instance.PersistenceVisibility = pvAlwaysVisible then
  begin
    if not wrapper.IsVisible then
      SetVisibleInstance(wrapper, true);
    exit(true);
  end else
  if Instance.PersistenceVisibility = pvAlwaysInvisible then
  begin
    if wrapper.IsVisible then
      SetVisibleInstance(wrapper, false);
    exit(false);
  end;

  if Assigned(Instance.Mesh) then
  begin
    //if Instance.IsVisible then
    //  DoEventInstanceBeforeKeyChange(Instance);
    // check intersect with frustum
    Result := (FFrustum.BoxCollision(Instance.BoundingBox, Instance.Mesh,
        Instance.ProdStackModelMatrix, d) = coOutside);
    wrapper.DistanceToScreen := d;
    if Result then
    begin
      if wrapper.IsVisible then
        SetVisibleInstance(wrapper, false);
    end else
    begin
      if wrapper.IsVisible then
      begin
        UpdatePosInAvlTree(wrapper);
        //
        //FVisibleGI.Remove(wrapper.FVisibilityHolder);
      end else
        SetVisibleInstance(wrapper, true);
    end;
    {$ifdef debug}
    if IsNan(wrapper.DistanceToScreen) then
      raise Exception.Create('Instance.DistanceToScreen is equal NAN! Check algorithm to calculate object position!');
    {$endif}
  end else
    Result := false;
end;

function TBlackSharkRenderer.AddPass(AShader: IBlackSharkShader;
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
  APass.Shader := nil; // interface ref counting handles cleanup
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
  { so, FCurrentUnderMouseInstance can to become equal nil after send event below }
  emp := FCurrentUnderMouseInstance = nil;
  if (not emp) then
    FCurrentUnderMouseInstance.GraphicObject.MouseDblClick(MouseData(FCurrentUnderMouseInstance.GraphicObject, X, Y, 0, [FMouseButtonKeep], ShiftState))
  else
  { now, if clicked on an empty point on the screen we send such event }
    FEventMouseDblClickInEmptySite.Send(nil, X, Y, 0, [FMouseButtonKeep], ShiftState);
  { and do not forget to send the common event about the double click }
  if Assigned(FCurrentUnderMouseInstance) then
    FEventMouseDblClick.Send(FCurrentUnderMouseInstance.GraphicObject, X, Y, 0, [FMouseButtonKeep], ShiftState)
  else
    FEventMouseDblClick.Send(nil, X, Y, 0, [FMouseButtonKeep], ShiftState);
end;

procedure TBlackSharkRenderer.MouseDown(MouseButton: TBSMouseButton; X, Y: int32; Shift: TBSShiftState);
var
  inst: TGraphicObject;
  wrapper: TRendererWrapperGraphicObject;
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
    if (inst.Interactive) then
    begin
      wrapper := FListWrappers.Items[inst.Index];
      if not wrapper.IsSelected and FAutoSelect then
      begin
        if not FBanResetSelected and not (Keyboard[FKeyMultiSelectAllows]) then
          ResetSelected;
        wrapper.IsSelected := true;
      end;
    FMouseDownInstance := inst;
    inst.MouseDown(MouseData(inst, X, Y, 0, [MouseButton], Shift));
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
    FCurrentUnderMouseInstance.GraphicObject.MouseLeave(MouseData(FCurrentUnderMouseInstance.GraphicObject, FMouseNowPos.X, FMouseNowPos.Y, 0, [], ShiftState));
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
    MouseDownInstance.MouseUp(MouseData(MouseDownInstance, X, Y, 0, [MouseButton], Shift));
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
      DropDragInstance(FDragInstances.ItemListFirst.Item.Instance.GraphicObject);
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
  item, next: TListDualGraphicObjects.PListItem;
begin
  ShiftState := Shift;
  if FSelectedInstances.Count > 0 then
  begin
    item := FSelectedInstances.ItemListFirst;
    while Assigned(item) do
    begin
      next := item.Next;
      if (item.Item.GraphicObject.Interactive) then
        item.Item.GraphicObject.KeyPress(KeyData(item.Item, word(Key), Shift));
      item := next;
    end;
  end;
  EventKeyPress.Send(nil, word(Key), Shift);
end;

procedure TBlackSharkRenderer.KeyDown(var Key: Word; Shift: TBSShiftState);
var
  item, next: TListDualGraphicObjects.PListItem;
begin
  ShiftState := Shift;
  if Key < 256 then
    Keyboard[byte(Key)] := true;
  if FSelectedInstances.Count > 0 then
  begin
    item := FSelectedInstances.ItemListFirst;
    while Assigned(item) do
    begin
      next := item.Next;
      if (item.Item.GraphicObject.Interactive) then
        item.Item.GraphicObject.KeyDown(KeyData(item.Item, Key, Shift));
      item := next;
    end;
  end;
  EventKeyDown.Send(nil, Key, Shift);
end;

procedure TBlackSharkRenderer.KeyUp(var Key: Word; Shift: TBSShiftState);
var
  item, next: TListDualGraphicObjects.PListItem;
begin
  ShiftState := Shift;
  if Key < 256 then
    Keyboard[byte(Key)] := false;
  if FSelectedInstances.Count > 0 then
  begin
    item := FSelectedInstances.ItemListFirst;
    while Assigned(item) do
    begin
      next := item.Next;
      if (item.Item.GraphicObject.Interactive) then
        item.Item.GraphicObject.KeyUp(KeyData(item.Item, Key, Shift));
      item := next;
    end;
  end;
  EventKeyUp.Send(nil, Key, Shift);
end;

procedure TBlackSharkRenderer.LinkSceneEvents;
begin
  ObsrvInstanceTransform := FScene.EventInstanceTransform.CreateObserver(GuiThread, EventInstanceTransform);
  ObsrvInstanceCreate := FScene.EventInstanceCreate.CreateObserver(GuiThread, EventInstanceCreate);
  ObsrvInstanceDelete := FScene.EventInstanceDelete.CreateObserver(GuiThread, EventInstanceDelete);
  ObsrvInstanceSceneSpaceTreeClientChanged := FScene.EventInstanceSceneSpaceTreeClientChanged.CreateObserver(GuiThread, EventInstanceSceneSpaceTreeClientChanged);

  ObsrvObjectChangeOrderDraw := FScene.EventObjectChangeOrderDraw.CreateObserver(GuiThread, EventObjectChangeOrderDraw);
  ObsrvObjectIncStencilUse := FScene.EventObjectIncStencilUse.CreateObserver(GuiThread, EventObjectIncStencilUse);
  ObsrvObjectDecStencilUse := FScene.EventObjectDecStencilUse.CreateObserver(GuiThread, EventObjectDecStencilUse);
end;

function TBlackSharkRenderer.GetObject(X, Y: int32): TGraphicObject;
var
  Ray: TRay3f;
  Distance: BSFloat;
begin
  Ray := MakeRay(X, Y);
  Result := GetObject(Ray, Distance);
end;

function TBlackSharkRenderer.GetObject(const Ray: TRay3f; out Distance: BSFloat): TGraphicObject;
var
  min_dist: BSFloat;
  modal_lev: int32;
  Selected: TGraphicObject;
  it: TListDualGraphicObjects.PListItem;
  tmp_dst: BSFloat;
  wrapper: TRendererWrapperGraphicObject;
begin
  min_dist := MaxSingle;
  modal_lev := 0;
  Selected := nil;
  // TODO: select area by descent in KD-tree
  it := FVisibleGI.ItemListLast;
  while Assigned(it) do
  begin
    wrapper := it.Item;
    Result := wrapper.GraphicObject;
    it := it.Prev;
    if not Result.Interactive or (Result.ModalLevel < FModalLevel) then
      continue;
    if HitTestInstance(Ray, Result, Distance) and (min_dist > Distance) and (modal_lev <= Result.ModalLevel) then
    begin
      if Result.StencilTest and (Result.StencilParent <> nil) then
      begin
        if not HitTestInstance(Ray, Result.StencilParent, tmp_dst) then
        begin
          if wrapper.IsDrag then
            DropDragInstance(Result);
          if wrapper.IsSelected then
            wrapper.IsSelected := false;
          continue;
        end;
      end;
      min_dist := Distance;
      Selected := Result;
      modal_lev := Result.ModalLevel;
    end;
  end;
  Result := Selected;
end;

function TBlackSharkRenderer.HitTestInstance(X, Y: int32; Instance: TGraphicObject; out Distance: BSFloat): boolean;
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

function TBlackSharkRenderer.HitTestInstance(const Ray: TRay3f; Instance: TGraphicObject; out Distance: BSFloat): boolean;
var
  k: int32;
  mvp: TMatrix4f;
  Shape: TMesh;
  Indexes: TListIndexes;
  v: TVec3f;
begin
  if not Assigned(Instance.Mesh) then
  begin
    //raise Exception.Create('Error Message');
    exit(false);
  end;
  Indexes := Instance.Mesh.Indexes;
  if (Indexes.Count < 3) then
    exit(false);
  mvp := Instance.ProdStackModelMatrix * FFrustum.ViewMatrix;
  {%H-}MatrixInvert(mvp);

  mvp.V[15] := 1.0;
  FLastRayTrans.Position := mvp * Ray.Position;
  mvp.V4[3] := vec4(0.0, 0, 0, 0);
  FLastRayTrans.Direction := mvp * Ray.Direction;
  LastRayHit := Ray;

  // hit into the BB object
  if not RayIntersectBox(FLastRayTrans, @Instance.Mesh.FBoundingBox, Distance) then
    exit(false);

  Shape := Instance.Mesh;

  if not FExactSelectObjects or (Shape.DrawingPrimitive = GL_LINES) then
    exit(true);

  k := 0;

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
  if Shape.DrawingPrimitive = GL_TRIANGLE_STRIP then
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

function TBlackSharkRenderer.HitTestInstance(X, Y: int32; Instance: TGraphicObject; out Point: TVec3f): boolean;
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

procedure TBlackSharkRenderer.ResetSelected(Exclude: TGraphicObject = nil);
var
  listItem, prev: TListDualGraphicObjects.PListItem;
begin
  listItem := FSelectedInstances.ItemListLast;
  while Assigned(listItem) do
  begin
    prev := listItem.Prev;
    if listItem.Item.GraphicObject = Exclude then
      continue;

    if listItem.Item.IsDrag then
      DropDragInstance(listItem.Item.GraphicObject);

    listItem.Item.IsSelected := false;
    listItem := prev;
  end;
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

procedure TBlackSharkRenderer.SetSelectedInstance(AInstance: TGraphicObject; AValue: boolean);
var
  wrapper: TRendererWrapperGraphicObject;
begin
  wrapper := FListWrappers.Items[AInstance.Index];
  if AValue then
  begin
    wrapper.FSelectionHoler := FSelectedInstances.PushToEnd(wrapper);
  end else
  begin
    FSelectedInstances.Remove(wrapper.FSelectionHoler);
  end;
  EventInstanceSelect.Send(AInstance);
end;

procedure TBlackSharkRenderer.BeginDragInstance(X, Y: int32; Instance: TGraphicObject{; CheckDragParent: boolean});
var
  wrapper: TRendererWrapperGraphicObject;
  dd: PDragInstanceData;
  m: TMatrix3f;
begin
  wrapper := FListWrappers.Items[Instance.Index];
  if not Instance.DragResolve or wrapper.IsDrag then
    exit;

  if (not wrapper.IsSelected) then
  begin
    if not Instance.SelectResolve then
      raise Exception.Create('SelectResolve disabled!');
    wrapper.IsSelected := true;
  end;

  dd := wrapper.BeginDrag;
  dd.BeginDragMousePos := vec2(X, Y);
  PlanePointProjection(FFrustum.Frustum.P[TBoxPlanes.bpNear], TVec3f(Instance.ProdStackModelMatrix.M3), dd.BeginDragDistance);
  dd._list_item := FDragInstances.PushToEnd(dd);
  dd.ParentDrag := false;
  dd.Ray := MakeRay(dd.BeginDragMousePos.x, dd.BeginDragMousePos.y);
  dd.Ray.Position := FFrustum.ViewMatrixInv * dd.Ray.Position;
  { for define a direction take 3x3 matrix }
  m := FFrustum.ViewMatrixInv;
  dd.Ray.Direction := m * dd.Ray.Direction;

  //Instance.Instance.Owner.DoBeginDrag(Instance.Instance, false);

end;

procedure TBlackSharkRenderer.DropDragInstance(Instance: TGraphicObject);
var
  wrapper: TRendererWrapperGraphicObject;
  drag_parent: boolean;
  go: TGraphicObject;
begin
  wrapper := FListWrappers.Items[Instance.Index];
  if not Assigned(wrapper.DragData) then
    exit;

  {$ifdef DEBUG_BS}
  //BSWriteMsg('TBlackSharkRenderer.DropDragInstance', 'Max.x: ' + FloatToStr(Instance.Instance.Owner.Mesh.FBoundingBox.Max.x) + '; Max.y: ' + FloatToStr(Instance.Instance.Owner.Mesh.FBoundingBox.Max.x));
  {$endif}
  FDragInstances.Remove(wrapper.DragData._list_item);
  drag_parent := wrapper.DragData.ParentDrag;
  if wrapper.Drop and (not drag_parent) then
  begin
    go := Instance.Parent;
    while Assigned(go) do
    begin
      wrapper := FListWrappers.Items[go.Index];
      if wrapper.DropChildren(Instance) then
        break;
      go := go.Parent;
    end;
  end;
end;

procedure TBlackSharkRenderer.DropInstance(Instance: TGraphicObject);
begin
  FListWrappers.Items[Instance.Index].Drop;
end;

procedure TBlackSharkRenderer.SetVisibleInstance(AWrapper: TRendererWrapperGraphicObject; AValue: boolean);
var
  key: double;
begin
  if (AWrapper.IsVisible = AValue) then
    exit;

  if AValue then
  begin
    AWrapper.FAvlNode := FListGIinFrustum[AWrapper.GraphicObject.DrawAsTransparent].Add(AWrapper.FKeyForSort.Key, AWrapper);
    AWrapper.FVisibilityHolder := FVisibleGI.PushToEnd(AWrapper);
  end else
  begin
    FListGIinFrustum[AWrapper.GraphicObject.DrawAsTransparent].Select(AWrapper.FAvlNode, key);
    AWrapper.FAvlNode := nil;
    FListGIinFrustum[AWrapper.GraphicObject.DrawAsTransparent].Delete(key, AWrapper);
    FVisibleGI.Remove(AWrapper.FVisibilityHolder);
  end;
end;

procedure TBlackSharkRenderer.StrictHitTest(const AData: TGraphicObject);
var
  wrapper: TRendererWrapperGraphicObject;
  d: BSFloat;
{$ifdef PRF_ON}
  tcounter: uint64;
{$endif}
begin
  {$ifdef PRF_ON}
  tcounter := TBTimer.CurrentTime.Counter;
  {$endif}
  inc(FLastCountSelectedByTree);
  if FExactMesureDistanceToBB then
    { more exact }
    d := PlaneMaxDistanceToBB(FFrustum.Frustum.P[TBoxPlanes.bpNear], @AData.BoundingBox)
  else
    d := PlaneDotProduct(FFrustum.Frustum.P[TBoxPlanes.bpNear], TVec3f(AData.BoundingBox.Middle));

  // update ProdStackModelMatrix and LastMVP
  wrapper := FListWrappers.Items[AData.Index];
  UpdateInstanceLastMVP(wrapper);
  wrapper.DistanceToScreen := d;
  if wrapper.IsVisible then
  begin
    UpdatePosInAvlTree(wrapper);
    // remove from FVisibleGI container; needed to detect hidden objects
    FVisibleGI.Remove(wrapper.FVisibilityHolder);
  end else
  begin
    // new visible unit
    if not AData.Hidden then
      SetVisibleInstance(wrapper, true);
  end;

  {$ifdef PRF_ON}
  SendMetric('TBlackSharkRenderer.StrictHitTest', TBTimer.CurrentTime.Counter - tcounter);
  {$endif}
end;

procedure TBlackSharkRenderer.UnlinkSceneEvents;
begin
  ObsrvInstanceTransform := nil;
  ObsrvInstanceCreate := nil;
  ObsrvInstanceDelete := nil;
  ObsrvInstanceSceneSpaceTreeClientChanged := nil;

  ObsrvObjectChangeOrderDraw := nil;
  ObsrvObjectIncStencilUse := nil;
  ObsrvObjectDecStencilUse := nil;
end;

procedure TBlackSharkRenderer.UpdateAllLastMVP;
var
  bucket: THashTableGraphicObjects.TBucket;
begin
  if Assigned(FScene) then
  begin
    if FScene.GraphicObjects.GetFirst(bucket) then
    repeat
      UpdateInstanceLastMVP(FListWrappers.Items[bucket.Value.Index]);
    until not FScene.GraphicObjects.GetNext(bucket);
  end;
end;

procedure TBlackSharkRenderer.UpdateInstanceLastMVP(AInstance: TRendererWrapperGraphicObject);
begin
  if AInstance.GraphicObject.OrthogonalProjection then
    AInstance.FLastMVP := AInstance.GraphicObject.ProdStackModelMatrix * FFrustum.LastOrthoViewProjMat
  else
    AInstance.FLastMVP := AInstance.GraphicObject.ProdStackModelMatrix * FFrustum.LastViewProjMat;
end;

procedure TBlackSharkRenderer.UpdatePosInAvlTree(AWrapper: TRendererWrapperGraphicObject);
var
  key: double;
begin
  FListGIinFrustum[AWrapper.GraphicObject.DrawAsTransparent].Select(AWrapper.FAvlNode, key);
  if key <> AWrapper.FKeyForSort.Key then
  begin
    FListGIinFrustum[AWrapper.GraphicObject.DrawAsTransparent].Delete(key, AWrapper);
    AWrapper.FAvlNode := FListGIinFrustum[AWrapper.GraphicObject.DrawAsTransparent].Add(AWrapper.FKeyForSort.Key, AWrapper);
  end;
end;

function TBlackSharkRenderer.CalculateMVP(const AInstance: TGraphicObject): TMatrix4f;
begin
  if AInstance.OrthogonalProjection then
    Result := AInstance.ProdStackModelMatrix * FFrustum.LastOrthoViewProjMat
  else
    Result := AInstance.ProdStackModelMatrix * FFrustum.LastViewProjMat;
end;

function TBlackSharkRenderer.Intersects(Instance: TGraphicObject; const ScreenRect: TRectBSf; Exact: boolean): boolean;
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
        Instance.Mesh.FBoundingBox.Named[APROPRIATE_BB_POINTS[p, 0]],
        Instance.Mesh.FBoundingBox.Named[APROPRIATE_BB_POINTS[p, 1]],
        Instance.Mesh.FBoundingBox.Named[APROPRIATE_BB_POINTS[p, 2]]));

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


  Indexes := Instance.Mesh.Indexes;
  if Result and Exact and (Indexes.Count > 2) then
  begin
    Result := false;
    k := 0;
    case Instance.Mesh.DrawingPrimitive of

      GL_TRIANGLES:
      while k < Indexes.Count - 2 do
      begin
        tri.A := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Mesh.ReadPoint(Indexes.Items[k]));
        tri.B := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Mesh.ReadPoint(Indexes.Items[k+1]));
        tri.C := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Mesh.ReadPoint(Indexes.Items[k+2]));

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
        tri.C := ScenePositionToScreenf(Instance.ProdStackModelMatrix * Instance.Mesh.ReadPoint(Indexes.Items[k]));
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
        tri.A := ScenePositionToScreenf(Instance.ProdStackModelMatrix*Instance.Mesh.ReadPoint(Indexes.Items[0]));
        tri.B := ScenePositionToScreenf(Instance.ProdStackModelMatrix*Instance.Mesh.ReadPoint(Indexes.Items[1]));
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
          tri.C := ScenePositionToScreenf(Instance.ProdStackModelMatrix*Instance.Mesh.ReadPoint(Indexes.Items[k]));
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

function TBlackSharkRenderer.IsInstanceDrag(Instance: TGraphicObject): boolean;
begin
  Result := FListWrappers.Items[Instance.Index].IsDrag;
end;

function TBlackSharkRenderer.IsInstanceSelected(Instance: TGraphicObject): boolean;
begin
  Result := FListWrappers.Items[Instance.Index].IsSelected;
end;

function TBlackSharkRenderer.IsInstanceVisible(Instance: TGraphicObject): boolean;
begin
  Result := FListWrappers.Items[Instance.Index].IsVisible;
end;

procedure TBlackSharkRenderer.DrawAllInstances;
var
  it: TArray<TRendererWrapperGraphicObject>;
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

procedure TBlackSharkRenderer.DrawInstance(AWrapper: TRendererWrapperGraphicObject);
begin
  if (AWrapper.GraphicObject.Mesh = nil) or not Assigned(AWrapper.GraphicObject.Draw)
  	or (AWrapper.GraphicObject.Mesh.Indexes.Count = 0) or (AWrapper.GraphicObject.Shader = nil)
      then
    	  exit;

  if not Assigned(AWrapper.VisibilityHolder) then
    AWrapper.FVisibilityHolder := FVisibleGI.PushToEnd(AWrapper);

  { doesn't draw a transparent object }
  //if (Instance.Instance.Owner.Opacity = 0) then
  //  exit;

  if LastDrawGI <> AWrapper.GraphicObject then
  begin
    LastDrawGI := AWrapper.GraphicObject;
    {$ifndef ultibo}
    if SupportsVAO then
      glBindVertexArray(GL_NONE);
    {$endif}

    BSShaderManager.UseShader(LastDrawGI.Shader, not SupportsVAO or not LastDrawGI.StaticObject);
    if LastCullFaceOption <> LastDrawGI.DrawSides then
    begin
      LastCullFaceOption := LastDrawGI.DrawSides;
      case LastDrawGI.DrawSides of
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

  end;

  LastDrawGI.BeforeDraw;
  LastDrawGI.Draw(AWrapper.LastMVP);
  LastDrawGI.AfterDraw;

  {$ifdef DEBUG_BS}
    CheckErrorGL('TBlackSharkRenderer.DrawInstance - Programm.UseProgram', TTypeCheckError.tcProgramm,
      LastDrawGI.Shader.ProgramID);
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

procedure TBlackSharkRenderer.DrawPassMSAA(Pass: PRenderPass);
var
  bm: TBlendMode;
begin
  bm := FBlendMode;
  SetBlendMode(TBlendMode.bmNone);
  glDisable(GL_DEPTH_TEST);
  DepthTestOn := false;
  Pass^.Shader.UseProgram(true);
  glUniform1fv(Pass^.RatioResolutions^.Location, 1, @BSConfig.VoxelSize);
  glVertexAttribPointer(
    Pass^.Position^.Location,     // attribute. No particular reason for 1, but must match the layout in the shader.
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
    APass.Position^.Location,     // attribute. No particular reason for 1, but must match the layout in the shader.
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
var
  wrapper: TRendererWrapperGraphicObject;
{$ifdef PRF_ON}
var
  tcounter: uint64;
{$endif}
begin
  {$ifdef PRF_ON}
  tcounter := TBTimer.CurrentTime.Counter;
  {$endif}
  //if Drawing then
  //  raise Exception.Create('Call OnChangeFrustum and Draw simultaneously');

  { query all objects to hit into frustum; when generated event EnumListVisibleObjectsByOctTree or
    EnumSingleVisibleObjectsByOctTree, already visible objects remove from FVisibleGI }

  FLastCountSelectedByTree := 0;
  FScene.Select(Frustum.BB, FSelectorConsumer);

  { now remained only objects which not hit into Frustum and to have property Visible = true;
    set Visible = false }
  while FVisibleGI.Count > 0 do
  begin
    wrapper := FVisibleGI.ItemListFirst.Item;
    if wrapper.GraphicObject.SceneSpaceTreeClient then
    begin
      SetVisibleInstance(wrapper, false);
    end else
    begin
      UpdateInstanceLastMVP(wrapper);
      FVisibleGI.Remove(wrapper.FVisibilityHolder);
    end;
  end;

  FEventMoveFrustum.Send(Self);
  FEventAfterEventMoveFrustum.Send(Self);
  {$ifdef PRF_ON}
  SendMetric('TBlackSharkRenderer.OnChangeFrustum', TBTimer.CurrentTime.Counter - tcounter);
  {$endif}
end;

function TBlackSharkRenderer.ScenePositionToAbsolute2d(const Position: TVec3f): TVec2f;
var
  vp: TVec3f;
  d: BSFloat;
begin
  vp := PlanePointProjection(FFrustum.Frustum.P[TBoxPlanes.bpNear], Position, d);
  Result.x := vp.x*BSConfig.VoxelSizeInv;
  Result.y := vp.y*BSConfig.VoxelSizeInv;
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

function TBlackSharkRenderer.ScenePositionToScreenf(const AInstance: TGraphicObject): TVec2f;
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
  dir := VecNormalize(v - FFrustum.Position);
  vp := PlaneCrossProduct(FFrustum.Frustum.P[TBoxPlanes.bpNear], Frustum.Position, dir, b, d);
  if b then
  begin
    GetProjectionPoint(FFrustum.EdgeNearTopNormalize, FFrustum.FPoints[TPointsFrustum.pfRTN], d, vp);
    Result.x := (1.0 - d / FFrustum.NearPlaneWidth) * FWindowWidth;
    GetProjectionPoint(FFrustum.EdgeNearLeftNormalize, FFrustum.FPoints[TPointsFrustum.pfLTN], d, vp);
    Result.y := (d / FFrustum.NearPlaneHeight) * FWindowHeight;
  end else
  begin
    Result := vec2(0.0, 0.0);
  end;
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

{ TRendererWrapperGraphicObject }

function TRendererWrapperGraphicObject.BeginDrag: PDragInstanceData;
//var
//  prnt: TGraphicObject;
//  wrpp: TRendererWrapperGraphicObject;
begin
  if Assigned(FDragData) then
    exit(FDragData);
  if FGraphicObject.DragResolve then
  begin
    new(FDragData);
    FillChar(FDragData^, SizeOf(TDragInstanceData), 0);
    FDragData.Instance := Self;
    FDragData.BeginDragPos := FGraphicObject.Position;

    //FGraphicObject.Scene.InstanceBeginDrag(FGraphicObject., CheckDragParent);
    FGraphicObject.EventBeginDrag.Send(Self, false);
  end else
    raise Exception.Create('DragResolve disabled!');
  Result := FDragData;
end;

constructor TRendererWrapperGraphicObject.Create(AGraphicObject: TGraphicObject; ARenderer: TBlackSharkRenderer);
begin
  FGraphicObject := AGraphicObject;
  FRenderer := ARenderer;
  ObsrvShaderChanged := FGraphicObject.EventShaderChanged.CreateObserver(OnShaderChanged);
  UpdateMvpUniform;
end;

function TRendererWrapperGraphicObject.Drag(CheckDragParent: boolean): boolean;
begin
  Result := Assigned(FGraphicObject.EventDrag);
  if Result then
    FGraphicObject.EventDrag.Send(Self, CheckDragParent);
end;

function TRendererWrapperGraphicObject.Drop: boolean;
begin
  if Assigned(FDragData) then
  begin
    dispose(FDragData);
    FDragData := nil;
  end;
  Result := Assigned(FGraphicObject.EventDrop);
  if Result then
    FGraphicObject.EventDrop.Send(Self, false);
end;

function TRendererWrapperGraphicObject.DropChildren(AInstance: TGraphicObject): boolean;
begin
  Result := Assigned(FGraphicObject.EventDropChildren);
  if Result then
    FGraphicObject.EventDropChildren.Send(AInstance, false);
end;

function TRendererWrapperGraphicObject.GetDistanceToScreen: BSFloat;
begin
  Result := FKeyForSort.Distance;
end;

function TRendererWrapperGraphicObject.GetIsDrag: boolean;
begin
  Result := Assigned(FDragData);
end;

function TRendererWrapperGraphicObject.GetIsSelected: boolean;
begin
  Result := Assigned(FSelectionHoler);
end;

function TRendererWrapperGraphicObject.GetIsVisible: boolean;
begin
  Result := Assigned(FAvlNode);
end;

procedure TRendererWrapperGraphicObject.OnShaderChanged(const AData: BData);
begin
  UpdateMvpUniform;
end;

procedure TRendererWrapperGraphicObject.SetDistanceToScreen(const Value: BSFloat);
begin
  FKeyForSort.Distance := Value;
end;

procedure TRendererWrapperGraphicObject.SetIsSelected(const Value: boolean);
begin
  FRenderer.SetSelectedInstance(FGraphicObject, Value);
end;

procedure TRendererWrapperGraphicObject.UpdateMvpUniform;
begin
  if Assigned(FGraphicObject.Shader) then
    FMVPUniform := FGraphicObject.Shader.Uniform['MVP']
  else
    FMVPUniform := nil;
end;

end.
