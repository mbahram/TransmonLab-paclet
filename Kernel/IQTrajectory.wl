(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`IQTrajectoryImpl` -- Physics-based IQ measurement simulation      *)
(* Produces single-shot IQ data by combining QuantumTrajectory (qubit SDE) with  *)
(* DispersiveReadout (cavity ring-up), using the shared Wiener process from the  *)
(* augmented SDE to ensure exact noise correlations between qubit dynamics and    *)
(* measurement record.                                                            *)
(*                                                                                *)
(* Supports two output modes:                                                     *)
(*   Default:        Final integrated (I, Q) point per shot                       *)
(*   TimeResolved:   Full measurement record J(t) per shot — TemporalData        *)
(*                                                                                *)
(* The time-resolved IQ at each step is (Gambetta07 Eq. 4.8, Girvin14 Eq. B.45): *)
(*   IQ_k(t_i) = alpha_k(t_i) + dW_par/(2 dt sqrt(kappa eta)) e^{i phi}         *)
(*                              + dW_perp/(2 dt sqrt(kappa eta)) e^{i(phi+pi/2)} *)
(* where alpha_k = p0 alpha0 + p1 alpha1 is the conditioned cavity field,         *)
(* dW_par is the shared Wiener increment, and dW_perp is independent.             *)
(*                                                                                *)
(* Reference: Gambetta07 (arXiv:0709.4264) Eq. 4.5, 4.8, 4.11                   *)
(*            Girvin14 (Les Houches) Eq. B.45: a_out = a_in + sqrt(kappa) a      *)
(*            Bishop10 (arXiv:1007.3520) Eq. 4.5, 4.7-4.8                        *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[IQTrajectory]


(* ======================================================================= *)
(*  Messages                                                                *)
(* ======================================================================= *)

IQTrajectory::undefprop = "property `` is undefined for this trajectory";

IQTrajectory::failprop = "property `` failed with ``";

IQTrajectory::unknownbasis =
  "Unknown measurement basis \"`1`\". Expected \"x\", \"y\", or \"z\", or provide explicit \"InitialStates\".";

IQTrajectory::t1limited =
  "Readout may be T\:2081-limited: T\:2081 \[CenterDot] \[Kappa] = `1` < 5. Significant qubit decay during readout will degrade IQ blob separation and readout fidelity.";

IQTrajectory::deprecated =
  "Property \"`1`\" is deprecated. Use \"`2`\" instead.";


(* ======================================================================= *)
(*  Default initial states for each measurement basis                       *)
(*  These represent |0> after basis rotation:                               *)
(*    z: no rotation -> ground state                                        *)
(*    x: Ry(-pi/2)|0> = |+x> = (|0>+|1>)/sqrt(2)                         *)
(*    y: Rx(pi/2)|0>  = |+y> = (|0>+i|1>)/sqrt(2)                        *)
(* ======================================================================= *)

(* "Calibration" is a special two-preparation protocol: half shots in |0⟩, half in |1⟩.
   This is the standard readout calibration procedure in cQED experiments. *)
$defaultInitialStates = <|
  "z" -> "Calibration",
  "x" -> {1.0, Pi/2, 0.0},
  "y" -> {1.0, Pi/2, Pi/2}
|>;


(* ======================================================================= *)
(*  Constructor                                                             *)
(* ======================================================================= *)

Options[IQTrajectory] = {
  "NShots"                -> 2000,
  "NSteps"                -> 1000,
  "Seed"                  -> Automatic,
  "MeasurementEfficiency" -> 1.0,
  "LOPhase"               -> Automatic,
  "RabiFrequency"         -> 0.0,
  "Bases"                 -> {"z"},
  "InitialStates"         -> Automatic,
  "TimeResolved"          -> False,
  "ShowProgress"          -> True
};

IQTrajectory[sys_TransmonSystem, dr_DispersiveReadout, opts : OptionsPattern[]] :=
  Module[
    {nShots, nSteps, seed, eta, loPhase, omegaX, bases,
     initialStates, timeResolved, showProgress, innerShowProgress,
     kappa, tFinal, alpha0Func, alpha1Func, runBases,
     currentBasisIndex = 0, basisFraction,
     basisResults, measData, trData, data},

    (* -- Parse options -- *)
    nShots         = OptionValue["NShots"];
    nSteps         = OptionValue["NSteps"];
    seed           = OptionValue["Seed"];
    eta            = OptionValue["MeasurementEfficiency"];
    loPhase        = OptionValue["LOPhase"];
    omegaX         = OptionValue["RabiFrequency"];
    bases          = OptionValue["Bases"];
    initialStates  = OptionValue["InitialStates"];
    timeResolved   = TrueQ[OptionValue["TimeResolved"]];
    showProgress   = TrueQ[OptionValue["ShowProgress"]];

    (* Resolve initial states *)
    If[initialStates === Automatic,
      initialStates = $defaultInitialStates;
    ];

    (* -- Extract cavity parameters -- *)
    kappa      = dr["Kappa"];         (* rad/s *)
    tFinal     = dr["ReadoutDuration"];  (* seconds *)
    alpha0Func = dr["Alpha0"];        (* complex InterpolatingFunction *)
    alpha1Func = dr["Alpha1"];        (* complex InterpolatingFunction *)

    (* -- T1 warning: readout may be limited by qubit decay -- *)
    With[{t1Kappa = kappa / sys["Gamma1"]},
      If[t1Kappa < 5, Message[IQTrajectory::t1limited, NumberForm[t1Kappa, 3]]]
    ];

    (* -- Run per-basis simulations --
       When there are 2+ bases AND ShowProgress is True, wrap the basis-level
       loop with a progress bar and silence the inner QuantumTrajectory bar so
       only one indicator is visible.  Single-basis runs (or ShowProgress False)
       fall through to a plain Map and let QuantumTrajectory show its own bar
       at the trajectory-ensemble level. *)
    innerShowProgress = showProgress && Length[bases] < 2;
    basisFraction := currentBasisIndex / Length[bases];

    runBases[] := Association @ MapIndexed[
      Function[{basis, idx},
        currentBasisIndex = First[idx];
        Module[{initState, basisSeed},

          initState = Lookup[initialStates, basis, $Failed];
          If[initState === $Failed,
            Message[IQTrajectory::unknownbasis, basis];
            initState = "Ground";  (* fallback *)
          ];

          (* Per-basis seed: deterministic but distinct *)
          basisSeed = If[seed === Automatic, Automatic,
            seed + Hash[basis, "CRC32"]];

          If[initState === "Calibration",
            basis -> iRunCalibrationBasis[sys, dr, nShots, nSteps,
              basisSeed, eta, loPhase, omegaX, seed,
              alpha0Func, alpha1Func, kappa, tFinal, timeResolved,
              innerShowProgress],

            basis -> iRunSingleBasis[sys, dr, initState, nShots, nSteps,
              basisSeed, eta, loPhase, omegaX, seed,
              alpha0Func, alpha1Func, kappa, tFinal, timeResolved,
              innerShowProgress]
          ]
        ]
      ],
      bases
    ];

    basisResults = If[showProgress && Length[bases] >= 2,
      Progress`EvaluateWithProgress[
        runBases[],
        <|
          "Text" -> Row[{"Simulating IQ across ", Length[bases], " bases"}],
          "Progress" :> basisFraction,
          "Percentage" :> basisFraction,
          "ElapsedTime" -> Automatic,
          "RemainingTime" -> Automatic
        |>
      ],
      runBases[]
    ];

    (* -- Build measurement data in IQAnalysis format -- *)
    (* IQAnalysis expects: <|"z" -> <|"i" -> {list}, "q" -> {list}|>, ...|> *)
    measData = Association @ Map[
      # -> <|"i" -> basisResults[#]["i"],
             "q" -> basisResults[#]["q"]|> &,
      bases
    ];

    (* -- Build time-resolved data (per-basis association) -- *)
    trData = If[timeResolved,
      Association @ Map[
        # -> <|
          "IQTraces"     -> basisResults[#]["IQTraces"],
          "IQCumulative" -> basisResults[#]["IQCumulative"],
          "TimeAxis"     -> basisResults[#]["TimeAxis"]
        |> &,
        bases
      ],
      None
    ];

    (* -- Assemble result -- *)
    data = <|
      "MeasurementData"       -> measData,
      "BasisResults"          -> basisResults,
      "Bases"                 -> bases,
      "NShots"                -> nShots,
      "NSteps"                -> nSteps,
      "ReadoutDuration"       -> tFinal,
      "MeasurementEfficiency" -> eta,
      "LOPhase"               -> basisResults[bases[[1]]]["QuantumTrajectory"]["LOPhase"],
      "GammaCI"               -> basisResults[bases[[1]]]["QuantumTrajectory"]["GammaCI"],
      "Kappa"                 -> kappa,
      "Seed"                  -> seed,
      "TimeResolved"          -> timeResolved,
      If[timeResolved, "TimeResolvedData" -> trData, Nothing]
    |>;

    IQTrajectory[data]
  ];


(* ======================================================================= *)
(*  Per-basis simulation helpers                                            *)
(* ======================================================================= *)

(* Single-preparation basis: all shots use one initial state *)
iRunSingleBasis[sys_, dr_, initState_, nShots_, nSteps_,
    basisSeed_, eta_, loPhase_, omegaX_, masterSeed_,
    alpha0Func_, alpha1Func_, kappa_, tFinal_,
    timeResolved_: False, showProgress_: True] :=
  Module[{qt, zTrajs, sTrajs, sqrtGCI, phi, timeAxis, perpSeed,
          iData, qData, result, trResult},
    qt = QuantumTrajectory[sys, dr,
      "NTrajectories"         -> nShots,
      "NSteps"                -> nSteps,
      "Seed"                  -> basisSeed,
      "MeasurementEfficiency" -> eta,
      "LOPhase"               -> loPhase,
      "RabiFrequency"         -> omegaX,
      "InitialState"          -> initState,
      "RecordHomodyne"        -> True,
      "ShowProgress"          -> showProgress
    ];

    zTrajs   = qt["Trajectories"];
    sTrajs   = qt["IntegratedSignal"];
    sqrtGCI  = Sqrt[qt["GammaCI"]];
    phi      = qt["LOPhase"];
    timeAxis = qt["TimeAxis"];

    perpSeed = If[masterSeed === Automatic,
      RandomInteger[{0, 10^9}],
      basisSeed + 7919
    ];

    {iData, qData} = iReconstructFinalIQ[
      zTrajs, sTrajs, timeAxis,
      alpha0Func, alpha1Func,
      kappa, eta, sqrtGCI, phi, tFinal, perpSeed
    ];

    result = <|"i" -> iData, "q" -> qData, "QuantumTrajectory" -> qt|>;

    (* Time-resolved reconstruction: instantaneous + cumulative IQ traces *)
    If[TrueQ[timeResolved],
      trResult = iReconstructTimeResolvedIQ[
        zTrajs, sTrajs, timeAxis,
        alpha0Func, alpha1Func,
        kappa, eta, sqrtGCI, phi, tFinal, perpSeed + 31337
      ];
      result = Join[result, trResult];
    ];

    result
  ];


(* Two-preparation calibration protocol: half ground + half excited.
   Standard cQED readout calibration — produces two well-separated IQ blobs. *)
iRunCalibrationBasis[sys_, dr_, nShots_, nSteps_,
    basisSeed_, eta_, loPhase_, omegaX_, masterSeed_,
    alpha0Func_, alpha1Func_, kappa_, tFinal_,
    timeResolved_: False, showProgress_: True] :=
  Module[{nGnd, nExc, seedGnd, seedExc, resGnd, resExc, result},

    nGnd = Ceiling[nShots / 2];
    nExc = nShots - nGnd;

    (* Deterministic sub-seeds: ground gets base seed, excited gets offset *)
    seedGnd = basisSeed;
    seedExc = If[basisSeed === Automatic, Automatic, basisSeed + 104729];

    resGnd = iRunSingleBasis[sys, dr, "Ground", nGnd, nSteps,
      seedGnd, eta, loPhase, omegaX, masterSeed,
      alpha0Func, alpha1Func, kappa, tFinal, timeResolved, showProgress];

    resExc = iRunSingleBasis[sys, dr, "Excited", nExc, nSteps,
      seedExc, eta, loPhase, omegaX, masterSeed,
      alpha0Func, alpha1Func, kappa, tFinal, timeResolved, showProgress];

    (* Concatenate IQ data; store ground QT as representative *)
    result = <|
      "i" -> Join[resGnd["i"], resExc["i"]],
      "q" -> Join[resGnd["q"], resExc["q"]],
      "QuantumTrajectory" -> resGnd["QuantumTrajectory"]
    |>;

    (* Concatenate time-resolved data if present *)
    If[TrueQ[timeResolved],
      result = Join[result, <|
        "IQTraces"     -> Join[resGnd["IQTraces"], resExc["IQTraces"]],
        "IQCumulative" -> Join[resGnd["IQCumulative"], resExc["IQCumulative"]],
        "TimeAxis"     -> resGnd["TimeAxis"]
      |>];
    ];

    result
  ];


(* ======================================================================= *)
(*  Core physics: IQ reconstruction from augmented SDE                      *)
(* ======================================================================= *)

(* Reconstruct final-time IQ points from z(t) and s(t) trajectories.

   Physics (Gambetta07 Eq. 4.5, 4.8, 4.11):
   The augmented SDE stores s(t) = Integral_0^t Jbar(t') dt' where
     Jbar(t) = Sqrt[GammaCI] * z(t) + xi(t)   (processed measurement record)
   with xi(t) = dW/dt being the SAME noise that drives the qubit SDE.

   The IQ point is reconstructed as:
   1. Signal: time-averaged conditioned cavity field
        alpha_k(t) = p0(t) alpha0(t) + p1(t) alpha1(t),  p0 = (1+z)/2
        signal_k = (1/T) Integral_0^T alpha_k(t) dt   (complex-valued)
   2. Parallel noise: from the shared Wiener process, projected onto IQ plane
        W_total = s(T) - Sqrt[GammaCI] * dt * Sum[z(t_i)]
        noise_parallel = W_total / (2 * T * Sqrt[kappa * eta]) * Exp[I * phi]
   3. Perpendicular noise: independent Gaussian
        noise_perp = N(0, 1/(2*Sqrt[kappa*eta*T])) * Exp[I*(phi + Pi/2)]
   4. IQ_k = signal_k + noise_parallel + noise_perp

   Both noise terms have variance 1/(4*kappa*eta*T) per quadrature,
   consistent with homodyne noise converted to cavity field units via
   alpha = J / (2*sqrt(kappa*eta)).  The parallel noise is EXACTLY
   correlated with the qubit trajectory by construction (same dW). *)

iReconstructFinalIQ[zTrajs_, sTrajs_, tVals_, alpha0Func_, alpha1Func_,
    kappa_, eta_, sqrtGCI_, phi_, tFinal_, perpSeed_] :=
  Module[{nShots, nSteps, dt, alpha0Vals, alpha1Vals,
          scaleFactor, perpSigma, perpNoise, iList, qList},

    nShots = Length[zTrajs];
    nSteps = Length[tVals] - 1;
    dt = N[tVals[[2]] - tVals[[1]]];

    (* Pre-evaluate deterministic cavity fields at all time points *)
    alpha0Vals = Developer`ToPackedArray[N[alpha0Func /@ tVals]];
    alpha1Vals = Developer`ToPackedArray[N[alpha1Func /@ tVals]];

    (* Noise conversion: Wiener process (units sqrt[s]) -> cavity field amplitude.
       The factor of 2 comes from the quadrature operator convention:
       J(t) = 2 sqrt(kappa eta) Re[e^{-i phi} alpha_k] + xi  (Gambetta07 Eq. 4.5)
       Converting to field units: alpha_est = J/(2 sqrt(kappa eta))
       => noise = dW / (2 sqrt(kappa eta) dt) per step, integrated over T. *)
    scaleFactor = If[kappa * eta > 0,
      1.0 / (2.0 * tFinal * Sqrt[kappa * eta]),
      0.0
    ];

    (* Perpendicular noise std dev in cavity field units *)
    perpSigma = If[kappa * eta * tFinal > 0,
      1.0 / (2.0 * Sqrt[kappa * eta * tFinal]),
      0.0
    ];

    (* Pre-generate all perpendicular noise samples (vectorized, one RNG call) *)
    perpNoise = BlockRandom[
      SeedRandom[perpSeed];
      RandomVariate[NormalDistribution[0, perpSigma], nShots]
    ];

    (* ── VECTORIZED computation across all shots ── *)
    (* All operations below act on packed nShots × (nSteps+1) matrices
       at C level, replacing the former per-shot Table loop. *)

    Module[{zClipped, p0, a0Row, a1Row, alphaK, signal,
            sFiniteMask, sLast, zIntegral, wTotal,
            noisePar, noisePerp, iqVec},

      (* 1. Clip z trajectories to physical domain [-1, 1].
            zTrajs is nShots × (nSteps+1); Clip operates element-wise. *)
      zClipped = Clip[N[zTrajs], {-1.0, 1.0}];

      (* 2. Conditioned cavity field per shot per time step:
            p0(t) = P(|0>) = (1 + z(t))/2.
            WL does NOT auto-broadcast 1D × 2D like NumPy.
            Use ConstantArray to expand 1D vectors into nShots×(nSteps+1)
            packed matrices so all arithmetic stays at C level. *)
      p0 = (1.0 + zClipped) / 2.0;
      a0Row = Developer`ToPackedArray[ConstantArray[alpha0Vals, nShots]];
      a1Row = Developer`ToPackedArray[ConstantArray[alpha1Vals, nShots]];
      alphaK = p0 * a0Row + (1.0 - p0) * a1Row;

      (* 3. Signal: time-averaged field via trapezoidal integration.
            Total[..., {2}] sums along axis 2 for each row → length-nShots vector. *)
      signal = dt * (alphaK[[All, 1]] / 2 +
                     Total[alphaK[[All, 2 ;; -2]], {2}] +
                     alphaK[[All, -1]] / 2) / tFinal;

      (* 4. Extract total Wiener noise from s(t):
              W_total = s(T) - sqrt(GammaCI) * dt * Sum_i z(t_i)
            Guard: if any s(t) blew up, fall back to zero correlated noise.
            Packed arrays cannot contain non-numerics, so Max[Abs[...]] suffices. *)
      sFiniteMask = Map[Max[Abs[#]] < 1.0*^10 &, sTrajs];
      sLast = sTrajs[[All, -1]];
      zIntegral = dt * Total[zClipped[[All, 1 ;; -2]], {2}];
      wTotal = MapThread[
        If[#1, #2 - sqrtGCI * #3, 0.0] &,
        {sFiniteMask, sLast, zIntegral}
      ];

      (* 5. Project noise onto IQ plane *)
      noisePar = wTotal * scaleFactor * Exp[I * phi];
      noisePerp = perpNoise * Exp[I * (phi + Pi/2)];

      (* 6. Total IQ *)
      iqVec = signal + noisePar + noisePerp;

      {Developer`ToPackedArray[N[Re[iqVec]]],
       Developer`ToPackedArray[N[Im[iqVec]]]}
    ]
  ];


(* ======================================================================= *)
(*  Time-resolved IQ reconstruction                                         *)
(* ======================================================================= *)

(* Reconstruct IQ(t) at every time step — the raw digitizer output.

   Physics (Gambetta07 Eq. 4.8, Girvin14 Eq. B.45, Bishop10 Eq. 4.5):
   At each time step t_i, the measured IQ point is:

     IQ_k(t_i) = alpha_k(t_i) + (dW_par_i / (2 dt sqrt(kappa eta))) e^{i phi}
                                + (dW_perp_i / (2 dt sqrt(kappa eta))) e^{i(phi+pi/2)}

   where alpha_k(t) = p0(t) alpha0(t) + p1(t) alpha1(t) is the conditioned
   cavity field, dW_par is the shared Wiener increment extracted from s(t),
   and dW_perp is independent Gaussian noise (perpendicular quadrature).

   The cumulative (running-average) IQ up to time t_i is:
     IQ_cum(t_i) = (1/t_i) * dt * Sum_{j=0}^{i} IQ(t_j)

   At t = T this converges to the single-point IQ from iReconstructFinalIQ. *)

iReconstructTimeResolvedIQ[zTrajs_, sTrajs_, tVals_, alpha0Func_, alpha1Func_,
    kappa_, eta_, sqrtGCI_, phi_, tFinal_, perpSeed_] :=
  Module[{nShots, nSteps, dt, alpha0Vals, alpha1Vals,
          noiseScale, ePar, ePerp,
          zClipped, p0, a0Row, a1Row, alphaK,
          sFiniteMask, dS, dWpar, dWperpAll,
          noisePar, noisePerp, iqInstant,
          cumSum, timeRow, iqCumulative},

    nShots = Length[zTrajs];
    nSteps = Length[tVals] - 1;
    dt = N[tVals[[2]] - tVals[[1]]];

    (* Pre-evaluate deterministic cavity fields at all time points *)
    alpha0Vals = Developer`ToPackedArray[N[alpha0Func /@ tVals]];
    alpha1Vals = Developer`ToPackedArray[N[alpha1Func /@ tVals]];

    (* Noise conversion factor: dW (units sqrt[s]) -> field amplitude per dt.
       Factor of 2 from quadrature operator: J = 2 sqrt(kappa eta) signal + xi. *)
    noiseScale = If[kappa * eta > 0, 1.0 / (2.0 * dt * Sqrt[kappa * eta]), 0.0];

    (* Unit phasors for parallel and perpendicular quadratures *)
    ePar  = Exp[I * phi];
    ePerp = Exp[I * (phi + Pi/2)];

    (* 1. Conditioned cavity field: nShots x (nSteps+1) complex matrix *)
    zClipped = Clip[N[zTrajs], {-1.0, 1.0}];
    p0 = (1.0 + zClipped) / 2.0;
    a0Row = Developer`ToPackedArray[ConstantArray[alpha0Vals, nShots]];
    a1Row = Developer`ToPackedArray[ConstantArray[alpha1Vals, nShots]];
    alphaK = p0 * a0Row + (1.0 - p0) * a1Row;

    (* 2. Extract per-step Wiener increments from s(t):
          dW_par_i = [s(t_{i+1}) - s(t_i)] - sqrt(GammaCI) * z(t_i) * dt
       Result: nShots x nSteps matrix (one fewer column than time points) *)
    sFiniteMask = Map[Max[Abs[#]] < 1.0*^10 &, sTrajs];
    dS = Map[Differences, sTrajs];  (* nShots x nSteps *)
    dWpar = MapThread[
      If[#1, #2 - sqrtGCI * #3 * dt, ConstantArray[0.0, nSteps]] &,
      {sFiniteMask, dS, zClipped[[All, 1 ;; -2]]}
    ];
    dWpar = Developer`ToPackedArray[N[dWpar]];

    (* 3. Independent perpendicular Wiener increments: nShots x nSteps *)
    dWperpAll = BlockRandom[
      SeedRandom[perpSeed];
      Developer`ToPackedArray[
        RandomVariate[NormalDistribution[0, Sqrt[dt]], {nShots, nSteps}]]
    ];

    (* 4. Instantaneous noisy IQ at each step: nShots x nSteps
          Uses interior time points [1..nSteps] of alphaK (drop last) *)
    noisePar  = dWpar  * noiseScale * ePar;
    noisePerp = dWperpAll * noiseScale * ePerp;
    iqInstant = alphaK[[All, 1 ;; -2]] + noisePar + noisePerp;

    (* 5. Running-average (cumulative) IQ: IQ_cum(t_i) = (1/t_i) sum_{j<=i} IQ_j * dt
          Accumulate sums along axis 2, then divide by elapsed time *)
    cumSum = Accumulate /@ iqInstant;  (* nShots x nSteps, cumulative sum along each row *)
    timeRow = Developer`ToPackedArray[
      ConstantArray[Range[nSteps] * dt, nShots]];
    iqCumulative = (cumSum * dt) / timeRow;

    <|
      "IQTraces"     -> iqInstant,       (* nShots x nSteps complex *)
      "IQCumulative" -> iqCumulative,    (* nShots x nSteps complex *)
      "TimeAxis"     -> Most[tVals]      (* nSteps time values *)
    |>
  ];


(* ======================================================================= *)
(*  Property access                                                         *)
(* ======================================================================= *)

(* Property dispatch Association -- O(1) hash lookup *)
$iqtPropertyFunctions = <|
  "RunIQAnalysis"          -> Function[{data, opts}, IQAnalysis[data["MeasurementData"]]],
  "ScatterPlot"            -> Function[{data, opts}, iScatterPlot[data, opts]],
  (* Measurement-record terminology (Gambetta07, Krantz19) *)
  "MeasurementRecord"      -> Function[{data, opts}, iMeasurementRecord[data]],
  "IntegratedRecord"       -> Function[{data, opts}, iIntegratedRecord[data]],
  "IRecord"                -> Function[{data, opts}, iIRecord[data]],
  "QRecord"                -> Function[{data, opts}, iQRecord[data]],
  "MeasurementRecordPlot"  -> Function[{data, opts}, iMeasurementRecordPlot[data, opts]],
  "IntegratedRecordPlot"   -> Function[{data, opts}, iIntegratedRecordPlot[data, opts]],
  (* Deprecated aliases — resolved to new name by dispatcher *)
  "IQTraces"               -> Function[{data, opts}, iMeasurementRecord[data]],
  "IQCumulative"           -> Function[{data, opts}, iIntegratedRecord[data]],
  "ITrace"                 -> Function[{data, opts}, iIRecord[data]],
  "QTrace"                 -> Function[{data, opts}, iQRecord[data]],
  "IQTracePlot"            -> Function[{data, opts}, iMeasurementRecordPlot[data, opts]],
  "IQCumulativePlot"       -> Function[{data, opts}, iIntegratedRecordPlot[data, opts]],
  "DynamicalEquation"      -> Function[{data, opts}, iIQTDynamicalEquation[data]],
  "Properties"             -> Function[{data, opts}, iIQTProperties[data]],
  "PropertyGuide"          -> Function[{data, opts}, iIQTPropertyGuide[]]
|>;

(* Deprecated property name mapping — Message issued by dispatcher before calling fn *)
$iqtDeprecatedNames = <|
  "IQTraces"         -> "MeasurementRecord",
  "IQCumulative"     -> "IntegratedRecord",
  "ITrace"           -> "IRecord",
  "QTrace"           -> "QRecord",
  "IQTracePlot"      -> "MeasurementRecordPlot",
  "IQCumulativePlot" -> "IntegratedRecordPlot"
|>;

(* Main property dispatcher — issues deprecation warning, then delegates *)
IQTrajectory[data_Association][key_String] := (
  With[{newName = Lookup[$iqtDeprecatedNames, key, None]},
    If[newName =!= None, Message[IQTrajectory::deprecated, key, newName]]];
  iDispatchProperty[IQTrajectory, $iqtPropertyFunctions, data, key, {}]
);

(* Nested access: iqt["BasisResults", "z"] or iqt["MeasurementData", "x"] *)
IQTrajectory[data_Association][key_String, sub_String] :=
  Module[{val},
    val = Lookup[data, key, Missing["KeyAbsent", key]];
    If[AssociationQ[val],
      Lookup[val, sub, Missing["KeyAbsent", sub]],
      val
    ]
  ];

(* Property access with plot options: iqt["ScatterPlot", ImageSize -> Large] *)
IQTrajectory[data_Association][key_String, opts__Rule] := (
  With[{newName = Lookup[$iqtDeprecatedNames, key, None]},
    If[newName =!= None, Message[IQTrajectory::deprecated, key, newName]]];
  iDispatchProperty[IQTrajectory, $iqtPropertyFunctions, data, key, {opts}]
);

(* Computed property names (excludes deprecated aliases) *)
$iqtComputedProperties = {
  "RunIQAnalysis", "ScatterPlot",
  "MeasurementRecord", "IntegratedRecord", "IRecord", "QRecord",
  "MeasurementRecordPlot", "IntegratedRecordPlot",
  "DynamicalEquation", "Properties", "PropertyGuide"
};

iIQTProperties[data_] := Sort @ DeleteDuplicates @ Join[
  Keys[data],
  $iqtComputedProperties
];

(* Class-level accessor: IQTrajectory[]["Properties"] *)
IQTrajectory[][key_String] := Switch[key,
  "Properties",
    Sort @ DeleteDuplicates @ Join[
      {"MeasurementData", "BasisResults", "Bases", "NShots", "NSteps",
       "ReadoutDuration", "MeasurementEfficiency", "LOPhase", "GammaCI",
       "Kappa", "Seed", "TimeResolved", "TimeResolvedData"},
      $iqtComputedProperties
    ],
  "PropertyGuide",
    iIQTPropertyGuide[],
  _,
    Missing["NotAvailable", "Construct an IQTrajectory[sys, dr, ...] first"]
];


(* ======================================================================= *)
(*  Time-resolved property accessors                                       *)
(*  Return TemporalData: multi-path time series (one path per shot)        *)
(* ======================================================================= *)

$trNotAvailable = Missing["NotAvailable",
  "TimeResolved -> True required in IQTrajectory constructor"];

(* Helper: extract raw matrix + time axis from stored data.
   Single basis → {matrix, timeAxis}.
   Multiple bases → <|basis -> {matrix, timeAxis}, ...|>. *)
iGetTimeResolvedRaw[data_, key_String] := Module[{trData, bases},
  trData = Lookup[data, "TimeResolvedData", None];
  If[trData === None, Return[$trNotAvailable]];
  bases = data["Bases"];
  If[Length[bases] === 1,
    {trData[bases[[1]]][key], trData[bases[[1]]]["TimeAxis"]},
    Association @ Map[
      # -> {trData[#][key], trData[#]["TimeAxis"]} &,
      bases
    ]
  ]
];

(* Helper: convert complex nShots × nSteps matrix to multivariate TemporalData
   with {I, Q} components per time point. TemporalData doesn't support complex
   values directly, so we store Re and Im as a 2-vector at each time point. *)
iComplexToTemporalData[matrix_, timeAxis_] := Module[{paths},
  paths = Map[Transpose[{Re[#], Im[#]}] &, matrix];
  (* paths: nShots × nSteps × 2 *)
  TemporalData[paths, {timeAxis}]
];

(* ── Multi-basis dispatch helper ──
   If raw is a single {matrix, timeAxis} pair, apply fn directly.
   If raw is an Association of basis → {matrix, timeAxis}, map fn over each. *)
iMapOverBases[fn_, raw_] :=
  If[AssociationQ[raw],
    Map[fn, raw],
    fn[raw]
  ];

(* MeasurementRecord: instantaneous noisy IQ(t) per shot → TemporalData
   Each path has {I, Q} components at each time point *)
iMeasurementRecord[data_] := Module[{raw},
  raw = iGetTimeResolvedRaw[data, "IQTraces"];
  If[MatchQ[raw, _Missing], raw,
    iMapOverBases[iComplexToTemporalData[#[[1]], #[[2]]] &, raw]
  ]
];

(* IntegratedRecord: running-average IQ(t) per shot → TemporalData *)
iIntegratedRecord[data_] := Module[{raw},
  raw = iGetTimeResolvedRaw[data, "IQCumulative"];
  If[MatchQ[raw, _Missing], raw,
    iMapOverBases[iComplexToTemporalData[#[[1]], #[[2]]] &, raw]
  ]
];

(* IRecord: Re[MeasurementRecord] — in-phase component → TemporalData (scalar paths) *)
iIRecord[data_] := Module[{raw},
  raw = iGetTimeResolvedRaw[data, "IQTraces"];
  If[MatchQ[raw, _Missing], raw,
    iMapOverBases[TemporalData[Re[#[[1]]], {#[[2]]}] &, raw]
  ]
];

(* QRecord: Im[MeasurementRecord] — quadrature component → TemporalData (scalar paths) *)
iQRecord[data_] := Module[{raw},
  raw = iGetTimeResolvedRaw[data, "IQTraces"];
  If[MatchQ[raw, _Missing], raw,
    iMapOverBases[TemporalData[Im[#[[1]]], {#[[2]]}] &, raw]
  ]
];


(* ======================================================================= *)
(*  Scatter plot                                                            *)
(* ======================================================================= *)

iScatterPlot[data_, opts_List:{}] := Module[
  {bases, measData, plots},

  bases    = data["Bases"];
  measData = data["MeasurementData"];

  plots = Map[
    Function[{basis},
      Module[{iVals, qVals},
        iVals = measData[basis]["i"];
        qVals = measData[basis]["q"];
        SmoothDensityHistogram[Transpose[{iVals, qVals}],
          ColorFunction -> "SunsetColors",
          PlotLabel -> basis
        ]
      ]
    ],
    bases
  ];

  Show[plots,
    Sequence @@ opts,
    PlotLabel -> "IQ Single-Shot Data",
    Frame -> True,
    FrameLabel -> {"I quadrature", "Q quadrature"}
  ]
];


(* ======================================================================= *)
(*  Time-resolved measurement record plots                                  *)
(* ======================================================================= *)

(* Single-basis measurement record plot *)
iMeasurementRecordPlotOne[traces_, timeAxisRaw_, basisLabel_, opts_] :=
  Module[{timeAxis, nPlot, iTraces, qTraces, iPlots, qPlots},
    timeAxis = timeAxisRaw * 10^6;  (* seconds -> microseconds *)
    nPlot    = Min[Length[traces], 10];
    iTraces  = Re[traces[[1 ;; nPlot]]];
    qTraces  = Im[traces[[1 ;; nPlot]]];
    iPlots = Map[ListLinePlot[Transpose[{timeAxis, #}]] &, iTraces];
    qPlots = Map[ListLinePlot[Transpose[{timeAxis, #}]] &, qTraces];
    Show[Join[iPlots, qPlots],
      Sequence @@ opts,
      PlotLabel -> StringJoin["J(t) \[LongDash] ", basisLabel, " basis"],
      Frame -> True,
      FrameLabel -> {"Time (\[Mu]s)", "Amplitude"}
    ]
  ];

(* I(t) and Q(t) measurement records — the raw digitizer output *)
iMeasurementRecordPlot[data_, opts_List:{}] := Module[
  {trData, bases, plots},

  trData = Lookup[data, "TimeResolvedData", None];
  If[trData === None, Return[$trNotAvailable]];

  bases = data["Bases"];
  plots = Map[
    iMeasurementRecordPlotOne[
      trData[#]["IQTraces"], trData[#]["TimeAxis"], #, opts] &,
    bases
  ];
  If[Length[plots] === 1, First[plots], plots]
];

(* Single-basis integrated record plot *)
iIntegratedRecordPlotOne[cumTraces_, timeAxisRaw_, basisLabel_, opts_] :=
  Module[{timeAxis, nPlot, iTraces, qTraces, iPlots, finalI, finalPoints},
    timeAxis = timeAxisRaw * 10^6;
    nPlot    = Min[Length[cumTraces], 20];
    iTraces  = Re[cumTraces[[1 ;; nPlot]]];
    qTraces  = Im[cumTraces[[1 ;; nPlot]]];
    iPlots   = Map[ListLinePlot[Transpose[{timeAxis, #}]] &, iTraces];
    finalI   = iTraces[[All, -1]];
    finalPoints = Graphics[{
      MapThread[Point[{#1, #2}] &,
        {ConstantArray[Last[timeAxis], nPlot], finalI}]
    }];
    Show[Append[iPlots, finalPoints],
      Sequence @@ opts,
      PlotLabel -> StringJoin["Integrated Record \[LongDash] ", basisLabel, " basis"],
      Frame -> True,
      FrameLabel -> {"Integration Time (\[Mu]s)", "I quadrature"}
    ]
  ];

(* Integrated record — shows SNR building with integration time *)
iIntegratedRecordPlot[data_, opts_List:{}] := Module[
  {trData, bases, plots},

  trData = Lookup[data, "TimeResolvedData", None];
  If[trData === None, Return[$trNotAvailable]];

  bases = data["Bases"];
  plots = Map[
    iIntegratedRecordPlotOne[
      trData[#]["IQCumulative"], trData[#]["TimeAxis"], #, opts] &,
    bases
  ];
  If[Length[plots] === 1, First[plots], plots]
];


(* ======================================================================= *)
(*  DynamicalEquation — IQ reconstruction equations                         *)
(* ======================================================================= *)

iIQTDynamicalEquation[data_] := Module[
  {kappa, eta, phi, tFinal, nSteps, noiseVar, basis, qt,
   iqSection, paramTable, noiseSection, pointerLine, refLine},

  kappa  = data["Kappa"];
  eta    = data["MeasurementEfficiency"];
  phi    = data["LOPhase"];
  tFinal = data["ReadoutDuration"];
  nSteps = data["NSteps"];
  basis  = data["Bases"][[1]];
  qt     = data["BasisResults"][basis]["QuantumTrajectory"];
  noiseVar = If[kappa * eta * tFinal > 0,
    1.0 / (4.0 * kappa * eta * tFinal), Infinity];

  (* ── Section 1: Conditioned cavity field ── *)
  iqSection = Column[{
    Style["Conditioned cavity field", Bold, 13],
    "",
    Row[{Subscript["\[Alpha]", "cond"], "(t) = ",
      Subscript["p", "0"], "(t) ", Subscript["\[Alpha]", "0"], "(t) + ",
      Subscript["p", "1"], "(t) ", Subscript["\[Alpha]", "1"], "(t)"}],
    Row[{"where ", Subscript["p", "0"],
      " = (1 + z)/2,  z(t) from qubit SDE"}],
    "",
    (* ── Instantaneous IQ (MeasurementRecord) ── *)
    Style["Instantaneous IQ record (MeasurementRecord)", Bold, 13],
    "",
    Row[{Subscript["IQ", "k"],
      " = ", Subscript["\[Alpha]", "cond"], "(",
      Subscript["t", "k"], ") + ",
      Row[{Subscript["dW", "\[DoubleVerticalBar]"]}],
      " / (2", Sqrt["\[Kappa]\[Eta]"], " dt) ",
      Superscript["e", Row[{"i\[Phi]"}]],
      " + ",
      Row[{Subscript["dW", "\[UpTee]"]}],
      " / (2", Sqrt["\[Kappa]\[Eta]"], " dt) ",
      Superscript["e", Row[{"i(\[Phi]+\[Pi]/2)"}]]
    }],
    "",
    Row[{Subscript["dW", "\[DoubleVerticalBar]"],
      " ~ \[ScriptCapitalN](0, ", Sqrt["dt"],
      ")   (shared Wiener increment from qubit SDE)"}],
    Row[{Subscript["dW", "\[UpTee]"],
      " ~ \[ScriptCapitalN](0, ", Sqrt["dt"],
      ")   (independent Wiener increment)"}],
    "",
    Row[{"IRecord(", Subscript["t", "k"], ") = Re[",
      Subscript["IQ", "k"], "],   QRecord(",
      Subscript["t", "k"], ") = Im[",
      Subscript["IQ", "k"], "]"}],
    "",
    (* ── Integrated IQ (IntegratedRecord) ── *)
    Style["Integrated IQ record (IntegratedRecord)", Bold, 13],
    "",
    Row[{Subscript["IQ", "cum"], "(",
      Subscript["t", "n"], ") = ",
      Row[{"1/", Subscript["t", "n"]}],
      " ", Style["\[Sum]", 14],
      Subscript[" ", Row[{"k=1"}]],
      Superscript[" ", "n"],
      " ", Subscript["IQ", "k"], " \[CapitalDelta]t"}]
  }, Spacings -> 0.3];

  (* ── Section 2: Noise parameters ── *)
  noiseSection = Column[{
    Style["Noise parameters", Bold, 12],
    Row[{Superscript["\[Sigma]", "2"], " = 1/(4\[Kappa]\[Eta]T) = ",
      NumberForm[noiseVar, 6], "  per quadrature"}],
    Row[{"\[Sigma] = ", NumberForm[Sqrt[noiseVar], 6]}]
  }, Spacings -> 0.3];

  (* ── Section 3: Parameter table ── *)
  paramTable = Dataset[{
    <|"Parameter" -> "\[Kappa]",
      "Value" -> NumberForm[kappa, 6],
      "Units" -> "rad/s",
      "Description" -> "Cavity linewidth"|>,
    <|"Parameter" -> "\[Eta]",
      "Value" -> NumberForm[eta, 4],
      "Units" -> "",
      "Description" -> "Measurement efficiency"|>,
    <|"Parameter" -> "\[Phi]",
      "Value" -> NumberForm[phi, 6],
      "Units" -> "rad",
      "Description" -> "LO phase"|>,
    <|"Parameter" -> "T",
      "Value" -> NumberForm[tFinal * 1*^6, 4],
      "Units" -> "\[Mu]s",
      "Description" -> "Readout duration"|>,
    <|"Parameter" -> "\!\(\*SubscriptBox[\(N\), \(steps\)]\)",
      "Value" -> nSteps,
      "Units" -> "",
      "Description" -> "SDE time steps"|>,
    <|"Parameter" -> "\!\(\*SuperscriptBox[\(\[Sigma]\), \(2\)]\)",
      "Value" -> NumberForm[noiseVar, 6],
      "Units" -> "",
      "Description" -> "Noise variance per quadrature"|>
  }];

  (* ── Section 4: Pointer to underlying qubit SDE ── *)
  pointerLine = Column[{
    Style["Underlying qubit SDE", Bold, 12],
    "Access via: iqt[\"BasisResults\", \"z\"][\"QuantumTrajectory\"][\"DynamicalEquation\"]"
  }, Spacings -> 0.3];

  (* ── Section 5: Reference ── *)
  refLine = Style[
    "Gambetta07 (arXiv:0709.4264) Eqs. IV.5, IV.8, IV.11; Girvin14 Eq. B.45",
    Italic, GrayLevel[0.4]];

  Column[{iqSection, "", noiseSection, "", paramTable, "",
    pointerLine, "", refLine},
    Spacings -> 1, Frame -> True, FrameStyle -> GrayLevel[0.85],
    Background -> GrayLevel[0.98]]
];


(* ======================================================================= *)
(*  PropertyGuide                                                           *)
(* ======================================================================= *)

iIQTPropertyGuide[] := Dataset[{
  <|"Property" -> "MeasurementData", "Type" -> "Association",
    "Description" -> "<|basis -> <|\"i\" -> {...}, \"q\" -> {...}|>|>, IQAnalysis-ready"|>,
  <|"Property" -> "BasisResults", "Type" -> "Association",
    "Description" -> "Per-basis results with QuantumTrajectory objects"|>,
  <|"Property" -> "RunIQAnalysis", "Type" -> "IQAnalysis",
    "Description" -> "Calls IQAnalysis[MeasurementData] and returns result"|>,
  <|"Property" -> "ScatterPlot", "Type" -> "Graphics",
    "Description" -> "IQ scatter plot colored by measurement basis"|>,
  <|"Property" -> "MeasurementRecord", "Type" -> "TemporalData",
    "Description" -> "Homodyne measurement record J(t) per shot \[LongDash] instantaneous noisy IQ (requires TimeResolved\[Rule]True)"|>,
  <|"Property" -> "IntegratedRecord", "Type" -> "TemporalData",
    "Description" -> "Running-average IQ(t) per shot \[LongDash] integrated homodyne signal (requires TimeResolved\[Rule]True)"|>,
  <|"Property" -> "IRecord", "Type" -> "TemporalData",
    "Description" -> "Re[J(t)] in-phase component per shot (requires TimeResolved\[Rule]True)"|>,
  <|"Property" -> "QRecord", "Type" -> "TemporalData",
    "Description" -> "Im[J(t)] quadrature component per shot (requires TimeResolved\[Rule]True)"|>,
  <|"Property" -> "MeasurementRecordPlot", "Type" -> "Graphics",
    "Description" -> "Raw I(t), Q(t) measurement record (requires TimeResolved\[Rule]True)"|>,
  <|"Property" -> "IntegratedRecordPlot", "Type" -> "Graphics",
    "Description" -> "Integrated record showing SNR build-up (requires TimeResolved\[Rule]True)"|>,
  <|"Property" -> "Bases", "Type" -> "List[String]",
    "Description" -> "Measurement bases used (e.g. {\"x\",\"y\",\"z\"})"|>,
  <|"Property" -> "NShots", "Type" -> "Integer",
    "Description" -> "Number of single-shot measurements per basis"|>,
  <|"Property" -> "NSteps", "Type" -> "Integer",
    "Description" -> "Time steps per trajectory in the SDE"|>,
  <|"Property" -> "ReadoutDuration", "Type" -> "Real",
    "Description" -> "Readout window duration (seconds)"|>,
  <|"Property" -> "MeasurementEfficiency", "Type" -> "Real",
    "Description" -> "\[Eta] \[Element] (0,1]"|>,
  <|"Property" -> "GammaCI", "Type" -> "Real",
    "Description" -> "Coherent information rate (1/s)"|>,
  <|"Property" -> "LOPhase", "Type" -> "Real",
    "Description" -> "Local oscillator phase used"|>,
  <|"Property" -> "Kappa", "Type" -> "Real",
    "Description" -> "Cavity linewidth (rad/s)"|>,
  <|"Property" -> "Seed", "Type" -> "Integer | Automatic",
    "Description" -> "Random seed for reproducibility"|>,
  <|"Property" -> "TimeResolved", "Type" -> "Boolean",
    "Description" -> "Whether time-resolved IQ traces were computed"|>,
  <|"Property" -> "DynamicalEquation", "Type" -> "Column",
    "Description" -> "IQ reconstruction equations with noise model and parameter values"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "List all available properties"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "Property reference table"|>
}];


(* ======================================================================= *)
(*  MakeBoxes -- Summary display                                            *)
(* ======================================================================= *)

$iqtIcon = Graphics[{
  FaceForm[RGBColor[0.90, 0.92, 0.98]], EdgeForm[None],
  Rectangle[{0, 0}, {1, 1}, RoundingRadius -> 0.08],
  (* Two Gaussian blobs *)
  Opacity[0.5], RGBColor[0.2, 0.4, 0.85],
  Disk[{0.3, 0.6}, 0.12],
  Opacity[0.5], RGBColor[0.85, 0.25, 0.25],
  Disk[{0.7, 0.4}, 0.12],
  (* Axes *)
  Opacity[1], GrayLevel[0.4], AbsoluteThickness[1],
  Line[{{0.05, 0.15}, {0.95, 0.15}}],
  Line[{{0.05, 0.15}, {0.05, 0.95}}],
  (* Scattered points *)
  Opacity[0.6], PointSize[0.02],
  RGBColor[0.2, 0.4, 0.85],
  Point[{{0.25, 0.55}, {0.35, 0.65}, {0.28, 0.62}, {0.33, 0.58}, {0.30, 0.54}}],
  RGBColor[0.85, 0.25, 0.25],
  Point[{{0.65, 0.35}, {0.75, 0.45}, {0.68, 0.42}, {0.73, 0.38}, {0.70, 0.34}}]
}, ImageSize -> {35, 35}, PlotRange -> {{-0.05, 1.05}, {-0.05, 1.05}},
   Background -> None];

IQTrajectory /: MakeBoxes[
    iqt : IQTrajectory[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[IQTrajectory,
    iqt, $iqtIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{Row[{Subscript["N", "shots"], ": "}],
        data["NShots"]}],
       BoxForm`SummaryItem[{"Bases: ",
        StringJoin[Riffle[data["Bases"], ", "]]}]},
      {BoxForm`SummaryItem[{Row[{Subscript["T", "read"], ": "}],
        iFormatTime[data["ReadoutDuration"]]}],
       BoxForm`SummaryItem[{"\[Eta]: ",
        NumberForm[N@data["MeasurementEfficiency"], 3]}]}
    },
    (* Collapsed *)
    {
      {BoxForm`SummaryItem[{
        Row[{Subscript["\[CapitalGamma]", "CI"], "/2\[Pi]: "}],
        iFormatFreq[data["GammaCI"] / (2 Pi)]}],
       BoxForm`SummaryItem[{Row[{Subscript["N", "steps"], ": "}],
        data["NSteps"]}]},
      If[TrueQ[Lookup[data, "TimeResolved", False]],
        {BoxForm`SummaryItem[{"J(t): ", "\[CheckmarkedBox] time-resolved"}]},
        Nothing
      ]
    },
    StandardForm
  ];


