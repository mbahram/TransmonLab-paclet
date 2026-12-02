(* ::Package:: *)
(* Inert pulse sequence specification. *)
(* Pure data structure: stores operations without evaluating them. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[PulseSequence]
PackageExport[Drive]
PackageExport[Delay]
PackageExport[Sync]
PackageExport[Readout]
PackageExport[SetFrequency]
PackageExport[FrameRotation]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Operation heads — inert markers for sequence operations                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* These are inert — they store data but do NOT evaluate.
   The BuildTimeline engine walks these to build envelopes. *)

(*
  Drive[pulse, element]              — play pulse on element
  Drive[pulse, element, duration]    — play with duration override
  Drive[ScaledPulse[p, a], element]  — play with amplitude scaling
  Delay[dt]                          — global delay (all elements)
  Delay[dt, element]                 — element-specific delay
  Sync[elem1, elem2, ...]           — align element clocks to max
  Readout[element, duration]         — measurement acquisition window
  Readout[pulse, element, duration]  — measurement with explicit pulse
  SetFrequency[element, freq]        — update IF frequency mid-sequence
  FrameRotation[element, angle]      — phase rotation on element
*)

(* Operation heads are inert data containers.
   No HoldRest needed — arguments are string literals and
   already-constructed Pulse objects, not expressions to protect. *)


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  PulseSequence constructor                                                 *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* List form: PulseSequence[{op1, op2, ...}] — unwrap and delegate *)
PulseSequence[ops_List] /;
  AllTrue[ops, MatchQ[#, _Drive | _Delay | _Sync | _Readout | _SetFrequency | _FrameRotation] &] :=
  PulseSequence[Sequence @@ ops];

(* Main form: PulseSequence[op1, op2, op3, ...] *)
(* Guard: only match valid operation heads, NOT Associations (result form)
   or pattern expressions (which appear during SubValues definition). *)
PulseSequence[ops__] /;
  AllTrue[{ops}, MatchQ[#, _Drive | _Delay | _Sync | _Readout | _SetFrequency | _FrameRotation] &] := Module[
  {opsList, elements},

  opsList = {ops};

  (* Auto-detect element names from operations *)
  elements = DeleteDuplicates @ Flatten @ Join[
    Cases[opsList,
      (Drive[_, elem_String, ___] | Delay[_, elem_String] |
       Readout[elem_String, ___] | Readout[_, elem_String, ___] |
       SetFrequency[elem_String, _] | FrameRotation[elem_String, _]) :> elem,
      {1}
    ],
    Cases[opsList, Sync[elems__String] :> {elems}, {1}]
  ];

  PulseSequence[<|
    "Operations" -> opsList,
    "Elements"   -> elements
  |>]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property access                                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

PulseSequence[data_Association]["Operations"] := data["Operations"];
PulseSequence[data_Association]["Elements"] := data["Elements"];

(* Count operations by type *)
PulseSequence[data_Association]["OperationCount"] := Length[data["Operations"]];

PulseSequence[data_Association]["DriveCount"] :=
  Count[data["Operations"], _Drive];

PulseSequence[data_Association]["ReadoutCount"] :=
  Count[data["Operations"], _Readout];

(* Human-readable summary *)
PulseSequence[data_Association]["Summary"] :=
  With[{counts = Counts[Head /@ data["Operations"]]},
    StringRiffle[
      KeyValueMap[ToString[#1] <> "\[Times]" <> ToString[#2] &, counts],
      " \[RightArrow] "
    ]
  ];

(* Estimated total duration in ns — rough estimate from operations *)
PulseSequence[data_Association]["EstimatedDuration"] :=
  Total[iOpDuration /@ data["Operations"]];

(* Duration contributed by each operation type *)
iOpDuration[Drive[p_Pulse, __]] := p["Duration"];
iOpDuration[Drive[sp_ScaledPulse, __]] := sp["Duration"];
iOpDuration[Delay[dt_, ___]] := dt;
iOpDuration[Readout[_String, dur_?NumericQ, ___]] := dur;
iOpDuration[Readout[_, _String, dur_?NumericQ, ___]] := dur;
iOpDuration[Readout[_String, ___]] := 200;  (* default readout duration *)
iOpDuration[_] := 0;

(* All available property names *)
PulseSequence[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[
    {"Operations", "Elements", "Envelope", "OperationCount", "DriveCount",
     "ReadoutCount", "Summary", "EstimatedDuration", "Plot", "Properties", "PropertyGuide"}];

(* Property guide — Dataset with type and description for each property *)
PulseSequence[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuidePulseSequence[]];

iPropertyGuidePulseSequence[] := {
  <|"Property" -> "Operations", "Type" -> "List[Drive|Delay|Sync|...]",
    "Description" -> "Ordered list of sequence operations (Drive, Delay, Sync, Readout, SetFrequency, FrameRotation)"|>,
  <|"Property" -> "Elements", "Type" -> "List[String]",
    "Description" -> "Auto-detected element names (e.g. {\"Qubit\", \"Resonator\"})"|>,
  <|"Property" -> "OperationCount", "Type" -> "Integer",
    "Description" -> "Total number of operations in the sequence (dimensionless)"|>,
  <|"Property" -> "DriveCount", "Type" -> "Integer",
    "Description" -> "Number of Drive operations (dimensionless)"|>,
  <|"Property" -> "ReadoutCount", "Type" -> "Integer",
    "Description" -> "Number of Readout operations (dimensionless)"|>,
  <|"Property" -> "Summary", "Type" -> "String",
    "Description" -> "Human-readable operation count summary (e.g. \"Drive\[Times]2 \[RightArrow] Delay\[Times]1\")"|>,
  <|"Property" -> "EstimatedDuration", "Type" -> "Real",
    "Description" -> "Rough total duration estimate from operations (ns)"|>,
  <|"Property" -> "Envelope", "Type" -> "InterpolatingFunction | Association",
    "Description" -> "seq[\"Envelope\"] → <|elem → InterpolatingFunction, ...|> for all elements; seq[\"Envelope\", elem] → single InterpolatingFunction"|>,
  <|"Property" -> "Plot", "Type" -> "Graphics",
    "Description" -> "Multi-lane waveform diagram via PulseSequencePlot. Accepts Graphics options: seq[\"Plot\", ImageSize -> 600]"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Plot — multi-lane waveform diagram via PulseSequencePlot                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

PulseSequence[data_Association]["Plot"] :=
  PulseSequencePlot[PulseSequence[data]];

PulseSequence[data_Association]["Plot", opts__Rule] :=
  PulseSequencePlot[PulseSequence[data], opts];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Envelope accessor — returns InterpolatingFunction via 1 ns uniform sampling *)
(*  seq["Envelope", "Qubit"][t] — single element, native Plot/NIntegrate/etc. *)
(*  seq["Envelope"] — Association of InterpolatingFunctions for all elements   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Walk operations, track per-element clocks, record pulse placements.
   Returns Association["elem" -> { <|"Start"->t, "Pulse"->p, ...|>, ... }] *)
iBuildPulsePlacements[ops_List, elements_List] := Module[
  {initClocks, reapResult, rawPlacements, allPlacements, grouped},
  initClocks = AssociationMap[0 &, elements];
  reapResult = Reap[
    Fold[iPlacementStep, initClocks, ops],
    "Placements"
  ];
  rawPlacements = reapResult[[2, 1]];
  allPlacements = Flatten[rawPlacements, 1];
  grouped = GroupBy[allPlacements, Key["Elem"]];
  (* Ensure all elements present, strip the routing "Elem" key *)
  AssociationMap[
    Map[KeyDrop["Elem"]] @ Lookup[grouped, #, {}] &,
    elements
  ]
];

(* ─── Pattern-matched step functions for Fold ─── *)

(* Drive: record pulse placement *)
iPlacementStep[clocks_, Drive[pulse_, elem_String, durOverride___]] :=
  Module[{pNativeDur, pulseDur},
    pNativeDur = If[MatchQ[pulse, _Pulse | _ScaledPulse], pulse["Duration"], 20];
    pulseDur = If[{durOverride} =!= {} && NumericQ[First[{durOverride}]],
      Round[First[{durOverride}]], Round[pNativeDur]];
    If[KeyExistsQ[clocks, elem],
      Sow[<|"Elem" -> elem, "Start" -> clocks[elem],
        "Pulse" -> pulse, "PulseDuration" -> pNativeDur,
        "TimelineDuration" -> pulseDur|>, "Placements"];
      <|clocks, elem -> clocks[elem] + pulseDur|>,
      clocks
    ]
  ];

(* Delay: global or element-specific *)
iPlacementStep[clocks_, Delay[dt_, elem_String]] :=
  If[KeyExistsQ[clocks, elem], <|clocks, elem -> clocks[elem] + dt|>, clocks];

iPlacementStep[clocks_, Delay[dt_]] :=
  Map[# + dt &, clocks];

(* Sync: align clocks to maximum *)
iPlacementStep[clocks_, Sync[elems__String]] :=
  Module[{validElems, maxClock},
    validElems = Intersection[{elems}, Keys[clocks]];
    If[Length[validElems] == 0, Return[clocks]];
    maxClock = Max[Lookup[clocks, validElems]];
    Merge[{clocks, AssociationMap[maxClock &, validElems]}, Last]
  ];

(* Readout with explicit pulse *)
iPlacementStep[clocks_, Readout[pulse_ /; MatchQ[pulse, _Pulse | _ScaledPulse], elem_String, dur___]] :=
  Module[{readDur},
    readDur = If[{dur} =!= {} && NumericQ[First[{dur}]], First[{dur}], pulse["Duration"]];
    If[KeyExistsQ[clocks, elem],
      Sow[<|"Elem" -> elem, "Start" -> clocks[elem],
        "Pulse" -> pulse, "PulseDuration" -> readDur,
        "TimelineDuration" -> Round[readDur]|>, "Placements"];
      <|clocks, elem -> clocks[elem] + Round[readDur]|>,
      clocks
    ]
  ];

(* Readout without pulse — constant 0.4 envelope *)
iPlacementStep[clocks_, Readout[elem_String, dur___]] :=
  Module[{readDur},
    readDur = If[{dur} =!= {} && NumericQ[First[{dur}]], First[{dur}], 200];
    If[KeyExistsQ[clocks, elem],
      Sow[<|"Elem" -> elem, "Start" -> clocks[elem],
        "Pulse" -> None, "PulseDuration" -> readDur,
        "TimelineDuration" -> Round[readDur]|>, "Placements"];
      <|clocks, elem -> clocks[elem] + Round[readDur]|>,
      clocks
    ]
  ];

(* Fallback: SetFrequency, FrameRotation, unknown — no placement *)
iPlacementStep[clocks_, _] := clocks;

(* Evaluate a single element's envelope at continuous time t (ns) *)
iSeqEvalElement[placements_List, t_?NumericQ] := Module[
  {active, placement, start, pulse, pDur, tDur, localT},

  (* Find the placement active at time t *)
  active = Select[placements, #["Start"] <= t < #["Start"] + #["TimelineDuration"] &];
  If[Length[active] == 0, Return[0.0]];

  placement = First[active];
  start = placement["Start"];
  pulse = placement["Pulse"];
  pDur = placement["PulseDuration"];
  tDur = placement["TimelineDuration"];
  localT = t - start;

  Which[
    (* No explicit pulse (bare Readout) → constant 0.4 *)
    pulse === None,
      0.4,
    (* Duration override: remap local time into pulse's native domain *)
    tDur != Round[pDur],
      pulse[localT * pDur / tDur],
    (* Normal: evaluate pulse at local time directly *)
    True,
      pulse[localT]
  ]
];

(* ─── Build InterpolatingFunction for one element from pre-computed placements ─── *)
(* Single-pass O(D+P): pre-sort placements, fill sample array segment-by-segment. *)
iBuildEnvelopeFromPlacements[elemPlacements_List, seqDur_] := Module[
  {nSamples = Round[seqDur] + 1, vals, sorted, startIdx, endIdx,
   pulse, pDur, tDur, start},
  vals = ConstantArray[0., nSamples];
  sorted = SortBy[elemPlacements, Key["Start"]];
  Do[
    start = p["Start"];
    pulse = p["Pulse"];
    pDur  = p["PulseDuration"];
    tDur  = p["TimelineDuration"];
    startIdx = Max[Round[start] + 1, 1];
    endIdx   = Min[Round[start + tDur - 1] + 1, nSamples];
    (* Pre-resolve dispatch once per placement, then vectorized Span assignment *)
    Module[{evalF = Which[
      pulse === None,      (0.4 &),
      tDur != Round[pDur], (pulse[(# - 1 - start) * pDur / tDur] &),
      True,                (pulse[# - 1 - start] &)
    ]},
      vals[[startIdx ;; endIdx]] = evalF /@ Range[startIdx, endIdx];
    ],
    {p, sorted}
  ];
  Interpolation[
    Transpose[{Range[0, nSamples - 1], vals}],
    InterpolationOrder -> 1,
    "ExtrapolationHandler" -> {Function[0.], "WarningMessage" -> False}]
];

(* Single-element wrapper: builds placements internally, then keeps one element. *)
iBuildEnvelope[ops_List, elements_List, elem_String, seqDur_] :=
  iBuildEnvelopeFromPlacements[iBuildPulsePlacements[ops, elements][elem], seqDur];

(* seq["Envelope", "Qubit"] → InterpolatingFunction for one element *)
PulseSequence[data_Association]["Envelope", elem_String] /;
  MemberQ[data["Elements"], elem] :=
    iBuildEnvelope[data["Operations"], data["Elements"], elem,
      PulseSequence[data]["EstimatedDuration"]];

(* seq["Envelope"] → Association of InterpolatingFunctions for all elements.
   Calls iBuildPulsePlacements ONCE, then builds envelopes per element
   from the shared placements. *)
PulseSequence[data_Association]["Envelope"] :=
  Module[{dur, allPlacements},
    dur = PulseSequence[data]["EstimatedDuration"];
    allPlacements = iBuildPulsePlacements[data["Operations"], data["Elements"]];
    AssociationMap[
      iBuildEnvelopeFromPlacements[allPlacements[#], dur] &,
      data["Elements"]
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: pulse sequence — three stacked pulses along a timeline *)
$pulseSequenceIcon = Graphics[{
  (* Light blue rounded background — matches TransmonSystem *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Timeline axis *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[1],
  Line[{{0.10, 0.30}, {0.90, 0.30}}],
  (* Three sequential Gaussian pulses *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.5],
  Line[Table[{x, 0.30 + 0.35 Exp[-((x - 0.25)/0.06)^2]}, {x, 0.10, 0.40, 0.01}]],
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.5],
  Line[Table[{x, 0.30 + 0.45 Exp[-((x - 0.50)/0.06)^2]}, {x, 0.35, 0.65, 0.01}]],
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.5],
  Line[Table[{x, 0.30 + 0.30 Exp[-((x - 0.75)/0.06)^2]}, {x, 0.60, 0.90, 0.01}]],
  (* Small tick marks on timeline *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[0.8],
  Line[{{0.25, 0.26}, {0.25, 0.30}}],
  Line[{{0.50, 0.26}, {0.50, 0.30}}],
  Line[{{0.75, 0.26}, {0.75, 0.30}}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

PulseSequence /: MakeBoxes[ps : PulseSequence[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[PulseSequence,
    ps, $pulseSequenceIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"Elements: ", StringRiffle[data["Elements"], ", "]}]},
      {BoxForm`SummaryItem[{"Operations: ", ToString[Length[data["Operations"]]]}]}
    },
    (* Collapsed *)
    {
      {BoxForm`SummaryItem[{"Sequence: ", ps["Summary"]}]},
      {BoxForm`SummaryItem[{"Est. duration: ", ToString[ps["EstimatedDuration"]] <> " ns"}]}
    },
    StandardForm
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  FrameRotation — Summary display                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: circular arc arrow representing phase rotation *)
$frameRotationIcon = Graphics[{
  (* Light blue rounded background — matches all other icons *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Circular arc — phase rotation *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.8],
  Circle[{0.50, 0.50}, 0.28, {0.3, 5.2}],
  (* Arrowhead at arc tip *)
  RGBColor[0.30, 0.55, 0.90],
  Polygon[{
    {0.50 + 0.28 Cos[5.2], 0.50 + 0.28 Sin[5.2]},
    {0.50 + 0.36 Cos[5.0], 0.50 + 0.36 Sin[5.0]},
    {0.50 + 0.20 Cos[5.0], 0.50 + 0.20 Sin[5.0]}
  }],
  (* Small angle marker at center *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.2],
  Line[{{0.50, 0.50}, {0.50 + 0.15, 0.50}}],
  Circle[{0.50, 0.50}, 0.10, {0, Pi/2}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

FrameRotation /: MakeBoxes[obj : FrameRotation[elem_String, angle_], StandardForm] :=
  BoxForm`ArrangeSummaryBox[FrameRotation,
    obj, $frameRotationIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"Element: ", elem}],
       BoxForm`SummaryItem[{"Angle: ",
         If[NumericQ[angle], NumberForm[N@angle, 4], angle]}]}
    },
    (* Collapsed — empty, only two fields *)
    {},
    StandardForm
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Drive — Summary display                                                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: Gaussian pulse with a downward arrow — "play pulse onto element" *)
$driveIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Baseline *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[0.8],
  Line[{{0.10, 0.30}, {0.90, 0.30}}],
  (* Gaussian pulse envelope *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.8],
  Line[Table[{x, 0.30 + 0.40 Exp[-((x - 0.50)/0.12)^2]}, {x, 0.10, 0.90, 0.01}]],
  (* Downward arrow — "drive onto element" *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.5],
  Line[{{0.50, 0.90}, {0.50, 0.75}}],
  Polygon[{{0.50, 0.72}, {0.44, 0.78}, {0.56, 0.78}}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Drive /: MakeBoxes[obj : Drive[pulse_, elem_String, rest___], StandardForm] :=
  Module[{pulseName, durOverride, ampInfo, visibleFields, collapsedFields},
    pulseName = If[MatchQ[pulse, _Pulse | _ScaledPulse],
      pulse["Name"],
      ToString[Short[pulse]]
    ];

    durOverride = If[{rest} =!= {} && NumericQ[First[{rest}]],
      ToString[Round[First[{rest}]]] <> " ns",
      None
    ];

    ampInfo = If[Head[pulse] === ScaledPulse,
      pulse["Amplitude"],
      None
    ];

    visibleFields = {
      {BoxForm`SummaryItem[{"Pulse: ", pulseName}],
       BoxForm`SummaryItem[{"Element: ", elem}]}
    };

    collapsedFields = DeleteCases[{
      If[durOverride =!= None,
        {BoxForm`SummaryItem[{"Duration: ", durOverride}]},
        Nothing
      ],
      If[ampInfo =!= None,
        {BoxForm`SummaryItem[{"Amplitude: ",
          If[NumericQ[ampInfo], NumberForm[N@ampInfo, 4], ampInfo]}]},
        Nothing
      ]
    }, Nothing];

    BoxForm`ArrangeSummaryBox[Drive,
      obj, $driveIcon,
      visibleFields,
      collapsedFields,
      StandardForm
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Delay — Summary display                                                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: timeline gap with double-headed arrow — time delay *)
$delayIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Timeline with gap *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[1.2],
  Line[{{0.08, 0.50}, {0.30, 0.50}}],
  Line[{{0.70, 0.50}, {0.92, 0.50}}],
  (* Vertical bars at gap edges *)
  AbsoluteThickness[1.5],
  Line[{{0.30, 0.35}, {0.30, 0.65}}],
  Line[{{0.70, 0.35}, {0.70, 0.65}}],
  (* Gold double-headed arrow spanning the gap *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.2],
  Arrowheads[{-0.10, 0.10}],
  Arrow[{{0.33, 0.50}, {0.67, 0.50}}],
  (* Dots suggesting time passage *)
  RGBColor[0.30, 0.55, 0.90],
  Disk[{0.43, 0.50}, 0.015],
  Disk[{0.50, 0.50}, 0.015],
  Disk[{0.57, 0.50}, 0.015]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Delay /: MakeBoxes[obj : Delay[dt_, rest___], StandardForm] :=
  Module[{elemInfo, visibleFields},
    elemInfo = If[{rest} =!= {} && StringQ[First[{rest}]],
      First[{rest}],
      "All"
    ];

    visibleFields = {
      {BoxForm`SummaryItem[{"Duration: ", ToString[dt] <> " ns"}],
       BoxForm`SummaryItem[{"Element: ", elemInfo}]}
    };

    BoxForm`ArrangeSummaryBox[Delay,
      obj, $delayIcon,
      visibleFields,
      {},
      StandardForm
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Sync — Summary display                                                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: two timelines converging to a vertical alignment bar *)
$syncIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Two element timelines at different heights *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.2],
  Line[{{0.10, 0.65}, {0.55, 0.65}}],
  Line[{{0.10, 0.35}, {0.40, 0.35}}],
  (* Dashed lines extending to alignment point *)
  Dashing[{0.03, 0.02}], AbsoluteThickness[0.8],
  Line[{{0.40, 0.35}, {0.60, 0.35}}],
  (* Gold vertical alignment bar *)
  Dashing[{}],
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[2.0],
  Line[{{0.60, 0.25}, {0.60, 0.75}}],
  (* Post-sync aligned timelines *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.2],
  Line[{{0.60, 0.65}, {0.90, 0.65}}],
  Line[{{0.60, 0.35}, {0.90, 0.35}}],
  (* Dots at alignment intersections *)
  RGBColor[0.95, 0.65, 0.12],
  Disk[{0.60, 0.65}, 0.03],
  Disk[{0.60, 0.35}, 0.03]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Sync /: MakeBoxes[obj : Sync[elems__String], StandardForm] :=
  BoxForm`ArrangeSummaryBox[Sync,
    obj, $syncIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"Elements: ", StringRiffle[{elems}, ", "]}]}
    },
    (* Collapsed — empty *)
    {},
    StandardForm
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Readout — Summary display                                                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: flat-top readout trapezoid with measurement eye *)
$readoutIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Readout pulse — flat-top trapezoid *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.8],
  Line[{{0.10, 0.30}, {0.20, 0.70}, {0.80, 0.70}, {0.90, 0.30}}],
  (* Baseline *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[0.8],
  Line[{{0.08, 0.30}, {0.92, 0.30}}],
  (* Measurement "eye" — two arcs *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.5],
  BezierCurve[{{0.30, 0.82}, {0.50, 0.92}, {0.70, 0.82}}],
  BezierCurve[{{0.30, 0.82}, {0.50, 0.72}, {0.70, 0.82}}],
  (* Pupil dot *)
  RGBColor[0.30, 0.55, 0.90],
  Disk[{0.50, 0.82}, 0.03]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Readout /: MakeBoxes[obj : Readout[args__], StandardForm] :=
  Module[{argList, elem, dur, hasPulse, pulseName, visibleFields, collapsedFields},
    argList = {args};

    (* Parse: Readout[pulse, elem, dur] vs Readout[elem, dur] vs Readout[elem] *)
    If[MatchQ[argList[[1]], _Pulse | _ScaledPulse],
      hasPulse = True;
      (* argList[[1]] is a Pulse or ScaledPulse — both respond to ["Name"] *)
      pulseName = argList[[1]]["Name"];
      elem = If[Length[argList] >= 2, argList[[2]], "?"];
      dur  = If[Length[argList] >= 3, argList[[3]], 200];
      ,
      hasPulse = False;
      pulseName = None;
      elem = argList[[1]];
      dur  = If[Length[argList] >= 2, argList[[2]], 200];
    ];

    visibleFields = {
      {BoxForm`SummaryItem[{"Element: ", elem}],
       BoxForm`SummaryItem[{"Duration: ", ToString[dur] <> " ns"}]}
    };

    collapsedFields = If[hasPulse,
      {{BoxForm`SummaryItem[{"Pulse: ", pulseName}]}},
      {}
    ];

    BoxForm`ArrangeSummaryBox[Readout,
      obj, $readoutIcon,
      visibleFields,
      collapsedFields,
      StandardForm
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  SetFrequency — Summary display                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: sine wave with frequency change at midpoint *)
$setFrequencyIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Low-frequency sine (left half) *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.5],
  Line[Table[{x, 0.50 + 0.25 Sin[2 Pi x / 0.40]}, {x, 0.08, 0.48, 0.01}]],
  (* High-frequency sine (right half) *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.5],
  Line[Table[{x, 0.50 + 0.25 Sin[2 Pi x / 0.22]}, {x, 0.52, 0.92, 0.01}]],
  (* Gold transition marker *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.5],
  Dashing[{0.03, 0.02}],
  Line[{{0.50, 0.15}, {0.50, 0.85}}],
  (* Small gold arrow at transition *)
  Dashing[{}],
  RGBColor[0.95, 0.65, 0.12],
  Polygon[{{0.50, 0.88}, {0.45, 0.82}, {0.55, 0.82}}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

SetFrequency /: MakeBoxes[obj : SetFrequency[elem_String, freq_], StandardForm] :=
  BoxForm`ArrangeSummaryBox[SetFrequency,
    obj, $setFrequencyIcon,
    {
      {BoxForm`SummaryItem[{"Element: ", elem}],
       BoxForm`SummaryItem[{"Frequency: ",
         If[NumericQ[freq], iFormatFreq[freq], ToString[freq]]}]}
    },
    {},
    StandardForm
  ];


