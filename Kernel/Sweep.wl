(* ::Package:: *)
(* Parameter sweep specification. *)
(* Defines what parameter to sweep and over what values. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[Sweep]

PackageScope["iApplySweep"]

Sweep::badkey = "Sweep key \"`1`\" is not a valid symbol name; sweep step skipped.";

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Sweep constructors                                                        *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Standard sweep types:
   "Amplitude"  — scale pulse amplitude from 0 to 1
   "Duration"   — stretch/compress pulse duration
   "Wait"       — vary delay time between operations
   "Frequency"  — shift drive/readout frequency
   "Custom"     — arbitrary parameter replacement *)

(* Pattern 1: Sweep["Amplitude", Range[0, 1, 0.05], "Pulse" -> "Gauss"] *)
Sweep[key_String, values_List, opts___Rule] :=
  Sweep[<|
    "Key"     -> key,
    "Values"  -> N[values],
    "Points"  -> Length[values],
    "Options" -> Association[{opts}]
  |>];

(* Note: Pattern 1 with opts___Rule already handles zero-option calls. *)


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property access                                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Sweep[data_Association]["Key"] := data["Key"];
Sweep[data_Association]["Values"] := data["Values"];
Sweep[data_Association]["Points"] := data["Points"];
Sweep[data_Association]["Options"] := data["Options"];

(* Target pulse/element for the sweep *)
Sweep[data_Association]["Pulse"] := Lookup[data["Options"], "Pulse", Automatic];
Sweep[data_Association]["Element"] := Lookup[data["Options"], "Element", Automatic];

(* Custom apply function *)
Sweep[data_Association]["Apply"] := Lookup[data["Options"], "Apply", None];

(* Range info *)
Sweep[data_Association]["Min"] := Min[data["Values"]];
Sweep[data_Association]["Max"] := Max[data["Values"]];
Sweep[data_Association]["Step"] := If[Length[data["Values"]] > 1,
  data["Values"][[2]] - data["Values"][[1]], 0];

(* Summary *)
Sweep[data_Association]["Summary"] := StringJoin[
  data["Key"], ": ",
  ToString[NumberForm[Min[data["Values"]], 3]], " \[RightArrow] ",
  ToString[NumberForm[Max[data["Values"]], 3]],
  " (", ToString[data["Points"]], " pts)"
];

(* All available property names *)
Sweep[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[
    {"Key", "Values", "Points", "Options", "Pulse", "Element", "Apply",
     "Min", "Max", "Step", "Summary", "Properties", "PropertyGuide"}];

(* Property guide — Dataset with type and description for each property *)
Sweep[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuideSweep[]];

iPropertyGuideSweep[] := {
  <|"Property" -> "Key", "Type" -> "String",
    "Description" -> "Sweep type: \"Amplitude\", \"Duration\", \"Wait\", \"Frequency\", or \"Custom\""|>,
  <|"Property" -> "Values", "Type" -> "List[Real]",
    "Description" -> "Sweep parameter values; units depend on Key (dimensionless for Amplitude, ns for Duration/Wait, Hz for Frequency)"|>,
  <|"Property" -> "Points", "Type" -> "Integer",
    "Description" -> "Number of sweep points (dimensionless)"|>,
  <|"Property" -> "Options", "Type" -> "Association",
    "Description" -> "Additional sweep options (\"Pulse\", \"Element\", \"Apply\")"|>,
  <|"Property" -> "Pulse", "Type" -> "String | Automatic",
    "Description" -> "Target pulse name for the sweep; Automatic matches all"|>,
  <|"Property" -> "Element", "Type" -> "String | Automatic",
    "Description" -> "Target element for frequency sweeps; Automatic picks first Drive element"|>,
  <|"Property" -> "Apply", "Type" -> "Function | None",
    "Description" -> "Custom apply function for \"Custom\" sweeps: f[ops, value] \[RightArrow] modified ops"|>,
  <|"Property" -> "Min", "Type" -> "Real",
    "Description" -> "Minimum sweep value; units match Key"|>,
  <|"Property" -> "Max", "Type" -> "Real",
    "Description" -> "Maximum sweep value; units match Key"|>,
  <|"Property" -> "Step", "Type" -> "Real",
    "Description" -> "Step size between first two sweep values; units match Key"|>,
  <|"Property" -> "Summary", "Type" -> "String",
    "Description" -> "Human-readable summary: key, range, and point count"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Sweep Application — modify sequence for a given sweep value               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Apply sweep value to a list of operations, returning modified operations.
   This is called by BuildTimeline for each sweep point. *)

iApplySweep[ops_List, sweep_Sweep, value_] :=
  iApplySweepByKey[sweep["Key"], ops, sweep, value];

(* Pattern-matched dispatch on sweep key *)
iApplySweepByKey["Amplitude", ops_, sweep_, value_] :=
  iApplyAmplitudeSweep[ops, value, sweep["Pulse"]];

iApplySweepByKey["Duration", ops_, sweep_, value_] :=
  iApplyDurationSweep[ops, value, sweep["Pulse"]];

iApplySweepByKey["Wait", ops_, _, value_] :=
  iApplyWaitSweep[ops, value];

iApplySweepByKey["Frequency", ops_, sweep_, value_] :=
  iApplyFrequencySweep[ops, value, sweep["Element"]];

iApplySweepByKey["Custom", ops_, sweep_, value_] := Module[{customApply},
  customApply = sweep["Apply"];
  If[customApply =!= None, customApply[ops, value], ops]
];

(* Unknown key: try symbolic replacement *)
iApplySweepByKey[key_String, ops_, _, value_] :=
  If[StringMatchQ[key, LetterCharacter ~~ WordCharacter...],
    ops /. Symbol[key] -> value,
    (Message[Sweep::badkey, key]; ops)
  ];

(* ─── Amplitude: scale the Drive pulse amplitudes ─── *)
(* Unwraps any existing ScaledPulse before re-wrapping to prevent
   nested ScaledPulse[ScaledPulse[...], ...] which hits the fallback
   in iResolvePulse and silently zeros the envelope. *)
iApplyAmplitudeSweep[ops_List, ampValue_, targetPulse_] :=
  Replace[ops,
    d : Drive[pulse_, rest__] /; iMatchesPulseTarget[pulse, targetPulse] :>
      Module[{basePulse = If[Head[pulse] === ScaledPulse, pulse["Pulse"], pulse]},
        Drive[ScaledPulse[basePulse, ampValue], rest]
      ],
    {1}
  ];

(* ─── Duration: resample the Drive pulse to new duration ─── *)
iApplyDurationSweep[ops_List, durValue_, targetPulse_] :=
  Replace[ops,
    Drive[pulse_, elem_, ___] /; iMatchesPulseTarget[pulse, targetPulse] :>
      Drive[pulse, elem, Round[durValue]],
    {1}
  ];

(* ─── Wait: modify Delay durations, preserving element argument ─── *)
iApplyWaitSweep[ops_List, waitValue_] :=
  Replace[ops, {
    Delay[_, elem_String] :> Delay[Round[waitValue], elem],
    _Delay                :> Delay[Round[waitValue]]
  }, {1}];

(* ─── Frequency: insert SetFrequency before first Drive on target ─── *)
iApplyFrequencySweep[ops_List, freqValue_, targetElement_] := Module[
  {elem, candidates},
  elem = If[targetElement === Automatic,
    (* Find first Drive element *)
    candidates = Cases[ops, Drive[_, e_String, ___] :> e, {1}, 1];
    If[Length[candidates] == 0, Return[ops, Module]];
    First[candidates],
    targetElement
  ];
  Prepend[ops, SetFrequency[elem, freqValue]]
];

(* Helper: check if a pulse matches the target name *)
iMatchesPulseTarget[pulse_Pulse, Automatic] := True;
iMatchesPulseTarget[pulse_Pulse, name_String] := (pulse["Name"] === name);
iMatchesPulseTarget[_ScaledPulse, _] := True;  (* already scaled, re-scale *)
iMatchesPulseTarget[_, _] := True;  (* fallback: match everything *)


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: parameter sweep — dial/knob with needle sweeping an arc *)
$sweepIcon = Graphics[{
  (* Light blue rounded background — matches TransmonSystem *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Background arc track — full semicircle *)
  RGBColor[0.75, 0.82, 0.90], AbsoluteThickness[1.8],
  Circle[{0.50, 0.38}, 0.38, {Pi, 2 Pi}],
  (* Swept arc — gold, from left to needle position *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[2.0],
  Circle[{0.50, 0.38}, 0.38, {Pi, 1.65 Pi}],
  (* Tick marks along arc *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[0.7],
  Table[With[{a = Pi + i*(Pi/6)},
    Line[{{0.50 + 0.34 Cos[a], 0.38 + 0.34 Sin[a]},
          {0.50 + 0.42 Cos[a], 0.38 + 0.42 Sin[a]}}]],
   {i, 0, 6}],
  (* Center pivot *)
  RGBColor[0.30, 0.55, 0.90],
  Disk[{0.50, 0.38}, 0.04],
  (* Needle — points to current sweep position *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.8],
  Line[{{0.50, 0.38},
        {0.50 + 0.30 Cos[1.65 Pi], 0.38 + 0.30 Sin[1.65 Pi]}}],
  (* Needle tip dot *)
  RGBColor[0.95, 0.65, 0.12],
  Disk[{0.50 + 0.30 Cos[1.65 Pi], 0.38 + 0.30 Sin[1.65 Pi]}, 0.025],
  (* Sample dots along the swept arc *)
  RGBColor[0.30, 0.55, 0.90],
  Table[Disk[{0.50 + 0.28 Cos[Pi + i*(0.65 Pi/4)],
              0.38 + 0.28 Sin[Pi + i*(0.65 Pi/4)]}, 0.02],
   {i, 0, 3}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Sweep /: MakeBoxes[sw : Sweep[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[Sweep,
    sw, $sweepIcon,
    {
      {BoxForm`SummaryItem[{"Key: ", data["Key"]}],
       BoxForm`SummaryItem[{"Points: ", ToString[data["Points"]]}]},
      {BoxForm`SummaryItem[{"Range: ",
        Row[{ScientificForm[N@Min[data["Values"]], 3],
          " \[RightArrow] ",
          ScientificForm[N@Max[data["Values"]], 3]}]}]}
    },
    {},
    StandardForm
  ];


