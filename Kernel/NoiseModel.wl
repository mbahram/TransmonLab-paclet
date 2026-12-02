(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`NoiseModelImpl` — Noise spectral densities and decoherence *)
(* Implements noise PSD objects, filter functions, and T1/Tphi from noise. *)
(* Reference: Krantz19 (arXiv:1904.06560) Section 4.7–4.8 *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[NoisePSD]
PackageExport[FilterFunction]
PackageExport[T1FromNoise]
PackageExport[TphiFromNoise]
PackageExport[SweetSpotAnalysis]

NoisePSD::undefprop = "property `` is undefined for this noise model";

NoisePSD::failprop = "property `` failed with ``";

FilterFunction::undefprop = "property `` is undefined for this filter";

FilterFunction::failprop = "property `` failed with ``";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  NoisePSD constructors                                                     *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* 1/f noise: S(omega) = A^2 * (2*Pi / |omega|)^gamma *)
NoisePSD["1/f", amplitude_?NumericQ, exponent_ : 1] :=
  NoisePSD[<|
    "Type" -> "1/f",
    "Amplitude" -> amplitude,
    "Exponent" -> exponent,
    "Function" -> Function[omega,
      amplitude^2 * (2 Pi / Max[Abs[omega], 1.*^-20])^exponent]
  |>];

(* White noise: S(omega) = A^2 *)
NoisePSD["White", amplitude_?NumericQ] :=
  NoisePSD[<|
    "Type" -> "White",
    "Amplitude" -> amplitude,
    "Function" -> Function[omega, amplitude^2]
  |>];

(* Lorentzian noise: S(omega) = A^2 / (1 + (omega/omega_c)^2) *)
NoisePSD["Lorentzian", amplitude_?NumericQ, cutoff_?NumericQ] :=
  NoisePSD[<|
    "Type" -> "Lorentzian",
    "Amplitude" -> amplitude,
    "Cutoff" -> cutoff,
    "Function" -> Function[omega, amplitude^2 / (1 + (omega / cutoff)^2)]
  |>];

(* Custom noise: user-supplied function *)
NoisePSD["Custom", func_] :=
  NoisePSD[<|
    "Type" -> "Custom",
    "Amplitude" -> None,
    "Function" -> func
  |>];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  NoisePSD callable and property access                                     *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Make NoisePSD callable: noisePSD[omega] evaluates S(omega) *)
NoisePSD[data_Association][omega_?NumericQ] := data["Function"][omega];

(* Computed property functions *)
$noisePSDPropertyFunctions = <|
  "Plot" -> Function[{data, opts},
    Module[{sFunc = data["Function"], omegaVals, sVals, omegaRange},
      omegaRange = If[KeyExistsQ[data, "Cutoff"],
        {0.01 * data["Cutoff"], 100 * data["Cutoff"]},
        {2 Pi * 1, 2 Pi * 10^10}  (* 1 Hz to 10 GHz *)
      ];
      omegaVals = 10^# & /@ Range[Log10[omegaRange[[1]]], Log10[omegaRange[[2]]], 0.05];
      sVals = sFunc /@ omegaVals;
      ListLogLogPlot[Transpose[{omegaVals / (2 Pi), sVals}],
        Sequence @@ opts,
        PlotLabel -> "Noise PSD: " <> data["Type"],
        Frame -> True,
        FrameLabel -> {"Frequency (Hz)", "S(f)"},
        Joined -> True
      ]
    ]],

  "Properties" -> Function[data,
    Sort @ DeleteDuplicates @ Join[Keys[data], {"Plot", "Properties", "PropertyGuide"}]],

  "PropertyGuide" -> Function[data, Dataset[{
    <|"Property" -> "Type", "Type" -> "String",
      "Description" -> "Noise type: \"1/f\", \"White\", \"Lorentzian\", \"Custom\""|>,
    <|"Property" -> "Amplitude", "Type" -> "Real",
      "Description" -> "Noise amplitude A (units depend on noise source)"|>,
    <|"Property" -> "Exponent", "Type" -> "Real",
      "Description" -> "1/f exponent gamma (only for 1/f type)"|>,
    <|"Property" -> "Cutoff", "Type" -> "Real",
      "Description" -> "Cutoff frequency (only for Lorentzian type)"|>,
    <|"Property" -> "Plot", "Type" -> "Graphics",
      "Description" -> "Computed: log-log plot of S(f) vs frequency"|>
  }]]
|>;

(* Main property dispatcher — delegates to FormatUtils helper *)
NoisePSD[data_Association][key_String] :=
  iDispatchProperty[NoisePSD, $noisePSDPropertyFunctions, data, key, {}];

(* Property access with options: noisePSD["Plot", PlotRange -> All] *)
NoisePSD[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[NoisePSD, $noisePSDPropertyFunctions, data, key, {opts}];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  FilterFunction constructors                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Filter functions use the built-in Sinc[x] = Sin[x]/x, with Sinc[0] = 1. *)

(* Ramsey free-induction filter g_0(\[Omega], \[Tau]) = sinc\.b2(\[Omega]\[Tau]/2).  Krantz19 Eq. (filter_def). *)
FilterFunction["Ramsey"] :=
  FilterFunction[<|
    "Protocol" -> "Ramsey",
    "NPulses" -> 0,
    "Function" -> Function[{omega, tau}, Sinc[omega * tau / 2]^2]
  |>];

(* Hahn echo filter g_1(\[Omega], \[Tau]) = sin\.b2(\[Omega]\[Tau]/4) \[CenterDot] sinc\.b2(\[Omega]\[Tau]/4).  Krantz19 Eq. (filter_def). *)
FilterFunction["Echo"] :=
  FilterFunction[<|
    "Protocol" -> "Echo",
    "NPulses" -> 1,
    "Function" -> Function[{omega, tau},
      Sin[omega * tau / 4]^2 * Sinc[omega * tau / 4]^2]
  |>];

(* CPMG: N-pulse dynamical-decoupling filter, the exact filter_def with
   instantaneous pi-pulses centered at delta_j = (j - 1/2)/N.  Krantz19
   (arXiv:1904.06560) Eq. (filter_def); Cywinski et al., PRB 77, 174509 (2008).
   Reduces to the Hahn echo at N = 1 and stays O(1) (no delta-pulse pole). *)
FilterFunction["CPMG", nPulses_Integer] :=
  FilterFunction[<|
    "Protocol" -> "CPMG",
    "NPulses" -> nPulses,
    "Function" -> Function[{omega, tau},
      With[{wt = omega * tau},
        If[Abs[wt] < 1.*^-15,
          0.,  (* DC suppressed by all dynamical-decoupling sequences *)
          Abs[1 + (-1)^(1 + nPulses) Exp[I wt] +
              2 Sum[(-1)^j Exp[I wt (j - 1/2)/nPulses], {j, 1, nPulses}]]^2 / wt^2
        ]
      ]]
  |>];

(* Callable: filterFunc[omega, tau] *)
FilterFunction[data_Association][omega_?NumericQ, tau_?NumericQ] :=
  data["Function"][omega, tau];

(* Computed property functions *)
$ffPropertyFunctions = <|
  "Plot" -> Function[{data, opts},
    Module[{fFunc = data["Function"], tau = 10.*^-6, omegaVals, gVals},
      (* Default: plot at tau = 10 us, omega from 0.1 to 10^7 rad/s *)
      omegaVals = Range[0.1, 5 * 10^6, 1000.];
      gVals = fFunc[#, tau] & /@ omegaVals;
      ListLinePlot[Transpose[{omegaVals / (2 Pi), gVals}],
        Sequence @@ opts,
        PlotLabel -> "Filter Function: " <> data["Protocol"] <>
          " (\[Tau] = 10 \[Mu]s)",
        Frame -> True,
        FrameLabel -> {"Frequency (Hz)", "g(\[Omega], \[Tau])"}
      ]
    ]],

  "Properties" -> Function[data,
    Sort @ DeleteDuplicates @ Join[Keys[data], {"Plot", "Properties", "PropertyGuide"}]],

  "PropertyGuide" -> Function[data, Dataset[{
    <|"Property" -> "Protocol", "Type" -> "String",
      "Description" -> "DD protocol: \"Ramsey\", \"Echo\", \"CPMG\""|>,
    <|"Property" -> "NPulses", "Type" -> "Integer",
      "Description" -> "Number of refocusing pulses"|>,
    <|"Property" -> "Plot", "Type" -> "Graphics",
      "Description" -> "Computed: g(\[Omega], \[Tau]) at default \[Tau] = 10 \[Mu]s"|>
  }]]
|>;

(* Main property dispatcher — delegates to FormatUtils helper *)
FilterFunction[data_Association][key_String] :=
  iDispatchProperty[FilterFunction, $ffPropertyFunctions, data, key, {}];

(* Property access with options: ff["Plot", PlotRange -> All] *)
FilterFunction[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[FilterFunction, $ffPropertyFunctions, data, key, {opts}];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  T1FromNoise — Fermi's golden rule                                        *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Fermi's golden rule: \[CapitalGamma]_1 = |\[LeftAngleBracket]0|\[PartialD]H_q/\[PartialD]\[Lambda]|1\[RightAngleBracket]|\.b2 \[CenterDot] S(\[Omega]_q),  T_1 = 1/\[CapitalGamma]_1.
   Krantz19 Eq. (Gamma1-PSD); Rasmussen21 Eq. (1343). *)
T1FromNoise[sys_TransmonSystem, noise_NoisePSD, matrixElement_?NumericQ] :=
  With[{gamma1 = matrixElement^2 * noise[2 Pi * sys["QubitFrequency"]]},
    If[gamma1 > 0, 1.0 / gamma1, Infinity]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  TphiFromNoise — pure dephasing from longitudinal noise                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Options[TphiFromNoise] = {
  Method -> Automatic,
  "Protocol" -> "Ramsey",
  "InfraredCutoff" -> 2 Pi * 1.0
};

(* Coherence function chi_N(tau) of Krantz19 Eq. (PureDephasing):
     chi_N(tau) = (tau^2/2) chi^2 Integral_{-inf}^{inf} g_N(omega,tau) S(omega) d omega,
   with coherence <exp(-chi_N(tau))>.  The integrand is even in omega, so the two-sided
   integral folds to tau^2 chi^2 Integral_0^inf.  Substituting x = omega tau turns every
   filter into a fixed dimensionless shape G_N(x) = g_N(x/tau, tau), giving
     chi_N(tau) = tau chi^2 Integral_{x_ir}^{x_max} G_N(x) S(x/tau) dx,
   where x_ir = omegaIR tau is the infrared regulator (the 1/f integral is log-divergent
   at omega -> 0) and g_N ~ 1/x^2 supplies ultraviolet convergence. *)
iTphiChiN[noise_NoisePSD, susc_?NumericQ, filt_FilterFunction, nPulses_Integer,
    tau_?NumericQ, omegaIR_?NumericQ] :=
  With[{xMax = Max[3000., 300. (nPulses + 1), 3. omegaIR tau]},
    tau susc^2 NIntegrate[filt[x/tau, tau] noise[x/tau], {x, omegaIR tau, xMax},
      Method -> "GlobalAdaptive", MaxRecursion -> 40]];

(* Tphi is the 1/e coherence time, chi_N(Tphi) = 1.  For a broadband spectrum chi_N
   increases monotonically in tau, so bracket the first crossing on a log grid and
   refine with FindRoot.  A strongly peaked (narrow-band) Custom spectrum can make
   chi_N non-monotone; the value returned there is only the first-crossing estimate. *)
iTphiSolve[noise_NoisePSD, susc_?NumericQ, filt_FilterFunction, nPulses_Integer,
    omegaIR_?NumericQ] :=
  Module[{chiOf, grid, bracket},
    chiOf[t_?NumericQ] := chiOf[t] = iTphiChiN[noise, susc, filt, nPulses, t, omegaIR];
    grid = 10.^Range[-9., 2., 0.5];
    bracket = SelectFirst[Partition[grid, 2, 1],
      chiOf[First[#]] <= 1. <= chiOf[Last[#]] &];
    Which[
      ! MissingQ[bracket],
        t /. FindRoot[chiOf[t] == 1., {t, First[bracket], Last[bracket]}],
      chiOf[Last[grid]] < 1., Infinity,
      True, First[grid]
    ]
  ];

(* Legacy single-frequency proxy: Gamma_phi = chi^2 S(omega = 2 Pi * 1 Hz), Tphi = 1/Gamma_phi.
   Order-of-magnitude only.  It samples S at one point, so it cannot distinguish noise shapes,
   and it mis-scales 1/f dephasing (returns Tphi ~ 1/chi^2 where the Gaussian 1/f decay gives
   Tphi ~ 1/chi).  Reachable via Method -> "SinglePoint". *)
iTphiSinglePoint[noise_NoisePSD, susc_?NumericQ] :=
  With[{gammaPhi = susc^2 noise[2 Pi * 1.0]},
    If[gammaPhi > 0, 1.0 / gammaPhi, Infinity]];

(* Resolve the "Protocol" option to a FilterFunction object. *)
iTphiFilter["Ramsey"] := FilterFunction["Ramsey"];
iTphiFilter["Echo"] := FilterFunction["Echo"];
iTphiFilter["CPMG"] := FilterFunction["CPMG", 1];
iTphiFilter[{"CPMG", n_Integer}] := FilterFunction["CPMG", n];
iTphiFilter[ff_FilterFunction] := ff;
iTphiFilter[other_] := (Message[TphiFromNoise::badproto, other]; FilterFunction["Ramsey"]);

(* Explicit susceptibility chi = d omega_q / d lambda, an ANGULAR-frequency derivative
   (rad/s per unit lambda). *)
TphiFromNoise[sys_TransmonSystem, noise_NoisePSD, susceptibility_?NumericQ,
    opts : OptionsPattern[]] :=
  If[Abs[susceptibility] < 1.*^-20,
    Message[TphiFromNoise::zerosens, susceptibility]; Infinity,
    Which[
      OptionValue[Method] === "SinglePoint",
        iTphiSinglePoint[noise, susceptibility],
      noise["Type"] === "White",
        (* White noise dephases exponentially.  The filter sum rule
           Integral_0^inf g_N(x) dx = Pi holds for every sequence, so dephasing is
           protocol-independent and closes in exact form: Gamma_phi = Pi chi^2 S0. *)
        1.0 / (Pi susceptibility^2 noise["Amplitude"]^2),
      True,
        With[{filt = iTphiFilter[OptionValue["Protocol"]]},
          iTphiSolve[noise, susceptibility, filt, filt["NPulses"],
            OptionValue["InfraredCutoff"]]]
    ]
  ];

(* Automatic: FluxSensitivity is d f_q / d Phi in Hz; convert to the angular
   susceptibility 2 Pi d f_q / d Phi expected by the estimator. *)
TphiFromNoise[sys_TransmonSystem, noise_NoisePSD, opts : OptionsPattern[]] :=
  With[{fluxSens = sys["FluxSensitivity"]},
    If[fluxSens === None || ! NumericQ[fluxSens],
      Message[TphiFromNoise::noflux]; Infinity,
      TphiFromNoise[sys, noise, 2 Pi fluxSens, opts]
    ]
  ];

TphiFromNoise::noflux =
  "TransmonSystem has no FluxSensitivity. Provide EJMax or pass susceptibility explicitly.";

TphiFromNoise::zerosens =
  "Susceptibility `1` is effectively zero; returning Infinity for Tphi.";

TphiFromNoise::badproto =
  "Protocol `1` is not recognized; using \"Ramsey\". Valid protocols are \"Ramsey\", \"Echo\", {\"CPMG\", n}, or a FilterFunction.";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  SweetSpotAnalysis                                                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

SweetSpotAnalysis[sys_TransmonSystem] := Module[
  {fluxSens, ejMax, d, phiExt, ec, secondDeriv},

  fluxSens = sys["FluxSensitivity"];
  If[fluxSens === None,
    Message[SweetSpotAnalysis::noejmax];
    Return[<|"Error" -> "Requires EJMax"|>]
  ];

  ejMax = sys["EJMax"];
  d = sys["JunctionAsymmetry"];
  phiExt = sys["FluxBias"];
  ec = sys["EC"];

  (* Second derivative d^2(omega_q)/d(phi)^2 via numerical differentiation *)
  secondDeriv = Module[{eps = 1.*^-6, fp, fm, f0},
    f0 = iFluxFreq[ejMax, d, phiExt, ec];
    fp = iFluxFreq[ejMax, d, phiExt + eps, ec];
    fm = iFluxFreq[ejMax, d, phiExt - eps, ec];
    (fp - 2 f0 + fm) / eps^2
  ];

  <|
    "FluxSensitivity" -> fluxSens,
    "AtSweetSpot" -> TrueQ[Abs[fluxSens] < 1.0],
    "SecondDerivative" -> secondDeriv,
    "JunctionAsymmetry" -> d,
    "FluxBias" -> phiExt
  |>
];

SweetSpotAnalysis::noejmax =
  "TransmonSystem has no EJMax. SweetSpotAnalysis requires flux-tunable qubit parameters.";

(* Helper: qubit frequency at a given flux point *)
iFluxFreq[ejMax_, d_, phiExt_, ec_] :=
  With[{ejEff = ejMax * Sqrt[Cos[Pi * phiExt]^2 + d^2 * Sin[Pi * phiExt]^2]},
    Sqrt[8.0 * ejEff * ec] - ec
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — NoisePSD display                                              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$noiseIcon = Graphics[{
  FaceForm[RGBColor[0.95, 0.92, 0.88]], EdgeForm[None],
  Rectangle[{0, 0}, {1, 1}, RoundingRadius -> 0.08],
  RGBColor[0.8, 0.3, 0.2], AbsoluteThickness[1.5],
  Line[Table[{t, 0.5 + 0.3 Sin[8 Pi t + RandomReal[{0, 2 Pi}]]},
             {t, 0, 1, 0.02}]]
}, ImageSize -> {35, 35}, PlotRange -> {{-0.05, 1.05}, {-0.05, 1.05}},
   Background -> None];

NoisePSD /: MakeBoxes[n : NoisePSD[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[NoisePSD,
    n, $noiseIcon,
    {
      {BoxForm`SummaryItem[{"Type: ", data["Type"]}]},
      If[data["Amplitude"] =!= None,
        {BoxForm`SummaryItem[{"Amplitude: ", ScientificForm[N@data["Amplitude"], 3]}]},
        Nothing
      ]
    },
    {
      If[KeyExistsQ[data, "Exponent"],
        {BoxForm`SummaryItem[{"Exponent: ", data["Exponent"]}]},
        Nothing
      ],
      If[KeyExistsQ[data, "Cutoff"],
        {BoxForm`SummaryItem[{"Cutoff: ", iFormatFreq[data["Cutoff"] / (2 Pi)]}]},
        Nothing
      ]
    },
    StandardForm
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes for FilterFunction display                                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$filterIcon = Graphics[{
  FaceForm[RGBColor[0.86, 0.92, 0.98]], EdgeForm[None],
  Rectangle[{0, 0}, {1, 1}, RoundingRadius -> 0.08],
  RGBColor[0.15, 0.4, 0.7], AbsoluteThickness[1.7],
  Line[Table[{t, 0.18 + 0.74 * Sinc[10 (t - 0.5)]^2},
             {t, 0, 1, 0.01}]]
}, ImageSize -> {35, 35}, PlotRange -> {{-0.05, 1.05}, {-0.05, 1.05}},
   Background -> None];

$omegaTauBox := RowBox[{"\[Omega]", "\[ThinSpace]", "\[Tau]"}];

iFilterFormula["Ramsey", _] :=
  DisplayForm @ SuperscriptBox[
    RowBox[{"sinc", "(", FractionBox[$omegaTauBox, "2"], ")"}],
    "2"
  ];

iFilterFormula["Echo", _] :=
  DisplayForm @ RowBox[{
    SuperscriptBox["sin", "2"],
    "(", FractionBox[$omegaTauBox, "4"], ")",
    "\[ThinSpace]",
    SuperscriptBox["sinc", "2"],
    "(", FractionBox[$omegaTauBox, "4"], ")"
  }];

iFilterFormula["CPMG", n_Integer] :=
  DisplayForm @ RowBox[{
    SubscriptBox["g", ToString[n]],
    "(", "\[Omega]", ",", "\[ThinSpace]", "\[Tau]", ")"
  }];

iFilterFormula[_, _] := "(unknown)";

iFilterBandpass["Ramsey", _] := "DC (lowpass)";
iFilterBandpass["Echo", _] := Row[{"1/", Style["\[Tau]", Italic]}];
iFilterBandpass["CPMG", n_Integer] :=
  Row[{ToString[n], "/(2", Style["\[Tau]", Italic], ")"}];
iFilterBandpass[_, _] := "(unknown)";

FilterFunction /: MakeBoxes[ff : FilterFunction[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[FilterFunction,
    ff, $filterIcon,
    {
      {BoxForm`SummaryItem[{"Protocol: ", data["Protocol"]}]},
      {BoxForm`SummaryItem[{"Refocusing pulses: ", data["NPulses"]}]}
    },
    {
      {BoxForm`SummaryItem[{"Filter: ",
        iFilterFormula[data["Protocol"], data["NPulses"]]}]},
      {BoxForm`SummaryItem[{"Peak frequency: ",
        iFilterBandpass[data["Protocol"], data["NPulses"]]}]}
    },
    StandardForm
  ];


