(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`ReadoutInferenceImpl` — Backward inference from IQ + system physics *)
(* Given IQAnalysis results + TransmonSystem parameters, infers:                    *)
(*   measurement efficiency η, readout photon number n̄, measurement-induced        *)
(*   dephasing rates, thermal population, T₁-backaction correction, readout         *)
(*   optimality assessment. With a Timeline, adds gate fidelity and error budget.   *)
(* References: Gambetta07, Krantz19, Boissonneault08                               *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[ReadoutInference]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Messages                                                                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

ReadoutInference::undefprop = "property `` is undefined for this inference";

ReadoutInference::failprop = "property `` failed with ``";

ReadoutInference::etarange =
  "Inferred measurement efficiency \[Eta] = `1` is outside [0, 1]. This may indicate a mismatch between IQ data and system parameters.";

ReadoutInference::ncritexceed =
  "Inferred readout photon number \!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\) = `1` exceeds \!\(\*SubscriptBox[\(n\), \(crit\)]\) = `2`. The dispersive approximation may be invalid.";

ReadoutInference::purcell =
  "Purcell decay rate \!\(\*SubscriptBox[\(\[CapitalGamma]\), \(Purcell\)]\)/2\[Pi] = `1` kHz exceeds intrinsic \!\(\*SubscriptBox[\(\[CapitalGamma]\), \(1\)]\)/2\[Pi] = `2` kHz. The readout cavity limits \!\(\*SubscriptBox[\(T\), \(1\)]\).";

ReadoutInference::suboptimal =
  "\[Chi]/\[Kappa] = `1` deviates from the optimal value 0.5. Readout efficiency is reduced by a factor of `2`.";

ReadoutInference::thermalpop =
  "Inferred thermal population P_th = `1` is anomalous (expected < 0.05 for typical cryogenic operation at `2` mK).";

ReadoutInference::shortreadout =
  "Readout duration `1` ns < cavity ring-up time 2/\[Kappa] = `2` ns. The cavity may not reach steady state.";

ReadoutInference::nochi =
  "Dispersive shift \[Chi]/2\[Pi] = `1` Hz is negligible. Backward inference of photon number and efficiency is unreliable.";

ReadoutInference::errorbudget =
  "Decomposed error contributions (`1`) do not account for total infidelity (`2`). Residual = `3`.";

ReadoutInference::nozbasis =
  "No Z-basis data in IQAnalysis result. Thermal population and backaction correction require Z-basis measurements.";

ReadoutInference::notimeline =
  "Tier 2 gate analysis requested but no Timeline provided. Use ReadoutInference[iq, sys, timeline] for gate fidelity.";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Constants                                                                 *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$hPlanck = 6.62607015*^-34;   (* J·s *)
$kBoltzmann = 1.380649*^-23;  (* J/K *)


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Constructors                                                              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Options[ReadoutInference] = {
  "ReadoutDuration"  -> Automatic,
  "ReadoutAmplitude" -> Automatic
};

(* Tier 1: IQAnalysis + TransmonSystem *)
ReadoutInference[iq_IQAnalysis, sys_TransmonSystem, opts : OptionsPattern[]] :=
  iConstructReadoutInference[iq, sys, None, {opts}];

(* Tier 2: IQAnalysis + TransmonSystem + Timeline *)
ReadoutInference[iq_IQAnalysis, sys_TransmonSystem, tl_Timeline, opts : OptionsPattern[]] :=
  iConstructReadoutInference[iq, sys, tl, {opts}];

(* Convenience: raw Association → runs IQAnalysis internally *)
ReadoutInference[data_Association, sys_TransmonSystem, opts : OptionsPattern[]] :=
  With[{iq = IQAnalysis[data]},
    If[iq === $Failed, $Failed,
      iConstructReadoutInference[iq, sys, None, {opts}]
    ]
  ] /; KeyExistsQ[data, "z"] || KeyExistsQ[data, "x"] || KeyExistsQ[data, "y"];

ReadoutInference[data_Association, sys_TransmonSystem, tl_Timeline, opts : OptionsPattern[]] :=
  With[{iq = IQAnalysis[data]},
    If[iq === $Failed, $Failed,
      iConstructReadoutInference[iq, sys, tl, {opts}]
    ]
  ] /; KeyExistsQ[data, "z"] || KeyExistsQ[data, "x"] || KeyExistsQ[data, "y"];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier 2 gate-analysis helpers (extracted from iConstructReadoutInference)  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Missing-tier-2 placeholders — when no Timeline is provided *)
iTier2Missing[] := <|
  "GateDuration"    -> Missing["NoTimeline"],
  "ExpectedState"   -> Missing["NoTimeline"],
  "ExpectedBloch"   -> Missing["NoTimeline"],
  "GateFidelity"    -> Missing["NoTimeline"],
  "ErrorBudget"     -> Missing["NoTimeline"],
  "T1Error"         -> Missing["NoTimeline"],
  "T2Error"         -> Missing["NoTimeline"],
  "LeakageEstimate" -> Missing["NoTimeline"],
  "SPAMError"       -> Missing["NoTimeline"],
  "PrepError"       -> Missing["NoTimeline"],
  "ReadoutError"    -> Missing["NoTimeline"],
  "OverRotation"    -> Missing["NoTimeline"],
  "DetuningError"   -> Missing["NoTimeline"]
|>;

(* Compute expected Bloch vector from an expected state (matrix or vector) *)
iExpectedBloch[expectedState_?MatrixQ] :=
  Table[Re[Tr[PauliMatrix[k] . expectedState]], {k, 3}];
iExpectedBloch[expectedState_?VectorQ] :=
  Table[Re[Conjugate[expectedState] . PauliMatrix[k] . expectedState], {k, 3}];

(* Gate fidelity ⟨ψ_expected|ρ_meas|ψ_expected⟩ for pure or mixed targets *)
iGateFidelity[expectedState_?MatrixQ, rhoM_] :=
  Re[Tr[MatrixPower[
    MatrixPower[expectedState, 1/2] . rhoM . MatrixPower[expectedState, 1/2],
    1/2
  ]]]^2;
iGateFidelity[expectedState_?VectorQ, rhoM_] :=
  Re[Conjugate[expectedState] . rhoM . expectedState];

(* Coherence-limited error: (1 - exp(-t/T))/2 with zero guard *)
iCoherenceError[time_?NumericQ, tCoh_?NumericQ] :=
  If[tCoh > 0 && time > 0, (1.0 - Exp[-time / tCoh]) / 2.0, 0.0];

(* Tier 2 main computation — returns an Association with all gate fields *)
iComputeTier2Gate[iq_, sys_, tl_, t1_, t2_, pThermal_, warnings_] :=
  Module[{gateDuration, expectedState, expectedBloch, gateFidelity,
          t1Error, t2Error, leakageEst, readoutError, prepError, spamError,
          overRotation, detuningErr, errorBudget, bv, normBv, normEb},
    gateDuration  = iExtractGateDuration[tl];
    expectedState = iComputeExpectedState[sys, tl];
    expectedBloch = iExpectedBloch[expectedState];
    gateFidelity  = iGateFidelity[expectedState, iq["DensityMatrixMLE"]];

    t1Error = iCoherenceError[gateDuration, t1];
    t2Error = iCoherenceError[gateDuration, t2];
    leakageEst = Max[0.0, 1.0 - iq["Purity"] - t1Error - t2Error];

    readoutError = 1.0 - Mean[Values[iq["AssignmentFidelity"]]];
    prepError    = If[NumericQ[pThermal], pThermal, 0.0];
    spamError    = prepError + readoutError;

    bv = iq["BlochVector"];
    {normBv, normEb} = {Norm[bv], Norm[expectedBloch]};
    overRotation = If[ListQ[expectedBloch],
      ArcCos[Clip[bv . expectedBloch / (normBv * normEb + 1.0*^-20), {-1.0, 1.0}]],
      0.0];
    detuningErr  = If[ListQ[expectedBloch], Abs[bv[[3]] - expectedBloch[[3]]], 0.0];

    errorBudget = <|
      "T1" -> t1Error, "T2" -> t2Error,
      "Leakage" -> leakageEst,
      "SPAM" -> spamError, "Prep" -> prepError, "Readout" -> readoutError,
      "OverRotation" -> overRotation, "Detuning" -> detuningErr
    |>;

    If[NumericQ[gateFidelity],
      With[{totalErr = t1Error + t2Error + leakageEst,
            infidelity = 1.0 - gateFidelity},
        If[Abs[totalErr - infidelity] > 0.05 && infidelity > 0.01,
          Message[ReadoutInference::errorbudget,
            NumberForm[totalErr, 3], NumberForm[infidelity, 3],
            NumberForm[totalErr - infidelity, 3]];
          Internal`StuffBag[warnings, "ErrorBudgetMismatch"]
        ]
      ]
    ];

    <|
      "GateDuration"    -> gateDuration,
      "ExpectedState"   -> expectedState,
      "ExpectedBloch"   -> expectedBloch,
      "GateFidelity"    -> gateFidelity,
      "ErrorBudget"     -> errorBudget,
      "T1Error"         -> t1Error,
      "T2Error"         -> t2Error,
      "LeakageEstimate" -> leakageEst,
      "SPAMError"       -> spamError,
      "PrepError"       -> prepError,
      "ReadoutError"    -> readoutError,
      "OverRotation"    -> overRotation,
      "DetuningError"   -> detuningErr
    |>
  ];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Internal constructor                                                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iConstructReadoutInference[iq_IQAnalysis, sys_TransmonSystem, tl_, optsList_List] :=
  Module[
    {warnings = Internal`Bag[],
     (* Options *)
     readoutDuration, readoutAmplitude,
     (* Layer 0: Input extraction *)
     chi, chiHz, kappa, kappaHz, epsMax, t1, t2, gamma1, gammaPhi,
     ncrit, purcellRate, omegaQ,
     obsSNR, obsSep, bases, hasZ, hasTomography,
     blobCentroids,
     (* Layer 1: Photon number *)
     ss0, ss1, predSep, nBarPred, nBarInferred,
     (* Layer 2: Measurement efficiency *)
     predSNR, eta,
     (* Layer 3: Measurement rates *)
     gammaD, beta, gammaCI, gammaBA, totalMeasRate, tOptimal,
     (* Layer 4: Backaction correction *)
     tRead, p1Obs, p1Corrected, blochCorrected, rhoCorrected,
     (* Layer 5: Optimality *)
     chiOverKappa, optimalityFactor, optimalityLabel, fCeiling,
     nBarOverNCrit,
     (* Layer 6: Thermal *)
     pThermal, tEffective, purcellT1, isPurcellLimited,
     (* Layer 7: Tier 2 gate analysis *)
     hasTier2, gateDuration, expectedState, expectedBloch,
     gateFidelity, errorBudget, t1Error, t2Error, leakageEst,
     spamError, prepError, readoutError, overRotation, detuningErr,
     (* Result *)
     result},

    (* ── Parse options (long-form OptionValue for explicit rule-list source) ── *)
    readoutDuration  = OptionValue[ReadoutInference, optsList, "ReadoutDuration"];
    readoutAmplitude = OptionValue[ReadoutInference, optsList, "ReadoutAmplitude"];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 0: Input Extraction                                            *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* System parameters *)
    chiHz    = sys["Chi"];                         (* Hz *)
    chi      = 2 Pi * chiHz;                       (* rad/s *)
    kappaHz  = sys["CavityLinewidth"];             (* Hz *)
    kappa    = 2 Pi * kappaHz;                     (* rad/s *)
    epsMax   = If[readoutAmplitude === Automatic,
                  sys["EpsilonMax"],               (* rad/s *)
                  readoutAmplitude];
    t1       = sys["T1"];                          (* s *)
    t2       = sys["T2"];                          (* s *)
    gamma1   = sys["Gamma1"];                      (* 1/s *)
    gammaPhi = sys["GammaPhi"];                    (* 1/s *)
    ncrit    = sys["CriticalPhotonNumber"];
    purcellRate = sys["PurcellRate"];              (* Hz *)
    omegaQ   = sys["QubitFrequency"];              (* Hz *)

    (* IQ parameters *)
    bases         = iq["Bases"];
    hasZ          = MemberQ[bases, "z"];
    hasTomography = iq["HasTomography"];
    blobCentroids = iq["BlobCentroids"];

    (* Observed SNR: average across bases *)
    obsSNR = Mean[Values[iq["SNR"]]];

    (* Observed blob separation: average centroid distance across bases *)
    obsSep = Mean @ Table[
      Norm[blobCentroids[b][[2]] - blobCentroids[b][[1]]],
      {b, bases}
    ];

    (* Readout duration *)
    tRead = Which[
      readoutDuration =!= Automatic, readoutDuration,
      tl =!= None, iExtractReadoutDuration[tl],
      True, 1.0*^-6  (* default 1 μs *)
    ];

    (* Validate: negligible chi *)
    If[Abs[chiHz] < 1.0,
      Message[ReadoutInference::nochi, NumberForm[chiHz, 4]];
      Internal`StuffBag[warnings, "NegligibleChi"];
    ];

    (* Validate: short readout *)
    If[kappa > 0 && tRead < 2.0 / kappa,
      Message[ReadoutInference::shortreadout,
        NumberForm[tRead * 10^9, 4],
        NumberForm[2.0 / kappa * 10^9, 4]];
      Internal`StuffBag[warnings, "ShortReadout"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 1: Photon Number                                               *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* Predicted pointer state steady states (from DispersiveReadout.wl) *)
    (* α₀ = -iε / (κ + 2iχ),  α₁ = -iε / (κ - 2iχ) *)
    ss0 = -I * epsMax / (2 (kappa/2 + I * chi));
    ss1 = -I * epsMax / (2 (kappa/2 - I * chi));

    predSep  = Abs[ss0 - ss1];
    nBarPred = (Abs[ss0]^2 + Abs[ss1]^2) / 2.0;

    (* Back-compute n̄ from observed blob separation *)
    (* D_obs = |α₀ - α₁| = ε·2|χ| / √((κ/2)² + χ²)² -- but we use ratio *)
    (* n̄_inferred = n̄_pred × (D_obs / D_pred)² when D_pred > 0 *)
    nBarInferred = If[predSep > 1.0*^-20,
      nBarPred * (obsSep / predSep)^2,
      0.0
    ];

    (* Validate: n_crit *)
    If[ncrit < Infinity && nBarInferred > ncrit,
      Message[ReadoutInference::ncritexceed,
        NumberForm[nBarInferred, 4], NumberForm[ncrit, 4]];
      Internal`StuffBag[warnings, "ExceedsNCrit"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 2: Measurement Efficiency                                      *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* Predicted SNR at steady state: |α₀ - α₁|_ss × √(κ · t_meas) *)
    predSNR = If[kappa > 0 && tRead > 0,
      predSep * Sqrt[kappa * tRead],
      predSep
    ];

    (* Measurement efficiency η = (SNR_obs / SNR_QL)². SNR_QL is the
       quantum-limited (η = 1) discrimination SNR for the PREDICTED pointer
       separation |α₀ - α₁| integrated over t_read:
         SNR_QL = 2 |α₀ - α₁| √(κ · t_read) = 2 · predSNR.
       The factor of 2 is the homodyne-record convention
       J(t) = 2√(κη) Re[e^{-iφ} α] + ξ (Gambetta07 Eq. 4.5), the same convention
       IQTrajectory uses to synthesize shots (per-quadrature σ = 1/(2√(κη t))).
       The reference is built from the predicted separation, not the observed
       one, so that η stays invariant under IQ-plane rescaling: SNR_obs is a
       gain-free ratio (separation / blob width), so its reference must also be
       gain-free. |α₀ - α₁|_pred is in photon units set by the system physics;
       the observed separation is in detector units and would cancel against
       SNR_obs, collapsing η to 1/(σ² κ t) and destroying both its
       gain-invariance and its [0, 1] bound. *)
    eta = With[{etaRefSNR = 2.0 * predSNR},
      If[etaRefSNR > 1.0*^-20, (obsSNR / etaRefSNR)^2, 0.0]
    ];

    (* Validate: η range *)
    If[eta < 0 || eta > 1.5,
      Message[ReadoutInference::etarange, NumberForm[eta, 4]];
      Internal`StuffBag[warnings, "EtaOutOfRange"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 3: Measurement Rates                                           *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* Measurement-induced dephasing: Γ_d = 8χ²n̄/κ (Gambetta07, Krantz19) *)
    gammaD = If[kappa > 0,
      8.0 * chi^2 * nBarInferred / kappa,
      0.0
    ];

    (* β = α₀ - α₁ — full pointer separation (Gambetta07; matches QuantumTrajectory) *)
    beta = ss0 - ss1;

    (* Coherent information rate: Γ_CI = η·κ·|β|² *)
    gammaCI = eta * kappa * Abs[beta]^2;

    (* Backaction rate: Γ_BA = (1-η)·κ·|β|² *)
    gammaBA = Max[0.0, (1.0 - eta)] * kappa * Abs[beta]^2;

    (* Total measurement rate *)
    totalMeasRate = gammaCI + gammaBA;

    (* Optimal measurement time: t_opt = 1/Γ_CI (time to accumulate 1 bit) *)
    tOptimal = If[gammaCI > 0, 1.0 / gammaCI, Infinity];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 4: T₁ Backaction Correction                                    *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* Correct observed Z populations for T₁ decay during readout *)
    p1Obs = If[hasZ,
      With[{pops = iq["PopulationsCorrected"]["z"]},
        pops[[2]]  (* P₁ corrected for readout errors *)
      ],
      Missing["NoZBasis"]
    ];

    (* T₁ correction: P₁_true = (P₁_obs - P_th·(1 - e^{-t/T₁})) / e^{-t/T₁} *)
    (* We first estimate P_th below, but for correction we assume small P_th initially *)
    p1Corrected = If[NumericQ[p1Obs] && t1 > 0 && tRead > 0,
      With[{decayFactor = Exp[-tRead / t1]},
        Clip[p1Obs / decayFactor, {0.0, 1.0}]
      ],
      p1Obs
    ];

    (* Corrected Bloch vector: only z-component changes *)
    blochCorrected = If[hasTomography && NumericQ[p1Corrected],
      With[{bv = iq["BlochVector"]},
        {bv[[1]], bv[[2]], 1.0 - 2.0 * p1Corrected}
      ],
      If[hasTomography, iq["BlochVector"], Missing["NoTomography"]]
    ];

    (* Corrected density matrix *)
    rhoCorrected = If[ListQ[blochCorrected],
      With[{sx = blochCorrected[[1]], sy = blochCorrected[[2]], sz = blochCorrected[[3]]},
        {
          {(1.0 + sz) / 2.0, (sx - I sy) / 2.0},
          {(sx + I sy) / 2.0, (1.0 - sz) / 2.0}
        }
      ],
      Missing["NoTomography"]
    ];

    If[!hasZ,
      Message[ReadoutInference::nozbasis];
      Internal`StuffBag[warnings, "NoZBasis"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 5: Readout Optimality Assessment                               *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* χ/κ ratio — optimal at 0.5 for maximum separation per photon *)
    chiOverKappa = If[kappaHz > 0, Abs[chiHz] / kappaHz, 0.0];

    (* Optimality factor: how much separation is reduced from optimal *)
    (* At χ/κ = 0.5, separation is maximized. Factor = D(χ/κ)/D(0.5) *)
    optimalityFactor = If[chiOverKappa > 0,
      (* |α₀ - α₁| ∝ 2|χ|/√((κ/2)² + χ²) — max at χ = κ/2 *)
      With[{x = chiOverKappa},
        (* Normalized: (2x/√(1/4 + x²)) / (2·0.5/√(1/4 + 0.25)) = x/√(0.25 + x²) *)
        (* At x=0.5: 0.5/√0.5 = 1/√2. Ratio = (x/√(0.25+x²))·√2 *)
        (x / Sqrt[0.25 + x^2]) * Sqrt[2.0]
      ],
      0.0
    ];

    optimalityLabel = Which[
      chiOverKappa < 0.3, "UnderCoupled",
      chiOverKappa > 0.7, "OverCoupled",
      True, "Optimal"
    ];

    (* Warn if suboptimal *)
    If[optimalityFactor < 0.8 && chiOverKappa > 0,
      Message[ReadoutInference::suboptimal,
        NumberForm[chiOverKappa, 3],
        NumberForm[optimalityFactor, 3]];
      Internal`StuffBag[warnings, "SuboptimalChiKappa"];
    ];

    (* Fidelity ceiling: maximum achievable single-shot readout fidelity *)
    (* F_ceiling = 1 - erfc(SNR_pred/2)/2 — from optimal discrimination *)
    fCeiling = If[predSNR > 0,
      1.0 - 0.5 Erfc[predSNR / 2.0],
      0.5
    ];

    (* Photon fraction n̄/n_crit *)
    nBarOverNCrit = If[ncrit < Infinity && ncrit > 0,
      nBarInferred / ncrit,
      0.0
    ];

    (* Purcell-limited T₁ *)
    purcellT1 = If[purcellRate > 0,
      1.0 / (2 Pi * purcellRate),
      Infinity
    ];
    isPurcellLimited = (purcellRate > 0 && gamma1 > 0 && 2 Pi * purcellRate > gamma1);

    If[isPurcellLimited,
      Message[ReadoutInference::purcell,
        NumberForm[purcellRate / 10^3, 4],
        NumberForm[gamma1 / (2 Pi * 10^3), 4]];
      Internal`StuffBag[warnings, "PurcellLimited"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 6: Thermal Population                                          *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    (* Thermal population from corrected Z-basis excited-state population *)
    pThermal = If[NumericQ[p1Corrected],
      Clip[p1Corrected, {0.0, 0.5}],
      Missing["NoZBasis"]
    ];

    (* Effective temperature: T_eff = hf_q / (k_B · ln((1-P_th)/P_th)) *)
    tEffective = If[NumericQ[pThermal] && pThermal > 1.0*^-10 && pThermal < 0.5 && omegaQ > 0,
      With[{ratio = (1.0 - pThermal) / pThermal},
        $hPlanck * omegaQ / ($kBoltzmann * Log[ratio]) * 1000.0  (* convert K → mK *)
      ],
      Missing["Indeterminate"]
    ];

    (* Warn if thermal pop is high *)
    If[NumericQ[pThermal] && pThermal > 0.05,
      Message[ReadoutInference::thermalpop,
        NumberForm[pThermal, 3],
        If[NumericQ[tEffective], NumberForm[tEffective, 4], "unknown"]];
      Internal`StuffBag[warnings, "HighThermalPopulation"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Layer 7: Tier 2 — Gate Analysis (requires Timeline)                  *)
    (*  Extracted into iComputeTier2Gate for testability.                    *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    hasTier2 = (tl =!= None);

    With[{tier2 = If[hasTier2 && hasTomography,
            iComputeTier2Gate[iq, sys, tl, t1, t2, pThermal, warnings],
            iTier2Missing[]]},
      gateDuration  = tier2["GateDuration"];
      expectedState = tier2["ExpectedState"];
      expectedBloch = tier2["ExpectedBloch"];
      gateFidelity  = tier2["GateFidelity"];
      errorBudget   = tier2["ErrorBudget"];
      t1Error       = tier2["T1Error"];
      t2Error       = tier2["T2Error"];
      leakageEst    = tier2["LeakageEstimate"];
      spamError     = tier2["SPAMError"];
      prepError     = tier2["PrepError"];
      readoutError  = tier2["ReadoutError"];
      overRotation  = tier2["OverRotation"];
      detuningErr   = tier2["DetuningError"];
    ];

    (* ══════════════════════════════════════════════════════════════════════ *)
    (*  Assemble Result                                                      *)
    (* ══════════════════════════════════════════════════════════════════════ *)

    result = <|
      (* Tier indicator *)
      "Tier" -> If[hasTier2, 2, 1],

      (* Layer 0: Input references *)
      "IQAnalysisData" -> iq,
      "TransmonSystemData" -> sys,
      "TimelineData" -> tl,

      (* Layer 1: Photon number *)
      "SteadyStateAlpha0" -> ss0,
      "SteadyStateAlpha1" -> ss1,
      "PredictedSeparation" -> predSep,
      "ObservedSeparation" -> obsSep,
      "PredictedPhotonNumber" -> nBarPred,
      "ReadoutPhotonNumber" -> nBarInferred,

      (* Layer 2: Measurement efficiency *)
      "ObservedSNR" -> obsSNR,
      "PredictedSNR" -> predSNR,
      "MeasurementEfficiency" -> eta,

      (* Layer 3: Measurement rates *)
      "MeasurementDephasingRate" -> gammaD,
      "MeasurementInformationRate" -> gammaCI,
      "BackactionRate" -> gammaBA,
      "TotalMeasurementRate" -> totalMeasRate,
      "OptimalMeasurementTime" -> tOptimal,

      (* Layer 4: Backaction correction *)
      "ReadoutDuration" -> tRead,
      "ReadoutBackactionProbability" -> If[NumericQ[p1Obs] && t1 > 0,
        1.0 - Exp[-tRead / t1], 0.0],
      "BackactionCorrectedBlochVector" -> blochCorrected,
      "BackactionCorrectedDensityMatrix" -> rhoCorrected,

      (* Layer 5: Optimality *)
      "EffectiveChiHz" -> chiHz,
      "ChiOverKappa" -> chiOverKappa,
      "ReadoutOptimality" -> optimalityLabel,
      "OptimalityFactor" -> optimalityFactor,
      "FidelityCeiling" -> fCeiling,
      "PhotonFraction" -> nBarOverNCrit,
      "PurcellLimitedT1" -> purcellT1,
      "PurcellLimited" -> isPurcellLimited,

      (* Layer 6: Thermal *)
      "ThermalPopulation" -> pThermal,
      "EffectiveTemperature" -> tEffective,

      (* Layer 7: Tier 2 gate analysis *)
      "ExpectedState" -> expectedState,
      "ExpectedBlochVector" -> expectedBloch,
      "GateFidelity" -> gateFidelity,
      "GateDuration" -> gateDuration,
      "ErrorBudget" -> errorBudget,
      "T1Error" -> t1Error,
      "T2Error" -> t2Error,
      "LeakageEstimate" -> leakageEst,
      "SPAMError" -> spamError,
      "PrepError" -> prepError,
      "ReadoutError" -> readoutError,
      "OverRotationAngle" -> overRotation,
      "DetuningError" -> detuningErr,

      (* Meta *)
      "Warnings" -> Internal`BagPart[warnings, All]
    |>;

    ReadoutInference[result]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Timeline helpers                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Readout duration = longest acquisition window. Readout windows are stored
   under "AdcAcquisitions" as <|"Element","Start","End"|> in ns. *)
iExtractReadoutDuration[tl_Timeline] :=
  With[{acqs = Lookup[tl["Data"], "AdcAcquisitions", {}]},
    If[ListQ[acqs] && Length[acqs] > 0,
      Max[(#["End"] - #["Start"]) & /@ acqs] * 10^-9,  (* ns → s *)
      0.0
    ]
  ];

(* Gate duration (seconds) = qubit evolution time before measurement. When the
   readout is sequenced after the gate, that is the first acquisition start.
   When the readout runs on its own clock concurrent with the drive (no Sync, so
   its acquisition starts at t=0), fall back to the extent of drive activity on
   the non-readout elements, so the coherence-error budget is not understated.
   Envelopes are sampled at 1 ns, so the last nonzero sample index is the drive
   end in ns. *)
iExtractGateDuration[tl_Timeline] :=
  Module[{data = tl["Data"], acqs, roStart, roElems, env, driveEnd},
    acqs = Lookup[data, "AdcAcquisitions", {}];
    roStart = If[ListQ[acqs] && Length[acqs] > 0, Min[#["Start"] & /@ acqs], 0];
    If[roStart > 0,
      roStart * 10^-9,  (* ns → s *)
      roElems = If[ListQ[acqs], Union[#["Element"] & /@ acqs], {}];
      env = Lookup[data, "Envelopes", <||>];
      driveEnd = Max[0, KeyValueMap[
        If[MemberQ[roElems, #1], 0,
          With[{nz = Flatten[Position[#2, s_ /; Abs[s] > 1.*^-12]]},
            If[nz === {}, 0, Last[nz]]]] &, env]];
      driveEnd * 10^-9
    ]
  ];

(* Compute expected state from Timeline using TransmonPhysics *)
iComputeExpectedState[sys_TransmonSystem, tl_Timeline] :=
  Module[{result, dms, rhoFull, rhoQubit, tr},
    (* Ideal (unitary) evolution: zero the decoherence rates by sending
       T1, T2 -> Infinity (so Gamma1 = GammaPhi = 0). Final density matrices
       are stored under "FinalDensityMatrices" (a list, one per sweep point). *)
    result = TransmonPhysics[tl, sys, "T1" -> Infinity, "T2" -> Infinity];
    If[Head[result] =!= TransmonPhysics || result === $Failed,
      {{1.0, 0.0}, {0.0, 0.0}},  (* fallback: |0⟩⟨0| *)
      dms = Lookup[result[[1]], "FinalDensityMatrices", {}];
      If[!ListQ[dms] || Length[dms] == 0,
        {{1.0, 0.0}, {0.0, 0.0}},
        (* Project the final multilevel state onto the qubit {|0⟩,|1⟩} subspace
           and renormalize; leakage out of the subspace is reported separately. *)
        rhoFull  = Last[dms];
        rhoQubit = rhoFull[[1 ;; 2, 1 ;; 2]];
        tr = Re[Tr[rhoQubit]];
        If[tr > 1.*^-12, rhoQubit / tr, {{1.0, 0.0}, {0.0, 0.0}}]
      ]
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property Dispatch                                                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Simple property lookup — delegates to FormatUtils helper *)
ReadoutInference[data_Association][key_String] :=
  iDispatchProperty[ReadoutInference, $riPropertyFunctions, data, key, {}];

(* Property access with options: ri["Plot", PlotRange -> All] *)
ReadoutInference[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[ReadoutInference, $riPropertyFunctions, data, key, {opts}];

(* Multiple keys *)
ReadoutInference[data_Association][keys__String] :=
  Lookup[data, {keys}];

(* Nested access *)
ReadoutInference[data_Association][key1_String, key2_String] :=
  With[{val = Lookup[data, key1, Missing["KeyAbsent", key1]]},
    If[AssociationQ[val], Lookup[val, key2, Missing["KeyAbsent", key2]],
      Missing["NotNested", key1]
    ]
  ];

(* Access back to IQAnalysis *)
ReadoutInference[data_Association]["IQAnalysis"] := data["IQAnalysisData"];
ReadoutInference[data_Association]["TransmonSystem"] := data["TransmonSystemData"];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Computed Property Functions                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$riPropertyFunctions = <|

  "Summary" -> Function[data,
    Module[{s, tier},
      tier = data["Tier"];
      s = "ReadoutInference (Tier " <> ToString[tier] <> "):\n";
      s = s <> "  \[Eta] = " <> ToString[NumberForm[data["MeasurementEfficiency"], 3]];
      s = s <> ",  \!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\) = " <> ToString[NumberForm[data["ReadoutPhotonNumber"], 3]];
      s = s <> ",  \[Chi]/\[Kappa] = " <> ToString[NumberForm[data["ChiOverKappa"], 3]];
      s = s <> "\n  \!\(\*SubscriptBox[\(\[CapitalGamma]\), \(d\)]\)/2\[Pi] = " <>
        iFormatFreq[data["MeasurementDephasingRate"] / (2 Pi)];
      s = s <> ",  F_ceiling = " <> ToString[NumberForm[data["FidelityCeiling"], 4]];
      s = s <> ",  " <> data["ReadoutOptimality"];

      If[NumericQ[data["ThermalPopulation"]],
        s = s <> "\n  P_th = " <> ToString[NumberForm[data["ThermalPopulation"], 3]];
        If[NumericQ[data["EffectiveTemperature"]],
          s = s <> " (" <> ToString[NumberForm[data["EffectiveTemperature"], 3]] <> " mK)";
        ];
      ];

      If[tier == 2 && NumericQ[data["GateFidelity"]],
        s = s <> "\n  Gate fidelity = " <> ToString[NumberForm[data["GateFidelity"], 4]];
        s = s <> ",  T_gate = " <> iFormatTime[data["GateDuration"]];
      ];

      If[Length[data["Warnings"]] > 0,
        s = s <> "\n  Warnings: " <> StringRiffle[data["Warnings"], ", "];
      ];
      s
    ]
  ],

  "Properties" -> Function[data,
    Sort @ DeleteDuplicates @ Join[
      Keys[data],
      {"Properties", "PropertyGuide", "Summary", "Diagnostics",
       "IQAnalysis", "TransmonSystem"}
    ]
  ],

  "PropertyGuide" -> Function[data,
    Dataset[iPropertyGuideReadoutInference[data["Tier"]]]
  ],

  "Diagnostics" -> Function[data,
    Module[{iq, bases, nShots, snrVals, sn,
            obsSNR, predSNR, eta, nBar,
            snrUncerts, obsSNRUncert, etaUncert, nBarUncert,
            pTh, pThUncert, tEff, tEffUncert,
            effRows, rateRows, optRows, thermalRows, gateRows, qualityRows},

      iq = data["IQAnalysisData"];
      bases = iq["Bases"];
      nShots = iq["NShots"];
      snrVals = iq["SNR"];
      sn = iq["ShotNoiseUncertainty"];

      obsSNR  = data["ObservedSNR"];
      predSNR = data["PredictedSNR"];
      eta     = data["MeasurementEfficiency"];
      nBar    = data["ReadoutPhotonNumber"];

      (* ── Uncertainty propagation ── *)

      (* SNR: \[Delta]SNR_avg = (1/N_bases)\[CenterDot]\[Sqrt](\[CapitalSigma] SNR_b^2/(2 n_b)) *)
      snrUncerts = AssociationMap[
        Function[b, snrVals[b] / Sqrt[2.0 nShots[b]]],
        bases];
      obsSNRUncert = Sqrt[Mean[Values[snrUncerts]^2]];

      (* \[Eta]: \[Delta]\[Eta] = 2\[Eta]\[CenterDot]\[Delta]SNR/SNR *)
      etaUncert = If[obsSNR > 1.0*^-10,
        2.0 eta * obsSNRUncert / obsSNR, 0.0];

      (* n-bar: same observable chain, \[Delta]n-bar/n-bar \[TildeEqual] \[Delta]\[Eta]/\[Eta] *)
      nBarUncert = If[eta > 1.0*^-10,
        nBar * etaUncert / eta, 0.0];

      (* P_th: from shot noise on \[Sigma]_z corrected for T1 backaction *)
      pTh = data["ThermalPopulation"];
      pThUncert = If[NumericQ[pTh] && AssociationQ[sn] && KeyExistsQ[sn, "z"],
        With[{t1 = data["TransmonSystemData"]["T1"],
              tRead = data["ReadoutDuration"]},
          If[t1 > 0, sn["z"] / (2.0 Exp[-tRead / t1]),
                      sn["z"] / 2.0]],
        0.0];

      (* T_eff: \[Delta]T = T / (P(1-P)\[CenterDot]|ln((1-P)/P)|) \[CenterDot] \[Delta]P *)
      tEff = data["EffectiveTemperature"];
      tEffUncert = If[NumericQ[tEff] && NumericQ[pTh] &&
                      pTh > 1.0*^-10 && pTh < 0.5 - 1.0*^-10 && pThUncert > 0,
        Abs[tEff / (pTh (1.0 - pTh) * Log[(1.0 - pTh) / pTh])] * pThUncert,
        0.0];

      (* ── Section 1: Efficiency ── *)
      effRows = {
        <|"Section" -> "Efficiency",
          "Metric" -> "\[Eta]",
          "Value" -> Around[eta, etaUncert],
          "Notes" -> "(obs/pred)\:00b2"|>,
        <|"Section" -> "Efficiency",
          "Metric" -> "SNR (obs)",
          "Value" -> Around[obsSNR, obsSNRUncert],
          "Notes" -> "avg over " <> ToString[Length[bases]] <> " bases"|>,
        <|"Section" -> "Efficiency",
          "Metric" -> "SNR (pred)",
          "Value" -> NumberForm[predSNR, {4, 2}],
          "Notes" -> "from system parameters"|>,
        <|"Section" -> "Efficiency",
          "Metric" -> "\!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\)",
          "Value" -> Around[nBar, nBarUncert],
          "Notes" -> "inferred photon number"|>
      };

      (* ── Section 2: Rates ── *)
      rateRows = {
        <|"Section" -> "Rates",
          "Metric" -> "\!\(\*SubscriptBox[\(\[CapitalGamma]\), \(d\)]\)/2\[Pi]",
          "Value" -> iFormatFreq[data["MeasurementDephasingRate"] / (2 Pi)],
          "Notes" -> "meas.\[Hyphen]induced dephasing"|>,
        <|"Section" -> "Rates",
          "Metric" -> "\!\(\*SubscriptBox[\(\[CapitalGamma]\), \(CI\)]\)/2\[Pi]",
          "Value" -> iFormatFreq[data["MeasurementInformationRate"] / (2 Pi)],
          "Notes" -> "information acquisition"|>,
        <|"Section" -> "Rates",
          "Metric" -> "\!\(\*SubscriptBox[\(\[CapitalGamma]\), \(BA\)]\)/2\[Pi]",
          "Value" -> iFormatFreq[data["BackactionRate"] / (2 Pi)],
          "Notes" -> "backaction"|>,
        <|"Section" -> "Rates",
          "Metric" -> "\!\(\*SubscriptBox[\(t\), \(opt\)]\)",
          "Value" -> If[data["OptimalMeasurementTime"] < Infinity,
            iFormatTime[data["OptimalMeasurementTime"]], "\[Infinity]"],
          "Notes" -> "1/\!\(\*SubscriptBox[\(\[CapitalGamma]\), \(CI\)]\)"|>,
        <|"Section" -> "Rates",
          "Metric" -> "\!\(\*SubscriptBox[\(t\), \(read\)]\)",
          "Value" -> iFormatTime[data["ReadoutDuration"]],
          "Notes" -> If[data["OptimalMeasurementTime"] < Infinity &&
                        data["ReadoutDuration"] < data["OptimalMeasurementTime"],
                      "< \!\(\*SubscriptBox[\(t\), \(opt\)]\)", ""]|>
      };

      (* ── Section 3: Optimality ── *)
      optRows = {
        <|"Section" -> "Optimality",
          "Metric" -> "\[Chi]/\[Kappa]",
          "Value" -> NumberForm[data["ChiOverKappa"], {3, 3}],
          "Notes" -> "optimal = 0.5"|>,
        <|"Section" -> "Optimality",
          "Metric" -> "Optimality",
          "Value" -> NumberForm[data["OptimalityFactor"], {3, 2}],
          "Notes" -> data["ReadoutOptimality"]|>,
        <|"Section" -> "Optimality",
          "Metric" -> "\!\(\*SubscriptBox[\(F\), \(ceil\)]\)",
          "Value" -> NumberForm[data["FidelityCeiling"], {4, 4}],
          "Notes" -> "max single\[Hyphen]shot fidelity"|>,
        <|"Section" -> "Optimality",
          "Metric" -> "\!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\)/\!\(\*SubscriptBox[\(n\), \(crit\)]\)",
          "Value" -> NumberForm[data["PhotonFraction"], {3, 3}],
          "Notes" -> If[data["PhotonFraction"] > 0.1, "high!", ""]|>
      };

      (* ── Section 4: Thermal (when Z-basis available) ── *)
      thermalRows = Join[
        If[NumericQ[pTh],
          {<|"Section" -> "Thermal",
             "Metric" -> "\!\(\*SubscriptBox[\(P\), \(th\)]\)",
             "Value" -> Around[pTh, pThUncert],
             "Notes" -> "residual excited pop."|>,
           If[NumericQ[tEff],
             <|"Section" -> "Thermal",
               "Metric" -> "\!\(\*SubscriptBox[\(T\), \(eff\)]\)",
               "Value" -> Around[tEff, tEffUncert],
               "Notes" -> "mK"|>,
             Nothing]},
          {}],
        {<|"Section" -> "Thermal",
           "Metric" -> "\!\(\*SubscriptBox[\(T\), \(1,Purcell\)]\)",
           "Value" -> If[data["PurcellLimitedT1"] < Infinity,
             iFormatTime[data["PurcellLimitedT1"]], "\[Infinity]"],
           "Notes" -> If[TrueQ[data["PurcellLimited"]], "Purcell limited!", ""]|>}
      ];

      (* ── Section 5: Gate analysis (Tier 2 only) ── *)
      gateRows = If[data["Tier"] == 2 && NumericQ[data["GateFidelity"]],
        With[{eb = data["ErrorBudget"]},
          {<|"Section" -> "Gate",
             "Metric" -> "\!\(\*SubscriptBox[\(F\), \(gate\)]\)",
             "Value" -> NumberForm[data["GateFidelity"], {4, 4}],
             "Notes" -> ""|>,
           <|"Section" -> "Gate",
             "Metric" -> "\!\(\*SubscriptBox[\(T\), \(gate\)]\)",
             "Value" -> iFormatTime[data["GateDuration"]],
             "Notes" -> ""|>,
           <|"Section" -> "Gate",
             "Metric" -> "\!\(\*SubscriptBox[\(\[Epsilon]\), \(T1\)]\)",
             "Value" -> NumberForm[eb["T1"], {3, 4}],
             "Notes" -> ""|>,
           <|"Section" -> "Gate",
             "Metric" -> "\!\(\*SubscriptBox[\(\[Epsilon]\), \(T2\)]\)",
             "Value" -> NumberForm[eb["T2"], {3, 4}],
             "Notes" -> ""|>,
           <|"Section" -> "Gate",
             "Metric" -> "\!\(\*SubscriptBox[\(\[Epsilon]\), \(SPAM\)]\)",
             "Value" -> NumberForm[eb["SPAM"], {3, 4}],
             "Notes" -> "prep + readout"|>,
           <|"Section" -> "Gate",
             "Metric" -> "Leakage",
             "Value" -> NumberForm[eb["Leakage"], {3, 4}],
             "Notes" -> "residual"|>}
        ],
        {}
      ];

      (* ── Section 6: Quality ── *)
      qualityRows = {
        <|"Section" -> "Quality",
          "Metric" -> "Tier",
          "Value" -> data["Tier"],
          "Notes" -> If[data["Tier"] == 2, "with Timeline", "IQ + System"]|>,
        <|"Section" -> "Quality",
          "Metric" -> "Warnings",
          "Value" -> If[data["Warnings"] === {}, "none",
            StringRiffle[data["Warnings"], "; "]],
          "Notes" -> ""|>
      };

      Dataset[Join[effRows, rateRows, optRows, thermalRows, gateRows, qualityRows]]
    ]
  ]

|>;


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  PropertyGuide                                                             *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iPropertyGuideReadoutInference[tier_Integer] := Join[
  (* Tier 1 properties — always present *)
  {
    <|"Property" -> "MeasurementEfficiency", "Type" -> "Real",
      "Description" -> "\[Eta] = (SNR_obs/SNR_QL)\:00b2 with quantum-limited SNR_QL = 2|\[Alpha]\:2080\[Minus]\[Alpha]\:2081|\[Sqrt](\[Kappa] t_read); quantum efficiency of the measurement chain"|>,
    <|"Property" -> "ReadoutPhotonNumber", "Type" -> "Real",
      "Description" -> "Inferred intracavity photon number \!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\), back-computed from blob separation"|>,
    <|"Property" -> "PredictedPhotonNumber", "Type" -> "Real",
      "Description" -> "Predicted \!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\) from steady-state pointer states"|>,
    <|"Property" -> "ObservedSNR", "Type" -> "Real",
      "Description" -> "Signal-to-noise ratio from IQ blob geometry (average across bases)"|>,
    <|"Property" -> "PredictedSNR", "Type" -> "Real",
      "Description" -> "Predicted SNR = |\[Alpha]\:2080 \[Minus] \[Alpha]\:2081| \[Times] \[Sqrt](\[Kappa]\[CenterDot]t_read)"|>,
    <|"Property" -> "ObservedSeparation", "Type" -> "Real",
      "Description" -> "Average blob centroid separation in IQ plane"|>,
    <|"Property" -> "PredictedSeparation", "Type" -> "Real",
      "Description" -> "Predicted pointer state separation |\[Alpha]\:2080 \[Minus] \[Alpha]\:2081|_ss"|>,
    <|"Property" -> "SteadyStateAlpha0", "Type" -> "Complex",
      "Description" -> "Predicted coherent state \[Alpha]\:2080 = \[Minus]i\[Epsilon]/(2(\[Kappa]/2 + i\[Chi])) for qubit in |0\[RightAngleBracket]"|>,
    <|"Property" -> "SteadyStateAlpha1", "Type" -> "Complex",
      "Description" -> "Predicted coherent state \[Alpha]\:2081 = \[Minus]i\[Epsilon]/(2(\[Kappa]/2 \[Minus] i\[Chi])) for qubit in |1\[RightAngleBracket]"|>,
    <|"Property" -> "MeasurementDephasingRate", "Type" -> "Real",
      "Description" -> Row[{Subscript["\[CapitalGamma]", "d"], " = 8\[Chi]\:00b2\!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\)/\[Kappa] \[LongDash] measurement-induced dephasing rate (rad/s)"}]|>,
    <|"Property" -> "MeasurementInformationRate", "Type" -> "Real",
      "Description" -> Row[{Subscript["\[CapitalGamma]", "CI"], " = \[Eta]\[CenterDot]\[Kappa]\[CenterDot]|\[Beta]|\:00b2 \[LongDash] coherent information acquisition rate (rad/s)"}]|>,
    <|"Property" -> "BackactionRate", "Type" -> "Real",
      "Description" -> Row[{Subscript["\[CapitalGamma]", "BA"], " = (1\[Minus]\[Eta])\[CenterDot]\[Kappa]\[CenterDot]|\[Beta]|\:00b2 \[LongDash] quantum backaction rate (rad/s)"}]|>,
    <|"Property" -> "TotalMeasurementRate", "Type" -> "Real",
      "Description" -> Row[{Subscript["\[CapitalGamma]", "CI"], " + ", Subscript["\[CapitalGamma]", "BA"], " \[LongDash] total measurement rate (rad/s)"}]|>,
    <|"Property" -> "OptimalMeasurementTime", "Type" -> "Real",
      "Description" -> Row[{"1/", Subscript["\[CapitalGamma]", "CI"], " \[LongDash] optimal integration time (s)"}]|>,
    <|"Property" -> "ReadoutDuration", "Type" -> "Real",
      "Description" -> "Readout integration time used for inference (s)"|>,
    <|"Property" -> "ReadoutBackactionProbability", "Type" -> "Real",
      "Description" -> "P(T\:2081 decay during readout) = 1 \[Minus] exp(\[Minus]t_read/T\:2081)"|>,
    <|"Property" -> "BackactionCorrectedBlochVector", "Type" -> "List",
      "Description" -> "Bloch vector with z-component corrected for T\:2081 decay during readout"|>,
    <|"Property" -> "BackactionCorrectedDensityMatrix", "Type" -> "Matrix",
      "Description" -> "\[Rho] reconstructed from backaction-corrected Bloch vector"|>,
    <|"Property" -> "EffectiveChiHz", "Type" -> "Real",
      "Description" -> "\[Chi]/2\[Pi] used for inference (Hz)"|>,
    <|"Property" -> "ChiOverKappa", "Type" -> "Real",
      "Description" -> "|\[Chi]|/\[Kappa] ratio (optimal = 0.5 for max separation per photon)"|>,
    <|"Property" -> "ReadoutOptimality", "Type" -> "String",
      "Description" -> "\"Optimal\", \"UnderCoupled\", or \"OverCoupled\" based on \[Chi]/\[Kappa]"|>,
    <|"Property" -> "OptimalityFactor", "Type" -> "Real",
      "Description" -> "Separation efficiency relative to \[Chi]/\[Kappa] = 0.5 optimum (0 to 1)"|>,
    <|"Property" -> "FidelityCeiling", "Type" -> "Real",
      "Description" -> "Maximum achievable single-shot readout fidelity from predicted SNR"|>,
    <|"Property" -> "PhotonFraction", "Type" -> "Real",
      "Description" -> Row[{"\!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\)/", Subscript["n", "crit"], " \[LongDash] fraction of critical photon number"}]|>,
    <|"Property" -> "PurcellLimitedT1", "Type" -> "Real",
      "Description" -> Row[{Subscript["T", "1,Purcell"], " = 1/(2\[Pi]", Subscript["\[CapitalGamma]", "Purcell"], ") (s)"}]|>,
    <|"Property" -> "PurcellLimited", "Type" -> "Boolean",
      "Description" -> "True if Purcell rate exceeds intrinsic relaxation"|>,
    <|"Property" -> "ThermalPopulation", "Type" -> "Real",
      "Description" -> Row[{Subscript["P", "th"], " \[LongDash] residual excited-state population from thermal effects"}]|>,
    <|"Property" -> "EffectiveTemperature", "Type" -> "Real",
      "Description" -> Row[{Subscript["T", "eff"], " (mK) from ", Subscript["P", "th"], " via Boltzmann distribution"}]|>,
    <|"Property" -> "Warnings", "Type" -> "List[String]",
      "Description" -> "Diagnostic warnings issued during inference"|>,
    <|"Property" -> "IQAnalysis", "Type" -> "IQAnalysis",
      "Description" -> "Original IQAnalysis result object"|>,
    <|"Property" -> "TransmonSystem", "Type" -> "TransmonSystem",
      "Description" -> "Original TransmonSystem used for inference"|>,
    <|"Property" -> "Summary", "Type" -> "String",
      "Description" -> "Human-readable multi-line summary"|>,
    <|"Property" -> "Properties", "Type" -> "List[String]",
      "Description" -> "All available property names"|>,
    <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
      "Description" -> "This guide"|>,
    <|"Property" -> "Diagnostics", "Type" -> "Dataset",
      "Description" -> "Key metrics with Around uncertainties: \[Eta], SNR, \!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\), rates, optimality, thermal, gate (Tier 2)"|>
  },
  (* Tier 2 properties — only when Timeline provided *)
  If[tier >= 2,
    {
      <|"Property" -> "ExpectedState", "Type" -> "Matrix | Vector",
        "Description" -> "Ideal quantum state predicted from timeline pulse simulation"|>,
      <|"Property" -> "ExpectedBlochVector", "Type" -> "List",
        "Description" -> "Bloch vector of expected state"|>,
      <|"Property" -> "GateFidelity", "Type" -> "Real",
        "Description" -> "F = \[LeftAngleBracket]\[Psi]_exp|\[Rho]_meas|\[Psi]_exp\[RightAngleBracket] \[LongDash] fidelity to expected state"|>,
      <|"Property" -> "GateDuration", "Type" -> "Real",
        "Description" -> "Total gate duration excluding readout (s)"|>,
      <|"Property" -> "ErrorBudget", "Type" -> "Association",
        "Description" -> "Decomposed error sources: T1, T2, Leakage, SPAM, Prep, Readout"|>,
      <|"Property" -> "T1Error", "Type" -> "Real",
        "Description" -> "\[Epsilon]_T1 = (1 \[Minus] exp(\[Minus]t_gate/T\:2081))/2"|>,
      <|"Property" -> "T2Error", "Type" -> "Real",
        "Description" -> "\[Epsilon]_T2 = (1 \[Minus] exp(\[Minus]t_gate/T\:2082))/2"|>,
      <|"Property" -> "LeakageEstimate", "Type" -> "Real",
        "Description" -> "Residual infidelity not explained by T\:2081/T\:2082 decoherence"|>,
      <|"Property" -> "SPAMError", "Type" -> "Real",
        "Description" -> "State preparation and measurement error"|>,
      <|"Property" -> "PrepError", "Type" -> "Real",
        "Description" -> "State preparation error (thermal population)"|>,
      <|"Property" -> "ReadoutError", "Type" -> "Real",
        "Description" -> "Readout assignment error (1 \[Minus] assignment fidelity)"|>,
      <|"Property" -> "OverRotationAngle", "Type" -> "Real",
        "Description" -> "Angular deviation between measured and expected Bloch vectors (rad)"|>,
      <|"Property" -> "DetuningError", "Type" -> "Real",
        "Description" -> "Z-component deviation between measured and expected Bloch vectors"|>
    },
    {}
  ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Format / Display                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: magnifying glass over IQ blob *)
$readoutInferenceIcon = Graphics[{
  (* Light purple rounded background *)
  FaceForm[RGBColor[0.92, 0.88, 0.96]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Two IQ blobs *)
  RGBColor[0.30, 0.55, 0.85], Opacity[0.5], Disk[{0.35, 0.45}, 0.14],
  RGBColor[0.85, 0.35, 0.30], Opacity[0.5], Disk[{0.65, 0.55}, 0.14],
  (* Magnifying glass *)
  Opacity[1], RGBColor[0.25, 0.25, 0.35], AbsoluteThickness[1.5],
  Circle[{0.55, 0.58}, 0.22],
  Line[{{0.55 - 0.22 Cos[Pi/4], 0.58 - 0.22 Sin[Pi/4]},
        {0.55 - 0.36 Cos[Pi/4], 0.58 - 0.36 Sin[Pi/4]}}]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

ReadoutInference /: MakeBoxes[
    ri : ReadoutInference[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[ReadoutInference,
    ri, $readoutInferenceIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"\[Eta]: ",
         NumberForm[N@data["MeasurementEfficiency"], 3]}],
       BoxForm`SummaryItem[{
         Row[{"\!\(\*OverscriptBox[\(n\), \(\[Dash]\)]\)", ": "}],
         NumberForm[N@data["ReadoutPhotonNumber"], 3]}]},
      {BoxForm`SummaryItem[{
         Row[{Subscript["\[CapitalGamma]", "d"], "/2\[Pi]: "}],
         iFormatFreq[data["MeasurementDephasingRate"] / (2 Pi)]}],
       BoxForm`SummaryItem[{
         Row[{Subscript["F", "ceil"], ": "}],
         NumberForm[N@data["FidelityCeiling"], 4]}]}
    },
    (* Collapsed *)
    {
      {BoxForm`SummaryItem[{"\[Chi]/\[Kappa]: ",
         NumberForm[N@data["ChiOverKappa"], 3]}],
       BoxForm`SummaryItem[{"optimality: ", data["ReadoutOptimality"]}]},
      {BoxForm`SummaryItem[{
         Row[{Subscript["T", "1,Purcell"], ": "}],
         If[data["PurcellLimitedT1"] < Infinity,
           iFormatTime[data["PurcellLimitedT1"]],
           "\[Infinity]"
         ]}],
       BoxForm`SummaryItem[{
         Row[{Subscript["P", "th"], ": "}],
         If[NumericQ[data["ThermalPopulation"]],
           ScientificForm[N@data["ThermalPopulation"], 3],
           "\[Dash]"
         ]}]},
      If[NumericQ[data["EffectiveTemperature"]],
        {BoxForm`SummaryItem[{
           Row[{Subscript["T", "eff"], ": "}],
           Row[{NumberForm[N@data["EffectiveTemperature"], 3], " mK"}]}],
         SpanFromLeft},
        Nothing
      ],
      (* Tier 2 extras *)
      If[data["Tier"] == 2 && NumericQ[data["GateFidelity"]],
        {BoxForm`SummaryItem[{"gate F: ",
           NumberForm[N@data["GateFidelity"], 4]}],
         BoxForm`SummaryItem[{
           Row[{Subscript["T", "gate"], ": "}],
           iFormatTime[data["GateDuration"]]}]},
        Nothing
      ],
      {BoxForm`SummaryItem[{"warnings: ",
         If[data["Warnings"] === {}, "none",
            StringRiffle[data["Warnings"], ", "]]}],
       SpanFromLeft}
    },
    StandardForm
  ] /; AssociationQ[data];


