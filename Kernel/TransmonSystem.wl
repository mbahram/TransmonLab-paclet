(* ::Package:: *)

(* Transmon cQED system parameters. *)
(* Pure Mathematica object: no external dependencies. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[TransmonSystem]

(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  TransmonSystem constructor                                                *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

(* Default parameter values \[LongDash] typical transmon in dispersive regime *)
$transmonDefaults = <|
  "QubitFrequency"     -> 5.10 * 10^9,       (* \[Omega]_q, Hz *)
  "ResonatorFrequency" -> 6.00 * 10^9,       (* \[Omega]_r, Hz *)
  "Anharmonicity"      -> -220 * 10^6,        (* \[Alpha]/2\[Pi], Hz \[LongDash] negative for transmon *)
  "Coupling"           -> 100 * 10^6,         (* g/2\[Pi], Hz *)
  "CavityLinewidth"    -> 1 * 10^6,           (* \[Kappa]/2\[Pi], Hz *)
  "T1"                 -> 50 * 10^-6,         (* seconds *)
  "T2"                 -> 30 * 10^-6,         (* seconds *)
  "OmegaMax"           -> 2 Pi * 30 * 10^6,   (* peak Rabi angular freq, rad/s: unit-amplitude resonant drive rotates at rate OmegaMax, pi-pulse needs OmegaMax*amp*(env integral)=pi *)
  "EpsilonMax"         -> 2 Pi * 5 * 10^6,    (* peak readout drive, rad/s *)
  "NMax"               -> 5,                   (* Fock space truncation *)
  "DriveElement"       -> "Qubit",
  "ReadoutElement"     -> "Resonator",
  "EJ"                 -> None,               (* Josephson energy, Hz \[LongDash] optional *)
  "EC"                 -> None,               (* Charging energy, Hz \[LongDash] optional *)
  "EJMax"              -> None,               (* Maximum EJ for SQUID, Hz \[LongDash] optional *)
  "JunctionAsymmetry"  -> 0,                  (* d = (EJ2-EJ1)/(EJ2+EJ1), 0 = symmetric *)
  "FluxBias"           -> 0                   (* \[CapitalPhi]_ext/\[CapitalPhi]_0, dimensionless *)
|>;

(* ── Derivation pipeline: each function takes params Association, returns augmented Association ── *)

iDeriveDetuning[p_] :=
  Append[p, "Detuning" -> p["QubitFrequency"] - p["ResonatorFrequency"]];

(* Dispersive shift \[Chi] = g\.b2\[Alpha] / [\[CapitalDelta](\[CapitalDelta]+\[Alpha])] (Hz).
   Koch07 Eq. 3.3 / Krantz19 Eq. 78: \[Chi] = -g\.b2/\[CapitalDelta] \[CenterDot] 1/(1+\[CapitalDelta]/\[Alpha]), algebraically the same. *)
iDeriveChi[p_] := Module[{delta = p["Detuning"], alpha = p["Anharmonicity"], g2pi = p["Coupling"], chi},
  If[! PossibleZeroQ[delta] && ! PossibleZeroQ[delta + alpha],
    chi = g2pi^2 * alpha / (delta * (delta + alpha));
    Join[p, <|"Chi" -> chi, "ChiRadPerSec" -> 2 Pi * chi|>],
    Join[p, <|"Chi" -> 0, "ChiRadPerSec" -> 0|>]
  ]
];

(* Critical photon number n_c = \[CapitalDelta]\.b2/(4g\.b2)  (Krantz19, text after Eq. (JCHdisp); Blais04). *)
iDeriveCriticalPhoton[p_] := Module[{g2pi = p["Coupling"], delta = p["Detuning"]},
  Append[p, "CriticalPhotonNumber" -> If[! PossibleZeroQ[g2pi], delta^2 / (4 * g2pi^2), Infinity]]
];

(* Purcell decay rate \[CapitalGamma]_Purcell = \[Kappa](g/\[CapitalDelta])\.b2  (Krantz19 Eq. (Purcell) / Eq. (Decay5)). *)
iDerivePurcell[p_] := Module[{delta = p["Detuning"], g2pi = p["Coupling"]},
  Append[p, "PurcellRate" -> If[! PossibleZeroQ[delta], p["CavityLinewidth"] * (g2pi / delta)^2, 0]]
];

(* Decoherence rates: \[CapitalGamma]_1 = 1/T_1, \[CapitalGamma]_\[CurlyPhi] = 1/T_2 - 1/(2T_1) *)
iDeriveDecoherence[p_] := Module[{T1 = p["T1"], T2 = p["T2"], gamma1, gammaPhi},
  gamma1 = If[T1 > 0, 1.0 / T1, 0.0];
  gammaPhi = If[T2 > 0 && T1 > 0, Max[1.0/T2 - 1.0/(2.0*T1), 0.0], 0.0];
  Join[p, <|"Gamma1" -> gamma1, "GammaPhi" -> gammaPhi|>]
];

(* Coupling and linewidth in rad/s *)
iDeriveRadPerSec[p_] :=
  Join[p, <|"gRadPerSec" -> 2 Pi * p["Coupling"],
            "KappaRadPerSec" -> 2 Pi * p["CavityLinewidth"]|>];

(* Self-Kerr nonlinearity \[Zeta] = -g\:2074/\[CapitalDelta]\:00b3 (Hz)  (Boissonneault08 Eq. (Kerr), 4th-order
   dispersive expansion; same scaling as Krantz19 Eq. (DispKerr) in transmon limit). *)
iDeriveSelfKerr[p_] := Module[{delta = p["Detuning"], g2pi = p["Coupling"]},
  Append[p, "SelfKerr" -> If[! PossibleZeroQ[delta], -g2pi^4 / delta^3, 0]]
];

(* NKappa: photon number scale n_\[Kappa] = \[Kappa]/|\[Zeta]| *)
iDeriveNKappa[p_] :=
  Append[p, "NKappa" -> If[! PossibleZeroQ[p["SelfKerr"]],
    p["CavityLinewidth"] / Abs[p["SelfKerr"]], Infinity]];

(* Flux sensitivity: d\[Omega]_q/d(\[CapitalPhi]_ext/\[CapitalPhi]_0) *)
iDeriveFluxSensitivity[p_] :=
  Append[p, "FluxSensitivity" ->
    If[p["EJMax"] =!= None && p["EC"] =!= None,
      iFluxSensitivity[p["EJMax"], p["JunctionAsymmetry"], p["FluxBias"], p["EC"]],
      None]];

(* Main constructor: TransmonSystem[rules___Rule] *)
TransmonSystem[rules___Rule] := Module[{params},

  (* Merge user rules with defaults *)
  params = Join[$transmonDefaults, Association[{rules}]];

  (* EJ/EC pre-processing *)
  params = iProcessEJEC[params];

  (* Derive all secondary quantities via functional pipeline *)
  params = Fold[#2[#1] &, params, {
    iDeriveDetuning, iDeriveChi, iDeriveCriticalPhoton,
    iDerivePurcell, iDeriveDecoherence, iDeriveRadPerSec,
    iDeriveSelfKerr, iDeriveNKappa, iDeriveFluxSensitivity
  }];

  (* Validate *)
  iValidateTransmonSystem[params];

  (* Return typed object *)
  TransmonSystem[params]
];

(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Validation                                                                *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  EJ/EC pre-processing helpers                                              *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

(* Asymmetric SQUID effective Josephson energy:
     EJ_eff(\[CapitalPhi]) = EJMax \[CenterDot] Sqrt[Cos[\[Pi]\[CurlyPhi]]^2 + d^2 Sin[\[Pi]\[CurlyPhi]]^2]
   with \[CurlyPhi] = \[CapitalPhi]_ext/\[CapitalPhi]_0 and asymmetry d = (EJ2-EJ1)/(EJ2+EJ1).
   Krantz19 Eq. (16); Bishop10 Eq. (2.45). *)
iEffectiveEJ[ejMax_, d_, phiExt_] :=
  ejMax * Sqrt[Cos[Pi * phiExt]^2 + d^2 * Sin[Pi * phiExt]^2];

(* Flux sensitivity: d\[Omega]_q/d\[CurlyPhi] via numerical derivative of exact diag.
   Uses symmetric finite difference of \[Omega]_q(\[CurlyPhi]) from TransmonSpectrum. *)
iFluxSensitivity[ejMax_, d_, phiExt_, ec_] :=
  Module[{dPhi = 1.*^-6, ejPlus, ejMinus, ejecPlus, ejecMinus, omegaPlus, omegaMinus},
    ejPlus  = iEffectiveEJ[ejMax, d, phiExt + dPhi];
    ejMinus = iEffectiveEJ[ejMax, d, phiExt - dPhi];
    ejecPlus  = ejPlus / ec;
    ejecMinus = ejMinus / ec;
    (* Guard against zero EJ (exactly at half-flux with d=0) *)
    If[ejecPlus <= 0 || ejecMinus <= 0, Return[0]];
    omegaPlus  = TransmonFrequency[TransmonSpectrum[ejecPlus, 2]] * ec;
    omegaMinus = TransmonFrequency[TransmonSpectrum[ejecMinus, 2]] * ec;
    (omegaPlus - omegaMinus) / (2.0 * dPhi)
  ];

(* Process EJ/EC: when both provided, compute QubitFrequency and Anharmonicity
   via exact charge-basis diagonalization (TransmonSpectrum). The perturbative
   formulas \[HBar]\[Omega]_01 \[TildeTilde] \[Sqrt](8 EJ EC) - EC and \[Alpha] \[TildeTilde] -EC (Krantz19 text after Eq. 24;
   Bishop10 Eq. 2.37) are exposed separately as TransmonFrequencyApprox /
   TransmonAnharmonicityApprox. *)
iProcessEJEC[params_Association] :=
  If[params["EJ"] === None || params["EC"] === None,
    params,
    With[{
      ec = params["EC"],
      ej = If[params["EJMax"] =!= None,
        iEffectiveEJ[params["EJMax"], params["JunctionAsymmetry"], params["FluxBias"]],
        params["EJ"]]
    },
      With[{ejec = ej / ec},
        With[{spec = TransmonSpectrum[ejec, 3]},
          Join[params, <|
            "EJ"               -> ej,
            "EJOverEC"         -> ejec,
            "QubitFrequency"   -> TransmonFrequency[spec] * ec,
            "Anharmonicity"    -> TransmonAnharmonicity[spec] * ec,
            "TransmonSpectrum" -> spec
          |>]
        ]
      ]
    ]
  ];

(* Validation rules: pair a predicate-on-params with a message-emit action.
   Scan iterates the list, emitting whichever messages apply. *)
$transmonValidationRules = {
  (* T\:2082 \[LessEqual] 2T\:2081 constraint *)
  Function[p, p["T2"] > 2 * p["T1"] + 10^-10] ->
    Function[p, Message[TransmonSystem::t2bound,
      p["T2"] * 10^6, 2 * p["T1"] * 10^6]],
  (* Dispersive regime: g < |\[CapitalDelta]| *)
  Function[p, Abs[p["Coupling"]] > Abs[p["Detuning"]] && p["Detuning"] != 0] ->
    Function[p, Message[TransmonSystem::dispersive,
      p["Coupling"] / 10^6, Abs[p["Detuning"]] / 10^6]],
  (* EJ/EC ratio check *)
  Function[p, p["EJ"] =!= None && p["EC"] =!= None && p["EC"] != 0 &&
              p["EJ"] / p["EC"] < 20] ->
    Function[p, Message[TransmonSystem::ejecratio, p["EJ"] / p["EC"]]]
};

iValidateTransmonSystem[params_Association] :=
  Scan[
    Function[rule, If[TrueQ[First[rule][params]], Last[rule][params]]],
    $transmonValidationRules
  ];

TransmonSystem::t2bound = "T\:2082 (`1` \[Mu]s) exceeds 2T\:2081 limit (`2` \[Mu]s). Check decoherence parameters.";
TransmonSystem::dispersive = "Coupling g/2\[Pi] = `1` MHz exceeds |\[CapitalDelta]|/2\[Pi] = `2` MHz \[LongDash] system is NOT in dispersive regime.";
TransmonSystem::ejecratio = "EJ/EC = `1` is below 20. Transmon regime requires EJ/EC >> 1.";

(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Property access: sys["Key"]                                               *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

TransmonSystem[data_Association][key_String] := Lookup[data, key, Missing["KeyAbsent", key]];

(* Multiple keys *)
TransmonSystem[data_Association][keys__String] := Lookup[data, {keys}];

(* All parameters *)
TransmonSystem[data_Association]["Parameters"] := data;

(* Summary string *)
TransmonSystem[data_Association]["Summary"] := StringJoin[
  "TransmonSystem: \[Omega]_q/2\[Pi] = ", iFormatFreq[data["QubitFrequency"]],
  ", \[Omega]_r/2\[Pi] = ", iFormatFreq[data["ResonatorFrequency"]],
  ", g/2\[Pi] = ", iFormatFreq[data["Coupling"]],
  ", \[Chi]/2\[Pi] = ", iFormatFreq[data["Chi"]],
  ", T\:2081 = ", iFormatTime[data["T1"]],
  ", T\:2082 = ", iFormatTime[data["T2"]]
];

(* All available property names *)
TransmonSystem[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[Keys[data],
    {"Parameters", "Summary", "Properties", "PropertyGuide"}];

(* Property guide — Dataset with type and description for each property *)
TransmonSystem[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuideTransmonSystem[]];

iPropertyGuideTransmonSystem[] := {
  <|"Property" -> "QubitFrequency", "Type" -> "Real",
    "Description" -> Row[{"Qubit transition frequency ", Subscript["\[Omega]", "q"], "/2\[Pi] (Hz)"}]|>,
  <|"Property" -> "ResonatorFrequency", "Type" -> "Real",
    "Description" -> Row[{"Resonator frequency ", Subscript["\[Omega]", "r"], "/2\[Pi] (Hz)"}]|>,
  <|"Property" -> "Anharmonicity", "Type" -> "Real",
    "Description" -> "Transmon anharmonicity \[Alpha]/2\[Pi] (Hz, negative for transmon)"|>,
  <|"Property" -> "Coupling", "Type" -> "Real",
    "Description" -> "Qubit-resonator coupling g/2\[Pi] (Hz)"|>,
  <|"Property" -> "CavityLinewidth", "Type" -> "Real",
    "Description" -> "Cavity linewidth \[Kappa]/2\[Pi] (Hz)"|>,
  <|"Property" -> "T1", "Type" -> "Real",
    "Description" -> "Energy relaxation time (s)"|>,
  <|"Property" -> "T2", "Type" -> "Real",
    "Description" -> "Dephasing time (s); must satisfy T\:2082 \[LessEqual] 2T\:2081"|>,
  <|"Property" -> "OmegaMax", "Type" -> "Real",
    "Description" -> "Peak Rabi angular frequency for the qubit drive (rad/s). \
At unit drive amplitude on resonance the Bloch vector rotates at angular rate \
OmegaMax, so a pulse of envelope integral A seconds gives rotation angle \
Theta = OmegaMax*amp*A and a pi-pulse needs OmegaMax*amp*A = pi. A short pulse \
therefore needs a proportionally larger OmegaMax to complete a pi rotation \
(e.g. a 10 ns sigma=2.5 ns Gaussian at amp 1 reaches only ~0.75 pi at \
OmegaMax = 2 Pi*60 MHz)."|>,
  <|"Property" -> "EpsilonMax", "Type" -> "Real",
    "Description" -> "Peak readout drive amplitude (rad/s)"|>,
  <|"Property" -> "NMax", "Type" -> "Integer",
    "Description" -> "Fock-space truncation dimension (dimensionless)"|>,
  <|"Property" -> "DriveElement", "Type" -> "String",
    "Description" -> "Element name used for qubit drive (e.g. \"Qubit\")"|>,
  <|"Property" -> "ReadoutElement", "Type" -> "String",
    "Description" -> "Element name used for readout (e.g. \"Resonator\")"|>,
  <|"Property" -> "Detuning", "Type" -> "Real",
    "Description" -> Row[{"Derived: qubit\[Dash]resonator detuning \[CapitalDelta] = ", Subscript["\[Omega]", "q"], " \[Minus] ", Subscript["\[Omega]", "r"], " (Hz)"}]|>,
  <|"Property" -> "Chi", "Type" -> "Real",
    "Description" -> "Derived: dispersive shift \[Chi]/2\[Pi] (Hz)"|>,
  <|"Property" -> "ChiRadPerSec", "Type" -> "Real",
    "Description" -> "Derived: dispersive shift \[Chi] (rad/s)"|>,
  <|"Property" -> "CriticalPhotonNumber", "Type" -> "Real",
    "Description" -> Row[{"Derived: critical photon number ", Subscript["n", "crit"], " = \[CapitalDelta]\:00b2/(4g\:00b2) (dimensionless)"}]|>,
  <|"Property" -> "PurcellRate", "Type" -> "Real",
    "Description" -> "Derived: Purcell decay rate \[Kappa](g/\[CapitalDelta])\:00b2 (Hz)"|>,
  <|"Property" -> "Gamma1", "Type" -> "Real",
    "Description" -> "Derived: relaxation rate 1/T\:2081 (1/s)"|>,
  <|"Property" -> "GammaPhi", "Type" -> "Real",
    "Description" -> "Derived: pure dephasing rate 1/T\:2082 - 1/(2T\:2081) (1/s)"|>,
  <|"Property" -> "gRadPerSec", "Type" -> "Real",
    "Description" -> "Derived: coupling g in rad/s"|>,
  <|"Property" -> "KappaRadPerSec", "Type" -> "Real",
    "Description" -> "Derived: cavity linewidth \[Kappa] in rad/s"|>,
  <|"Property" -> "EJ", "Type" -> "Real | None",
    "Description" -> "Josephson energy EJ (Hz); None if not specified"|>,
  <|"Property" -> "EC", "Type" -> "Real | None",
    "Description" -> "Charging energy EC (Hz); None if not specified"|>,
  <|"Property" -> "EJMax", "Type" -> "Real | None",
    "Description" -> "Maximum EJ for SQUID (Hz); None if not specified"|>,
  <|"Property" -> "JunctionAsymmetry", "Type" -> "Real",
    "Description" -> "SQUID junction asymmetry d = (EJ2-EJ1)/(EJ2+EJ1); 0 = symmetric"|>,
  <|"Property" -> "FluxBias", "Type" -> "Real",
    "Description" -> Row[{"External flux bias ", Subscript["\[CapitalPhi]", "ext"], "/", Subscript["\[CapitalPhi]", "0"], " (dimensionless)"}]|>,
  <|"Property" -> "EJOverEC", "Type" -> "Real",
    "Description" -> "Derived: EJ/EC ratio (dimensionless); only when EJ and EC provided"|>,
  <|"Property" -> "SelfKerr", "Type" -> "Real",
    "Description" -> Row[{"Derived: self-Kerr nonlinearity \[Zeta] = -", Superscript["g", "4"], "/\[CapitalDelta]\[CupCap] (Hz)"}]|>,
  <|"Property" -> "NKappa", "Type" -> "Real",
    "Description" -> Row[{"Derived: photon number scale ", Subscript["n", "\[Kappa]"], " = \[Kappa]/|\[Zeta]| (dimensionless)"}]|>,
  <|"Property" -> "FluxSensitivity", "Type" -> "Real | None",
    "Description" -> Row[{"Derived: ", "d", Subscript["\[Omega]", "q"], "/d\[CurlyPhi] (Hz); requires EJMax"}]|>,
  <|"Property" -> "Parameters", "Type" -> "Association",
    "Description" -> "Full parameter association (all keys above)"|>,
  <|"Property" -> "Summary", "Type" -> "String",
    "Description" -> "Human-readable one-line summary of the system"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};

(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Formatting helpers                                                        *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

(* iFormatFreq, iFormatTime — from WolframQuantumComputation`TransmonLab`FormatUtils` *)

(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  MakeBoxes \[LongDash] Summary display                                               *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

(* Icon: minimalist CPB loop \[LongDash] Cooper-pair box with Josephson junction and capacitor *)
$transmonIcon = Graphics[{
  (* Light blue rounded background *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* CPB loop \[LongDash] smaller rectangle, thinner line *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[1],
  Line[{{.425,.74}, {0.22, 0.74},{0.22, 0.26}, {0.78, 0.26},{0.78, 0.74},{.575,.74}}],
  (* Josephson junction X on bottom \[LongDash] larger *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[2],
  Line[{{0.38, 0.12}, {0.62, 0.40}}],
  Line[{{0.38, 0.40}, {0.62, 0.12}}],
  (* Capacitor plates on top \[LongDash] larger, wider gap *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[2],
  Line[{{0.43, 0.58}, {0.43, 0.88}}],
  Line[{{0.57, 0.58}, {0.57, 0.88}}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

TransmonSystem /: MakeBoxes[sys : TransmonSystem[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[TransmonSystem,
    sys, $transmonIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{Row[{Subscript["\[Omega]", "q"], "/2\[Pi]: "}], iFormatFreq[data["QubitFrequency"]]}],
       BoxForm`SummaryItem[{Row[{Subscript["\[Omega]", "r"], "/2\[Pi]: "}], iFormatFreq[data["ResonatorFrequency"]]}]},
      {BoxForm`SummaryItem[{"g/2\[Pi]: ", iFormatFreq[data["Coupling"]]}],
       BoxForm`SummaryItem[{"\[Chi]/2\[Pi]: ", iFormatFreq[data["Chi"]]}]}
    },
    (* Collapsed (click to expand) *)
    {
      {BoxForm`SummaryItem[{"\[Alpha]/2\[Pi]: ", iFormatFreq[data["Anharmonicity"]]}],
       BoxForm`SummaryItem[{"\[Kappa]/2\[Pi]: ", iFormatFreq[data["CavityLinewidth"]]}]},
      {BoxForm`SummaryItem[{Row[{Subscript["T", "1"], ": "}], iFormatTime[data["T1"]]}],
       BoxForm`SummaryItem[{Row[{Subscript["T", "2"], ": "}], iFormatTime[data["T2"]]}]},
      {BoxForm`SummaryItem[{Row[{Subscript["\[CapitalOmega]", "max"], "/2\[Pi]: "}], iFormatFreq[data["OmegaMax"] / (2 Pi)]}],
       BoxForm`SummaryItem[{Row[{Subscript["n", "crit"], ": "}], NumberForm[N@data["CriticalPhotonNumber"], 3]}]},
      {BoxForm`SummaryItem[{"\[CapitalDelta]/2\[Pi]: ", iFormatFreq[data["Detuning"]]}],
       BoxForm`SummaryItem[{Row[{Subscript["\[CapitalGamma]", "Purcell"], "/2\[Pi]: "}], iFormatFreq[data["PurcellRate"]]}]},
      Sequence @@ If[KeyExistsQ[data, "EJOverEC"] && NumericQ[data["EJOverEC"]],
        {{BoxForm`SummaryItem[{"EJ/EC: ", NumberForm[N@data["EJOverEC"], 4]}],
          BoxForm`SummaryItem[{"\[Zeta]/2\[Pi]: ", iFormatFreq[data["SelfKerr"]]}]}},
        {}
      ]
    },
    StandardForm
  ];

