(* ::Package:: *)
(* Multi-lane waveform diagram for PulseSequence. *)
(* Produces a Graphics object with one horizontal lane per element, showing *)
(* pulse envelopes, readout windows, sync markers, and instantaneous operations. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[PulseSequencePlot]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layout constants                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$laneHeight   = 0.8;   (* vertical extent for pulse envelopes within a lane *)
$lanePadding  = 0.4;   (* gap between lanes *)
$laneSpacing  = $laneHeight + $lanePadding;  (* center-to-center distance *)

(* Colors *)
$syncColor        = RGBColor[0.85, 0.20, 0.20];
$readoutFill      = RGBColor[0.95, 0.65, 0.12];
$readoutEdge      = RGBColor[0.80, 0.50, 0.05];
$markerColor      = GrayLevel[0.35];
$baselineColor    = GrayLevel[0.75];
$delayColor       = GrayLevel[0.85];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  PulseSequencePlot — Main entry point                                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

PulseSequencePlot[seq_PulseSequence, opts___Rule] := Module[
  {ops, elements, nLanes, laneY, elemColor, placements, tMax, primitives,
   baselines, yMin, yMax},

  ops      = seq["Operations"];
  elements = seq["Elements"];
  nLanes   = Length[elements];

  (* Lane center y-coordinates: first element at top *)
  laneY = AssociationThread[elements ->
    Table[(nLanes - i) * $laneSpacing, {i, 1, nLanes}]];

  (* Per-element color via standard palette *)
  elemColor = AssociationThread[elements ->
    Table[ColorData[97, i], {i, 1, nLanes}]];

  (* Walk operations to build placement records *)
  {placements, tMax} = iWalkOpsForPlot[ops, elements];

  (* Draw lane baselines *)
  baselines = KeyValueMap[
    {Directive[$baselineColor, AbsoluteThickness[0.5]],
     Line[{{0, #2}, {tMax, #2}}]} &,
    laneY];

  (* Convert each placement to Graphics primitives *)
  primitives = iPlacementToPrimitives[#, laneY, elemColor] & /@ placements;

  (* Vertical extent *)
  yMin = Min[Values[laneY]] - $laneHeight/2 - 0.2;
  yMax = Max[Values[laneY]] + $laneHeight/2 + 0.2;

  Graphics[
    {baselines, primitives},
    Frame -> {{True, False}, {True, False}},
    FrameLabel -> {{"", None}, {"t (ns)", None}},
    FrameTicks -> {
      {Thread[{Values[laneY], Keys[laneY]}], None},
      {Automatic, None}},
    PlotRange -> {{-tMax * 0.03, tMax * 1.03}, {yMin, yMax}},
    ImageSize -> 700,
    AspectRatio -> Max[0.25, 0.22 * nLanes],
    BaseStyle -> {FontFamily -> "Helvetica", FontSize -> 10},
    opts
  ]
];

(* Convenience: auto-wrap a bare Pulse in a single-element PulseSequence *)
PulseSequencePlot[p_Pulse, opts___Rule] :=
  PulseSequencePlot[
    PulseSequence[{Drive[p, "qubit"]}],
    opts];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Clock-walking: Fold over ops, emit placement records                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Returns {placementsList, tMax} *)
iWalkOpsForPlot[ops_List, elements_List] := Module[
  {initClocks, result, placements, tMax},

  initClocks = AssociationMap[0 &, elements];

  result = Reap[
    Fold[iPlotStep, initClocks, ops],
    "PlotPlacements"
  ];

  placements = If[result[[2]] === {}, {}, result[[2, 1]]];
  tMax = Max[Values[result[[1]]], 1];  (* final clocks *)

  {placements, tMax}
];

(* ─── Drive (recognised pulse: Pulse or ScaledPulse) ─── *)
iPlotStep[clocks_, Drive[pulse:(_Pulse | _ScaledPulse), elem_String, durOverride___]] :=
  Module[{dur, t0, samples, ampLabel},
    dur = If[{durOverride} =!= {} && NumericQ[First[{durOverride}]],
      First[{durOverride}],
      pulse["Duration"]];
    t0 = clocks[elem];
    samples = pulse["Samples"];
    ampLabel = If[Head[pulse] === ScaledPulse, pulse["Amplitude"], None];
    Sow[<|"Type" -> "Drive", "Element" -> elem,
          "Start" -> t0, "Duration" -> dur, "Samples" -> samples,
          "PulseName" -> pulse["Name"], "Amplitude" -> ampLabel|>,
      "PlotPlacements"];
    <|clocks, elem -> t0 + dur|>
  ];

(* ─── Drive fallback (unknown pulse-like input — produce a flat sample block) ─── *)
iPlotStep[clocks_, Drive[_, elem_String, durOverride___]] :=
  Module[{dur, t0},
    dur = If[{durOverride} =!= {} && NumericQ[First[{durOverride}]],
      First[{durOverride}], 20];
    t0 = clocks[elem];
    Sow[<|"Type" -> "Drive", "Element" -> elem,
          "Start" -> t0, "Duration" -> dur,
          "Samples" -> ConstantArray[0.5, Round[dur]],
          "PulseName" -> None, "Amplitude" -> None|>,
      "PlotPlacements"];
    <|clocks, elem -> t0 + dur|>
  ];

(* ─── Readout with pulse ─── *)
iPlotStep[clocks_, Readout[pulse_ /; MatchQ[pulse, _Pulse | _ScaledPulse],
    elem_String, dur___]] := Module[
  {rdur, t0, samples},
  rdur = If[{dur} =!= {} && NumericQ[First[{dur}]],
    First[{dur}], pulse["Duration"]];
  t0 = clocks[elem];
  samples = pulse["Samples"];
  Sow[<|"Type" -> "Readout", "Element" -> elem,
        "Start" -> t0, "Duration" -> rdur, "Samples" -> samples|>,
    "PlotPlacements"];
  <|clocks, elem -> t0 + rdur|>
];

(* ─── Readout bare (no pulse) ─── *)
iPlotStep[clocks_, Readout[elem_String, dur___]] := Module[
  {rdur, t0},
  rdur = If[{dur} =!= {} && NumericQ[First[{dur}]], First[{dur}], 200];
  t0 = clocks[elem];
  Sow[<|"Type" -> "Readout", "Element" -> elem,
        "Start" -> t0, "Duration" -> rdur, "Samples" -> None|>,
    "PlotPlacements"];
  <|clocks, elem -> t0 + rdur|>
];

(* ─── Delay (global) ─── *)
iPlotStep[clocks_, Delay[dt_?NumericQ]] := Module[{t0Max},
  t0Max = Max[Values[clocks]];
  Sow[<|"Type" -> "Delay", "Element" -> All,
        "Start" -> t0Max, "Duration" -> dt|>,
    "PlotPlacements"];
  AssociationMap[clocks[#] + dt &, Keys[clocks]]
];

(* ─── Delay (per-element) ─── *)
iPlotStep[clocks_, Delay[dt_?NumericQ, elem_String]] := Module[{t0},
  t0 = clocks[elem];
  Sow[<|"Type" -> "Delay", "Element" -> elem,
        "Start" -> t0, "Duration" -> dt|>,
    "PlotPlacements"];
  <|clocks, elem -> t0 + dt|>
];

(* ─── Sync ─── *)
iPlotStep[clocks_, Sync[elems__String]] := Module[{syncElems, tSync},
  syncElems = {elems};
  tSync = Max[clocks[#] & /@ syncElems];
  Sow[<|"Type" -> "Sync", "Elements" -> syncElems,
        "Time" -> tSync|>,
    "PlotPlacements"];
  <|clocks, AssociationThread[syncElems -> tSync]|>
];

(* ─── FrameRotation ─── *)
iPlotStep[clocks_, FrameRotation[elem_String, angle_]] := (
  Sow[<|"Type" -> "FrameRotation", "Element" -> elem,
        "Time" -> clocks[elem], "Angle" -> angle|>,
    "PlotPlacements"];
  clocks  (* instantaneous — no clock advance *)
);

(* ─── SetFrequency ─── *)
iPlotStep[clocks_, SetFrequency[elem_String, freq_]] := (
  Sow[<|"Type" -> "SetFrequency", "Element" -> elem,
        "Time" -> clocks[elem], "Frequency" -> freq|>,
    "PlotPlacements"];
  clocks
);

(* ─── Fallback: unknown op ─── *)
iPlotStep[clocks_, _] := clocks;

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Placement → Graphics primitives                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iPlacementToPrimitives[p_Association, laneY_, elemColor_] :=
  Switch[p["Type"],
    "Drive",         iDrawDrive[p, laneY, elemColor],
    "Readout",       iDrawReadout[p, laneY],
    "Delay",         iDrawDelay[p, laneY],
    "Sync",          iDrawSync[p, laneY],
    "FrameRotation", iDrawFrameRotation[p, laneY],
    "SetFrequency",  iDrawSetFrequency[p, laneY],
    _,               {}
  ];

(* ─── Drive: filled waveform envelope + labels ─── *)
iDrawDrive[p_, laneY_, elemColor_] := Module[
  {elem, t0, dur, samples, yBase, color, nPts, displayPts, ts, ys,
   envLine, fillPoly, labels, pName, ampVal, labelParts},

  elem    = p["Element"];
  t0      = p["Start"];
  dur     = p["Duration"];
  samples = p["Samples"];
  yBase   = laneY[elem];
  color   = elemColor[elem];

  (* Resample to match duration *)
  nPts = Round[dur];
  If[Length[samples] != nPts && nPts > 0,
    samples = iLinearResample[samples, Length[samples], nPts]];

  (* Upsample short pulses for display smoothness:
     pulses < 20 ns get 4× points so Gaussians look like curves *)
  displayPts = Length[samples];
  If[displayPts > 0 && displayPts < 20,
    samples = iLinearResample[samples, displayPts, displayPts * 4];
    ts = Table[t0 + dur * i / (Length[samples] - 1), {i, 0, Length[samples] - 1}],
    (* Normal: 1 point per ns *)
    ts = Table[t0 + i, {i, 0, Length[samples] - 1}]
  ];
  ys = yBase + $laneHeight * 0.45 * samples;

  envLine  = Line[Transpose[{ts, ys}]];
  fillPoly = Polygon[Join[
    Transpose[{ts, ys}],
    {{Last[ts], yBase}, {First[ts], yBase}}
  ]];

  (* Build label: pulse name + amplitude annotation *)
  pName  = Lookup[p, "PulseName", None];
  ampVal = Lookup[p, "Amplitude", None];
  labelParts = {};
  If[pName =!= None && StringQ[pName], AppendTo[labelParts, pName]];
  If[ampVal =!= None && NumericQ[ampVal],
    AppendTo[labelParts, "a=" <> ToString[NumberForm[N[ampVal], 2]]]];
  labels = If[labelParts =!= {},
    {Text[Style[StringRiffle[labelParts, "  "], FontSize -> 7,
        FontColor -> Darker[color, 0.3]],
      {t0 + dur/2, yBase + $laneHeight * 0.48}, {0, -1}]},
    {}];

  {Directive[color, Opacity[0.25]], fillPoly,
   Directive[color, AbsoluteThickness[1.5], Opacity[1]], envLine,
   labels}
];

(* ─── Readout: filled waveform envelope (same style as Drive) + label ─── *)
iDrawReadout[p_, laneY_] := Module[
  {elem, t0, dur, yBase, samples, nPts, ts, ys, envLine, fillPoly, label},

  elem  = p["Element"];
  t0    = p["Start"];
  dur   = p["Duration"];
  yBase = laneY[elem];

  (* Use provided samples, or constant 0.4 for bare readout *)
  samples = If[p["Samples"] =!= None, p["Samples"],
    ConstantArray[0.4, Max[Round[dur], 1]]];

  nPts = Round[dur];
  If[Length[samples] != nPts && nPts > 0,
    samples = iLinearResample[samples, Length[samples], nPts]];

  ts = Table[t0 + i, {i, 0, Length[samples] - 1}];
  ys = yBase + $laneHeight * 0.45 * samples;

  envLine  = Line[Transpose[{ts, ys}]];
  fillPoly = Polygon[Join[
    Transpose[{ts, ys}],
    {{Last[ts], yBase}, {First[ts], yBase}}
  ]];

  label = {$readoutEdge,
    Text[Style["Readout", FontSize -> 8, FontColor -> $readoutEdge],
      {t0 + dur/2, yBase + $laneHeight * 0.5}, {0, -1}]};

  {Directive[$readoutFill, Opacity[0.25]], fillPoly,
   Directive[$readoutEdge, AbsoluteThickness[1.5], Opacity[1]], envLine,
   label}
];

(* ─── Delay: light dashed region ─── *)
iDrawDelay[p_, laneY_] := Module[
  {elem, t0, dur, targets, yBase},

  elem = p["Element"];
  t0   = p["Start"];
  dur  = p["Duration"];

  targets = If[elem === All, Keys[laneY], {elem}];

  Table[
    yBase = laneY[e];
    {Directive[$delayColor, Opacity[0.3]],
     Rectangle[{t0, yBase - $laneHeight * 0.3},
               {t0 + dur, yBase + $laneHeight * 0.3}],
     Directive[GrayLevel[0.6], Dashed, AbsoluteThickness[0.5]],
     Line[{{t0, yBase}, {t0 + dur, yBase}}]},
    {e, targets}
  ]
];

(* ─── Sync: vertical dashed line connecting lanes ─── *)
iDrawSync[p_, laneY_] := Module[
  {elems, tSync, ys, yMin, yMax},

  elems = p["Elements"];
  tSync = p["Time"];
  ys    = laneY[#] & /@ elems;
  yMin  = Min[ys] - $laneHeight * 0.35;
  yMax  = Max[ys] + $laneHeight * 0.35;

  {Directive[$syncColor, Dashed, AbsoluteThickness[1]],
   Line[{{tSync, yMin}, {tSync, yMax}}],
   $syncColor,
   Text[Style["\[UpArrow]", FontSize -> 7, FontColor -> $syncColor],
     {tSync, yMin}, {0, 1}],
   Text[Style["Sync", FontSize -> 7, FontColor -> $syncColor],
     {tSync, yMin}, {-1.3, 1}]}
];

(* ─── FrameRotation: marker with angle ─── *)
iDrawFrameRotation[p_, laneY_] := Module[
  {elem, t, angle, yBase, label},

  elem  = p["Element"];
  t     = p["Time"];
  angle = p["Angle"];
  yBase = laneY[elem];

  label = If[angle === Pi, "\[Pi]",
    If[angle === Pi/2, "\[Pi]/2",
    If[angle === -Pi/2, "-\[Pi]/2",
      ToString[NumberForm[N[angle], 3]]]]];

  {Directive[$markerColor, AbsoluteThickness[1.5]],
   Line[{{t, yBase - $laneHeight * 0.3}, {t, yBase + $laneHeight * 0.3}}],
   $markerColor,
   Text[Style[Row[{Subscript["V", "Z"], "(" <> label <> ")"}], FontSize -> 7, FontColor -> $markerColor],
     {t, yBase + $laneHeight * 0.35}, {0, -1}]}
];

(* ─── SetFrequency: marker with frequency ─── *)
iDrawSetFrequency[p_, laneY_] := Module[
  {elem, t, freq, yBase},

  elem = p["Element"];
  t    = p["Time"];
  freq = p["Frequency"];
  yBase = laneY[elem];

  {Directive[RGBColor[0.2, 0.5, 0.2], AbsoluteThickness[1.5]],
   Line[{{t, yBase - $laneHeight * 0.3}, {t, yBase + $laneHeight * 0.3}}],
   RGBColor[0.2, 0.5, 0.2],
   Text[Style["f=" <> ToString[NumberForm[N[freq], 4]], FontSize -> 7,
     FontColor -> RGBColor[0.2, 0.5, 0.2]],
     {t, yBase - $laneHeight * 0.38}, {0, 1}]}
];

(* Linear resampling delegated to WolframQuantumComputation`TransmonLab`FormatUtils`iLinearResample *)

