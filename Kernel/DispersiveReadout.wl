(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`DispersiveReadoutImpl` — Semiclassical dispersive readout *)
(* Solves the coherent-state cavity ring-up ODEs for qubit in |0> and |1>:   *)
(*   alpha0'[t] = -(kappa/2 + I chi) alpha0[t] - I epsMax env[t] / 2        *)
(*   alpha1'[t] = -(kappa/2 - I chi) alpha1[t] - I epsMax env[t] / 2        *)
(* No entanglement, no qubit dynamics — classical pointer states only.        *)
(* Reference: Gambetta07 (arXiv:0709.4264) Eq. (alpha); Bishop10 Eq. 3.16;     *)
(*            Krantz19 (arXiv:1904.06560) Section 6.B.                        *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[DispersiveReadout]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Messages                                                                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

DispersiveReadout::undefprop = "property `` is undefined for this readout";

DispersiveReadout::failprop = "property `` failed with ``";

DispersiveReadout::nondispersive =
  "System is not in the dispersive regime: g/2\[Pi] = `1` MHz \[GreaterEqual] |\[CapitalDelta]|/2\[Pi] = `2` MHz. The semiclassical readout model assumes g \[LessLess] |\[CapitalDelta]|.";

DispersiveReadout::nochi =
  "Dispersive shift \[Chi]/2\[Pi] = `1` Hz is negligible. IQ trajectories will overlap and readout cannot distinguish qubit states.";

DispersiveReadout::ncrit =
  "Peak intracavity photon number \!\(\*SubscriptBox[\(\[LeftAngleBracket]n\[RightAngleBracket]\), \(max\)]\) = `1` exceeds \!\(\*SubscriptBox[\(n\), \(crit\)]\) = `2`. The dispersive approximation breaks down; consider reducing the drive amplitude.";

DispersiveReadout::shortreadout =
  "Readout duration `1` ns < cavity ring-up time 2/\[Kappa] = `2` ns. The cavity will not reach steady state and separation will be reduced.";

DispersiveReadout::purcell =
  "Purcell decay rate \!\(\*SubscriptBox[\(\[CapitalGamma]\), \(Purcell\)]\)/2\[Pi] = `1` kHz exceeds intrinsic relaxation rate \!\(\*SubscriptBox[\(\[CapitalGamma]\), \(1\)]\)/2\[Pi] = `2` kHz. The readout cavity is the dominant \!\(\*SubscriptBox[\(T\), \(1\)]\) relaxation channel.";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Constructor                                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Main form: TransmonSystem + bare Pulse *)
DispersiveReadout[sys_TransmonSystem, pulse_Pulse, opts___Rule] :=
  iConstructDispersiveReadout[sys, pulse, 1.0, {opts}];

(* ScaledPulse form: extract underlying pulse and amplitude *)
DispersiveReadout[sys_TransmonSystem, sp_ScaledPulse, opts___Rule] :=
  iConstructDispersiveReadout[sys, sp["Pulse"], sp["Amplitude"], {opts}];

(* ── Internal constructor ── *)

iConstructDispersiveReadout[
    sys_TransmonSystem, pulse_Pulse,
    amplitude_?NumericQ, opts_List] :=
  Module[
    {chi, kappa, epsMax, tReadNs, tRead, envFunc,
     ncrit, purcellRate, gamma1,
     alpha0Sol, alpha1Sol,
     nSamples, tSamples,
     i0Data, q0Data, i1Data, q1Data, sepData, n0Data, n1Data,
     nMax0, nMax1, ss0, ss1, warnings, data},

    (* ── Extract physical parameters ── *)
    chi    = 2 Pi * sys["Chi"];                    (* dispersive shift, rad/s *)
    kappa  = 2 Pi * sys["CavityLinewidth"];        (* cavity linewidth, rad/s *)
    epsMax = amplitude * sys["EpsilonMax"];         (* effective drive, rad/s *)
    tReadNs = pulse["Duration"];                   (* readout duration, ns *)
    tRead  = tReadNs * 10^-9;                      (* readout duration, seconds *)
    envFunc = pulse["Envelope"];                    (* InterpolatingFunction, t in seconds *)
    ncrit  = sys["CriticalPhotonNumber"];
    purcellRate = sys["PurcellRate"];               (* Purcell rate /2pi, Hz *)
    gamma1 = sys["Gamma1"];                        (* 1/T1, 1/s *)

    (* ── Validate physics ── *)
    warnings = iValidateDispersiveReadout[sys, chi, kappa, tReadNs, tRead];

    (* ── Solve cavity ring-up ODEs ── *)
    {alpha0Sol, alpha1Sol} = iSolveDispersiveODE[chi, kappa, epsMax, envFunc, tRead];

    (* ── Sample solutions and build derived InterpolatingFunctions ── *)
    nSamples = Max[500, Round[tReadNs]];
    tSamples = Developer`ToPackedArray[
      Table[N[i * tRead / nSamples], {i, 0, nSamples}]];

    (* Sample complex trajectories — pack all arrays for kernel-level efficiency *)
    Module[{a0Vals, a1Vals},
      a0Vals = Developer`ToPackedArray[alpha0Sol /@ tSamples];
      a1Vals = Developer`ToPackedArray[alpha1Sol /@ tSamples];

      i0Data  = Transpose[{tSamples, Re[a0Vals]}];
      q0Data  = Transpose[{tSamples, Im[a0Vals]}];
      i1Data  = Transpose[{tSamples, Re[a1Vals]}];
      q1Data  = Transpose[{tSamples, Im[a1Vals]}];
      sepData = Transpose[{tSamples, Abs[a0Vals - a1Vals]}];
      n0Data  = Transpose[{tSamples, Abs[a0Vals]^2}];
      n1Data  = Transpose[{tSamples, Abs[a1Vals]^2}];

      nMax0 = Max[Abs[a0Vals]^2];
      nMax1 = Max[Abs[a1Vals]^2];
    ];

    (* ── Post-solve validation: n_crit and Purcell checks ── *)
    warnings = Join[warnings, Flatten @ Last @ Reap[
      If[ncrit < Infinity && Max[nMax0, nMax1] > ncrit,
        Message[DispersiveReadout::ncrit,
          NumberForm[Max[nMax0, nMax1], 4],
          NumberForm[ncrit, 4]];
        Sow["ExceedsNCrit"];
      ];
      If[purcellRate > 0 && gamma1 > 0 && 2 Pi * purcellRate > gamma1,
        Message[DispersiveReadout::purcell,
          NumberForm[purcellRate / 10^3, 4],
          NumberForm[gamma1 / (2 Pi * 10^3), 4]];
        Sow["PurcellLimited"];
      ];
    ]];

    (* ── Analytical steady state (constant drive env = 1) ──
       Gambetta07 Eq. (alpha) at \[CapitalDelta]_r = 0, \[Epsilon]_d = epsMax/2. *)
    ss0 = -I * epsMax / (2 (kappa/2 + I * chi));
    ss1 = -I * epsMax / (2 (kappa/2 - I * chi));

    (* ── Assemble result association ── *)
    data = <|
      (* Raw parameters *)
      "Chi"                  -> chi,
      "ChiHz"                -> sys["Chi"],
      "Kappa"                -> kappa,
      "KappaHz"              -> sys["CavityLinewidth"],
      "EpsilonMax"           -> epsMax,
      "ReadoutDuration"      -> tRead,
      "CriticalPhotonNumber" -> ncrit,
      "MaxPhotonNumber"      -> Max[nMax0, nMax1],

      (* Primary solutions: complex InterpolatingFunctions, t in seconds *)
      "Alpha0" -> alpha0Sol,
      "Alpha1" -> alpha1Sol,

      (* Derived real-valued InterpolatingFunctions, t in seconds *)
      "IQ" -> <|
        "I0" -> Interpolation[i0Data, InterpolationOrder -> 3],
        "Q0" -> Interpolation[q0Data, InterpolationOrder -> 3],
        "I1" -> Interpolation[i1Data, InterpolationOrder -> 3],
        "Q1" -> Interpolation[q1Data, InterpolationOrder -> 3]
      |>,
      "Separation"   -> Interpolation[sepData, InterpolationOrder -> 3],
      "PhotonNumber" -> <|
        "0" -> Interpolation[n0Data, InterpolationOrder -> 3],
        "1" -> Interpolation[n1Data, InterpolationOrder -> 3]
      |>,

      (* Analytical quantities *)
      "SteadyState" -> <|"Alpha0" -> ss0, "Alpha1" -> ss1|>,
      "SNR"         -> Abs[ss0 - ss1],

      (* Diagnostics *)
      "Warnings" -> warnings
    |>;

    DispersiveReadout[data]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Validation                                                                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iValidateDispersiveReadout[sys_, chi_, kappa_, tReadNs_, tRead_] :=
  Flatten @ Last @ Reap[

    (* 1. Dispersive regime: g < |Delta| *)
    If[Abs[sys["Coupling"]] >= Abs[sys["Detuning"]] && sys["Detuning"] != 0,
      Message[DispersiveReadout::nondispersive,
        NumberForm[sys["Coupling"] / 10^6, 4],
        NumberForm[Abs[sys["Detuning"]] / 10^6, 4]];
      Sow["NonDispersive"];
    ];

    (* 2. Negligible dispersive shift *)
    If[Abs[sys["Chi"]] < 1.0,   (* < 1 Hz *)
      Message[DispersiveReadout::nochi,
        NumberForm[sys["Chi"], 4]];
      Sow["NegligibleChi"];
    ];

    (* 3. Readout shorter than ring-up time *)
    If[kappa > 0 && tRead < 2.0 / kappa,
      Message[DispersiveReadout::shortreadout,
        NumberForm[tReadNs, 4],
        NumberForm[2.0 / kappa * 10^9, 4]];
      Sow["ShortReadout"];
    ];
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  ODE solver                                                                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Solve the two dispersive readout ODEs as a single coupled system.
   \[Alpha]\:2080 and \[Alpha]\:2081 share the same drive envelope, so solving together
   lets NDSolve share adaptive step-size control and RHS evaluations
   — one Jacobian evaluation instead of two, shared interpolation grid.
   Returns {alpha0_ifunc, alpha1_ifunc}. *)
iSolveDispersiveODE[chi_, kappa_, epsMax_, envFunc_, tRead_] :=
  Module[{a0, a1, t, sol},
    sol = NDSolve[{
      a0'[t] == -(kappa/2 + I * chi) * a0[t] - I * epsMax * envFunc[t] / 2,
      a1'[t] == -(kappa/2 - I * chi) * a1[t] - I * epsMax * envFunc[t] / 2,
      a0[0] == 0, a1[0] == 0
    }, {a0, a1}, {t, 0, tRead}][[1]];
    {a0 /. sol, a1 /. sol}
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property access: dr["Key"]                                                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* ── Computed property functions ── *)

$drPropertyFunctions = <|
  "Parameters" -> Function[data,
    KeyTake[data, {
      "Chi", "ChiHz", "Kappa", "KappaHz", "EpsilonMax",
      "ReadoutDuration", "CriticalPhotonNumber", "MaxPhotonNumber"
    }]],

  "Summary" -> Function[data, StringJoin[
    "DispersiveReadout: \[Chi]/2\[Pi] = ", iFormatFreq[data["ChiHz"]],
    ", \[Kappa]/2\[Pi] = ", iFormatFreq[data["KappaHz"]],
    ", T_read = ", iFormatTime[data["ReadoutDuration"]],
    ", SNR = ", ToString[NumberForm[data["SNR"], 4]]
  ]],

  "IQPlot" -> Function[{data, opts},
    With[{tRead = data["ReadoutDuration"], iq = data["IQ"], nPts = 500},
      With[{tVals = Developer`ToPackedArray[Table[N[i * tRead / nPts], {i, 0, nPts}]]},
        (* InterpolatingFunction is Listable in WL >= 12 — call directly on the vector. *)
        ListLinePlot[
          {Transpose[{iq["I0"][tVals], iq["Q0"][tVals]}],
           Transpose[{iq["I1"][tVals], iq["Q1"][tVals]}]},
          Sequence @@ opts,
          PlotLabel -> "IQ Trajectories",
          AxesLabel -> {"I", "Q"},
          PlotLegends -> {"|0\[RightAngleBracket]", "|1\[RightAngleBracket]"}
        ]
      ]
    ]],

  "PhotonPlot" -> Function[{data, opts},
    With[{tRead = data["ReadoutDuration"], nPts = 500,
          n0 = data["PhotonNumber"]["0"], n1 = data["PhotonNumber"]["1"]},
      With[{tVals = Developer`ToPackedArray[Table[N[i * tRead / nPts], {i, 0, nPts}]]},
        ListLinePlot[
          {Transpose[{tVals * 10^6, n0[tVals]}],
           Transpose[{tVals * 10^6, n1[tVals]}]},
          Sequence @@ opts,
          PlotLabel -> "Intracavity Photon Number",
          PlotLegends -> {"|0\[RightAngleBracket]", "|1\[RightAngleBracket]"},
          Frame -> True,
          FrameLabel -> {"Time (\[Mu]s)", "\[LeftAngleBracket]n\[RightAngleBracket]"}
        ]
      ]
    ]],

  "SeparationPlot" -> Function[{data, opts},
    With[{tRead = data["ReadoutDuration"], sep = data["Separation"], nPts = 500},
      With[{tVals = Developer`ToPackedArray[Table[N[i * tRead / nPts], {i, 0, nPts}]]},
        ListLinePlot[Transpose[{tVals * 10^6, sep[tVals]}],
          Sequence @@ opts,
          PlotLabel -> "IQ Separation",
          Frame -> True,
          FrameLabel -> {"Time (\[Mu]s)", "Separation"}
        ]
      ]
    ]],

  "Plot" -> Function[{data, opts},
    <|
      "IQTrajectories" -> $drPropertyFunctions["IQPlot"][data, opts],
      "PhotonNumber"   -> $drPropertyFunctions["PhotonPlot"][data, opts],
      "Separation"     -> $drPropertyFunctions["SeparationPlot"][data, opts]
    |>
  ],

  "Properties" -> Function[data,
    Sort @ DeleteDuplicates @ Join[
      {"Alpha0", "Alpha1", "IQ", "Separation", "PhotonNumber",
       "SteadyState", "SNR", "ReadoutDuration", "CriticalPhotonNumber",
       "MaxPhotonNumber", "Chi", "ChiHz", "Kappa", "KappaHz",
       "EpsilonMax", "Warnings",
       "Parameters", "Summary", "Properties", "PropertyGuide",
       "Plot", "IQPlot", "PhotonPlot", "SeparationPlot"},
      Keys[data]
    ]],

  "PropertyGuide" -> Function[data, Dataset[iPropertyGuideDispersiveReadout[]]]
|>;

(* Main property dispatcher — delegates to FormatUtils helper *)
DispersiveReadout[data_Association][key_String] :=
  iDispatchProperty[DispersiveReadout, $drPropertyFunctions, data, key, {}];

(* Property access with options: dr["IQPlot", PlotRange -> All] *)
DispersiveReadout[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[DispersiveReadout, $drPropertyFunctions, data, key, {opts}];

(* Multiple keys *)
DispersiveReadout[data_Association][keys__String] :=
  Lookup[data, {keys}];

(* Nested access: dr["IQ", "I0"] etc. *)
DispersiveReadout[data_Association][key1_String, key2_String] :=
  Module[{val = Lookup[data, key1, Missing["KeyAbsent", key1]]},
    If[AssociationQ[val],
      Lookup[val, key2, Missing["KeyAbsent", {key1, key2}]],
      Missing["InvalidAccess", {key1, key2}]
    ]
  ];

(* Property guide *)
DispersiveReadout[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuideDispersiveReadout[]];

iPropertyGuideDispersiveReadout[] := {
  <|"Property" -> "Alpha0", "Type" -> "InterpolatingFunction",
    "Description" -> "Cavity coherent-state amplitude \[Alpha]\:2080(t) for qubit in |0\[RightAngleBracket] (complex, t in seconds)"|>,
  <|"Property" -> "Alpha1", "Type" -> "InterpolatingFunction",
    "Description" -> "Cavity coherent-state amplitude \[Alpha]\:2081(t) for qubit in |1\[RightAngleBracket] (complex, t in seconds)"|>,
  <|"Property" -> "IQ", "Type" -> "Association",
    "Description" -> "<|\"I0\", \"Q0\", \"I1\", \"Q1\"|> \[LongDash] real-valued IQ quadrature InterpolatingFunctions (t in seconds)"|>,
  <|"Property" -> "Separation", "Type" -> "InterpolatingFunction",
    "Description" -> "|\[Alpha]\:2080(t) \[Minus] \[Alpha]\:2081(t)| \[LongDash] IQ-plane distance between pointer states (t in seconds)"|>,
  <|"Property" -> "PhotonNumber", "Type" -> "Association",
    "Description" -> "<|\"0\", \"1\"|> \[LongDash] intracavity photon number |\[Alpha](t)|\:00b2 for each qubit state (t in seconds)"|>,
  <|"Property" -> "SteadyState", "Type" -> "Association",
    "Description" -> "<|\"Alpha0\", \"Alpha1\"|> \[LongDash] analytical steady-state coherent amplitudes for constant drive (complex)"|>,
  <|"Property" -> "SNR", "Type" -> "Real",
    "Description" -> "Steady-state IQ separation |\[Alpha]\:2080 \[Minus] \[Alpha]\:2081|_ss (\[Proportional] measurement strength, units of \[Sqrt]photons)"|>,
  <|"Property" -> "ReadoutDuration", "Type" -> "Real",
    "Description" -> "Total readout pulse duration (seconds)"|>,
  <|"Property" -> "CriticalPhotonNumber", "Type" -> "Real",
    "Description" -> Row[{"Critical photon number ", Subscript["n", "crit"], " = \[CapitalDelta]\:00b2/(4g\:00b2) above which dispersive approximation fails"}]|>,
  <|"Property" -> "MaxPhotonNumber", "Type" -> "Real",
    "Description" -> "Maximum intracavity photon number reached during the readout pulse"|>,
  <|"Property" -> "Chi", "Type" -> "Real",
    "Description" -> "Dispersive shift \[Chi] (rad/s)"|>,
  <|"Property" -> "ChiHz", "Type" -> "Real",
    "Description" -> "Dispersive shift \[Chi]/2\[Pi] (Hz)"|>,
  <|"Property" -> "Kappa", "Type" -> "Real",
    "Description" -> "Cavity linewidth \[Kappa] (rad/s)"|>,
  <|"Property" -> "KappaHz", "Type" -> "Real",
    "Description" -> "Cavity linewidth \[Kappa]/2\[Pi] (Hz)"|>,
  <|"Property" -> "EpsilonMax", "Type" -> "Real",
    "Description" -> "Peak readout drive amplitude \[Epsilon]_max (rad/s), including ScaledPulse factor"|>,
  <|"Property" -> "Warnings", "Type" -> "List[String]",
    "Description" -> "Physics warnings issued during construction (empty list if none)"|>,
  <|"Property" -> "Parameters", "Type" -> "Association",
    "Description" -> "Core physical parameters used in the simulation"|>,
  <|"Property" -> "Summary", "Type" -> "String",
    "Description" -> "Human-readable one-line summary"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "Plot", "Type" -> "Row[Graphics]",
    "Description" -> "Computed: combined IQ + photon + separation plots"|>,
  <|"Property" -> "IQPlot", "Type" -> "Graphics",
    "Description" -> "Computed: IQ-plane trajectories for |0\[RightAngleBracket] and |1\[RightAngleBracket]"|>,
  <|"Property" -> "PhotonPlot", "Type" -> "Graphics",
    "Description" -> "Computed: intracavity photon number vs time"|>,
  <|"Property" -> "SeparationPlot", "Type" -> "Graphics",
    "Description" -> "Computed: IQ separation |\[Alpha]\:2080 \[Minus] \[Alpha]\:2081|(t) vs time"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};


(* iFormatFreq, iFormatTime — from WolframQuantumComputation`TransmonLab`FormatUtils` *)


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: IQ phase-space circle with two pointer-state dots *)
$dispersiveReadoutIcon = Graphics[{
  (* Light teal rounded background *)
  FaceForm[RGBColor[0.87, 0.95, 0.92]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* IQ circle — coherent state phase-space orbit *)
  RGBColor[0.20, 0.50, 0.40], AbsoluteThickness[1.2],
  Circle[{0.50, 0.50}, 0.30],
  (* |0> pointer state — blue dot *)
  RGBColor[0.20, 0.40, 0.85], PointSize[0.07],
  Point[{0.50 + 0.30 Cos[Pi/6], 0.50 + 0.30 Sin[Pi/6]}],
  (* |1> pointer state — red dot *)
  RGBColor[0.85, 0.25, 0.25], PointSize[0.07],
  Point[{0.50 + 0.30 Cos[5 Pi/6], 0.50 + 0.30 Sin[5 Pi/6]}],
  (* Separation arrow *)
  RGBColor[0.55, 0.20, 0.70], AbsoluteThickness[1.2],
  Arrowheads[0.12],
  Arrow[{
    {0.50 + 0.20 Cos[5 Pi/6], 0.50 + 0.20 Sin[5 Pi/6]},
    {0.50 + 0.20 Cos[Pi/6], 0.50 + 0.20 Sin[Pi/6]}
  }]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

DispersiveReadout /: MakeBoxes[
    dr : DispersiveReadout[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[DispersiveReadout,
    dr, $dispersiveReadoutIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"\[Chi]/2\[Pi]: ", iFormatFreq[data["ChiHz"]]}],
       BoxForm`SummaryItem[{"\[Kappa]/2\[Pi]: ", iFormatFreq[data["KappaHz"]]}]},
      {BoxForm`SummaryItem[{
         Row[{Subscript["T", "read"], ": "}],
         iFormatTime[data["ReadoutDuration"]]}],
       BoxForm`SummaryItem[{"SNR: ",
         NumberForm[N@data["SNR"], 4]}]}
    },
    (* Collapsed (click to expand) *)
    {
      {BoxForm`SummaryItem[{
         Row[{Subscript["\[Epsilon]", "max"], "/2\[Pi]: "}],
         iFormatFreq[data["EpsilonMax"] / (2 Pi)]}],
       BoxForm`SummaryItem[{
         Row[{Subscript["n", "crit"], ": "}],
         NumberForm[N@data["CriticalPhotonNumber"], 3]}]},
      {BoxForm`SummaryItem[{
         Row[{Subscript["\[LeftAngleBracket]n\[RightAngleBracket]", "max"], ": "}],
         NumberForm[N@data["MaxPhotonNumber"], 4]}],
       BoxForm`SummaryItem[{"warnings: ",
         If[data["Warnings"] === {}, "none",
            StringRiffle[data["Warnings"], ", "]]}]}
    },
    StandardForm
  ];


