(* ::Package:: *)
(* Timeline engine: PulseSequence to envelopes. *)
(* Converts physicist-friendly sequence into envelope arrays for TransmonPhysics. *)
(* Output format: Association with "Envelopes", "Duration", "SweepFrames", etc. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[BuildTimeline]
PackageExport[Timeline]

BuildTimeline::sweepcount = "BuildTimeline supports 1 or 2 sweeps, but `1` were provided.";
BuildTimeline::badpulse = "Unrecognized pulse input `1`. Expected Pulse or ScaledPulse; substituting zero envelope.";
BuildTimeline::ampclip =
  "envelope sample reaches `1` on element `2`; clipped to [-1, 1]. \
The DAC range is [-1, 1], so any amplitude sweep with peak > 1 is non-linear \
above that point. Sweep over [0, 1] to keep the integrated rotation angle \
linear in the sweep variable.";

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  BuildTimeline — Main entry point                                          *)
(*  Canonical order: sys, seq, [sweep(s)], matching physicist workflow.        *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* No sweep *)
BuildTimeline[sys_TransmonSystem, seq_PulseSequence] :=
  Timeline[iBuildTimelineSingle[seq["Operations"], seq["Elements"], sys]];

(* Single sweep — normalize to list form *)
BuildTimeline[sys_TransmonSystem, seq_PulseSequence, sweep_Sweep] :=
  BuildTimeline[sys, seq, {sweep}];

(* Sweep list — handles 1D, 2D, nD *)
BuildTimeline[sys_TransmonSystem, seq_PulseSequence, sweeps : {__Sweep}] :=
  Switch[Length[sweeps],
    1, Timeline[iBuildTimelineSwept[seq, sys, sweeps[[1]]]],
    2, Timeline[iBuildTimeline2D[seq, sys, sweeps[[1]], sweeps[[2]]]],
    _, (Message[BuildTimeline::sweepcount, Length[sweeps]]; $Failed)
  ];

(* ─── Reversed-argument aliases: [seq, sys, ...] order ─── *)
BuildTimeline[seq_PulseSequence, sys_TransmonSystem] :=
  BuildTimeline[sys, seq];
BuildTimeline[seq_PulseSequence, sys_TransmonSystem, sweep_Sweep] :=
  BuildTimeline[sys, seq, sweep];
BuildTimeline[seq_PulseSequence, sys_TransmonSystem, sw1_Sweep, sw2_Sweep] :=
  BuildTimeline[sys, seq, {sw1, sw2}];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Timeline — Property access                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Direct key access *)
Timeline[data_Association][key_String] :=
  Lookup[data, key, Missing["KeyAbsent", key]];

(* Properties list *)
Timeline[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[Keys[data],
    {"Properties", "PropertyGuide", "Summary", "HasSweep", "Is2DSweep"}];

(* PropertyGuide *)
Timeline[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuideTimeline[]];

(* Computed properties *)
Timeline[data_Association]["Summary"] := Module[{dur, nElem, sweepKey, sweepPts},
  dur = Lookup[data, "Duration", 0];
  nElem = Length[Lookup[data, "Elements", {}]];
  sweepKey = Lookup[data, "SweepKey", None];
  sweepPts = Lookup[data, "SweepPoints", 1];
  StringJoin[
    ToString[dur] <> " ns, " <> ToString[nElem] <> " element(s)",
    If[sweepKey =!= None,
      ", " <> sweepKey <> " sweep (" <> ToString[sweepPts] <> " pts)",
      ", single shot"
    ]
  ]
];

Timeline[data_Association]["HasSweep"] :=
  Lookup[data, "SweepKey", None] =!= None;

Timeline[data_Association]["Is2DSweep"] :=
  KeyExistsQ[data, "SweepValues2"];

(* Raw data extraction — returns the inner Association *)
Timeline[data_Association]["Data"] := data;

iPropertyGuideTimeline[] := {
  <|"Property" -> "Duration", "Type" -> "Integer",
    "Description" -> "Total padded duration in nanoseconds"|>,
  <|"Property" -> "Envelopes", "Type" -> "Association[String -> PackedArray]",
    "Description" -> "Per-element envelope arrays (1 sample/ns, clipped to [-1, 1])"|>,
  <|"Property" -> "AdcAcquisitions", "Type" -> "List[Association]",
    "Description" -> "Readout acquisition windows: {<|\"Element\", \"Start\", \"End\"|>, ...}"|>,
  <|"Property" -> "Events", "Type" -> "List[Association]",
    "Description" -> "Timeline events: Sync alignments, frequency updates, frame rotations"|>,
  <|"Property" -> "Elements", "Type" -> "List[String]",
    "Description" -> "Quantum element names (e.g. {\"Qubit\", \"Resonator\"})"|>,
  <|"Property" -> "SweepFrames", "Type" -> "Association[Integer -> Association]",
    "Description" -> "Per-sweep-point envelope and acquisition data"|>,
  <|"Property" -> "SweepKey", "Type" -> "String | None",
    "Description" -> "Swept parameter name (None for single-shot)"|>,
  <|"Property" -> "SweepValues", "Type" -> "List[Real]",
    "Description" -> "Sweep parameter values (outer sweep for 2D)"|>,
  <|"Property" -> "SweepValues2", "Type" -> "List[Real] (2D only)",
    "Description" -> "Inner sweep values for 2D sweeps"|>,
  <|"Property" -> "SweepPoints", "Type" -> "Integer",
    "Description" -> "Total number of sweep points (product for 2D)"|>,
  <|"Property" -> "Name", "Type" -> "String",
    "Description" -> "Experiment/sweep name"|>,
  <|"Property" -> "Source", "Type" -> "String",
    "Description" -> "Source identifier (\"TransmonLab\")"|>,
  <|"Property" -> "Summary", "Type" -> "String",
    "Description" -> "Human-readable summary: duration, elements, sweep info"|>,
  <|"Property" -> "HasSweep", "Type" -> "Boolean",
    "Description" -> "True if this timeline contains sweep data"|>,
  <|"Property" -> "Is2DSweep", "Type" -> "Boolean",
    "Description" -> "True if this is a 2D sweep timeline"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Single-shot timeline builder                                              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iBuildTimelineSingle[ops_List, elements_List, sys_TransmonSystem] := Module[
  {totalDuration, paddedDuration, envI, envQ,
   initState, rawEvents, rawAcqs, rawPlacements,
   events, acqs, placements},

  totalDuration = iComputeTotalDurationFast[ops, elements];
  paddedDuration = Round[Max[totalDuration + 100, 500]];

  (* Pre-allocate envelope arrays *)
  envI = AssociationMap[ConstantArray[0.0, paddedDuration] &, elements];
  envQ = AssociationMap[ConstantArray[0.0, paddedDuration] &, elements];

  (* Initial per-element state: lightweight clock/phase/IF tracking *)
  initState = AssociationMap[<|"Clock" -> 0, "Phase" -> 0., "IF" -> 0.|> &, elements];

  (* Pass 1: Fold over operations — pattern-matched dispatch updates state,
     Sow/Reap collects events, acquisitions, and envelope placements.
     No direct mutation of envI/envQ inside Fold; pattern-matched SubValues
     capture arrays by value, making Part-assignment a no-op. *)
  {rawEvents, rawAcqs, rawPlacements} = Reap[
    Fold[iStepTimeline[paddedDuration], initState, ops],
    {"Events", "Acquisitions", "Placements"}
  ][[2]];
  events = Flatten[rawEvents, 1];
  acqs = Flatten[rawAcqs, 1];
  placements = Flatten[rawPlacements, 1];

  (* Pass 2: apply collected placements to Module-local envelope arrays.
     Part-assignment works here because envI/envQ are Module symbols. *)
  Do[
    With[{elem = p["Elem"], s = p["Start"], n = p["N"]},
      If[n > 0,
        envI[[Key[elem], s + 1 ;; s + n]] += p["I"][[1 ;; n]];
        envQ[[Key[elem], s + 1 ;; s + n]] += p["Q"][[1 ;; n]];
      ];
    ],
    {p, placements}
  ];

  (* Check for clip overflow before clipping. The standard WL message-stop
     mechanism (BuildTimeline::ampclip, General::stop) suppresses repeats
     after 3 occurrences, so sweep frames that all overflow do not spam. *)
  KeyValueMap[
    Function[{elem, peak},
      If[peak > 1.0 + 10.^-12,
        Message[BuildTimeline::ampclip, NumberForm[peak, 3], elem]]],
    Merge[{envI, envQ}, Max[Abs /@ #] &]];

  (* Clip and pack envelopes *)
  envI = Map[Developer`ToPackedArray[Clip[#, {-1.0, 1.0}]] &, envI];
  envQ = Map[Developer`ToPackedArray[Clip[#, {-1.0, 1.0}]] &, envQ];

  <|
    "Duration"         -> paddedDuration,
    "Envelopes"        -> envI,
    "EnvelopesQ"       -> envQ,
    "AdcAcquisitions"  -> acqs,
    "Events"           -> events,
    "Elements"         -> elements,
    "SweepFrames"      -> <||>,
    "SweepKey"         -> None,
    "SweepValues"      -> {},
    "SweepPoints"      -> 1,
    "Name"             -> "Experiment",
    "Source"           -> "TransmonLab"
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Pattern-matched timeline step functions                                  *)
(*  iStepTimeline[padDur] returns a step function for Fold.                 *)
(*  Envelope placements are Sow'd as "Placements" — applied in Pass 2.     *)
(*  State: <|elem -> <|"Clock"->n, "Phase"->φ, "IF"->f|>, ...|>            *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* ─── Drive: resolve pulse, compute I/Q rotation, Sow placement ─── *)
iStepTimeline[padDur_][state_, Drive[pulse_, elem_String, durOverride___]] :=
  Module[{resolved, sI, sQ, amp, n, phase, cosP, sinP, startT, nPlace},
    resolved = iResolvePulse[pulse,
      If[{durOverride} =!= {} && NumericQ[First[{durOverride}]],
        First[{durOverride}], Automatic]];
    sI  = resolved["Samples"];
    sQ  = resolved["SamplesQ"];
    amp = resolved["AmpScale"];
    n   = resolved["Length"];

    phase = N[state[elem, "Phase"]];
    cosP = Cos[phase]; sinP = Sin[phase];

    startT = Round[state[elem, "Clock"]];
    nPlace = Min[n, padDur - startT];

    (* Sow placement data — I/Q rotation applied here:
         I_out = amp * (sI·cos φ − sQ·sin φ)
         Q_out = amp * (sI·sin φ + sQ·cos φ) *)
    If[nPlace > 0,
      Sow[<|"Elem" -> elem, "Start" -> startT, "N" -> nPlace,
        "I" -> amp * (sI * cosP - sQ * sinP),
        "Q" -> amp * (sI * sinP + sQ * cosP)|>, "Placements"];
    ];

    <|state, elem -> <|state[elem], "Clock" -> startT + n|>|>
  ];

(* ─── Global Delay: advance all element clocks ─── *)
iStepTimeline[_][state_, Delay[dt_?NumericQ]] :=
  Map[MapAt[# + dt &, Key["Clock"]], state];

(* ─── Element-specific Delay ─── *)
iStepTimeline[_][state_, Delay[dt_?NumericQ, elem_String]] :=
  <|state, elem -> <|state[elem], "Clock" -> state[elem, "Clock"] + dt|>|>;

(* ─── Sync: align element clocks to maximum ─── *)
iStepTimeline[_][state_, Sync[elems__String]] :=
  Module[{syncElems = {elems}, maxClock},
    maxClock = Max[state[#, "Clock"] & /@ syncElems];
    Sow[<|"Type" -> "Align", "Timestamp" -> maxClock, "Elements" -> syncElems|>, "Events"];
    Merge[{state, AssociationMap[<|state[#], "Clock" -> maxClock|> &, syncElems]}, Last]
  ];

(* ─── Readout with explicit pulse ─── *)
iStepTimeline[padDur_][state_,
    Readout[pulse_ /; MatchQ[pulse, _Pulse | _ScaledPulse], elem_String, dur___]] :=
  Module[{readDur, resolved, samples, startT, nPlace},
    readDur = If[{dur} =!= {} && NumericQ[First[{dur}]], First[{dur}], pulse["Duration"]];
    resolved = iResolvePulse[pulse, readDur];
    samples = resolved["Samples"];
    startT = Round[state[elem, "Clock"]];
    nPlace = Min[Length[samples], padDur - startT];
    If[nPlace > 0,
      Sow[<|"Elem" -> elem, "Start" -> startT, "N" -> nPlace,
        "I" -> samples, "Q" -> ConstantArray[0.0, Length[samples]]|>, "Placements"];
    ];
    Sow[<|"Element" -> elem, "Start" -> startT, "End" -> startT + Round[readDur]|>, "Acquisitions"];
    <|state, elem -> <|state[elem], "Clock" -> startT + Round[readDur]|>|>
  ];

(* ─── Readout without pulse — constant 0.4 envelope ─── *)
iStepTimeline[padDur_][state_, Readout[elem_String, dur___]] :=
  Module[{readDur, startT, nPlace},
    readDur = If[{dur} =!= {} && NumericQ[First[{dur}]], First[{dur}], 200];
    startT = Round[state[elem, "Clock"]];
    nPlace = Min[Round[readDur], padDur - startT];
    If[nPlace > 0,
      Sow[<|"Elem" -> elem, "Start" -> startT, "N" -> nPlace,
        "I" -> ConstantArray[0.4, nPlace], "Q" -> ConstantArray[0.0, nPlace]|>, "Placements"];
    ];
    Sow[<|"Element" -> elem, "Start" -> startT, "End" -> startT + Round[readDur]|>, "Acquisitions"];
    <|state, elem -> <|state[elem], "Clock" -> startT + Round[readDur]|>|>
  ];

(* ─── SetFrequency ─── *)
iStepTimeline[_][state_, SetFrequency[elem_String, freq_]] := (
  Sow[<|"Type" -> "FrequencyUpdate", "Element" -> elem,
    "Frequency" -> freq, "Timestamp" -> state[elem, "Clock"]|>, "Events"];
  <|state, elem -> <|state[elem], "IF" -> freq|>|>
);

(* ─── FrameRotation ─── *)
iStepTimeline[_][state_, FrameRotation[elem_String, angle_]] := (
  Sow[<|"Type" -> "FrameRotation", "Element" -> elem,
    "Angle" -> angle, "Timestamp" -> state[elem, "Clock"]|>, "Events"];
  <|state, elem -> <|state[elem], "Phase" -> state[elem, "Phase"] + angle|>|>
);

(* ─── Unknown operations — pass through ─── *)
iStepTimeline[_][state_, _] := state;


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Swept timeline builder                                                    *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iBuildTimelineSwept[seq_PulseSequence, sys_TransmonSystem, sweep_Sweep] := Module[
  {baseOps, elements, sweepValues, allFrames, sweepFrames},

  baseOps = seq["Operations"];
  elements = seq["Elements"];
  sweepValues = sweep["Values"];

  (* Each iteration is independent — Table over the sweep values. *)
  allFrames = Table[
    Module[{modOps},
      modOps = iApplySweep[baseOps, sweep, sweepValues[[idx]]];
      iBuildTimelineSingle[modOps, elements, sys]
    ],
    {idx, Length[sweepValues]}
  ];

  sweepFrames = AssociationThread[
    Range[Length[sweepValues]],
    KeyTake[#, {"Envelopes", "EnvelopesQ", "AdcAcquisitions", "Events"}] & /@ allFrames
  ];

  <|
    "Duration"         -> allFrames[[1]]["Duration"],
    "Envelopes"        -> allFrames[[1]]["Envelopes"],
    "EnvelopesQ"       -> allFrames[[1]]["EnvelopesQ"],
    "AdcAcquisitions"  -> allFrames[[1]]["AdcAcquisitions"],
    "Events"           -> allFrames[[1]]["Events"],
    "Elements"         -> elements,
    "SweepFrames"      -> sweepFrames,
    "SweepKey"         -> sweep["Key"],
    "SweepValues"      -> sweepValues,
    "SweepPoints"      -> sweep["Points"],
    "Name"             -> sweep["Key"] <> "Sweep",
    "Source"           -> "TransmonLab"
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  2D sweep builder                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iBuildTimeline2D[seq_PulseSequence, sys_TransmonSystem, sweep1_Sweep, sweep2_Sweep] := Module[
  {baseOps, elements, vals1, vals2, allFrames, sweepFrames},

  baseOps = seq["Operations"];
  elements = seq["Elements"];
  vals1 = sweep1["Values"];
  vals2 = sweep2["Values"];

  (* Nested Table + Flatten: outer product over (v1, v2). *)
  allFrames = Flatten[
    Table[
      Module[{modOps1, modOps2, fd},
        modOps1 = iApplySweep[baseOps, sweep1, v1];
        modOps2 = iApplySweep[modOps1, sweep2, v2];
        fd = iBuildTimelineSingle[modOps2, elements, sys];
        <|"Envelopes" -> fd["Envelopes"], "EnvelopesQ" -> fd["EnvelopesQ"],
          "AdcAcquisitions" -> fd["AdcAcquisitions"],
          "Duration" -> fd["Duration"],
          "SweepValue1" -> v1, "SweepValue2" -> v2|>
      ],
      {v1, vals1}, {v2, vals2}
    ], 1];

  sweepFrames = AssociationThread[
    Range[Length[allFrames]],
    KeyTake[#, {"Envelopes", "EnvelopesQ", "AdcAcquisitions", "SweepValue1", "SweepValue2"}] & /@ allFrames
  ];

  <|
    "Duration"         -> allFrames[[1]]["Duration"],
    "Envelopes"        -> allFrames[[1]]["Envelopes"],
    "EnvelopesQ"       -> allFrames[[1]]["EnvelopesQ"],
    "AdcAcquisitions"  -> allFrames[[1]]["AdcAcquisitions"],
    "Elements"         -> elements,
    "SweepFrames"      -> sweepFrames,
    "SweepKey"         -> sweep1["Key"] <> "_" <> sweep2["Key"],
    "SweepValues"      -> vals1,
    "SweepValues2"     -> vals2,
    "SweepPoints"      -> sweep1["Points"] * sweep2["Points"],
    "Name"             -> sweep1["Key"] <> "\[Times]" <> sweep2["Key"],
    "Source"           -> "TransmonLab"
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  iLinearResample — imported from WolframQuantumComputation`TransmonLab`FormatUtils`                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Helper: resolve pulse to <|"Samples", "SamplesQ", "Length", "AmpScale"|> *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Helper: extract Q-samples from a pulse (DRAG derivative; zero for others) *)
iExtractQSamples[pulse_Pulse] := pulse["SamplesQ"];
iExtractQSamples[sp_ScaledPulse] := sp["SamplesQ"];
iExtractQSamples[_] := {};

(* Unified resolver: handles Pulse, ScaledPulse, Automatic/override duration.
   Uses Replace for type dispatch. *)
iResolvePulse[input_, durOverride_] := Module[
  {pulse, amp, origSamples, origQ, origLen, newLen, resampled, resampledQ},

  (* Extract base pulse and amplitude via pattern dispatch *)
  {pulse, amp} = Replace[input, {
    p_Pulse       :> {p, 1.0},
    sp_ScaledPulse :> {sp["Pulse"], N[sp["Amplitude"]]},
    _              :> {None, 1.0}
  }];

  If[pulse === None,
    Message[BuildTimeline::badpulse, Short[input]];
    Return[<|"Samples" -> ConstantArray[0.0, 20], "SamplesQ" -> ConstantArray[0.0, 20],
      "Length" -> 20, "AmpScale" -> 1.0|>]
  ];

  origSamples = pulse["Samples"];
  origQ = iExtractQSamples[pulse];
  origLen = Length[origSamples];
  newLen = If[durOverride === Automatic, origLen, Round[durOverride]];

  If[newLen == origLen,
    <|"Samples" -> origSamples, "SamplesQ" -> origQ,
      "Length" -> origLen, "AmpScale" -> amp|>,
    (* Resample via shared iLinearResample *)
    resampled = iLinearResample[origSamples, origLen, newLen];
    resampledQ = If[Length[origQ] == origLen,
      iLinearResample[origQ, origLen, newLen],
      ConstantArray[0.0, newLen]
    ];
    <|"Samples" -> Developer`ToPackedArray[N[resampled]],
      "SamplesQ" -> Developer`ToPackedArray[N[resampledQ]],
      "Length" -> newLen, "AmpScale" -> amp|>
  ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Helper: compute total duration from operations                            *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Lightweight duration estimator — Fold-based, no mutable state.
   Each step returns updated clocks Association. *)
iComputeTotalDurationFast[ops_List, elements_List] :=
  Max @ Values @ Fold[iAdvanceClock, AssociationMap[0 &, elements], ops];

(* Pattern-matched clock advancement, one rule per operation type. *)
iAdvanceClock[clocks_Association, Drive[pulse_, elem_String, durOverride___]] :=
  Module[{dur},
    dur = If[{durOverride} =!= {} && NumericQ[First[{durOverride}]],
      Round[First[{durOverride}]],
      If[MatchQ[pulse, _Pulse | _ScaledPulse], Round[pulse["Duration"]], 20]
    ];
    If[KeyExistsQ[clocks, elem], <|clocks, elem -> clocks[elem] + dur|>, clocks]
  ];

iAdvanceClock[clocks_Association, Delay[dt_, elem_String]] :=
  If[KeyExistsQ[clocks, elem], <|clocks, elem -> clocks[elem] + dt|>, clocks];

iAdvanceClock[clocks_Association, Delay[dt_]] :=
  Map[# + dt &, clocks];

iAdvanceClock[clocks_Association, Sync[elems__String]] :=
  Module[{syncElems = {elems}, maxClock},
    maxClock = Max[Lookup[clocks, Intersection[syncElems, Keys[clocks]]]];
    Merge[{clocks, AssociationMap[maxClock &, Intersection[syncElems, Keys[clocks]]]}, Last]
  ];

iAdvanceClock[clocks_Association, Readout[pulse_ /; MatchQ[pulse, _Pulse | _ScaledPulse], elem_String, dur___]] :=
  Module[{d = If[{dur} =!= {} && NumericQ[First[{dur}]], Round[First[{dur}]], Round[pulse["Duration"]]]},
    If[KeyExistsQ[clocks, elem], <|clocks, elem -> clocks[elem] + d|>, clocks]
  ];

iAdvanceClock[clocks_Association, Readout[elem_String, dur___]] :=
  Module[{d = If[{dur} =!= {} && NumericQ[First[{dur}]], Round[First[{dur}]], 200]},
    If[KeyExistsQ[clocks, elem], <|clocks, elem -> clocks[elem] + d|>, clocks]
  ];

(* Fallback: unknown ops don't advance clocks *)
iAdvanceClock[clocks_Association, _] := clocks;


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: timeline — horizontal envelope bars over a time axis *)
$timelineIcon = Graphics[{
  (* Light blue rounded background — matches all TransmonLab objects *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Timeline axis — horizontal *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[1],
  Line[{{0.10, 0.25}, {0.90, 0.25}}],
  (* Time tick marks *)
  AbsoluteThickness[0.7],
  Line[{{0.10, 0.22}, {0.10, 0.25}}],
  Line[{{0.30, 0.22}, {0.30, 0.25}}],
  Line[{{0.50, 0.22}, {0.50, 0.25}}],
  Line[{{0.70, 0.22}, {0.70, 0.25}}],
  Line[{{0.90, 0.22}, {0.90, 0.25}}],
  (* Element 1 (Qubit) — blue Gaussian envelope *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.8],
  Line[Table[{x, 0.55 + 0.18 Exp[-((x - 0.30) / 0.08)^2]}, {x, 0.12, 0.48, 0.01}]],
  (* Element 2 (Resonator) — gold flat-top readout pulse *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.8],
  Line[{{0.55, 0.55}, {0.58, 0.72}, {0.80, 0.72}, {0.83, 0.55}}],
  (* Baseline for envelopes *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[0.5], Dashing[{0.02, 0.02}],
  Line[{{0.10, 0.55}, {0.90, 0.55}}],
  (* Element labels — small dots *)
  Dashing[{}],
  RGBColor[0.30, 0.55, 0.90], Disk[{0.07, 0.68}, 0.025],
  RGBColor[0.95, 0.65, 0.12], Disk[{0.07, 0.58}, 0.025]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Timeline /: MakeBoxes[tl : Timeline[data_Association], StandardForm] :=
  Module[{sweepInfo, elemStr},
    sweepInfo = If[Lookup[data, "SweepKey", None] =!= None,
      Lookup[data, "SweepKey", "?"] <> " (" <> ToString[Lookup[data, "SweepPoints", 1]] <> " pts)",
      "None (single shot)"
    ];
    elemStr = StringRiffle[Lookup[data, "Elements", {}], ", "];

    BoxForm`ArrangeSummaryBox[Timeline,
      tl, $timelineIcon,
      (* Always visible *)
      {
        {BoxForm`SummaryItem[{"Duration: ", ToString[Lookup[data, "Duration", "?"]] <> " ns"}],
         BoxForm`SummaryItem[{"Elements: ", elemStr}]},
        {BoxForm`SummaryItem[{"Sweep: ", sweepInfo}],
         SpanFromLeft}
      },
      (* Collapsed *)
      {
        {BoxForm`SummaryItem[{"Name: ", Lookup[data, "Name", "?"]}],
         BoxForm`SummaryItem[{"Source: ", Lookup[data, "Source", "?"]}]},
        If[KeyExistsQ[data, "SweepValues2"],
          {BoxForm`SummaryItem[{"2D sweep: ",
            ToString[Length[Lookup[data, "SweepValues", {}]]] <> " \[Times] " <>
            ToString[Length[Lookup[data, "SweepValues2", {}]]] <> " points"}],
           SpanFromLeft},
          Nothing
        ]
      },
      StandardForm
    ]
  ];


