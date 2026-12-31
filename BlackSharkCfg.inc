{$define DEBUG_BS}

{$ifdef DEBUG_BS}
  {.$define PRF_ON}
{$endif}

{$ifdef ANDROID}
  {$define DBG_IO}
  {$define SingleWinOnly}
{$endif}

{$ifdef ultibo}
  {$define DBG_IO}
  {$define SingleWinOnly}
{$endif}

{$INLINE ON}

{$ifdef FPC}
  {$mode delphi}
  {.$FPUTYPE SSE}
{$else}
  {$if declared(FireMonkeyVersion)}
    {$define FMX}
  {$endif}
{$endif FPC}

{$ifdef LINUX}
  { undefine X for other Linux windowmanagers }
  {$define X}
  {$define UseCThreads}
{$endif LINUX}

{$ifdef FMX}
   { This definition is an attempt to adapt TBlackSharkViewPort for FMXLinux, but the adaptation is not complete yet }
   {$ifdef X}
     {$define FMXX}
   {$endif}
   {$ifdef ANDROID}
     {$define FMXX}
   {$endif}
{$endif}
