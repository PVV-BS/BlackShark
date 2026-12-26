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

unit bs.profiler;

{$I BlackSharkCfg.inc}

interface

type
  TMetric = record
    Name: string;
    Count: uint32;
    AverageTime: uint32;
    function ToString: string;
  end;
  PMetric = ^TMetric;

procedure SendMetric(const AName: string; ATime: uint32);
function CountMetric: uint32;
function GetAllMetrics: TArray<PMetric>;

implementation

uses
    SysUtils
  , bs.collections
  , bs.log
  ;

var
  Metrics: THashTable<string, PMetric>;


procedure Init;
begin
  Metrics := THashTable<string, PMetric>.Create;
end;

procedure UnInit;
var
  bucket: THashTable<string, PMetric>.TBucket;
begin
  BSWriteMsg('Profiler', 'Name' + #$09 + 'Average time' + #$09 + 'Count');
  if Metrics.GetFirst(bucket) then
  repeat
    BSWriteMsg('Profiler', bucket.Value.ToString);
    dispose(bucket.Value);
  until not Metrics.GetNext(bucket);
  Metrics.Free;
end;

procedure SendMetric(const AName: string; ATime: uint32);
var
  m: PMetric;
begin
  if not Metrics.Find(AName, m) then
  begin
    new(m);
    FillChar(m^, SizeOf(TMetric), 0);
    m.Name := AName;
    m.AverageTime := ATime;
    Metrics.Items[AName] := m;
  end else
  if m.AverageTime > 0 then
  begin
    if ATime > 0 then
      m.AverageTime := (m.AverageTime + ATime) shr 1
  end else
    m.AverageTime := ATime;

  inc(m.Count);
end;

function CountMetric: uint32;
begin
  Result := Metrics.Count;
end;

function GetAllMetrics: TArray<PMetric>;
begin
  Result := Metrics.Values;
end;

{ TMetric }

function TMetric.ToString: string;
begin
  Result := Name + #$09 + IntToStr(AverageTime) + #$09 + IntToStr(Count);
end;

initialization
  Init;

finalization
  UnInit;


end.
