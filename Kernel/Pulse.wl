(* ::Package:: *)
(* Pulse definition for transmon cQED experiments. *)
(* Pure Mathematica: symbolic functions, numeric arrays, named shapes. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[Pulse]
PackageExport[ScaledPulse]
PackageExport[Amplitude]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Messages                                                                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Amplitude::notnumeric = "scale `1` is not numeric";
Amplitude::badtarget  = "expected Pulse or ScaledPulse, got `1`";

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Shared constructor helper                                                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Wraps a base Pulse in ScaledPulse if "Amplitude" option is present and != 1. *)
iMaybeScale[basePulse_, allOpts_Association] :=
  With[{ampVal = Lookup[allOpts, "Amplitude", None]},
    If[ampVal =!= None && ampVal != 1.0,
      ScaledPulse[basePulse, ampVal],
      basePulse
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Pulse constructors — multiple calling patterns                            *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Pattern 1: Named shape — Pulse["Gaussian", 20, "Sigma" -> 5] *)
Pulse[name_String, shape_String, duration_?NumericQ, opts___Rule] := Module[
  {allOpts = Association[{opts}]},
  iMaybeScale[
    Pulse[<|"Name" -> name, "Shape" -> shape, "Duration" -> N[duration],
      "Options" -> KeyDrop[allOpts, "Amplitude"]|>],
    allOpts
  ]
];

(* Pattern 2: Named shape without explicit name *)
Pulse[shape_String, duration_?NumericQ, opts___Rule] :=
  Pulse[shape, shape, duration, opts];

(* Pattern 3: Pure function + duration — Pulse[Exp[-#^2/2]&, 20] *)
Pulse[f_Function, duration_?NumericQ, opts___Rule] := Module[
  {allOpts = Association[{opts}]},
  iMaybeScale[
    Pulse[<|"Name" -> "Custom", "Shape" -> "Function",
      "Duration" -> N[duration], "Function" -> f, "Options" -> <||>|>],
    allOpts
  ]
];

(* Pattern 4: Pure function + duration + name *)
Pulse[name_String, f_Function, duration_?NumericQ, opts___Rule] := Module[
  {allOpts = Association[{opts}]},
  iMaybeScale[
    Pulse[<|"Name" -> name, "Shape" -> "Function",
      "Duration" -> N[duration], "Function" -> f, "Options" -> <||>|>],
    allOpts
  ]
];

(* Pattern 5: Constant amplitude + duration — Pulse[0.4, 200]
   Constructs a ScaledPulse[squareBase, amplitude] so that amplitude
   lives in the scaling layer and "Samples" (normalized) agrees with
   the callable form pulse[t].  Pulse[1.0, 200] returns the bare square. *)
Pulse[amplitude_?NumericQ, duration_?NumericQ] :=
  Module[{basePulse},
    basePulse = Pulse[<|
      "Name"     -> "Constant",
      "Shape"    -> "Square",
      "Duration" -> N[duration],
      "Options"  -> <||>
    |>];
    If[amplitude != 1.0,
      ScaledPulse[basePulse, N[amplitude]],
      basePulse
    ]
  ] /; duration > 1;  (* distinguish from two-number ambiguity *)

(* Pattern 6: Numeric sample list — Pulse[{0.01, 0.05, ...}] *)
Pulse[samples_List] :=
  Pulse[<|
    "Name"     -> "Samples",
    "Shape"    -> "Numeric",
    "Duration" -> N[Length[samples]],
    "Samples"  -> Developer`ToPackedArray[N[samples]],
    "Options"  -> <||>
  |>] /; AllTrue[samples, NumericQ];

(* Pattern 7: Numeric samples with name *)
Pulse[name_String, samples_List] :=
  Pulse[<|
    "Name"     -> name,
    "Shape"    -> "Numeric",
    "Duration" -> N[Length[samples]],
    "Samples"  -> Developer`ToPackedArray[N[samples]],
    "Options"  -> <||>
  |>] /; AllTrue[samples, NumericQ];

(* Pattern 8: InterpolatingFunction — duration inferred from domain *)
Pulse[f_InterpolatingFunction] := Module[
  {domain, dur},
  domain = f["Domain"][[1]];
  dur = domain[[2]] - domain[[1]];
  Pulse[<|
    "Name"                  -> "Interpolated",
    "Shape"                 -> "Interpolation",
    "Duration"              -> N[dur],
    "InterpolatingFunction" -> f,
    "Options"               -> <||>
  |>]
];

(* Pattern 8b: InterpolatingFunction with explicit duration —
   the function's domain is remapped to [0, duration] at sample time
   (see iEvalShape["Interpolation", ...]). *)
Pulse[f_InterpolatingFunction, duration_?NumericQ] :=
  Pulse[<|
    "Name"                  -> "Interpolated",
    "Shape"                 -> "Interpolation",
    "Duration"              -> N[duration],
    "InterpolatingFunction" -> f,
    "Options"               -> <||>
  |>];

(* Pattern 9: Symbolic expression with iterator — Pulse[{Sin[t], {t, 0, 100}}] *)
Pulse[{expr_, {var_Symbol, tMin_?NumericQ, tMax_?NumericQ}}] :=
  Pulse[<|
    "Name"       -> "Symbolic",
    "Shape"      -> "Symbolic",
    "Duration"   -> N[tMax - tMin],
    "Expression" -> Hold[expr],
    "Variable"   -> var,
    "Domain"     -> {N[tMin], N[tMax]},
    "Options"    -> <||>
  |>];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Named Shape Library — generate envelope functions                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Gaussian: centered, amplitude 1 at peak *)
iNamedShapeFunction["Gaussian", duration_, opts_] := Module[
  {sigma, center},
  sigma = Lookup[opts, "Sigma", duration / 5];
  center = Lookup[opts, "Center", duration / 2];
  Function[t, Exp[-((t - center)^2) / (2 * sigma^2)]]
];

(* DRAG: Gaussian I-channel + derivative Q-channel for leakage suppression.
   I-channel: standard Gaussian.
   Q-channel: beta * d(Gaussian)/dt = beta * [-(t-c)/sigma^2] * Gaussian(t).
   "DRAGBeta" option controls the correction strength (default 1.0);
   physically beta ~ 1/(2*alpha) but is often treated as a free parameter.
   Reference: Motzoi et al., PRL 103, 110501 (2009) [arXiv:0901.0534];
              Krantz19 Section 4.5, Eqs. 87-89. *)
iNamedShapeFunction["DRAG", duration_, opts_] := Module[
  {sigma, center},
  sigma = Lookup[opts, "Sigma", duration / 5];
  center = Lookup[opts, "Center", duration / 2];
  Function[t, Exp[-((t - center)^2) / (2 sigma^2)]]
];

(* DRAG Q-channel: derivative of Gaussian scaled by beta *)
iDRAGQShapeFunction[duration_, opts_] := Module[
  {sigma, center, beta},
  sigma = Lookup[opts, "Sigma", duration / 5];
  center = Lookup[opts, "Center", duration / 2];
  beta = Lookup[opts, "DRAGBeta", 1.0];
  Function[t, beta * (-(t - center) / sigma^2) * Exp[-((t - center)^2) / (2 sigma^2)]]
];

(* FlatTop: Gaussian rise/fall with flat middle *)
iNamedShapeFunction["FlatTop", duration_, opts_] := Module[
  {riseTime, sigma},
  riseTime = Lookup[opts, "RiseTime", 10];
  sigma = riseTime / 3;
  Function[t,
    Which[
      t < riseTime,
        Exp[-((t - riseTime)^2) / (2 * sigma^2)],
      t > duration - riseTime,
        Exp[-((t - (duration - riseTime))^2) / (2 * sigma^2)],
      True,
        1.0
    ]
  ]
];

(* Cosine: half-cosine envelope *)
iNamedShapeFunction["Cosine", duration_, opts_] :=
  Function[t, Sin[Pi * t / duration]^2];

(* Square: flat pulse *)
iNamedShapeFunction["Square", duration_, opts_] :=
  Function[t, 1.0];

(* Constant: same as Square, included for clarity *)
iNamedShapeFunction["Constant", duration_, opts_] :=
  Function[t, 1.0];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Envelope Generation — Pulse → samples or InterpolatingFunction            *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Linear interpolation for sample-based pulses *)
iInterpolateSamples[samples_List, t_?NumericQ] := Module[
  {n = Length[samples], idx, lo, hi},
  idx = t + 1;  (* samples indexed 1..n correspond to time 0..n-1 ns *)
  If[idx <= 1, Return[N[samples[[1]]]]];
  If[idx >= n, Return[N[samples[[n]]]]];
  lo = Floor[idx];
  hi = lo + 1;
  N[samples[[lo]] + (samples[[hi]] - samples[[lo]]) * (idx - lo)]
];

(* ─── Core shape evaluator: pattern-matched dispatch on shape string ─── *)
(* All shape-dependent logic lives here; iPulseEvaluate and iGetPulseSamples
   both delegate to iEvalShapeAt, which dispatches to iEvalShape. *)
iEvalShapeAt[data_Association, t_?NumericQ] := iEvalShape[data["Shape"], data, t];

(* Named shapes: Gaussian, DRAG, FlatTop, Cosine, Square *)
iEvalShape[shape : "Gaussian" | "DRAG" | "FlatTop" | "Cosine" | "Square", data_, t_] :=
  N[iNamedShapeFunction[shape, data["Duration"], Lookup[data, "Options", <||>]][t]];

(* Constant: flat value *)
iEvalShape["Constant", data_, _] := N[Lookup[data, "ConstantValue", 1.0]];

(* Function: user-provided pure function *)
iEvalShape["Function", data_, t_] := N[data["Function"][t]];

(* Numeric: linear interpolation of sample array *)
iEvalShape["Numeric", data_, t_] := iInterpolateSamples[data["Samples"], t];

(* Interpolation: InterpolatingFunction with domain remapping *)
iEvalShape["Interpolation", data_, t_] :=
  With[{interp = data["InterpolatingFunction"]},
    With[{domain = interp["Domain"][[1]]},
      N[interp[domain[[1]] + (domain[[2]] - domain[[1]]) * t / data["Duration"]]]
    ]
  ];

(* Symbolic: held expression with variable substitution *)
iEvalShape["Symbolic", data_, t_] :=
  With[{
    expr = ReleaseHold[data["Expression"]],
    var = data["Variable"],
    domain = data["Domain"]
  },
    N[expr /. var -> (domain[[1]] + (domain[[2]] - domain[[1]]) * t / data["Duration"])]
  ];

(* Fallback: unknown shape *)
iEvalShape[_, _, _] := 0.0;

(* Get envelope samples: 1 sample per ns, normalized to [-1, 1].
   Pulse objects are always normalized — amplitude scaling lives in ScaledPulse. *)
iGetPulseSamples[data_Association] := Module[
  {dur, samples, maxAbs},
  dur = Round[data["Duration"]];

  (* Fast path for pre-computed numeric samples *)
  samples = If[data["Shape"] === "Numeric",
    N[data["Samples"]],
    Table[iEvalShapeAt[data, t], {t, 0, dur - 1}]
  ];

  (* Normalize to [-1, 1] *)
  maxAbs = Max[Abs[samples]];
  If[maxAbs > 0,
    Developer`ToPackedArray[samples / maxAbs],
    Developer`ToPackedArray[samples]
  ]
];

(* DRAG I/Q: single Table pass computes both channels, normalized by the same
   maxAbs(I) factor so the relative I/Q scale matches the derivative formula. *)
iGetDRAGSamplesIQ[data_Association] := Module[
  {dur, opts, sigma, center, beta, samplesIQ, maxAbsI},
  dur = Round[data["Duration"]];
  opts = Lookup[data, "Options", <||>];
  sigma = Lookup[opts, "Sigma", dur / 5];
  center = Lookup[opts, "Center", dur / 2];
  beta = Lookup[opts, "DRAGBeta", 1.0];
  samplesIQ = Table[
    With[{g = Exp[-((t - center)^2) / (2 sigma^2)]},
      {g, beta * (-(t - center) / sigma^2) * g}
    ],
    {t, 0, dur - 1}
  ];
  maxAbsI = Max[Abs[samplesIQ[[All, 1]]]];
  If[maxAbsI > 0,
    <|"I" -> Developer`ToPackedArray[samplesIQ[[All, 1]] / maxAbsI],
      "Q" -> Developer`ToPackedArray[samplesIQ[[All, 2]] / maxAbsI]|>,
    <|"I" -> Developer`ToPackedArray[samplesIQ[[All, 1]]],
      "Q" -> Developer`ToPackedArray[samplesIQ[[All, 2]]]|>
  ]
];

(* Get Q-quadrature samples for DRAG pulses.
   For non-DRAG shapes, returns zero array.
   Normalized consistently with I-channel: divided by the same maxAbs. *)
iGetPulseSamplesQ[data_Association] := Module[{shape, dur},
  shape = data["Shape"];
  dur = Round[data["Duration"]];
  If[shape =!= "DRAG",
    ConstantArray[0.0, dur],
    iGetDRAGSamplesIQ[data]["Q"]
  ]
];

(* Get envelope as InterpolatingFunction in seconds.
   Domain covers [0, Duration*10^-9] — an extra zero-valued sample at t = Duration
   ensures the interpolation spans the full pulse window. *)
iGetPulseEnvelope[data_Association] := Module[
  {samples, tAxisSec, pairs},
  samples = iGetPulseSamples[data];
  (* Append a zero at t = Duration so the domain reaches dur * 10^-9 *)
  samples = Append[samples, 0.0];
  tAxisSec = Range[0, Length[samples] - 1] * 10^-9;
  pairs = Transpose[{tAxisSec, samples}];
  Interpolation[pairs, InterpolationOrder -> 1]
];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Callable evaluation: pulse[t] for native Plot compatibility               *)
(*  Plot[pulse[t], {t, 0, 100}] just works.                                  *)
(*  Domain: t ∈ [0, Duration] → envelope value; outside → 0.0                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Callable evaluator: domain check + core shape dispatch.
   Returns raw envelope value at continuous time t (ns);
   outside domain → 0.0.  Delegates to iEvalShapeAt for shape logic. *)
iPulseEvaluate[data_Association, t_?NumericQ] :=
  If[t < 0 || t > data["Duration"], 0.0, iEvalShapeAt[data, t]];

(* Callable downvalue: pulse[t] evaluates for numeric t,
   stays unevaluated for symbolic t → Plot works naturally *)
Pulse[data_Association][t_?NumericQ] := iPulseEvaluate[data, t];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property access: pulse["Key"]                                             *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Pulse[data_Association]["Name"] := data["Name"];
Pulse[data_Association]["Shape"] := data["Shape"];
Pulse[data_Association]["Duration"] := data["Duration"];
Pulse[data_Association]["Options"] := Lookup[data, "Options", <||>];

(* Sampling — returns normalized array, 1 sample/ns *)
Pulse[data_Association]["Samples"] := iGetPulseSamples[data];

(* Envelope — returns InterpolatingFunction in seconds *)
Pulse[data_Association]["Envelope"] := iGetPulseEnvelope[data];

(* Amplitude — always 1.0 for bare Pulse (scaling lives in ScaledPulse) *)
Pulse[data_Association]["Amplitude"] := 1.0;

(* EnvelopeArea — integral of normalized envelope in ns (dimensionless × ns) *)
Pulse[data_Association]["EnvelopeArea"] := Total[iGetPulseSamples[data]] * 1.0;

(* Q-quadrature samples — nonzero only for DRAG pulses *)
Pulse[data_Association]["SamplesQ"] := iGetPulseSamplesQ[data];

(* Quick plot *)
Pulse[data_Association]["Plot"] := Module[{samples},
  samples = iGetPulseSamples[data];
  ListLinePlot[samples,
    PlotLabel -> data["Name"] <> " (" <> ToString[Round[data["Duration"]]] <> " ns)",
    Frame -> True,
    FrameLabel -> {"Time (ns)", "Amplitude"}
  ]
];

(* Plot with options: pulse["Plot", PlotRange -> All] *)
Pulse[data_Association]["Plot", opts__Rule] := Module[{samples},
  samples = iGetPulseSamples[data];
  ListLinePlot[samples,
    PlotLabel -> data["Name"] <> " (" <> ToString[Round[data["Duration"]]] <> " ns)",
    Frame -> True,
    FrameLabel -> {"Time (ns)", "Amplitude"},
    opts
  ]
];

(* All data *)
Pulse[data_Association]["Data"] := data;

(* All available property names *)
Pulse[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[
    {"Name", "Shape", "Duration", "Options", "Samples", "SamplesQ", "Envelope",
     "Amplitude", "EnvelopeArea", "Plot", "Data", "Properties", "PropertyGuide"}];

(* Property guide — Dataset with type and description for each property *)
Pulse[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuidePulse[]];

iPropertyGuidePulse[] := {
  <|"Property" -> "Name", "Type" -> "String",
    "Description" -> "Pulse name (e.g. \"Gaussian\", \"DRAG\", \"Custom\")"|>,
  <|"Property" -> "Shape", "Type" -> "String",
    "Description" -> "Shape identifier: \"Gaussian\", \"DRAG\", \"FlatTop\", \"Cosine\", \"Square\", \"Constant\", \"Function\", \"Numeric\", \"Interpolation\", \"Symbolic\""|>,
  <|"Property" -> "Duration", "Type" -> "Real",
    "Description" -> "Pulse duration (ns)"|>,
  <|"Property" -> "Options", "Type" -> "Association",
    "Description" -> "Shape options (e.g. \"Sigma\", \"RiseTime\", \"Center\")"|>,
  <|"Property" -> "Samples", "Type" -> "List[Real]",
    "Description" -> "Computed: normalized envelope samples at 1 sample/ns, values in [-1, 1] (dimensionless)"|>,
  <|"Property" -> "Envelope", "Type" -> "InterpolatingFunction",
    "Description" -> "Computed: envelope as InterpolatingFunction with time axis in seconds"|>,
  <|"Property" -> "Amplitude", "Type" -> "Real",
    "Description" -> "Always 1.0 for bare Pulse (amplitude scaling lives in ScaledPulse via Amplitude[a])"|>,
  <|"Property" -> "EnvelopeArea", "Type" -> "Real",
    "Description" -> "Integral of normalized envelope (ns). For ScaledPulse, scales by amplitude."|>,
  <|"Property" -> "Plot", "Type" -> "Graphics",
    "Description" -> "Computed: ListLinePlot of the pulse envelope"|>,
  <|"Property" -> "Data", "Type" -> "Association",
    "Description" -> "Raw internal data association"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Amplitude scaling — Amplitude[a][Pulse[...]] → ScaledPulse               *)
(*                                                                            *)
(*  Single pathway: all amplitude scaling goes through ScaledPulse.           *)
(*  Pulse objects are always normalized; amplitude is an external multiplier. *)
(*                                                                            *)
(*  Entry points:                                                             *)
(*    Amplitude[0.5] @ Pulse["Gaussian", 20]       operator form             *)
(*    Amplitude[0.5][ Pulse["Gaussian", 20] ]       explicit call            *)
(*    Pulse["Gaussian", 20, "Amplitude" -> 0.5]     option form              *)
(*  All three produce: ScaledPulse[Pulse[...], 0.5]                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Amplitude[a] applied to a bare Pulse → ScaledPulse *)
Amplitude[a_?NumericQ][p_Pulse] := ScaledPulse[p, a];

(* Amplitude[a] applied to an already-scaled pulse → compose multiplicatively,
   never nest ScaledPulse inside ScaledPulse *)
Amplitude[a_?NumericQ][sp_ScaledPulse] :=
  ScaledPulse[sp["Pulse"], a * sp["Amplitude"]];

Amplitude[a_?NumericQ][arg_] /; ! MatchQ[arg, _Pulse | _ScaledPulse] :=
  (Message[Amplitude::badtarget, arg]; $Failed);

Amplitude[a_] /; ! NumericQ[a] :=
  (Message[Amplitude::notnumeric, a]; $Failed);

(* ─── ScaledPulse property access ─── *)

ScaledPulse[p_Pulse, a_?NumericQ]["Samples"] := Module[{samples},
  samples = p["Samples"];
  Developer`ToPackedArray[a * samples]
];

ScaledPulse[p_Pulse, a_?NumericQ]["Duration"] := p["Duration"];
ScaledPulse[p_Pulse, a_?NumericQ]["EnvelopeArea"] := a * p["EnvelopeArea"];
ScaledPulse[p_Pulse, a_?NumericQ]["SamplesQ"] := Developer`ToPackedArray[a * p["SamplesQ"]];
ScaledPulse[p_Pulse, a_]["Amplitude"] := a;
ScaledPulse[p_Pulse, a_]["Pulse"] := p;
ScaledPulse[p_Pulse, a_]["Name"] := p["Name"];

ScaledPulse[p_Pulse, a_?NumericQ]["Plot"] :=
  ListLinePlot[a * p["Samples"],
    PlotLabel  -> p["Name"] <> " (" <> ToString[Round[p["Duration"]]] <> " ns)",
    Frame      -> True,
    FrameLabel -> {"Time (ns)", "Amplitude"}
  ];

ScaledPulse[p_Pulse, a_?NumericQ]["Plot", opts__Rule] :=
  ListLinePlot[a * p["Samples"],
    PlotLabel  -> p["Name"] <> " (" <> ToString[Round[p["Duration"]]] <> " ns)",
    Frame      -> True,
    FrameLabel -> {"Time (ns)", "Amplitude"},
    opts
  ];

(* Callable: ScaledPulse delegates to underlying pulse, then scales *)
ScaledPulse[p_Pulse, a_?NumericQ][t_?NumericQ] := N[a * p[t]];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Duration override — for time sweeps                                       *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Create a pulse with modified duration (resampled to preserve shape).
   Uses shared iLinearResample from FormatUtils. *)
iResamplePulse[data_Association, newDuration_?NumericQ] := Module[
  {samples, origLen, newLen, resampled},
  samples = iGetPulseSamples[data];
  origLen = Length[samples];
  newLen = Round[newDuration];
  If[newLen == origLen, Return[Pulse[data]]];
  resampled = iLinearResample[samples, origLen, newLen];
  Pulse[Join[data, <|
    "Duration" -> N[newDuration],
    "Samples"  -> Developer`ToPackedArray[N[resampled]],
    "Shape"    -> "Numeric"
  |>]]
];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: drive pulse — Gaussian envelope with carrier wave *)
$pulseIcon = Graphics[{
  (* Light blue rounded background — matches TransmonSystem *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Gaussian envelope *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.5],
  Line[Table[{x, 0.5 + 0.35 Exp[-((x - 0.5)/0.18)^2]}, {x, 0.05, 0.95, 0.01}]],
  Line[Table[{x, 0.5 - 0.35 Exp[-((x - 0.5)/0.18)^2]}, {x, 0.05, 0.95, 0.01}]],
  (* Carrier wave *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.2],
  Line[Table[{x, 0.5 + 0.35 Exp[-((x - 0.5)/0.18)^2] Sin[18 Pi x]},
    {x, 0.10, 0.90, 0.005}]]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Pulse /: MakeBoxes[p : Pulse[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[Pulse,
    p, $pulseIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"Name: ", data["Name"]}],
       BoxForm`SummaryItem[{"Shape: ", data["Shape"]}]},
      {BoxForm`SummaryItem[{"Duration: ", ToString[Round[data["Duration"]]] <> " ns"}]}
    },
    (* Collapsed *)
    {
      If[KeyExistsQ[data["Options"], "Sigma"],
        {BoxForm`SummaryItem[{"σ: ", ToString[data["Options"]["Sigma"]] <> " ns"}]},
        Nothing
      ]
    },
    StandardForm
  ];

(* ScaledPulse summary — same icon as Pulse, adds Amplitude to visible row *)
ScaledPulse /: MakeBoxes[sp : ScaledPulse[p_Pulse, a_], StandardForm] :=
  BoxForm`ArrangeSummaryBox[ScaledPulse,
    sp, $pulseIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"Name: ", p["Name"]}],
       BoxForm`SummaryItem[{"Shape: ", p["Shape"]}]},
      {BoxForm`SummaryItem[{"Duration: ", ToString[Round[p["Duration"]]] <> " ns"}],
       BoxForm`SummaryItem[{"Amplitude: ",
         If[NumericQ[a], NumberForm[N@a, 4], a]}]}
    },
    (* Collapsed *)
    {
      If[KeyExistsQ[p["Options"], "Sigma"],
        {BoxForm`SummaryItem[{"\[Sigma]: ", ToString[p["Options"]["Sigma"]] <> " ns"}]},
        Nothing
      ]
    },
    StandardForm
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Amplitude — Summary display (unapplied operator form)                    *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: vertical slider/knob — amplitude control *)
$amplitudeIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Vertical slider track *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[1.0],
  Line[{{0.50, 0.15}, {0.50, 0.85}}],
  (* Tick marks *)
  AbsoluteThickness[0.7],
  Line[{{0.42, 0.15}, {0.58, 0.15}}],
  Line[{{0.42, 0.50}, {0.58, 0.50}}],
  Line[{{0.42, 0.85}, {0.58, 0.85}}],
  (* Blue filled region below knob *)
  RGBColor[0.30, 0.55, 0.90], Opacity[0.3],
  Rectangle[{0.44, 0.15}, {0.56, 0.60}],
  Opacity[1],
  (* Gold slider knob *)
  RGBColor[0.95, 0.65, 0.12],
  Disk[{0.50, 0.60}, {0.10, 0.05}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

Amplitude /: MakeBoxes[obj : Amplitude[a_], StandardForm] :=
  BoxForm`ArrangeSummaryBox[Amplitude,
    obj, $amplitudeIcon,
    {
      {BoxForm`SummaryItem[{"Scale: ",
         If[NumericQ[a], NumberForm[N@a, 4], a]}]}
    },
    {},
    StandardForm
  ];


