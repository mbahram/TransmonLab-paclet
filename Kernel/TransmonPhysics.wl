(* ::Package:: *)
(* WolframQuantumComputation`TransmonLab`TransmonPhysicsImpl` — Physics simulation for transmon cQED *)
(* Pure Mathematica Lindblad/Bloch solver: no QUA, no Python, no hardware *)
(* Tier A:  QubitOnly (2\[Times]2 Bloch/NDSolve) *)
(* Tier B\[Prime]: Dispersive (dispersive \[Chi]\[CenterDot]\[Sigma]z\[CenterDot]n Lindblad, NDSolve) *)
(* Tier B:  JaynesCummings (full qubit\[CircleTimes]resonator Lindblad, NDSolve) *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[TransmonPhysics]

(* $Rx, $Ry, $Rz, $t, $rho usage strings are declared in Usage.wl
   so they live in the WolframQuantumComputation`TransmonLab` context, accessible to users. *)
PackageExport["$Rx"]
PackageExport["$Ry"]
PackageExport["$Rz"]
PackageExport["$t"]
PackageExport["$rho"]

PackageScope["iBuildJCOperators"]
PackageScope["iBuildDuffingOperators"]
PackageScope["iBuildLiouvillian"]
PackageScope["iValidateDispersiveParams"]
PackageScope["$iSkipDispersiveChecks"]


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Constants and Defaults                                                    *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$defaultParams = <|
  "Model" -> "QubitOnly",               (* "QubitOnly", "Dispersive", or "JaynesCummings" *)
  "OmegaMax" -> 2 Pi * 30 * 10^6,     (* peak Rabi angular freq, rad/s: unit-amplitude resonant drive rotates at rate OmegaMax, pi-pulse needs OmegaMax*amp*(env integral)=pi *)
  "T1" -> 50 * 10^-6,                  (* relaxation time, s *)
  "T2" -> 30 * 10^-6,                  (* dephasing time, s *)
  "DetuningQubit" -> 0,                (* qubit-drive detuning, rad/s *)
  "DetuningResonator" -> 0,            (* resonator-readout detuning, rad/s *)
  "g" -> 2 Pi * 100 * 10^6,           (* coupling strength, rad/s *)
  "Chi" -> 0,                          (* dispersive shift \[Chi]\[CenterDot]\[Sigma]z\[CenterDot]n, rad/s; default 0 to avoid double-counting with g *)
  "Delta" -> 0,                        (* qubit-resonator detuning, rad/s; 0 = not provided *)
  "CriticalPhotonNumber" -> Infinity,  (* n_crit = \[CapitalDelta]\[Conjugate]/(4g\[Conjugate]); Infinity when unavailable *)
  "Kappa" -> 2 Pi * 1 * 10^6,         (* cavity linewidth, rad/s *)
  "EpsilonMax" -> 2 Pi * 5 * 10^6,    (* peak readout drive, rad/s *)
  "NMax" -> 5,                          (* Fock space truncation *)
  "InitialState" -> "Ground",           (* "Ground", "Excited", or numeric p \[Element] [0,1] for thermal mixture *)
  (* Readout calibration points for Tier A (qubit-only) *)
  "ICalibration" -> <|"Ground" -> 1.0, "Excited" -> -1.0|>,
  "QCalibration" -> <|"Ground" -> 0.0, "Excited" -> 0.0|>,
  "NLevels" -> 2,                          (* transmon levels for Duffing model; 2 = qubit only *)
  "Anharmonicity" -> -2 Pi * 220 * 10^6,   (* alpha in rad/s — used by Duffing model *)
  "WithCavity" -> True,                     (* keep g*(B\[Dagger]A + B A\[Dagger]) JC coupling in Duffing H0 *)
  "ChebyshevNodes" -> Automatic             (* sweep acceleration: Automatic | n_Integer | None *)
|>;


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Chebyshev Sweep Acceleration                                             *)
(*  Solve NDSolve at exact Chebyshev-Lobatto nodes in sweep-value space,     *)
(*  then interpolate to the full sweep grid via the barycentric formula.     *)
(*  For amplitude sweeps the drive envelope scales linearly with amplitude,  *)
(*  so we compute solutions at exact Chebyshev amplitudes (no grid snap).    *)
(*  Barycentric Type-2 formula: O(n) per target, numerically stable.         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iChebyshevNodeValues[xMin_?NumericQ, xMax_?NumericQ, nNodes_Integer] :=
  N[(xMin + xMax) / 2.0 + (xMax - xMin) / 2.0 *
    Cos[Pi * Range[0, nNodes - 1] / (nNodes - 1)]];

iResolveChebyshevNodes[sweepPts_Integer, params_Association, solverOpts_List : {}] := Module[
  {chebyOpt, nNodes, retainTraj},
  retainTraj = TrueQ[Lookup[solverOpts, "RetainTrajectories",
                  Lookup[solverOpts, RetainTrajectories, False]]];
  If[retainTraj, Return[{False, 0}]];
  chebyOpt = Lookup[params, "ChebyshevNodes", Automatic];
  Which[
    chebyOpt === None,           {False, 0},
    IntegerQ[chebyOpt] && chebyOpt > 0,
      If[chebyOpt >= sweepPts, {False, 0}, {True, chebyOpt}],
    sweepPts <= 25,              {False, 0},
    True,
      nNodes = Clip[Ceiling[sweepPts * 0.35], {20, 50}];
      {True, nNodes}
  ]
];

iScaleEnvelopeSamples[baseSamples_List, scaleFactor_?NumericQ] :=
  N[scaleFactor] * baseSamples;

iMakeChebyEnvelope[baseSamples_List, chebyVal_?NumericQ, refVal_?NumericQ] :=
  If[refVal == 0. || Length[baseSamples] == 0,
    Function[t, 0.0],
    iSamplesToInterpolation[iScaleEnvelopeSamples[baseSamples, chebyVal / refVal]]
  ];

iChebyshevBarycentricReal[nodeXs_List, nodeYs_List, targetXs_List] := Module[
  {n = Length[nodeXs], weights, eps = 10.^-14},
  weights = Table[(-1.)^k, {k, 0, n - 1}];
  weights[[1]] *= 0.5;  weights[[-1]] *= 0.5;
  Map[Function[x,
    Module[{diff = x - nodeXs, atNode, wOverD},
      atNode = FirstPosition[diff, _?(Abs[#] < eps &), None, {1}, Heads -> False];
      If[atNode =!= None, nodeYs[[atNode[[1]]]],
        wOverD = weights / diff;
        Total[wOverD * nodeYs] / Total[wOverD]
      ]
    ]
  ], targetXs]
];

iChebyshevBarycentricComplex[nodeXs_List, nodeYs_List, targetXs_List] :=
  iChebyshevBarycentricReal[nodeXs, Re[nodeYs], targetXs] +
  I * iChebyshevBarycentricReal[nodeXs, Im[nodeYs], targetXs];

iInterpolateSweepResults[chebyNodeXs_List, sweepValues_List, nodeResults_List] := Module[
  {sweepPts, nodeXs, allKeys, interpResults, nNodes},
  sweepPts = Length[sweepValues];
  nNodes = Length[chebyNodeXs];
  nodeXs = N[chebyNodeXs];
  allKeys = Keys[nodeResults[[1]]];
  interpResults = Association @ Map[Function[key, Module[
    {nodeVals, sample, interpAll},
    nodeVals = Lookup[nodeResults, key];
    sample = nodeVals[[1]];
    interpAll = Which[
      NumberQ[sample] && Im[sample] == 0,
        iChebyshevBarycentricReal[nodeXs, N[Re /@ nodeVals], N[sweepValues]],
      NumberQ[sample],
        iChebyshevBarycentricComplex[nodeXs, N[nodeVals], N[sweepValues]],
      ListQ[sample] && VectorQ[sample, NumericQ] && Length[sample] > 0,
        Module[{nComp = Length[sample], compInterps},
          compInterps = Table[
            If[AllTrue[nodeVals[[All, k]], Im[#] == 0 &],
              iChebyshevBarycentricReal[nodeXs, N[Re[nodeVals[[All, k]]]], N[sweepValues]],
              iChebyshevBarycentricComplex[nodeXs, N[nodeVals[[All, k]]], N[sweepValues]]
            ], {k, nComp}];
          Transpose[compInterps]
        ],
      MatrixQ[sample, NumericQ],
        Module[{nr, nc, elemInterps},
          {nr, nc} = Dimensions[sample];
          elemInterps = Table[
            iChebyshevBarycentricComplex[nodeXs, N[nodeVals[[All, i, j]]], N[sweepValues]],
            {i, nr}, {j, nc}];
          Table[elemInterps[[All, All, s]], {s, sweepPts}]
        ],
      True,
        Table[If[ListQ[sample], {}, None], {sweepPts}]
    ];
    key -> interpAll
  ]], allKeys];
  Table[Association @ Map[# -> interpResults[#][[s]] &, allKeys], {s, sweepPts}]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Lindblad Superoperator & Default Solver Settings                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Lindblad RHS: dρ/dt = -i[H,ρ] + Σ(L.ρ.L† - ½{L†L,ρ})
   Matches LindbladSolve's ℒ[ρ][h,lk] exactly.
   H can be time-dependent (contains InterpolatingFunction objects). *)
iLindbladRHS[rho_, H_, lindblads_List] :=
  -I (H . rho - rho . H) +
  Total[
    Function[l,
      l . rho . ConjugateTranspose[l] -
      0.5 (ConjugateTranspose[l] . l . rho + rho . ConjugateTranspose[l] . l)
    ] /@ lindblads
  ];

(* Commutator superoperator: vec(-i[H,ρ]) = -i(H⊗I − I⊗Hᵀ) vec(ρ) *)
iCommutatorSuperop[H_, id_] := -I * (KroneckerProduct[H, id] - KroneckerProduct[id, Transpose[H]]);

(* Build Liouvillian superoperator matrices for vectorized Lindblad equation.
   Row-major vectorization: vec(ρ) = Flatten[ρ], giving
     vec(Aρ) = (A⊗I)vec(ρ),  vec(ρA) = (I⊗Aᵀ)vec(ρ),
     vec(AρB) = (A⊗Bᵀ)vec(ρ).
   Returns {L_const, L_drive, L_readout} as dim²×dim² numerical matrices.
   L_const includes the time-independent Hamiltonian part plus all dissipators.
   Full superoperator: L(t) = L_const + A(t)*L_drive + A_R(t)*L_readout *)
iBuildLiouvillian[H0_, Hd_, Hr_, lindblads_List, dim_Integer] := Module[
  {idDim, sH0, sHd, sHr, sDiss},
  idDim = IdentityMatrix[dim, SparseArray];

  (* Commutator superoperators *)
  {sH0, sHd, sHr} = iCommutatorSuperop[#, idDim] & /@ {H0, Hd, Hr};

  (* Dissipator: Σ_k (L_k⊗conj(L_k) − ½ L_k†L_k⊗I − ½ I⊗(L_k†L_k)ᵀ) *)
  sDiss = If[Length[lindblads] > 0,
    Total @ Map[Function[Lk, Module[{LdLk = ConjugateTranspose[Lk] . Lk},
      KroneckerProduct[Lk, Conjugate[Lk]] -
      0.5 * KroneckerProduct[LdLk, idDim] -
      0.5 * KroneckerProduct[idDim, Transpose[LdLk]]
    ]], lindblads],
    SparseArray[{}, {dim^2, dim^2}, 0. + 0. I]
  ];

  (* Convert to Normal (dense) for small systems where BLAS outperforms sparse;
     keep sparse for large Hilbert spaces (Duffing nLevels >= 3, NMax >= 8). *)
  If[dim^2 <= 400,
    {Normal[N[sH0 + sDiss]], Normal[N[sHd]], Normal[N[sHr]]},
    {N[sH0 + sDiss], N[sHd], N[sHr]}
  ]
];

(* Centralized collapse operator construction — model-aware.
   For 2-level (JC/Dispersive): T1 via SigmaPlus, dephasing via SigmaZ, cavity via A.
   For multilevel (Duffing): T1 via sqrt(k) * |k-1><k|, dephasing via NQ, cavity via A. *)
iCollapseOperators[model_String, ops_Association, params_Association] := Module[
  {Gamma1 = N[params["Gamma1"]], GammaPhi = N[params["GammaPhi"]],
   Kappa = N[params["Kappa"]]},
  If[model === "Duffing",
    (* Relaxation: single annihilation operator D[Sqrt[Gamma1] b]. Level k decays
       at k*Gamma1 (harmonic-oscillator scaling); the single operator keeps the
       coherence-transfer cross terms that a sum of per-level |k-1><k| operators
       would drop. *)
    Join[
      If[Gamma1 > 0, {Sqrt[Gamma1] * ops["B"]}, {}],
      (* Pure dephasing: Sqrt[2 GammaPhi] n decays the 0-1 coherence at GammaPhi,
         matching the 2-level Sqrt[GammaPhi/2] SigmaZ term (on the qubit,
         SigmaZ = I - 2n, and the dissipator ignores the identity). *)
      If[GammaPhi > 0, {Sqrt[2.0 * GammaPhi] * ops["NQ"]}, {}],
      If[Kappa > 0, {Sqrt[Kappa] * ops["A"]}, {}]
    ],
    (* 2-level: standard qubit collapse operators *)
    Join[
      If[Gamma1 > 0, {Sqrt[Gamma1] * ops["SigmaPlus"]}, {}],
      If[GammaPhi > 0, {Sqrt[GammaPhi / 2.0] * ops["SigmaZ"]}, {}],
      If[Kappa > 0, {Sqrt[Kappa] * ops["A"]}, {}]
    ]
  ]
];

(* Default NDSolve settings — user overrides take precedence via last-wins *)
$defaultSolverOpts = {
  Method -> "StiffnessSwitching",
  AccuracyGoal -> 8,
  PrecisionGoal -> 8,
  MaxSteps -> Automatic
};

(* ── Progress / option-threading helpers ──
   Used by the sweep solvers to (a) override the per-point PopulationSampleTime
   when sampling populations at the end of the drive, and (b) wrap the per-point
   loop in Progress`EvaluateWithProgress so long sweeps surface percentage + ETA
   to the front end.  The QF pattern (StepMonitor :> (currentT = t)) lives in
   iRunNDSolveWithProgress; this is the outer-loop sibling for sweeps. *)

iThreadPopSampleTime[solverOpts_List, popTime_] := Append[
  DeleteCases[solverOpts,
    HoldPattern["PopulationSampleTime" -> _] |
    HoldPattern[PopulationSampleTime -> _]],
  "PopulationSampleTime" -> popTime
];

(* Sibling of iThreadPopSampleTime for the cavity-field sample time.  The
   cavity field pointer is read at the readout-window midpoint while
   populations are read at the end of the drive — the two times differ
   whenever the drive ends before the readout window. *)
iThreadCavitySampleTime[solverOpts_List, cavityTime_] := Append[
  DeleteCases[solverOpts,
    HoldPattern["CavitySampleTime" -> _] |
    HoldPattern[CavitySampleTime -> _]],
  "CavitySampleTime" -> cavityTime
];

(* Strip "ShowProgress" from solverOpts and force it False.  Used by the
   sweep wrappers to silence per-point NDSolve progress bars while the
   outer iSweepWithProgress shows the sweep-level bar. *)
iSuppressInnerProgress[solverOpts_List] := Append[
  DeleteCases[solverOpts,
    HoldPattern["ShowProgress" -> _] | HoldPattern[ShowProgress -> _]],
  "ShowProgress" -> False
];

(* Only suppress inner progress when the outer loop runs >= 2 times; for a
   single-point call (n == 1) let the inner NDSolve show its own bar. *)
iMaybeSuppressInner[solverOpts_List, n_Integer] :=
  If[n >= 2, iSuppressInnerProgress[solverOpts], solverOpts];

(* iSweepWithProgress[label, n, indexFn, solverOpts] evaluates
   Table[indexFn[k], {k, n}] and, when solverOpts requests progress
   (default True) and n >= 2, wraps the loop so the FE shows percentage
   and remaining time.  Single-point calls fall through to indexFn[1]
   so the inner NDSolve progress bar in iRunNDSolveWithProgress dominates. *)
iSweepWithProgress[label_String, n_Integer /; n >= 1, indexFn_, solverOpts_List] :=
  Module[{showProgress, currentK = 0, fraction},
    showProgress = TrueQ[Lookup[solverOpts, "ShowProgress",
                          Lookup[solverOpts, ShowProgress, True]]];
    fraction := currentK / n;
    If[!showProgress || n < 2,
      Table[indexFn[k], {k, n}],
      Progress`EvaluateWithProgress[
        Table[(currentK = k; indexFn[k]), {k, n}],
        <|
          "Text" -> label,
          "Progress" :> fraction,
          "Percentage" :> fraction,
          "ElapsedTime" -> Automatic,
          "RemainingTime" -> Automatic
        |>
      ]
    ]
  ];

(* Cavity-model solver defaults (JC and Dispersive).
   The qubit⊗resonator Hilbert space has dim = 2·NMax, giving a dim²-element
   vectorized density matrix.  DetuningResonator (ΔR) puts the cavity in the
   qubit-drive rotating frame, adding a ΔR·n̂ term to H0 whose eigenvalues
   reach ΔR·NMax ∼ 2π × several GHz — far faster than the drive envelope.
   This creates high-frequency oscillations that dominate the step-size budget.
   → "Adams" (variable-step variable-order predictor-corrector): efficient for
     non-stiff oscillatory ODEs — reuses previous RHS evaluations and adapts
     order up to 12, avoiding the Jacobian evaluations and stiffness-detection
     overhead of "StiffnessSwitching".
   → AccuracyGoal/PrecisionGoal 7: one notch below the QubitOnly default (8)
     to reflect the higher per-step cost of cavity models.  Sufficient for
     populations and Bloch vectors (trace deviation comfortably < 10⁻⁶).
   Users can still override with explicit Method/AccuracyGoal options. *)
$defaultCavitySolverOpts = {
  Method -> "Adams",
  AccuracyGoal -> 7,
  PrecisionGoal -> 7,
  MaxSteps -> Automatic
};


(* Last time (seconds) at which any drive or readout envelope is nonzero, scanned
   on a 1 ns grid over [0, tRange].  Returns 0. when every envelope is flat, so a
   drive-free timeline integrates no active head.  The Lindblad generator is
   time-dependent only up to this time; past it it is the constant superConst. *)
iLastEnvelopeActivity[envI_, envQ_, envR_, tRange_?NumericQ] := Module[
  {n, grid, active, pos, atol = 1.*^-9},
  n = Max[Ceiling[tRange / 1.*^-9], 1];
  grid = N[Subdivide[0., tRange, n]];
  active = Map[
    (Abs[envI[#]] > atol || Abs[envQ[#]] > atol || Abs[envR[#]] > atol) &, grid];
  pos = Flatten[Position[active, True]];
  If[pos === {}, 0., grid[[Last[pos]]]]
];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Unified Lindblad ODE Solver                                                *)
(*  Handles ODE assembly, NDSolve, error handling for all cavity models.       *)
(*  Model-specific result extraction is passed as extractResults function,    *)
(*  invoked as extractResults[rhoForPops, rhoForCavity, status] so populations *)
(*  can be sampled at the end of the drive while the cavity field is sampled  *)
(*  at the readout midpoint.  When "PopulationSampleTime" is absent or larger *)
(*  than tRange the two rhos coincide (backward compatible).                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iSolveLindblad[hamiltonians_List, lindblads_List, rho0_,
               driveEnvInterp_, readoutEnvInterp_, durationSec_?NumericQ,
               extractResults_,
               solverOpts_List : {},
               driveEnvInterpQ_ : None] := Module[
  {H0, Hd, HdQ, Hr, HrSin, deltaR,
   dim, tRange, tActive, tSolve, envQ,
   superConst, superDrive, superDriveQ, superReadout, superReadoutSin,
   rhoVec0, readoutRHS, Lc, rhoHeadVec, usableQ,
   eqs, additionalEqs, ndsolveOpts, sol, rhoSol,
   rhoFinal, rhoForPops, rhoForCavity, popSampleTime, cavitySampleTime, warnings},

  (* Extract Hamiltonians: 4-tuple {H0,Hd,HdQ,Hr} (no rotating-frame readout),
     or 6-tuple {H0,Hd,HdQ,Hr,HrSin,DeltaR} when the readout drive needs both
     the cos and sin pieces of the rotating-frame phase. *)
  H0 = hamiltonians[[1]]; Hd = hamiltonians[[2]];
  HdQ = hamiltonians[[3]]; Hr = hamiltonians[[4]];
  HrSin = If[Length[hamiltonians] >= 5, hamiltonians[[5]], None];
  deltaR = If[Length[hamiltonians] >= 6, N[hamiltonians[[6]]], 0.0];

  dim = Length[rho0];
  tRange = If[durationSec > 0, durationSec, 1.0*10^-6];
  envQ = If[driveEnvInterpQ === None, Function[t, 0.0], driveEnvInterpQ];

  (* Precompute Liouvillian superoperators *)
  {superConst, superDrive, superReadout} =
    iBuildLiouvillian[H0, Hd, Hr, lindblads, dim];
  superDriveQ = iCommutatorSuperop[HdQ, IdentityMatrix[dim, SparseArray]];
  If[dim^2 <= 400, superDriveQ = Normal[N[superDriveQ]], superDriveQ = N[superDriveQ]];

  (* Rotating-frame readout: when ΔR ≠ 0, the cavity drive at ω_res
     in the qubit frame oscillates as ε(t)·[cos(ΔR·t)·(a†+a) + sin(ΔR·t)·i·(a−a†)].
     superReadout handles cos part; superReadoutSin handles sin part. *)
  If[Abs[deltaR] > 0 && HrSin =!= None,
    superReadoutSin = iCommutatorSuperop[HrSin, IdentityMatrix[dim, SparseArray]];
    If[dim^2 <= 400,
      superReadoutSin = Normal[N[superReadoutSin]],
      superReadoutSin = N[superReadoutSin]];
    readoutRHS = Function[{tt, rhoVec},
      readoutEnvInterp[tt] * (Cos[deltaR * tt] * (superReadout . rhoVec) +
                               Sin[deltaR * tt] * (superReadoutSin . rhoVec))];,
    superReadoutSin = None;
    readoutRHS = Function[{tt, rhoVec},
      readoutEnvInterp[tt] * (superReadout . rhoVec)];
  ];

  rhoVec0 = N[Flatten[rho0]];

  (* Integrate only the active head [0, tSolve] with NDSolve.  Past the last
     drive/readout sample the generator is the constant superConst, whose
     propagator MatrixExp[superConst (t - tSolve)] is exact for any elapsed time
     — so a microsecond idle, where NDSolve would otherwise take one step per
     ~2 GHz resonator-detuning oscillation and exhaust its step budget, is a
     single matrix exponential.  The +2 ns past the last active sample lets the
     envelope ramp-down close before the constant tail begins.  When activity
     runs to the horizon (tSolve == tRange) this is the previous single solve. *)
  tActive = iLastEnvelopeActivity[driveEnvInterp, envQ, readoutEnvInterp, tRange];
  tSolve = Clip[tActive + 2.*^-9, {Min[2.*^-9, tRange], tRange}];

  (* ODE — readoutRHS applies the readout drive in the correct rotating frame *)
  eqs = {
    \[FormalRho]'[\[FormalT]] == (superConst + driveEnvInterp[\[FormalT]] * superDrive +
              envQ[\[FormalT]] * superDriveQ) . \[FormalRho][\[FormalT]] +
              readoutRHS[\[FormalT], \[FormalRho][\[FormalT]]],
    \[FormalRho][0] == rhoVec0
  };

  additionalEqs = Flatten[{Lookup[solverOpts, "AdditionalEquations",
                    Lookup[solverOpts, AdditionalEquations, {}]]}] /.
    {$rho -> Function[tt, ArrayReshape[\[FormalRho][tt], {dim, dim}]], $t -> \[FormalT]};

  (* ReturnEquations short-circuit — report the full horizon as before *)
  If[TrueQ[Lookup[solverOpts, "ReturnEquations",
            Lookup[solverOpts, ReturnEquations, False]]],
    Return[{eqs, {\[FormalRho]}, {\[FormalT], 0, tRange}, Sequence @@ $defaultCavitySolverOpts}]
  ];

  ndsolveOpts = FilterRules[
    DeleteCases[solverOpts,
      HoldPattern[("AdditionalEquations" | "ReturnEquations" |
                   "ReturnSolution" | AdditionalEquations |
                   ReturnEquations | ReturnSolution) -> _]],
    Options[NDSolveValue]
  ];
  (* User NDSolve options take precedence over the defaults.  WL applies the
     FIRST setting when an option key is duplicated, so the user opts lead and
     the defaults supply only the keys the user did not set. *)
  ndsolveOpts = Join[ndsolveOpts, $defaultCavitySolverOpts];

  (* Integrate the active head.  Messages (e.g. a genuine step-budget overflow)
     print; a solve counts as usable only if the returned InterpolatingFunction
     actually spans [0, tSolve], not merely because no message fired. *)
  warnings = {};
  sol = iRunNDSolveWithProgress[
    Join[eqs, additionalEqs], \[FormalRho], tSolve, ndsolveOpts,
    Lookup[solverOpts, "ShowProgress", False]];

  usableQ = ListQ[sol] && Length[sol] > 0 &&
    MatchQ[\[FormalRho] /. First[sol], _InterpolatingFunction] &&
    (\[FormalRho] /. First[sol])["Domain"][[1, 2]] >= tSolve - 1.*^-12;

  (* Genuine non-convergence surfaces as a hard failure ($Failed density matrix
     plus a "SolveFailed" flag the sweep wrappers lift to a $Failed call), never
     a plausible-looking ground state the caller would mistake for an answer. *)
  If[!usableQ,
    Message[TransmonPhysics::solvefail];
    Return[Join[
      extractResults[rho0, rho0, "Failed"],
      <|"DensityMatrix" -> $Failed, "Solution" -> None,
        "TraceDeviation" -> Missing["SolveFailed"],
        "Warnings" -> Append[warnings,
          "NDSolve did not span [0, " <> ToString[tSolve] <> "] s"],
        "SolveFailed" -> True|>
    ]]
  ];

  sol = First[sol];

  (* ReturnSolution: short-circuit with raw NDSolve rules (the active head) *)
  If[TrueQ[Lookup[solverOpts, "ReturnSolution",
            Lookup[solverOpts, ReturnSolution, False]]],
    Return[sol]
  ];

  (* rhoSol[t]: the NDSolve head inside [0, tSolve], the exact constant-generator
     propagation of the head endpoint past it.  rhoSol["Domain"] reports the full
     solved span [0, tRange] (the head plus the matrix-exponential idle tail), so
     a caller can read off the horizon as it would from an InterpolatingFunction. *)
  Lc = N[superConst];
  rhoHeadVec = \[FormalRho][tSolve] /. sol;
  rhoSol = Function[tVal,
    Which[
      tVal === "Domain", {{0., tRange}},
      TrueQ[tVal <= tSolve + 1.*^-12],
        ArrayReshape[\[FormalRho][Clip[tVal, {0., tSolve}]] /. sol, {dim, dim}],
      True,
        ArrayReshape[MatrixExp[Lc * (tVal - tSolve)] . rhoHeadVec, {dim, dim}]
    ]];

  rhoFinal = rhoSol[tRange];

  (* Sample populations at the end of the drive and the cavity field at the
     readout-window midpoint, independently of the integration horizon tRange.
     The sweep wrappers thread "PopulationSampleTime" -> driveEnd and
     "CavitySampleTime" -> readout midpoint; both default to tRange so a bare
     iSolveLindblad call samples everything at the horizon (backward compatible). *)
  popSampleTime = Lookup[solverOpts, "PopulationSampleTime", tRange];
  rhoForPops = If[NumericQ[popSampleTime] && 0 < popSampleTime < tRange,
    rhoSol[popSampleTime], rhoFinal];
  cavitySampleTime = Lookup[solverOpts, "CavitySampleTime", tRange];
  rhoForCavity = If[NumericQ[cavitySampleTime] && 0 < cavitySampleTime < tRange,
    rhoSol[cavitySampleTime], rhoFinal];

  Join[
    extractResults[rhoForPops, rhoForCavity, "Success"],
    <|"DensityMatrix" -> rhoFinal, "Solution" -> rhoSol,
      "TraceDeviation" -> Abs[Re[Tr[rhoFinal]] - 1.0],
      "Warnings" -> warnings|>
  ]
];

(* Wrap NDSolve in Progress`EvaluateWithProgress for live "Integrating ... %"
   feedback.  Reuses the canonical QF recipe (StepMonitor :> (currentT = t)
   with Association of RuleDelayed bindings).  When showProgress is False the
   progress wrapper is skipped so test-suite output stays clean. *)
iRunNDSolveWithProgress[eqsAll_, rhoSym_, tRange_, ndsolveOpts_, showProgress_] :=
  If[TrueQ[showProgress],
    Module[{currentT = 0.},
      Progress`EvaluateWithProgress[
        NDSolve[
          eqsAll, rhoSym, {\[FormalT], 0, tRange},
          StepMonitor :> (currentT = \[FormalT]),
          Sequence @@ ndsolveOpts
        ],
        <|
          "Text" -> "Integrating Lindblad equation",
          "Progress" :> currentT / tRange,
          "Percentage" :> currentT / tRange,
          "ElapsedTime" -> Automatic,
          "RemainingTime" -> Automatic
        |>
      ]
    ],
    NDSolve[
      eqsAll, rhoSym, {\[FormalT], 0, tRange},
      Sequence @@ ndsolveOpts
    ]
  ];

(* Sibling helper for the Bloch (QubitOnly) NDSolve. *)
iRunBlochWithProgress[eqsAll_, tRange_, ndsolveOpts_, showProgress_] :=
  If[TrueQ[showProgress],
    Module[{currentT = 0.},
      Progress`EvaluateWithProgress[
        NDSolve[
          eqsAll, {\[FormalX], \[FormalY], \[FormalZ]},
          {\[FormalT], 0, tRange},
          StepMonitor :> (currentT = \[FormalT]),
          Sequence @@ ndsolveOpts
        ],
        <|
          "Text" -> "Integrating Bloch equations",
          "Progress" :> currentT / tRange,
          "Percentage" :> currentT / tRange,
          "ElapsedTime" -> Automatic,
          "RemainingTime" -> Automatic
        |>
      ]
    ],
    NDSolve[
      eqsAll, {\[FormalX], \[FormalY], \[FormalZ]},
      {\[FormalT], 0, tRange},
      Sequence @@ ndsolveOpts
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Dispersive Model Warnings                                                 *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

TransmonPhysics::undefprop = "property `` is undefined for this result";

TransmonPhysics::failprop = "property `` failed with ``";

TransmonPhysics::t2limit =
  "T2 = `1` s exceeds 2\[Times]T1 = `2` s. \
Pure dephasing rate clipped to 0 (physically, T2 \[LessEqual] 2\[Times]T1).";

TransmonPhysics::dispchi =
  "Dispersive model requires nonzero Chi. Current Chi = `1` rad/s. \
The dispersive interaction \[Chi]\[CenterDot]\[Sigma]z\[CenterDot]n is zero \[LongDash] model produces no qubit-state-dependent cavity shift.";

TransmonPhysics::dispratio =
  "Dispersive approximation may be inaccurate: g/|\[CapitalDelta]| = `1` (should be \[LessLess] 1). \
For g/|\[CapitalDelta]| > 0.1, consider using Model \[Rule] \"JaynesCummings\" for full qubit\[CircleTimes]cavity coupling.";

(* a photon-number estimate as the warning shows it: whole photons from 10 up,
   two decimals below, and a whole number without a trailing point *)
iApproxCount[x_] := With[{v = If[Abs[N[x]] >= 10, Round[N[x]], Round[N[x], 0.01]]},
  If[v == Round[v], Round[v], v]];

TransmonPhysics::dispphoton =
  "Estimated steady-state photon number n \[TildeTilde] `1` may approach the critical photon number \
n_crit \[TildeTilde] `2`; the dispersive approximation breaks down as n approaches n_crit.";

TransmonPhysics::dispinfo =
  "Dispersive model: g/2\[Pi] = `1` MHz is nonzero but NOT used in the Hamiltonian \[LongDash] \
only \[Chi]/2\[Pi] = `2` MHz enters the dispersive interaction. \
For full Jaynes\[Dash]Cummings coupling, use Model \[Rule] \"JaynesCummings\".";

TransmonPhysics::solvefail =
  "NDSolve failed to converge. The cavity-model (Lindblad) solver returns $Failed for the \
affected run; the qubit-only Bloch solver returns a ground-state fallback. Check the \"Warnings\" key for details.";

TransmonPhysics::notrajectory =
  "Bloch trajectories are not retained during parameter sweeps (Chebyshev \
acceleration cannot interpolate time-dependent data). To compute trajectories \
for all sweep points, add \"RetainTrajectories\" \[Rule] True to the \
TransmonPhysics call.";

(* Validate dispersive model parameters. Called once per sweep before solving.
   Emits warnings via Message[]; does NOT abort \[LongDash] solver proceeds
   so the user sees results alongside the warnings. *)
(* True inside a fit's objective, so the checks report once per fit, on its
   final forward evaluation, not on every optimizer step. *)
$iSkipDispersiveChecks = False;

iValidateDispersiveParams[params_Association] /; TrueQ[$iSkipDispersiveChecks] := Null;

iValidateDispersiveParams[params_Association] := Module[
  {chi, g, delta, ncrit, ratio, epsilonMax, kappa, nEstimate},

  chi   = N[Lookup[params, "Chi", 0]];
  g     = N[Lookup[params, "g", 0]];
  delta = N[Lookup[params, "Delta", 0]];
  ncrit = Lookup[params, "CriticalPhotonNumber", Infinity];

  (* Chi = 0 makes the dispersive Hamiltonian trivial: no qubit-cavity interaction *)
  If[chi == 0. || chi == 0,
    Message[TransmonPhysics::dispchi, chi];
  ];

  (* Informational: g is nonzero but not used in the Hamiltonian *)
  If[Abs[g] > 0,
    Message[TransmonPhysics::dispinfo,
      NumberForm[Abs[g] / (2 Pi * 10^6), 4],
      NumberForm[Abs[chi] / (2 Pi * 10^6), 4]];
  ];

  (* Check dispersive regime validity: g/|Delta| should be << 1 *)
  If[Abs[delta] > 0 && Abs[g] > 0,
    ratio = Abs[g] / Abs[delta];
    If[ratio > 0.1,
      Message[TransmonPhysics::dispratio, NumberForm[ratio, 3]];
    ];
  ];

  (* Estimate steady-state photon number from drive and cavity decay:
     n_ss ~ (epsilon / kappa)^2 for a driven lossy cavity.
     Warn if approaching critical photon number. *)
  If[ncrit < Infinity && ncrit > 0,
    epsilonMax = N[Lookup[params, "EpsilonMax", 0]];
    kappa = N[Lookup[params, "Kappa", 0]];
    If[kappa > 0 && epsilonMax > 0,
      nEstimate = (epsilonMax / kappa)^2;
      If[nEstimate > 0.5 * ncrit,
        Message[TransmonPhysics::dispphoton, iApproxCount[nEstimate], iApproxCount[ncrit]];
      ];
    ];
  ];
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  TransmonPhysics — Main Entry Points                                       *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Option architecture: physics params + solver control + NDSolve passthrough.
   Following LindbladSolve's pattern: user can pass any NDSolve option and it
   reaches the solver via FilterRules. Last-wins semantics for overrides. *)
Options[TransmonPhysics] = DeleteDuplicatesBy[First] @ Join[
  Normal[$defaultParams],
  {
    "AdditionalEquations"     -> {},     (* WhenEvent, extra ODEs — injected into NDSolve *)
    "ReturnEquations"         -> False,  (* True → return raw ODE system, don't solve *)
    "ReturnSolution"          -> False,  (* True → return raw ρ(t) InterpolatingFunction *)
    "ShowProgress"            -> True,   (* surface progress bars during long sweeps *)
    "PopulationSampleTime"    -> Automatic  (* override drive-end auto-detection (s) *)
  },
  Options[NDSolveValue]
];

(* ─── Entry point 1: TransmonSystem + PulseSequence (no sweep) ─── *)
TransmonPhysics[sys_TransmonSystem, seq_PulseSequence, opts : OptionsPattern[]] := Module[
  {timelineData, physOpts},

  timelineData = BuildTimeline[sys, seq];
  physOpts = iMergeSystemOpts[sys, {opts}];

  iSolveTimeline[timelineData, physOpts]
];

(* ─── Entry point 2: TransmonSystem + PulseSequence + single sweep (normalize) ─── *)
TransmonPhysics[sys_TransmonSystem, seq_PulseSequence, sweep_Sweep, opts : OptionsPattern[]] :=
  TransmonPhysics[sys, seq, {sweep}, opts];

(* ─── Entry point 3: TransmonSystem + PulseSequence + sweep list ─── *)
TransmonPhysics[sys_TransmonSystem, seq_PulseSequence, sweeps : {__Sweep}, opts : OptionsPattern[]] := Module[
  {timelineData, physOpts},

  timelineData = BuildTimeline[sys, seq, sweeps];
  physOpts = iMergeSystemOpts[sys, {opts}];

  iSolveTimeline[timelineData, physOpts]
];

(* ─── Entry point 4: Named Association spec ─── *)
TransmonPhysics[spec_Association, opts : OptionsPattern[]] /;
  KeyExistsQ[spec, "System"] := Module[
  {sys, seq, sweeps},
  sys = spec["System"];
  seq = spec["Sequence"];
  sweeps = Lookup[spec, "Sweep", {}];
  If[MatchQ[sweeps, _Sweep], sweeps = {sweeps}];
  If[sweeps === {} || sweeps === None,
    TransmonPhysics[sys, seq, opts],
    TransmonPhysics[sys, seq, sweeps, opts]
  ]
];

(* ─── Entry point 5: Raw timeline Association + options ─── *)
TransmonPhysics[timelineData_Association, opts : OptionsPattern[]] /;
  KeyExistsQ[timelineData, "Envelopes"] := Module[
  {physOpts},
  physOpts = {opts};
  iSolveTimeline[timelineData, physOpts]
];

(* ─── Entry point 6: Timeline object + options ─── *)
TransmonPhysics[tl_Timeline, opts : OptionsPattern[]] := Module[
  {physOpts},
  physOpts = {opts};
  iSolveTimeline[tl, physOpts]
];

(* ─── Entry point 7: Timeline + TransmonSystem (bridge) ─── *)
TransmonPhysics[tl_Timeline, sys_TransmonSystem, opts : OptionsPattern[]] := Module[
  {physOpts},
  physOpts = iMergeSystemOpts[sys, {opts}];
  iSolveTimeline[tl, physOpts]
];

(* ─── Backward-compatible aliases: old [seq, sys, ...] order ─── *)
TransmonPhysics[seq_PulseSequence, sys_TransmonSystem, opts : OptionsPattern[]] :=
  TransmonPhysics[sys, seq, opts];
TransmonPhysics[seq_PulseSequence, sys_TransmonSystem, sweep_Sweep, opts : OptionsPattern[]] :=
  TransmonPhysics[sys, seq, sweep, opts];
TransmonPhysics[seq_PulseSequence, sys_TransmonSystem, sw1_Sweep, sw2_Sweep, opts : OptionsPattern[]] :=
  TransmonPhysics[sys, seq, {sw1, sw2}, opts];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Helper: merge TransmonSystem parameters with user overrides               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iMergeSystemOpts[sys_TransmonSystem, userOpts_List] := Module[
  {sysParams, merged, model, nLevels},

  (* Extract Model if stored in the TransmonSystem, default to QubitOnly *)
  model = sys["Model"];
  If[MissingQ[model], model = "QubitOnly"];

  (* Extract NLevels (Duffing-only knob) if stored in the TransmonSystem;
     skip the key when absent so $defaultParams["NLevels"] = 2 wins. *)
  nLevels = sys["NLevels"];

  (* Extract physics parameters from TransmonSystem in option format *)
  sysParams = Join[
    {
      "Model"              -> model,
      "OmegaMax"           -> sys["OmegaMax"],
      "T1"                 -> sys["T1"],
      "T2"                 -> sys["T2"],
      "g"                  -> sys["gRadPerSec"],
      "Chi"                -> sys["ChiRadPerSec"],
      "Kappa"              -> sys["KappaRadPerSec"],
      "EpsilonMax"         -> sys["EpsilonMax"],
      "NMax"               -> sys["NMax"],
      "Delta"              -> 2 Pi * sys["Detuning"],
      "CriticalPhotonNumber" -> sys["CriticalPhotonNumber"],
      "DetuningQubit"      -> 0,
      "DetuningResonator"  -> -2 Pi * sys["Detuning"],
      "Anharmonicity"      -> 2 Pi * sys["Anharmonicity"]
    },
    If[MissingQ[nLevels], {}, {"NLevels" -> nLevels}]
  ];

  (* User opts override system defaults *)
  merged = Join[sysParams, Flatten[userOpts]];

  (* Remove duplicates: later entries win *)
  DeleteDuplicatesBy[Reverse[merged], First] // Reverse
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Core Solver: works on timeline Association directly                       *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Timeline wrapper dispatch — unwrap via property access *)
iSolveTimeline[tl_Timeline, opts_List] :=
  iSolveTimeline[tl["Data"], opts];

iSolveTimeline[timelineData_Association, opts_List] := Module[
  {params, model, sweepKey, sweepValues, sweepPts, name, startTime,
   solverOpts, result},

  startTime = AbsoluteTime[];

  (* Parse and validate parameters *)
  params = iParsePhysicsParams[opts];
  model = Lookup[params, "Model", "QubitOnly"];

  (* Extract solver-relevant options (NDSolve passthrough + our custom ones)
     These are the raw user opts that get passed to sweep solvers *)
  solverOpts = opts;

  sweepKey = Lookup[timelineData, "SweepKey", None];
  sweepValues = Lookup[timelineData, "SweepValues", {}];
  sweepPts = Lookup[timelineData, "SweepPoints", 1];
  name = Lookup[timelineData, "Name", "Experiment"];

  (* ReturnEquations: short-circuit before sweep solvers.
     Build equations for first sweep point only, return raw ODE system.
     Shared envelope extraction — only the solver call varies by model. *)
  If[TrueQ[Lookup[solverOpts, "ReturnEquations",
            Lookup[solverOpts, ReturnEquations, False]]],
    Return @ Module[{driveEnv, driveEnvQ, readoutEnv, rt, ops},
      driveEnv = iExtractDriveEnvelope[timelineData, 1];
      driveEnvQ = iExtractDriveEnvelopeQ[timelineData, 1];
      readoutEnv = iExtractReadoutEnvelope[timelineData, 1];
      (* Integrate the returned system to the drive-end sample time so that a
         user who solves it and reads the endpoint reproduces the populations
         the internal solver reports (which are sampled at the drive end). *)
      rt = iExtractDriveEndTime[timelineData, 1];
      Switch[model,
        "QubitOnly",
          iSolveQubitOnlyOnePoint[params, driveEnv, rt, solverOpts, driveEnvQ],
        "Dispersive",
          (iValidateDispersiveParams[params];
           ops = iBuildJCOperators[Lookup[params, "NMax", 5]];
           iSolveDispersiveOnePoint[params, ops, driveEnv, readoutEnv, rt, solverOpts, driveEnvQ]),
        "JaynesCummings",
          (ops = iBuildJCOperators[Lookup[params, "NMax", 5]];
           iSolveJCOnePoint[params, ops, driveEnv, readoutEnv, rt, solverOpts, driveEnvQ]),
        "Duffing",
          (ops = iBuildDuffingOperators[
             Lookup[params, "NLevels", 3], Lookup[params, "NMax", 5]];
           iSolveDuffingOnePoint[params, ops, driveEnv, readoutEnv, rt, solverOpts, driveEnvQ]),
        "FastDuffing",
          <|"Error" -> "ReturnEquations is not supported by the FastDuffing \
model. FastDuffing uses MatrixExp on a reduced Liouvillian, not NDSolve."|>,
        _, <|"Error" -> "Unknown model: " <> ToString[model]|>
      ]
    ]
  ];

  (* Dispatch to appropriate solver via Association lookup *)
  result = Lookup[
    <|"QubitOnly"      -> iSolveSweepQubitOnly,
      "Dispersive"     -> iSolveSweepDispersive,
      "JaynesCummings" -> iSolveSweepJaynesCummings,
      "Duffing"        -> iSolveSweepDuffing,
      "FastDuffing"    -> iSolveSweepFastDuffing|>,
    model,
    Function[{td, p, so}, <|"Error" -> "Unknown model: " <> ToString[model]|>]
  ][timelineData, params, solverOpts];

  (* A genuine solver non-convergence (surfaced as $Failed by the sweep solvers)
     aborts the whole call with $Failed — never a silently wrong density matrix.
     The solvefail message was already issued at the failing point. *)
  If[result === $Failed, Return[$Failed]];

  (* Package result — now includes Solutions and SolverDiagnostics *)
  TransmonPhysics[<|
    "Model" -> model,
    "Parameters" -> params,
    "SweepValues" -> sweepValues,
    "SweepKey" -> sweepKey,
    "SweepPoints" -> sweepPts,
    "Populations" -> result["Populations"],
    "BlochTrajectories" -> Lookup[result, "BlochTrajectories", {}],
    "FinalDensityMatrices" -> Lookup[result, "FinalDensityMatrices", {}],
    "PredictedIQ" -> result["PredictedIQ"],
    "CavityAlpha" -> Lookup[result, "CavityAlpha", {}],
    "NumberOperator" -> Lookup[result, "NumberOperator", None],
    "Solutions" -> Lookup[result, "Solutions", {}],
    "SolverDiagnostics" -> Lookup[result, "SolverDiagnostics", <||>],
    "NLevels" -> Lookup[params, "NLevels", 2],
    "Leakage" -> Lookup[result, "Leakage", {}],
    "Name" -> name <> " (physics)",
    "ExecutionTime" -> AbsoluteTime[] - startTime,
    "Timeline" -> timelineData
  |>]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Parameter Parsing and Validation                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iParsePhysicsParams[opts___] := Module[
  {model, T1, T2, Gamma1, GammaPhi, params},

  model = OptionValue[TransmonPhysics, {opts}, "Model"];
  If[model === Automatic || !StringQ[model], model = "QubitOnly"];

  T1 = OptionValue[TransmonPhysics, {opts}, "T1"];
  T2 = OptionValue[TransmonPhysics, {opts}, "T2"];

  (* Decoherence rates *)
  Gamma1 = If[T1 > 0 && T1 < Infinity, 1.0 / T1, 0.0];
  (* Pure dephasing: 1/T_\[Phi] = 1/T_2 - 1/(2T_1) *)
  GammaPhi = If[T2 > 0 && T1 > 0,
    Max[1.0/T2 - 1.0/(2.0*T1), 0.0],
    0.0
  ];
  If[T2 > 0 && T1 > 0 && T2 > 2.0 * T1,
    Message[TransmonPhysics::t2limit, T2, 2.0 * T1]
  ];

  params = <|
    "Model"              -> model,
    "OmegaMax"           -> OptionValue[TransmonPhysics, {opts}, "OmegaMax"],
    "T1"                 -> T1,
    "T2"                 -> T2,
    "DetuningQubit"      -> OptionValue[TransmonPhysics, {opts}, "DetuningQubit"],
    "DetuningResonator"  -> OptionValue[TransmonPhysics, {opts}, "DetuningResonator"],
    "InitialState"       -> OptionValue[TransmonPhysics, {opts}, "InitialState"],
    "ICalibration"       -> OptionValue[TransmonPhysics, {opts}, "ICalibration"],
    "QCalibration"       -> OptionValue[TransmonPhysics, {opts}, "QCalibration"],
    "Gamma1"             -> Gamma1,
    "GammaPhi"           -> GammaPhi
  |>;

  (* Add cavity-model params if needed (JC, Dispersive, Duffing, FastDuffing).
     FastDuffing only uses g and Delta to compute the Lamb shift; the rest are
     accepted so the same TransmonSystem→params plumbing works uniformly. *)
  If[MemberQ[{"JaynesCummings", "Dispersive", "Duffing", "FastDuffing"}, model],
    params = Join[params, <|
      "g"                    -> OptionValue[TransmonPhysics, {opts}, "g"],
      "Chi"                  -> OptionValue[TransmonPhysics, {opts}, "Chi"],
      "Kappa"                -> OptionValue[TransmonPhysics, {opts}, "Kappa"],
      "EpsilonMax"           -> OptionValue[TransmonPhysics, {opts}, "EpsilonMax"],
      "NMax"                 -> OptionValue[TransmonPhysics, {opts}, "NMax"],
      "Delta"                -> OptionValue[TransmonPhysics, {opts}, "Delta"],
      "CriticalPhotonNumber" -> OptionValue[TransmonPhysics, {opts}, "CriticalPhotonNumber"]
    |>];
  ];

  (* Duffing-specific params *)
  If[model === "Duffing" || model === "FastDuffing",
    params = Join[params, <|
      "NLevels"       -> OptionValue[TransmonPhysics, {opts}, "NLevels"],
      "Anharmonicity" -> OptionValue[TransmonPhysics, {opts}, "Anharmonicity"],
      "WithCavity"    -> OptionValue[TransmonPhysics, {opts}, "WithCavity"]
    |>];
  ];

  (* Chebyshev sweep acceleration *)
  params = Join[params, <|
    "ChebyshevNodes" -> OptionValue[TransmonPhysics, {opts}, "ChebyshevNodes"]
  |>];

  params
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Envelope Extraction from Timeline Data                                    *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Extract the drive envelope for a given sweep point as an InterpolatingFunction.
   Returns: InterpolatingFunction over [0, duration] in SECONDS (not ns).
   Values: dimensionless amplitude in [-1, 1]. *)

(* Shared helper: samples → InterpolatingFunction in seconds. *)
iSamplesToInterpolation[envSamples_List] := Module[
  {padded, tAxisSec, pairs},
  padded = Append[envSamples, 0.0];
  tAxisSec = Range[0, Length[padded] - 1] * 10^-9;
  pairs = Transpose[{tAxisSec, N[padded]}];
  Interpolation[pairs, InterpolationOrder -> 3]
];

(* Extract raw envelope samples for a given element and sweep index.
   Returns {} if not found. *)
iExtractEnvelopeSamples[timelineData_Association, elemKey_String, sweepIdx_Integer,
                         envelopeKey_String : "Envelopes"] := Module[
  {frames, frame},
  frames = Lookup[timelineData, "SweepFrames", <||>];
  If[KeyExistsQ[frames, sweepIdx],
    frame = frames[sweepIdx];
    If[KeyExistsQ[frame, envelopeKey] && KeyExistsQ[frame[envelopeKey], elemKey],
      Return[frame[envelopeKey][elemKey]]
    ];
  ];
  (* Fallback: top-level envelope *)
  If[KeyExistsQ[timelineData, envelopeKey],
    Lookup[timelineData[envelopeKey], elemKey, {}],
    {}
  ]
];

iExtractDriveEnvelope[timelineData_Association, sweepIdx_Integer] := Module[
  {driveElem, envSamples},

  driveElem = iIdentifyDriveElement[timelineData];
  If[driveElem === None, Return[Function[t, 0.0]]];

  envSamples = iExtractEnvelopeSamples[timelineData, driveElem, sweepIdx, "Envelopes"];
  If[Length[envSamples] == 0, Return[Function[t, 0.0]]];

  iSamplesToInterpolation[envSamples]
];

(* Extract Q-quadrature drive envelope for a given sweep point.
   Returns: InterpolatingFunction over [0, duration] in SECONDS.
   Values: dimensionless amplitude in [-1, 1].
   Returns a zero envelope when the timeline has no "EnvelopesQ" key
   (an I-only timeline — non-DRAG pulses leave Q empty). *)

iExtractDriveEnvelopeQ[timelineData_Association, sweepIdx_Integer] := Module[
  {driveElem, envSamples},

  If[!KeyExistsQ[timelineData, "EnvelopesQ"],
    Return[Function[t, 0.0]]];

  driveElem = iIdentifyDriveElement[timelineData];
  If[driveElem === None, Return[Function[t, 0.0]]];

  envSamples = iExtractEnvelopeSamples[timelineData, driveElem, sweepIdx, "EnvelopesQ"];
  If[Length[envSamples] == 0, Return[Function[t, 0.0]]];

  iSamplesToInterpolation[envSamples]
];

(* Extract readout envelope — uses shared helper *)
iExtractReadoutEnvelope[timelineData_Association, sweepIdx_Integer] := Module[
  {readoutElem, envSamples},

  readoutElem = iIdentifyReadoutElement[timelineData];
  If[readoutElem === None, Return[Function[t, 0.0]]];

  envSamples = iExtractEnvelopeSamples[timelineData, readoutElem, sweepIdx, "Envelopes"];
  If[Length[envSamples] == 0, Return[Function[t, 0.0]]];

  iSamplesToInterpolation[envSamples]
];

(* Extract readout timing window (in seconds) *)
iExtractReadoutWindow[timelineData_Association, sweepIdx_Integer] := Module[
  {frames, frame, acqs, acq},

  frames = Lookup[timelineData, "SweepFrames", <||>];

  frame = If[KeyExistsQ[frames, sweepIdx], frames[sweepIdx], <||>];
  acqs = If[KeyExistsQ[frame, "AdcAcquisitions"],
    frame["AdcAcquisitions"],
    Lookup[timelineData, "AdcAcquisitions", {}]
  ];

  If[Length[acqs] == 0,
    (* Default: readout at end of simulation *)
    {Lookup[timelineData, "Duration", 4000] * 0.8 * 10^-9,
     Lookup[timelineData, "Duration", 4000] * 10^-9},
    acq = First[acqs];
    {acq["Start"] * 10^-9, acq["End"] * 10^-9}
  ]
];

(* Population-sample time (in seconds): the moment at which to read off
   populations / Bloch vector / leakage from the solution.  The intent is
   "after all drive operations have completed and after any idle delay,
   but before the readout backaction starts contaminating the bare-|k>
   projector with cavity-dressed-state admixture".

   We use Max[drive-envelope-end, readout-start] when both signals are
   present.  Why both:
     * `readout-start` captures Delays between the drive and the readout
       (T1 / T2 decay during the idle window shows up in P1).  Required
       for `Drive + Delay + Readout` patterns.
     * `drive-envelope-end` is needed when Drive and Readout run on
       parallel element clocks (no Sync) — in that case readout-start = 0
       and we would otherwise sample before the drive runs.
   For a `Drive + Sync + Readout` timeline (the canonical user case)
   both quantities coincide. *)
iExtractDriveEndTime[timelineData_Association, sweepIdx_Integer] := Module[
  {driveElem, envSamples, leadingZeros, drivePoint, readoutWindow,
   readoutStart, hasReadout},

  readoutWindow = iExtractReadoutWindow[timelineData, sweepIdx];
  hasReadout = Length[Lookup[timelineData, "AdcAcquisitions", {}]] > 0 ||
    AnyTrue[Values[Lookup[timelineData, "SweepFrames", <||>]],
            Length[Lookup[#, "AdcAcquisitions", {}]] > 0 &];
  readoutStart = If[hasReadout, First[readoutWindow], 0.];

  driveElem = iIdentifyDriveElement[timelineData];
  drivePoint = If[driveElem === None, 0.,
    envSamples = iExtractEnvelopeSamples[
      timelineData, driveElem, sweepIdx, "Envelopes"];
    If[Length[envSamples] == 0, 0.,
      leadingZeros = LengthWhile[Reverse[envSamples], Abs[#] < 10.^-12 &];
      N[(Length[envSamples] - leadingZeros) * 10.^-9]
    ]
  ];

  (* Population sample time:
       - With a readout present, sample at the end of the drive/delay block
         (Max[drive-end, readout-start]); for a Drive+Sync+Readout timeline the
         two coincide, and for a drive overlapping the readout drive-end wins.
       - With NO readout, sample at the end of the timeline so a trailing idle
         Delay (e.g. a T1 free-decay block) is included rather than truncated at
         the end of the drive pulse. *)
  Which[
    hasReadout, N[Max[drivePoint, readoutStart]],
    True,       N[Lookup[timelineData, "Duration", 0] * 10.^-9]
  ]
];

(* Identify drive element from timelineData *)
iIdentifyDriveElement[timelineData_Association] := Module[
  {elemKeys, candidate},

  elemKeys = Lookup[timelineData, "Elements", {}];
  If[MemberQ[elemKeys, "Qubit"], Return["Qubit"]];

  (* First element that is NOT a readout/resonator element *)
  candidate = SelectFirst[elemKeys,
    !StringContainsQ[ToLowerCase[#], "resonator"] &&
    !StringContainsQ[ToLowerCase[#], "readout"] &,
    None
  ];
  (* If no non-resonator element exists, there is no qubit drive element.
     Do NOT fall back to the resonator — that would feed the readout
     envelope into the Bloch equations as a qubit drive. *)
  candidate
];

(* Identify readout element from timelineData *)
iIdentifyReadoutElement[timelineData_Association] := Module[
  {elemKeys, candidate},

  elemKeys = Lookup[timelineData, "Elements", {}];
  If[MemberQ[elemKeys, "Resonator"], Return["Resonator"]];

  candidate = SelectFirst[elemKeys,
    StringContainsQ[ToLowerCase[#], "resonator"] ||
    StringContainsQ[ToLowerCase[#], "readout"] &,
    None
  ];
  If[candidate =!= None, candidate,
    If[Length[elemKeys] > 1, elemKeys[[2]], None]
  ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier A: Qubit-Only Lindblad Solver (2×2 density matrix)                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Bloch equations with I/Q drive (supports FrameRotation):
     dRx/dt = -Δ·Ry + Ω·envQ(t)·Rz - Rx/T2
     dRy/dt = Δ·Rx - Ω·envI(t)·Rz - Ry/T2
     dRz/dt = Ω·envI(t)·Ry - Ω·envQ(t)·Rx - (Rz - 1)/T1

   The effective drive field in the rotating frame is:
     Ω_eff = OmegaMax × (envI(t)·x̂ + envQ(t)·ŷ + (Δ/OmegaMax)·ẑ)
   where envI = env·cos(φ) and envQ = env·sin(φ) encode the
   accumulated FrameRotation phase φ.  When φ=0 (no FrameRotation),
   envQ=0 and the equations reduce to the standard single-drive form. *)

iSolveQubitOnlyOnePoint[params_Association, driveEnvInterp_, durationSec_?NumericQ,
                         solverOpts_List : {},
                         driveEnvInterpQ_ : None] := Module[
  {OmegaMax, DeltaQ, Gamma1, T2inv, tRange,
   Rx0 = 0., Ry0 = 0., Rz0 = 1.,
   envQ, blochEqs, additionalEqs, ndsolveOpts,
   sol, warnings, blochX, blochY, blochZ, rho11Final, popSampleTime, tPop},

  OmegaMax = N[params["OmegaMax"]];
  DeltaQ = N[params["DetuningQubit"]];
  Gamma1 = N[params["Gamma1"]];
  T2inv = If[params["T2"] > 0 && params["T2"] < Infinity,
    1.0 / params["T2"], 0.0];
  tRange = If[durationSec > 0, durationSec, 1.0*10^-6];

  (* Q-envelope: use provided, or zero when the caller does not supply one
     (non-DRAG pulses have no Q channel). *)
  envQ = If[driveEnvInterpQ === None, Function[t, 0.0], driveEnvInterpQ];

  (* InitialState: "Ground" (default), "Excited", "Superposition",
     a numeric Bloch-vector list {Rx, Ry, Rz}, or numeric p \[Element] [0,1]
     for a thermal mixture with excited-state fraction p. *)
  Module[{initState = params["InitialState"]},
    Which[
      initState === "Excited",
        Rx0 = 0.; Ry0 = 0.; Rz0 = -1.,
      initState === "Superposition",
        Rx0 = 1.; Ry0 = 0.; Rz0 = 0.,
      ListQ[initState] && Length[initState] === 3 && AllTrue[initState, NumericQ],
        Rx0 = N[initState[[1]]]; Ry0 = N[initState[[2]]]; Rz0 = N[initState[[3]]],
      NumericQ[initState] && 0. <= initState <= 1.,
        Rx0 = 0.; Ry0 = 0.; Rz0 = 1.0 - 2.0 * N[initState],
      True,
        Null
    ];
  ];

  (* Bloch equations with I/Q drive envelopes embedded symbolically —
     NDSolve handles InterpolatingFunction natively.
     envI (driveEnvInterp) drives σx rotation, envQ drives σy rotation. *)
  blochEqs = {
    \[FormalX]'[\[FormalT]] == -DeltaQ * \[FormalY][\[FormalT]] + OmegaMax * envQ[\[FormalT]] * \[FormalZ][\[FormalT]] - T2inv * \[FormalX][\[FormalT]],
    \[FormalY]'[\[FormalT]] == DeltaQ * \[FormalX][\[FormalT]] - OmegaMax * driveEnvInterp[\[FormalT]] * \[FormalZ][\[FormalT]] - T2inv * \[FormalY][\[FormalT]],
    \[FormalZ]'[\[FormalT]] == OmegaMax * driveEnvInterp[\[FormalT]] * \[FormalY][\[FormalT]] - OmegaMax * envQ[\[FormalT]] * \[FormalX][\[FormalT]] - Gamma1 * (\[FormalZ][\[FormalT]] - 1.0),
    \[FormalX][0] == Rx0, \[FormalY][0] == Ry0, \[FormalZ][0] == Rz0
  };

  (* AdditionalEquations: user can inject WhenEvent for echo pulses, etc.
     ODE variables are formal symbols: \[FormalX][\[FormalT]], \[FormalY][\[FormalT]], \[FormalZ][\[FormalT]].
     Users can reference these directly, or use the public placeholders
     $Rx, $Ry, $Rz, $t which are substituted to the formal symbols here. *)
  additionalEqs = Flatten[{Lookup[solverOpts, "AdditionalEquations",
                    Lookup[solverOpts, AdditionalEquations, {}]]}] /.
    {$Rx -> \[FormalX], $Ry -> \[FormalY], $Rz -> \[FormalZ], $t -> \[FormalT]};

  (* ReturnEquations: short-circuit *)
  If[TrueQ[Lookup[solverOpts, "ReturnEquations",
            Lookup[solverOpts, ReturnEquations, False]]],
    Return[{Join[blochEqs, additionalEqs], {\[FormalX], \[FormalY], \[FormalZ]},
            {\[FormalT], 0, tRange}, Sequence @@ $defaultSolverOpts}]
  ];

  (* Filter NDSolve-compatible options, merge with defaults *)
  ndsolveOpts = FilterRules[
    DeleteCases[solverOpts,
      HoldPattern[("AdditionalEquations" | "ReturnEquations" |
                   "ReturnSolution" | AdditionalEquations |
                   ReturnEquations | ReturnSolution) -> _]],
    Options[NDSolveValue]
  ];
  ndsolveOpts = Join[$defaultSolverOpts, ndsolveOpts];

  (* Real solver failures propagate via Check; transient
     InterpolatingFunction::dmval warnings print and WL auto-caps them. *)
  warnings = {};
  sol = Check[
    iRunBlochWithProgress[
      Join[blochEqs, additionalEqs], tRange, ndsolveOpts,
      Lookup[solverOpts, "ShowProgress", False]],
    (warnings = Join[warnings, $MessageList]; $Failed)
  ];

  If[sol === $Failed || !ListQ[sol] || Length[sol] == 0,
    Message[TransmonPhysics::solvefail];
    Return[<|
      "P1" -> 0.0,
      "BlochVector" -> {0., 0., 1.},
      "BlochTrajectory" -> <|
        "X" -> Function[t, 0.], "Y" -> Function[t, 0.], "Z" -> Function[t, 1.]
      |>,
      "DensityMatrix" -> {{1., 0.}, {0., 0.}},
      "Solution" -> None,
      "Warnings" -> warnings
    |>];
  ];

  sol = First[sol];

  (* ReturnSolution: short-circuit with raw NDSolve rules *)
  If[TrueQ[Lookup[solverOpts, "ReturnSolution",
            Lookup[solverOpts, ReturnSolution, False]]],
    Return[sol]
  ];

  (* Sample the Bloch vector at the end of the drive ("PopulationSampleTime",
     threaded by the sweep wrapper); fall back to the integration horizon tRange
     when the option is absent or out of range.  Matches iSolveLindblad so every
     model tier reports populations at the same physical instant. *)
  popSampleTime = Lookup[solverOpts, "PopulationSampleTime", tRange];
  tPop = If[NumericQ[popSampleTime] && 0 < popSampleTime <= tRange,
    popSampleTime, tRange];
  blochX = \[FormalX][tPop] /. sol;
  blochY = \[FormalY][tPop] /. sol;
  blochZ = \[FormalZ][tPop] /. sol;
  rho11Final = (1.0 - blochZ) / 2.0;

  <|
    "P1" -> Clip[rho11Final, {0., 1.}],
    "BlochVector" -> {blochX, blochY, blochZ},
    "BlochTrajectory" -> <|
      "X" -> (\[FormalX] /. sol), "Y" -> (\[FormalY] /. sol), "Z" -> (\[FormalZ] /. sol)
    |>,
    (* Standard: \[Rho] = (I + R\[CenterDot]\[Sigma])/2, giving
       \[Rho]_{12} = (Rx - i Ry)/2,  \[Rho]_{21} = (Rx + i Ry)/2.
       Convention: \[Sigma]z = diag(+1,-1), index 1 = |g\[RightAngleBracket], index 2 = |e\[RightAngleBracket]. *)
    "DensityMatrix" -> {
      {1.0 - rho11Final, (blochX - I * blochY) / 2.0},
      {(blochX + I * blochY) / 2.0, rho11Final}
    },
    "Solution" -> sol,
    "TraceDeviation" -> 0.0,  (* Bloch: trace preserved by construction *)
    "Warnings" -> warnings
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier A: I/Q Prediction from Populations                                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Linear interpolation between ground/excited calibration points *)
iComputeIQFromPopulation[P1_?NumericQ, params_Association] := With[
  {iCal = params["ICalibration"], qCal = params["QCalibration"]},
  {
    iCal["Ground"] (1.0 - P1) + iCal["Excited"] P1,
    qCal["Ground"] (1.0 - P1) + qCal["Excited"] P1
  }
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier A: Sweep Solver                                                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iSolveSweepQubitOnly[timelineData_Association, params_Association,
                      solverOpts_List : {}] := Module[
  {sweepPts, results, P1s, iqs, warnings,
   doCheby, nNodes, sweepValues, rawResults, chebyNodeXs, refVal,
   baseDriveSamples, baseDriveQSamples, readoutTime, driveElem, driveEndTime},

  sweepPts = Max[Lookup[timelineData, "SweepPoints", 1], 1];
  {doCheby, nNodes} = iResolveChebyshevNodes[sweepPts, params, solverOpts];
  sweepValues = N[Lookup[timelineData, "SweepValues", Range[sweepPts]]];

  If[doCheby,
    chebyNodeXs = iChebyshevNodeValues[Min[sweepValues], Max[sweepValues], nNodes];
    refVal = sweepValues[[-1]];
    driveElem = iIdentifyDriveElement[timelineData];
    baseDriveSamples = If[driveElem =!= None,
      iExtractEnvelopeSamples[timelineData, driveElem, sweepPts, "Envelopes"], {}];
    baseDriveQSamples = If[driveElem =!= None && KeyExistsQ[timelineData, "EnvelopesQ"],
      iExtractEnvelopeSamples[timelineData, driveElem, sweepPts, "EnvelopesQ"], {}];
    readoutTime = N[Last[iExtractReadoutWindow[timelineData, sweepPts]]];
    driveEndTime = iExtractDriveEndTime[timelineData, sweepPts];
    With[{innerOpts = iMaybeSuppressInner[
            iThreadPopSampleTime[solverOpts, driveEndTime], nNodes],
          horizon = Max[driveEndTime, readoutTime]},
      rawResults = iSweepWithProgress["Solving QubitOnly sweep", nNodes,
        Function[k, Module[{driveEnv, driveEnvQ, cv = chebyNodeXs[[k]]},
          driveEnv = iMakeChebyEnvelope[baseDriveSamples, cv, refVal];
          driveEnvQ = iMakeChebyEnvelope[baseDriveQSamples, cv, refVal];
          iSolveQubitOnlyOnePoint[params, driveEnv, horizon, innerOpts, driveEnvQ]
        ]],
        solverOpts]
    ];
    results = iInterpolateSweepResults[chebyNodeXs, sweepValues, rawResults],
    With[{innerOpts = iMaybeSuppressInner[solverOpts, sweepPts]},
      rawResults = iSweepWithProgress["Solving QubitOnly sweep", sweepPts,
        Function[i, Module[{driveEnv, driveEnvQ, roTime, dEnd, optsI},
          driveEnv = iExtractDriveEnvelope[timelineData, i];
          driveEnvQ = iExtractDriveEnvelopeQ[timelineData, i];
          roTime = N[Last[iExtractReadoutWindow[timelineData, i]]];
          dEnd = iExtractDriveEndTime[timelineData, i];
          optsI = iThreadPopSampleTime[innerOpts, dEnd];
          iSolveQubitOnlyOnePoint[params, driveEnv, Max[dEnd, roTime], optsI, driveEnvQ]
        ]],
        solverOpts]
    ];
    results = rawResults
  ];

  (* Destructure results functionally.
     QubitOnly: IQ from calibration-based interpolation between ground/excited
     reference points (ICalibration, QCalibration). Cavity models (JC/Dispersive/
     Duffing) use Re/Im of the cavity field ⟨a⟩ from the density matrix instead. *)
  P1s = Lookup[results, "P1"];
  iqs = iComputeIQFromPopulation[#, params] & /@ P1s;
  warnings = Select[
    MapIndexed[If[Length[Lookup[#1, "Warnings", {}]] > 0, First[#2] -> #1["Warnings"], Nothing] &, results],
    True &
  ];

  <|
    "Populations" -> <|
      "0" -> Developer`ToPackedArray[1.0 - P1s],
      "1" -> Developer`ToPackedArray[P1s]
    |>,
    "PredictedIQ" -> <|
      "I" -> Developer`ToPackedArray[iqs[[All, 1]]],
      "Q" -> Developer`ToPackedArray[iqs[[All, 2]]]
    |>,
    "BlochTrajectories" -> If[doCheby, {}, Lookup[results, "BlochTrajectory"]],
    "FinalDensityMatrices" -> Lookup[results, "DensityMatrix"],
    "Solutions" -> If[doCheby, {}, Lookup[results, "Solution", None]],
    "SolverDiagnostics" -> <|
      "TraceDeviation" -> Lookup[results, "TraceDeviation", 0.],
      "Warnings" -> warnings
    |>
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier B: Jaynes-Cummings Lindblad Solver                                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Build cavity annihilation operator truncated to NMax — sparse for efficiency *)
iBuildAnnihilation[nMax_Integer] :=
  SparseArray[Band[{1, 2}] -> Sqrt[Range[nMax - 1.0]], {nMax, nMax}];

(* Lift a subsystem operator into the tensor-product Hilbert space *)
iLiftLeft[op_, idR_]  := KroneckerProduct[op, idR];
iLiftRight[op_, idL_] := KroneckerProduct[idL, op];

(* Build full Hilbert space operators via Kronecker product — all sparse *)
iBuildJCOperators[nMax_Integer] := Module[
  {dim, id2, idN, sigmaZ, sigmaX, sigmaY, sigmaPlus, sigmaMinus,
   a, adag, n},

  dim = 2 * nMax;
  id2 = IdentityMatrix[2, SparseArray];
  idN = IdentityMatrix[nMax, SparseArray];

  sigmaZ = SparseArray[{{1., 0.}, {0., -1.}}];
  sigmaX = SparseArray[{{0., 1.}, {1., 0.}}];
  sigmaY = SparseArray[{{0., -I}, {I, 0.}}];
  (* Convention: SigmaPlus = |g><e| (de-excites qubit), SigmaMinus = |e><g| (excites qubit).
     This is the MATRIX index convention (upper-triangular = "Plus"), which is
     reversed from the standard physics convention (σ⁺ = |e><g|, σ⁻ = |g><e|).
     All physics (JC coupling, T1 collapse, Bloch extraction) is self-consistent. *)
  sigmaPlus = SparseArray[{{0., 1.}, {0., 0.}}];
  sigmaMinus = SparseArray[{{0., 0.}, {1., 0.}}];

  a = iBuildAnnihilation[nMax];
  adag = Transpose[a];
  n = adag . a;

  <|
    "Dim" -> dim,
    "SigmaZ" -> iLiftLeft[sigmaZ, idN],
    "SigmaX" -> iLiftLeft[sigmaX, idN],
    "SigmaY" -> iLiftLeft[sigmaY, idN],
    "SigmaPlus" -> iLiftLeft[sigmaPlus, idN],
    "SigmaMinus" -> iLiftLeft[sigmaMinus, idN],
    "A" -> iLiftRight[a, id2],
    "ADag" -> iLiftRight[adag, id2],
    "Number" -> iLiftRight[n, id2],
    "Id" -> IdentityMatrix[dim, SparseArray]
  |>
];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Shared Cavity Lindblad Solver — used by both JC and Dispersive tiers     *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Shared initial state construction for cavity models.
   Convention: qubit LEFT, cavity RIGHT → |g,0⟩ = index 1, |e,0⟩ = index nMax+1. *)
iBuildCavityInitialState[dim_Integer, nMax_Integer, initState_] := Module[
  {rho0 = ConstantArray[0. + 0. I, {dim, dim}]},
  Which[
    initState === "Excited",
      rho0[[nMax + 1, nMax + 1]] = 1. + 0. I,
    NumericQ[initState] && 0. <= initState <= 1.,
      rho0[[1, 1]] = (1.0 - N[initState]) + 0. I;
      rho0[[nMax + 1, nMax + 1]] = N[initState] + 0. I,
    True,
      rho0[[1, 1]] = 1. + 0. I
  ];
  rho0
];

(* 2-level result extraction: P1, CavityAlpha, BlochVector.
   rhoPop samples populations / Bloch vector (drive-end time);
   rhoCav samples the cavity field (readout midpoint). *)
iExtractCavityResults[ops_Association, nMax_Integer] :=
  Function[{rhoPop, rhoCav, status},
    If[status === "Failed",
      <|"P1" -> 0.0, "CavityAlpha" -> 0. + 0. I, "BlochVector" -> {0., 0., 1.}|>,
      Module[{P1 = Re[Total[Table[rhoPop[[nMax + k, nMax + k]], {k, 1, nMax}]]]},
        <|"P1" -> Clip[Re[P1], {0., 1.}],
          "CavityAlpha" -> Tr[ops["A"] . rhoCav],
          "BlochVector" -> {
            Re[Tr[ops["SigmaX"] . rhoPop]],
            Re[-I * Tr[(ops["SigmaPlus"] - ops["SigmaMinus"]) . rhoPop]],
            Re[Tr[ops["SigmaZ"] . rhoPop]]}|>
      ]
    ]
  ];

(* Core cavity solver — delegates to unified iSolveLindblad *)
iSolveCavityOnePoint[params_Association, ops_Association,
                      hamiltonians_List,
                      driveEnvInterp_, readoutEnvInterp_, durationSec_?NumericQ,
                      solverOpts_List : {},
                      driveEnvInterpQ_ : None] := Module[
  {nMax = params["NMax"], rho0, lindblads},
  rho0 = iBuildCavityInitialState[ops["Dim"], nMax, params["InitialState"]];
  lindblads = iCollapseOperators["JaynesCummings", ops, params];
  iSolveLindblad[hamiltonians, lindblads, rho0,
    driveEnvInterp, readoutEnvInterp, durationSec,
    iExtractCavityResults[ops, nMax],
    solverOpts, driveEnvInterpQ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Hamiltonian builders — model-specific, thin wrappers                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Build {H0, Hd, HdQ, Hr} for either JaynesCummings or Dispersive model.
   JC adds the full g(a†σ⁻ + aσ⁺) coupling; Dispersive uses only χ·σz·n̂.
   Shared extraction + drive/readout Hamiltonians eliminate ~30 lines of duplication. *)
iBuildModelHamiltonians[model_String, params_Association, ops_Association] := Module[
  {DeltaQ, DeltaR, chiShift, OmegaMax, EpsilonMax, aOp, nOp, H0,
   gCoupling, deltaQR, lambShift},
  DeltaQ = N[params["DetuningQubit"]];
  DeltaR = N[params["DetuningResonator"]];
  chiShift = N[params["Chi"]];
  OmegaMax = N[params["OmegaMax"]];
  EpsilonMax = N[params["EpsilonMax"]];
  aOp = ops["A"]; nOp = ops["Number"];

  If[model === "JaynesCummings",
    (* JC is a 2-level model: the g coupling generates a Lamb shift
       g^2/Delta_qr on the qubit transition.  DeltaQ is the DRESSED
       (experimentally observed) qubit detuning, so we must convert to
       the BARE detuning before handing to the exact JC Hamiltonian.
       The chi*sigma_z*n term is omitted — it emerges naturally from
       diagonalizing the g coupling. *)
    gCoupling = N[params["g"]];
    deltaQR = DeltaQ - DeltaR;  (* qubit-resonator detuning *)
    lambShift = If[Abs[deltaQR] > 0, gCoupling^2 / deltaQR, 0.0];
    H0 = ((DeltaQ + lambShift) / 2.0) * ops["SigmaZ"] + DeltaR * nOp +
         gCoupling * (ops["ADag"] . ops["SigmaPlus"] + aOp . ops["SigmaMinus"]);,
    (* Dispersive: perturbative model, chi*sigma_z*n is the dispersive shift *)
    H0 = (DeltaQ / 2.0) * ops["SigmaZ"] + DeltaR * nOp +
         chiShift * ops["SigmaZ"] . nOp;
  ];

  {H0,
   (OmegaMax / 2.0) * ops["SigmaX"],
   (OmegaMax / 2.0) * ops["SigmaY"],
   EpsilonMax * (ops["ADag"] + aOp),
   (* Sin-quadrature readout for rotating-frame modulation:
      In the qubit rotating frame, the cavity drive at ω_res oscillates as
      ε(t)·(a†·e^{-iΔRt} + a·e^{iΔRt}) = ε(t)·[cos(ΔR·t)·(a†+a) + i·sin(ΔR·t)·(a−a†)]
      Hr is the cos part; HrSin = i·ε·(a−a†) is the sin part. *)
   I * EpsilonMax * (aOp - ops["ADag"]),
   DeltaR}
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Backward-compatible thin wrappers for one-point solvers                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* JC one-point: build JC Hamiltonians, delegate to shared solver *)
iSolveJCOnePoint[params_Association, ops_Association,
                  driveEnvInterp_, readoutEnvInterp_, durationSec_?NumericQ,
                  solverOpts_List : {},
                  driveEnvInterpQ_ : None] :=
  iSolveCavityOnePoint[params, ops,
    iBuildModelHamiltonians["JaynesCummings", params, ops],
    driveEnvInterp, readoutEnvInterp, durationSec,
    solverOpts, driveEnvInterpQ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier B\[Prime]: Dispersive Lindblad Solver                                       *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Dispersive one-point: build dispersive Hamiltonians, delegate to shared solver *)
iSolveDispersiveOnePoint[params_Association, ops_Association,
                          driveEnvInterp_, readoutEnvInterp_, durationSec_?NumericQ,
                          solverOpts_List : {},
                          driveEnvInterpQ_ : None] :=
  iSolveCavityOnePoint[params, ops,
    iBuildModelHamiltonians["Dispersive", params, ops],
    driveEnvInterp, readoutEnvInterp, durationSec,
    solverOpts, driveEnvInterpQ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Shared Cavity Sweep Solver — used by both JC and Dispersive tiers        *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Core sweep loop: iterate over sweep points, extract envelopes, delegate to
   onePointSolver.  JC and Dispersive differ only in which solver function
   is passed — everything else (envelope extraction, result accumulation) is
   identical and shared here. *)
iSolveSweepCavity[timelineData_Association, params_Association,
                   onePointSolver_, solverOpts_List : {}] := Module[
  {sweepPts, ops, results, P1s, alphas, warnings,
   doCheby, nNodes, sweepValues, rawResults, chebyNodeXs, refVal,
   baseDriveSamples, baseDriveQSamples, readoutEnv, readoutMid, driveElem,
   driveEndTime, horizon, perPointOpts},

  sweepPts = Max[Lookup[timelineData, "SweepPoints", 1], 1];
  ops = iBuildJCOperators[params["NMax"]];

  {doCheby, nNodes} = iResolveChebyshevNodes[sweepPts, params, solverOpts];
  sweepValues = N[Lookup[timelineData, "SweepValues", Range[sweepPts]]];

  If[doCheby,
    chebyNodeXs = iChebyshevNodeValues[Min[sweepValues], Max[sweepValues], nNodes];
    refVal = sweepValues[[-1]];
    driveElem = iIdentifyDriveElement[timelineData];
    baseDriveSamples = If[driveElem =!= None,
      iExtractEnvelopeSamples[timelineData, driveElem, sweepPts, "Envelopes"], {}];
    baseDriveQSamples = If[driveElem =!= None && KeyExistsQ[timelineData, "EnvelopesQ"],
      iExtractEnvelopeSamples[timelineData, driveElem, sweepPts, "EnvelopesQ"], {}];
    readoutEnv = iExtractReadoutEnvelope[timelineData, sweepPts];
    readoutMid = N[Mean[iExtractReadoutWindow[timelineData, sweepPts]]];
    driveEndTime = iExtractDriveEndTime[timelineData, sweepPts];
    (* Integrate far enough to cover the drive end (where populations are read)
       and the readout midpoint (where the cavity field is read).  Not to the
       readout-window END — that needlessly extends the stiff cavity/Duffing
       solve and can exhaust the NDSolve step budget. *)
    horizon = Max[driveEndTime, readoutMid];
    perPointOpts = iMaybeSuppressInner[
      iThreadCavitySampleTime[
        iThreadPopSampleTime[solverOpts, driveEndTime], readoutMid], nNodes];
    rawResults = iSweepWithProgress[
      "Solving "  <> Lookup[params, "Model", "cavity"] <> " sweep",
      nNodes,
      Function[k, Module[{driveEnv, driveEnvQ, cv = chebyNodeXs[[k]]},
        driveEnv = iMakeChebyEnvelope[baseDriveSamples, cv, refVal];
        driveEnvQ = iMakeChebyEnvelope[baseDriveQSamples, cv, refVal];
        onePointSolver[params, ops, driveEnv, readoutEnv,
                       horizon, perPointOpts, driveEnvQ]
      ]],
      solverOpts
    ];
    results = iInterpolateSweepResults[chebyNodeXs, sweepValues, rawResults],
    rawResults = iSweepWithProgress[
      "Solving " <> Lookup[params, "Model", "cavity"] <> " sweep",
      sweepPts,
      Function[i, Module[{driveEnv, driveEnvQ, roEnv, roMid, dEnd, optsI},
        driveEnv = iExtractDriveEnvelope[timelineData, i];
        driveEnvQ = iExtractDriveEnvelopeQ[timelineData, i];
        roEnv = iExtractReadoutEnvelope[timelineData, i];
        roMid = N[Mean[iExtractReadoutWindow[timelineData, i]]];
        dEnd = iExtractDriveEndTime[timelineData, i];
        optsI = iMaybeSuppressInner[
          iThreadCavitySampleTime[
            iThreadPopSampleTime[solverOpts, dEnd], roMid], sweepPts];
        onePointSolver[params, ops, driveEnv, roEnv,
                       Max[dEnd, roMid], optsI, driveEnvQ]
      ]],
      solverOpts
    ];
    results = rawResults
  ];

  (* A hard solver failure at any point fails the whole call rather than
     returning a plausible-looking state (checked on the raw per-point results,
     since the Chebyshev interpolation does not carry the "SolveFailed" flag). *)
  If[AnyTrue[rawResults, TrueQ[Lookup[#, "SolveFailed", False]] &],
    Return[$Failed]];

  (* Destructure results functionally *)
  P1s = Lookup[results, "P1"];
  alphas = Lookup[results, "CavityAlpha"];
  warnings = MapIndexed[
    If[Length[Lookup[#1, "Warnings", {}]] > 0,
      First[#2] -> #1["Warnings"], Nothing] &,
    results
  ];

  <|
    "Populations" -> <|
      "0" -> Developer`ToPackedArray[1.0 - P1s],
      "1" -> Developer`ToPackedArray[P1s]
    |>,
    "PredictedIQ" -> <|
      "I" -> Developer`ToPackedArray[Re /@ alphas],
      "Q" -> Developer`ToPackedArray[Im /@ alphas]
    |>,
    "FinalDensityMatrices" -> Lookup[results, "DensityMatrix"],
    "CavityAlpha" -> alphas,
    "NumberOperator" -> ops["Number"],
    "Solutions" -> If[doCheby, {}, Lookup[results, "Solution", None]],
    "SolverDiagnostics" -> <|
      "TraceDeviation" -> Lookup[results, "TraceDeviation", 0.],
      "Warnings" -> warnings
    |>
  |>
];

(* Dispersive sweep: validate params, then delegate to shared loop *)
iSolveSweepDispersive[timelineData_Association, params_Association,
                       solverOpts_List : {}] := (
  iValidateDispersiveParams[params];
  iSolveSweepCavity[timelineData, params, iSolveDispersiveOnePoint, solverOpts]
);

(* JC sweep: delegate directly to shared loop *)
iSolveSweepJaynesCummings[timelineData_Association, params_Association,
                           solverOpts_List : {}] :=
  iSolveSweepCavity[timelineData, params, iSolveJCOnePoint, solverOpts];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier C: Duffing Model — Multilevel Transmon                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Build operators for nLevels-dimensional transmon × nMax-dimensional cavity.
   Convention: transmon LEFT, resonator RIGHT (same as JC). *)
iBuildDuffingOperators[nLevels_Integer, nMax_Integer] := Module[
  {dim, idQ, idN, b, bdag, nQ, a, adag, nR,
   lowering, projectors},

  dim = nLevels * nMax;
  idQ = IdentityMatrix[nLevels, SparseArray];
  idN = IdentityMatrix[nMax, SparseArray];

  (* Transmon lowering: b_jk = Sqrt[k] delta_{j,k-1} — sparse *)
  b = SparseArray[Band[{1, 2}] -> Sqrt[Range[nLevels - 1.0]], {nLevels, nLevels}];
  bdag = Transpose[b];
  nQ = bdag . b;

  (* Cavity operators *)
  a = iBuildAnnihilation[nMax];
  adag = Transpose[a];
  nR = adag . a;

  (* Transition lowering operators: |k-1><k| for k=1..nLevels-1 — sparse *)
  lowering = Table[
    iLiftLeft[SparseArray[{k, k + 1} -> 1., {nLevels, nLevels}], idN],
    {k, 1, nLevels - 1}
  ];

  (* Level projectors: |k><k| for k=1..nLevels — sparse *)
  projectors = Table[
    iLiftLeft[SparseArray[{k, k} -> 1., {nLevels, nLevels}], idN],
    {k, 1, nLevels}
  ];

  <|
    "Dim" -> dim,
    "NLevels" -> nLevels,
    "NMax" -> nMax,
    "B" -> iLiftLeft[b, idN],
    "BDag" -> iLiftLeft[bdag, idN],
    "NQ" -> iLiftLeft[nQ, idN],
    "A" -> iLiftRight[a, idQ],
    "ADag" -> iLiftRight[adag, idQ],
    "Number" -> iLiftRight[nR, idQ],
    "Id" -> IdentityMatrix[dim, SparseArray],
    "Lowering" -> lowering,
    "Projectors" -> projectors
  |>
];


(* Build Hamiltonians for Duffing model.
   Bare:       H0 = DeltaQ*nQ + (alpha/2)*nQ.(nQ-I) + DeltaR*nR
   With JC:    + g*(bdag.a + b.adag)   ← the cavity Lamb-shifts the qubit
   Hd = (OmegaMax/2)*(b + bdag), HdQ = (OmegaMax/2)*(-i*b + i*bdag)
   Hr = EpsilonMax*(adag + a)

   The 1/2 on Hd encodes the peak-Rabi = OmegaMax convention: in the {|0>,|1>}
   subspace b+bdag -> sigma_x, so (OmegaMax/2) sigma_x rotates the Bloch vector
   at angular rate OmegaMax (a unit-amplitude resonant pi-pulse needs area
   OmegaMax*(env integral) = pi).  Dropping the 1/2 would make every rotation
   twice as fast; the QubitOnly Bloch tier and testDuffingPhysics pin this.

   "WithCavity" -> True (default) includes the JC coupling; False drops it
   so the qubit Lindblad is decoupled from the cavity sector.  The cavity
   is still in the Hilbert space (NMax > 1) and can still be driven by Hr
   for the IQ pointer, but the qubit populations are no longer Lamb-shifted
   by the cavity dressing — useful when the caller wants the bare-transmon
   answer without paying the full Tier-1 reduction. *)
iBuildDuffingHamiltonians[params_Association, ops_Association] := Module[
  {DeltaQ, DeltaR, alpha, g, OmegaMax, EpsilonMax, withCavity, H0, Hd, HdQ, Hr,
   nQ, idFull},

  DeltaQ = N[params["DetuningQubit"]];
  DeltaR = N[params["DetuningResonator"]];
  alpha = N[params["Anharmonicity"]];
  g = N[params["g"]];
  OmegaMax = N[params["OmegaMax"]];
  EpsilonMax = N[params["EpsilonMax"]];
  withCavity = TrueQ @ Lookup[params, "WithCavity", True];

  nQ = ops["NQ"];
  idFull = ops["Id"];

  H0 = DeltaQ * nQ + (alpha / 2.0) * nQ . (nQ - idFull) +
       DeltaR * ops["Number"] +
       If[withCavity,
          g * (ops["BDag"] . ops["A"] + ops["B"] . ops["ADag"]),
          0 * idFull];

  Hd = (OmegaMax / 2.0) * (ops["B"] + ops["BDag"]);
  HdQ = (OmegaMax / 2.0) * (-I * ops["B"] + I * ops["BDag"]);
  Hr = EpsilonMax * (ops["ADag"] + ops["A"]);

  {H0, Hd, HdQ, Hr,
   I * EpsilonMax * (ops["A"] - ops["ADag"]),
   DeltaR}
];


(* Multilevel result extraction: per-level populations, leakage, cavity alpha.
   rhoPop samples populations / leakage (drive-end time);
   rhoCav samples the cavity field (readout midpoint).  This split is what
   keeps the reported Leakage free of dispersive cavity-dressed-state
   admixture that contaminates the bare |k> projector at the readout. *)
iExtractDuffingResults[ops_Association, nMax_Integer, nLevels_Integer] :=
  Function[{rhoPop, rhoCav, status},
    If[status === "Failed",
      <|"P1" -> 0.0, "Populations" -> ConstantArray[0., nLevels],
        "Leakage" -> 0.0, "CavityAlpha" -> 0. + 0. I|>,
      Module[{populations},
        populations = Re[Tr[# . rhoPop] & /@ ops["Projectors"]];
        <|"P1" -> Clip[populations[[2]], {0., 1.}],
          "Populations" -> populations,
          "Leakage" -> If[nLevels >= 3, Total[populations[[3 ;;]]], 0.],
          "CavityAlpha" -> Tr[ops["A"] . rhoCav]|>
      ]
    ]
  ];

(* One-point Duffing solver — delegates to unified iSolveLindblad *)
iSolveDuffingOnePoint[params_Association, ops_Association,
                       driveEnvInterp_, readoutEnvInterp_, durationSec_?NumericQ,
                       solverOpts_List : {},
                       driveEnvInterpQ_ : None] := Module[
  {nMax = ops["NMax"], nLevels = ops["NLevels"], rho0, lindblads, hamiltonians},
  rho0 = iBuildCavityInitialState[ops["Dim"], nMax, params["InitialState"]];
  lindblads = iCollapseOperators["Duffing", ops, params];
  hamiltonians = iBuildDuffingHamiltonians[params, ops];
  iSolveLindblad[hamiltonians, lindblads, rho0,
    driveEnvInterp, readoutEnvInterp, durationSec,
    iExtractDuffingResults[ops, nMax, nLevels],
    solverOpts, driveEnvInterpQ]
];


(* Duffing sweep solver — like iSolveSweepCavity but with Duffing operators *)
iSolveSweepDuffing[timelineData_Association, params_Association,
                    solverOpts_List : {}] := Module[
  {sweepPts, ops, results, nLevels, warnings,
   doCheby, nNodes, sweepValues, rawResults, chebyNodeXs, refVal,
   baseDriveSamples, baseDriveQSamples, readoutEnv, readoutMid, driveElem,
   driveEndTime, horizon, perPointOpts},

  sweepPts = Max[Lookup[timelineData, "SweepPoints", 1], 1];
  nLevels = Lookup[params, "NLevels", 3];
  ops = iBuildDuffingOperators[nLevels, params["NMax"]];

  {doCheby, nNodes} = iResolveChebyshevNodes[sweepPts, params, solverOpts];
  sweepValues = N[Lookup[timelineData, "SweepValues", Range[sweepPts]]];

  If[doCheby,
    chebyNodeXs = iChebyshevNodeValues[Min[sweepValues], Max[sweepValues], nNodes];
    refVal = sweepValues[[-1]];
    driveElem = iIdentifyDriveElement[timelineData];
    baseDriveSamples = If[driveElem =!= None,
      iExtractEnvelopeSamples[timelineData, driveElem, sweepPts, "Envelopes"], {}];
    baseDriveQSamples = If[driveElem =!= None && KeyExistsQ[timelineData, "EnvelopesQ"],
      iExtractEnvelopeSamples[timelineData, driveElem, sweepPts, "EnvelopesQ"], {}];
    readoutEnv = iExtractReadoutEnvelope[timelineData, sweepPts];
    readoutMid = N[Mean[iExtractReadoutWindow[timelineData, sweepPts]]];
    driveEndTime = iExtractDriveEndTime[timelineData, sweepPts];
    (* Integrate far enough to cover the drive end (where populations are read)
       and the readout midpoint (where the cavity field is read).  Not to the
       readout-window END — that needlessly extends the stiff cavity/Duffing
       solve and can exhaust the NDSolve step budget. *)
    horizon = Max[driveEndTime, readoutMid];
    perPointOpts = iMaybeSuppressInner[
      iThreadCavitySampleTime[
        iThreadPopSampleTime[solverOpts, driveEndTime], readoutMid], nNodes];
    rawResults = iSweepWithProgress[
      "Solving Duffing sweep",
      nNodes,
      Function[k, Module[{driveEnv, driveEnvQ, cv = chebyNodeXs[[k]]},
        driveEnv = iMakeChebyEnvelope[baseDriveSamples, cv, refVal];
        driveEnvQ = iMakeChebyEnvelope[baseDriveQSamples, cv, refVal];
        iSolveDuffingOnePoint[params, ops, driveEnv, readoutEnv,
                              horizon, perPointOpts, driveEnvQ]
      ]],
      solverOpts
    ];
    results = iInterpolateSweepResults[chebyNodeXs, sweepValues, rawResults],
    rawResults = iSweepWithProgress[
      "Solving Duffing sweep",
      sweepPts,
      Function[i, Module[{driveEnv, driveEnvQ, roEnv, roMid, dEnd, optsI},
        driveEnv = iExtractDriveEnvelope[timelineData, i];
        driveEnvQ = iExtractDriveEnvelopeQ[timelineData, i];
        roEnv = iExtractReadoutEnvelope[timelineData, i];
        roMid = N[Mean[iExtractReadoutWindow[timelineData, i]]];
        dEnd = iExtractDriveEndTime[timelineData, i];
        optsI = iMaybeSuppressInner[
          iThreadCavitySampleTime[
            iThreadPopSampleTime[solverOpts, dEnd], roMid], sweepPts];
        iSolveDuffingOnePoint[params, ops, driveEnv, roEnv,
                              Max[dEnd, roMid], optsI, driveEnvQ]
      ]],
      solverOpts
    ];
    results = rawResults
  ];

  (* A hard solver failure at any point fails the whole call rather than
     returning a plausible-looking state (checked on the raw per-point results,
     since the Chebyshev interpolation does not carry the "SolveFailed" flag). *)
  If[AnyTrue[rawResults, TrueQ[Lookup[#, "SolveFailed", False]] &],
    Return[$Failed]];

  (* Extract warnings from solver results — matches iSolveSweepCavity pattern *)
  warnings = MapIndexed[
    If[Length[Lookup[#1, "Warnings", {}]] > 0,
      First[#2] -> #1["Warnings"], Nothing] &,
    results
  ];

  (* Package: multilevel populations + leakage *)
  <|
    "Populations" -> Association @ Table[
      ToString[k - 1] -> Developer`ToPackedArray[
        Lookup[results, "Populations"][[All, k]]
      ],
      {k, 1, nLevels}
    ],
    "Leakage" -> Developer`ToPackedArray[Lookup[results, "Leakage"]],
    "PredictedIQ" -> <|
      "I" -> Developer`ToPackedArray[Re /@ Lookup[results, "CavityAlpha"]],
      "Q" -> Developer`ToPackedArray[Im /@ Lookup[results, "CavityAlpha"]]
    |>,
    "FinalDensityMatrices" -> Lookup[results, "DensityMatrix"],
    "CavityAlpha" -> Lookup[results, "CavityAlpha"],
    "NumberOperator" -> ops["Number"],
    "Solutions" -> If[doCheby, {}, Lookup[results, "Solution", None]],
    "SolverDiagnostics" -> <|
      "TraceDeviation" -> Lookup[results, "TraceDeviation", 0.],
      "Warnings" -> warnings
    |>
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tier C': FastDuffing — reduced-Hilbert multilevel transmon solver         *)
(*                                                                            *)
(*  Drops the cavity from the Hilbert space and propagates only the           *)
(*  NLevels x NLevels qubit reduced density matrix.  The cavity Lamb shift    *)
(*  g^2/Delta is absorbed into an effective DetuningQubit so the bare-frame   *)
(*  drive is correctly off-resonant from the dressed qubit.                   *)
(*                                                                            *)
(*  Integrator: piecewise-constant MatrixExp on the (NLevels^2 x NLevels^2)   *)
(*  Liouvillian.  Trace is preserved to machine precision for any dt (each    *)
(*  step exponentiates an exact Lindbladian); population accuracy is          *)
(*  first-order in dt from freezing the envelope across each 1 ns step.       *)
(*  Domain: g/|Delta| < 0.2, populations only (no IQ pointer).                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Reduced qubit-only operators (no cavity).  Memoized on NLevels — operators
   are tiny and reused across many sweeps. *)
iBuildFastDuffingOps[nLevels_Integer] := iBuildFastDuffingOps[nLevels] = With[{
    b = SparseArray[Band[{1, 2}] -> Sqrt[Range[nLevels - 1.0]], {nLevels, nLevels}]
  },
  <|
    "Dim" -> nLevels,
    "B" -> b,
    "BDag" -> Transpose[b],
    "NQ" -> Transpose[b] . b,
    "Lowering" -> Table[
      SparseArray[{k, k + 1} -> 1., {nLevels, nLevels}], {k, nLevels - 1}],
    "AOp" -> SparseArray[{}, {nLevels, nLevels}, 0. + 0. I]
  |>
];

(* Liouvillian superoperators for the FastDuffing reduced Lindblad.
   Returns dense (NLevels^2 x NLevels^2) matrices.  Lconst includes the
   anharmonic Hamiltonian plus Lindblad dissipators; Ldrive and LdriveQ are
   the in-phase and quadrature drive commutator superoperators, each scaled
   per-sample by its own envelope.  HdQ = (OmegaMax/2) i (bdag - b) is the
   quadrature the DRAG Q channel drives, so |1>->|2> leakage responds to the
   Q envelope here exactly as it does in the full Duffing solver. *)
iBuildFastDuffingLiouvillian[ops_Association, params_Association] := Module[
  {nLevels = ops["Dim"], idDim, DeltaQ, alpha, OmegaMax, Gamma1, GammaPhi,
   H0, Hd, HdQ, dissList, sH0, sHd, sHdQ, sDiss},
  idDim = IdentityMatrix[nLevels, SparseArray];
  DeltaQ = N[Lookup[params, "DetuningQubit", 0.]];
  alpha = N[params["Anharmonicity"]];
  OmegaMax = N[params["OmegaMax"]];
  Gamma1 = N[Lookup[params, "Gamma1", 0.]];
  GammaPhi = N[Lookup[params, "GammaPhi", 0.]];

  H0 = DeltaQ * ops["NQ"] + (alpha / 2.0) * ops["NQ"] . (ops["NQ"] - idDim);
  Hd = (OmegaMax / 2.0) * (ops["B"] + ops["BDag"]);
  HdQ = (OmegaMax / 2.0) * (-I * ops["B"] + I * ops["BDag"]);

  dissList = Join[
    (* Relaxation: single annihilation operator (keeps coherence-transfer terms). *)
    If[Gamma1 > 0, {Sqrt[Gamma1] * ops["B"]}, {}],
    (* Pure dephasing: Sqrt[2 GammaPhi] n, 0-1 coherence decay GammaPhi. *)
    If[GammaPhi > 0, {Sqrt[2.0 * GammaPhi] * ops["NQ"]}, {}]
  ];

  sH0 = iCommutatorSuperop[H0, idDim];
  sHd = iCommutatorSuperop[Hd, idDim];
  sHdQ = iCommutatorSuperop[HdQ, idDim];
  sDiss = If[Length[dissList] > 0,
    Total[Map[Function[Lk, With[{LdLk = ConjugateTranspose[Lk] . Lk},
      KroneckerProduct[Lk, Conjugate[Lk]] -
        0.5 * KroneckerProduct[LdLk, idDim] -
        0.5 * KroneckerProduct[idDim, Transpose[LdLk]]
    ]], dissList]],
    SparseArray[{}, {nLevels^2, nLevels^2}, 0. + 0. I]
  ];

  {Normal[N[sH0 + sDiss]], Normal[N[sHd]], Normal[N[sHdQ]]}
];

(* Cavity Lamb shift g^2 / Delta absorbed into DetuningQubit.  Both g and
   Delta are stored in rad/s (g = 2pi * Coupling, Delta = 2pi * Detuning), so
   g^2/Delta is rad/s — directly the right unit for H0's DeltaQ*nQ term.
   For a transmon below the cavity (Delta < 0) the shift is negative and
   pulls the dressed qubit down, so the bare-frequency drive sits above
   the dressed transition. *)
iComputeLambShift[params_Association] := With[{
    g = N[Lookup[params, "g", 0]],
    delta = N[Lookup[params, "Delta", 0]]
  },
  If[delta == 0., 0., g^2 / delta]
];

(* One-amplitude FastDuffing propagation.  driveSamples and driveSamplesQ are
   the in-phase and quadrature envelope samples (equal length, 1 ns spacing);
   each piecewise-constant MatrixExp step applies both channels.  idleSec is the
   drive-free window between the last drive sample and the population-sample time
   (a trailing Delay, or BuildTimeline's padding): the generator there is the
   constant Lconst, which carries the T1/T2 dissipators, so one matrix
   exponential relaxes and dephases the state across the whole idle — without it
   the idle is never propagated and the state does not decay.  Returns a single
   result Association in the same shape as iSolveDuffingOnePoint, so the
   sweep-result packager downstream is unchanged. *)
iSolveFastDuffingOnePoint[ops_Association,
                          driveSamples_List, driveSamplesQ_List, dtSec_?NumericQ,
                          Lconst_, Ldrive_, LdriveQ_, vec0_, idleSec_?NumericQ] := Module[
  {vec, rho, populations, nLevels = ops["Dim"]},
  vec = Fold[
    MatrixExp[(Lconst + #2[[1]] * Ldrive + #2[[2]] * LdriveQ) * dtSec, #1] &,
    vec0,
    Transpose[{driveSamples, driveSamplesQ}]
  ];
  If[idleSec > 0., vec = MatrixExp[Lconst * idleSec, vec]];
  rho = ArrayReshape[vec, {nLevels, nLevels}];
  (* Cavity-free reduced space: level populations are the density-matrix diagonal. *)
  populations = Re[Diagonal[rho]];
  <|
    "P1" -> Clip[populations[[2]], {0., 1.}],
    "Populations" -> populations,
    "Leakage" -> If[nLevels >= 3, Total[populations[[3 ;;]]], 0.],
    "CavityAlpha" -> 0. + 0. I,
    "DensityMatrix" -> rho,
    "TraceDeviation" -> Abs[Total[populations] - 1.0],
    "Warnings" -> {},
    "Solution" -> None
  |>
];

(* In-phase and quadrature drive samples, aligned to one common length.
   The drive length is inferred from the I channel (trailing readout-window
   zeros trimmed); the Q channel (nonzero only for DRAG pulses) is padded with
   zeros or truncated to that length so the FastDuffing fold can pair them.
   Returns {{}, {}} when there is no drive or it is shorter than 2 samples. *)
iExtractDriveSamplesIQ[timelineData_Association, sweepIdx_Integer] := Module[
  {driveElem, samplesI, samplesQ, nDrive},
  driveElem = iIdentifyDriveElement[timelineData];
  If[driveElem === None, Return[{{}, {}}]];
  samplesI = iExtractEnvelopeSamples[timelineData, driveElem, sweepIdx, "Envelopes"];
  nDrive = Length[samplesI] - LengthWhile[Reverse[samplesI], Abs[#] < 10.^-12 &];
  If[nDrive < 2, Return[{{}, {}}]];
  samplesQ = If[KeyExistsQ[timelineData, "EnvelopesQ"],
    iExtractEnvelopeSamples[timelineData, driveElem, sweepIdx, "EnvelopesQ"], {}];
  {Take[N[samplesI], nDrive], PadRight[Take[N[samplesQ], UpTo[nDrive]], nDrive, 0.]}
];

(* Drive samples scaled to the Chebyshev node value, matching the Chebyshev
   path in iSolveSweepDuffing. *)
iScaleSamplesForCheby[baseSamples_List, chebyVal_?NumericQ, refVal_?NumericQ] :=
  If[refVal == 0. || Length[baseSamples] == 0,
    {},
    N[(chebyVal / refVal) * baseSamples]
  ];

iSolveSweepFastDuffing[timelineData_Association, params_Association,
                       solverOpts_List : {}] := Module[
  {sweepPts, ops, nLevels, lambShift, effectiveParams,
   Lconst, Ldrive, LdriveQ, vec0, results, rawResults,
   doCheby, nNodes, sweepValues, chebyNodeXs, refVal, baseDriveSamples,
   baseDriveSamplesQ, idleSecCheby, populationsByLevel, warnings, groundResult},

  sweepPts = Max[Lookup[timelineData, "SweepPoints", 1], 1];
  nLevels = Lookup[params, "NLevels", 3];
  ops = iBuildFastDuffingOps[nLevels];

  (* No-drive sweep points collapse to this ground-state record. *)
  groundResult = <|"P1" -> 0.,
    "Populations" -> Prepend[ConstantArray[0., nLevels - 1], 1.0],
    "Leakage" -> 0., "CavityAlpha" -> 0. + 0. I,
    "DensityMatrix" -> SparseArray[{1, 1} -> 1., {nLevels, nLevels}],
    "TraceDeviation" -> 0., "Warnings" -> {}, "Solution" -> None|>;

  (* Lamb shift goes into DetuningQubit so the bare-drive is correctly
     off-resonant from the dressed qubit.  TrueQ[WithCavity] = False
     turns this off (caller wants the bare-transmon answer). *)
  lambShift = If[TrueQ[Lookup[params, "WithCavity", True]],
    iComputeLambShift[params], 0.];
  effectiveParams = Append[params, "DetuningQubit" ->
    N[Lookup[params, "DetuningQubit", 0]] + lambShift];

  {Lconst, Ldrive, LdriveQ} = iBuildFastDuffingLiouvillian[ops, effectiveParams];
  vec0 = N @ Flatten @ Normal @
    SparseArray[{1, 1} -> 1., {nLevels, nLevels}];

  {doCheby, nNodes} = iResolveChebyshevNodes[sweepPts, params, solverOpts];
  sweepValues = N[Lookup[timelineData, "SweepValues", Range[sweepPts]]];

  If[doCheby,
    chebyNodeXs = iChebyshevNodeValues[Min[sweepValues], Max[sweepValues], nNodes];
    refVal = sweepValues[[-1]];
    {baseDriveSamples, baseDriveSamplesQ} = iExtractDriveSamplesIQ[timelineData, sweepPts];
    (* Idle after the drive (amplitude-independent, so computed once): the
       population-sample time less the drive extent.  Matches the Duffing
       convention iExtractDriveEndTime (= Duration with no readout). *)
    idleSecCheby = Max[iExtractDriveEndTime[timelineData, sweepPts] -
      Length[baseDriveSamples] * 10.^-9, 0.];
    rawResults = iSweepWithProgress["Solving FastDuffing sweep", nNodes,
      Function[k, With[{
          scaled = iScaleSamplesForCheby[baseDriveSamples, chebyNodeXs[[k]], refVal],
          scaledQ = iScaleSamplesForCheby[baseDriveSamplesQ, chebyNodeXs[[k]], refVal]
        },
        If[Length[scaled] < 2,
          groundResult,
          iSolveFastDuffingOnePoint[ops, scaled, scaledQ,
            10.^-9, Lconst, Ldrive, LdriveQ, vec0, idleSecCheby]
        ]
      ]],
      solverOpts];
    results = iInterpolateSweepResults[chebyNodeXs, sweepValues, rawResults],
    rawResults = iSweepWithProgress["Solving FastDuffing sweep", sweepPts,
      Function[i, With[{iq = iExtractDriveSamplesIQ[timelineData, i]},
        With[{samples = iq[[1]], samplesQ = iq[[2]]},
          If[Length[samples] < 2,
            groundResult,
            iSolveFastDuffingOnePoint[ops, samples, samplesQ,
              10.^-9, Lconst, Ldrive, LdriveQ, vec0,
              Max[iExtractDriveEndTime[timelineData, i] -
                Length[samples] * 10.^-9, 0.]]
          ]
        ]
      ]],
      solverOpts];
    results = rawResults
  ];

  warnings = MapIndexed[
    If[Length[Lookup[#1, "Warnings", {}]] > 0,
      First[#2] -> #1["Warnings"], Nothing] &,
    results
  ];

  populationsByLevel = Association @ Table[
    ToString[k - 1] -> Developer`ToPackedArray[
      Lookup[results, "Populations"][[All, k]]
    ],
    {k, 1, nLevels}
  ];

  <|
    "Populations" -> populationsByLevel,
    "Leakage" -> Developer`ToPackedArray[Lookup[results, "Leakage"]],
    "PredictedIQ" -> <|
      "I" -> Developer`ToPackedArray[ConstantArray[0., Length[results]]],
      "Q" -> Developer`ToPackedArray[ConstantArray[0., Length[results]]]
    |>,
    "FinalDensityMatrices" -> Lookup[results, "DensityMatrix"],
    "CavityAlpha" -> Lookup[results, "CavityAlpha"],
    "NumberOperator" -> None,
    "Solutions" -> {},
    "SolverDiagnostics" -> <|
      "TraceDeviation" -> Lookup[results, "TraceDeviation", 0.],
      "Warnings" -> warnings,
      "LambShift" -> lambShift
    |>
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property Access                                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

TransmonPhysics[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[Keys[data],
    {"Properties", "PropertyGuide", "Plot", "IQPlot",
     "Magnitude", "Phase", "Purity", "VonNeumannEntropy",
     "PhotonNumber", "Solution", "MaxTime", "DensityMatrices"}];

TransmonPhysics[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuidePhysics[]];

(* Property dispatch table — O(1) hash lookup. Add a new property by inserting
   an entry into $physicsPropertyFunctions. *)
$physicsPropertyFunctions = <|
  "Plot" -> Function[{data, opts}, iAutoPlotPhysics[data, opts]],

  "IQPlot" -> Function[{data, opts},
    With[{iq = data["PredictedIQ"]},
      If[AssociationQ[iq] && Length[iq["I"]] > 0,
        ListPlot[Transpose[{iq["I"], iq["Q"]}],
          PlotLabel -> Lookup[data, "Name", "IQ"],
          AxesLabel -> {"I", "Q"},
          Sequence @@ opts],
        Graphics[Text["No IQ data"]]
      ]
    ]
  ],

  "Magnitude" -> Function[data,
    With[{iq = data["PredictedIQ"]},
      If[AssociationQ[iq], Sqrt[iq["I"]^2 + iq["Q"]^2], {}]
    ]
  ],

  "Phase" -> Function[data,
    With[{iq = data["PredictedIQ"]},
      If[AssociationQ[iq], MapThread[ArcTan, {iq["I"], iq["Q"]}], {}]
    ]
  ],

  "Purity" -> Function[data,
    With[{dms = Lookup[data, "FinalDensityMatrices", {}]},
      If[ListQ[dms] && Length[dms] > 0,
        Table[Re[Tr[dm . dm]], {dm, dms}],
        {}
      ]
    ]
  ],

  "VonNeumannEntropy" -> Function[data,
    With[{dms = Lookup[data, "FinalDensityMatrices", {}]},
      If[ListQ[dms] && Length[dms] > 0,
        Table[
          Module[{evals = Eigenvalues[dm]},
            evals = Select[Re[evals], # > 1.*^-15 &];
            -Total[evals * Log[evals]]
          ],
          {dm, dms}
        ],
        {}
      ]
    ]
  ],

  "PhotonNumber" -> Function[data,
    With[{dms = Lookup[data, "FinalDensityMatrices", {}],
          nOp = Lookup[data, "NumberOperator", None]},
      If[nOp =!= None && ListQ[dms] && Length[dms] > 0,
        Table[Re[Tr[nOp . dm]], {dm, dms}],
        {}
      ]
    ]
  ],

  "Solution" -> Function[data,
    Module[{sols = Lookup[data, "Solutions", {}],
            sp = Lookup[data, "SweepPoints", 1]},
      If[sols === {} && sp > 1,
        Message[TransmonPhysics::notrajectory]];
      sols
    ]
  ],

  (* MaxTime: final simulation time in seconds, derived from Timeline duration (ns → s) *)
  "MaxTime" -> Function[data,
    Module[{tl = Lookup[data, "Timeline", <||>]},
      If[AssociationQ[tl] && KeyExistsQ[tl, "Duration"],
        tl["Duration"] * 1.0*^-9,
        Missing["NoTimeline"]
      ]
    ]
  ],

  (* Backward-compatible alias: "DensityMatrices" → "FinalDensityMatrices" *)
  "DensityMatrices" -> Function[data, Lookup[data, "FinalDensityMatrices", {}]],

  (* Leakage: directly stored for Duffing model *)
  "Leakage" -> Function[data, Lookup[data, "Leakage", {}]],

  (* BlochTrajectories: warn when empty on sweep results *)
  "BlochTrajectories" -> Function[data,
    Module[{bt = Lookup[data, "BlochTrajectories", {}],
            sp = Lookup[data, "SweepPoints", 1]},
      If[bt === {} && sp > 1,
        Message[TransmonPhysics::notrajectory]];
      bt
    ]
  ],

  (* Solutions: same issue as BlochTrajectories under Chebyshev *)
  "Solutions" -> Function[data,
    Module[{sols = Lookup[data, "Solutions", {}],
            sp = Lookup[data, "SweepPoints", 1]},
      If[sols === {} && sp > 1,
        Message[TransmonPhysics::notrajectory]];
      sols
    ]
  ]
|>;

(* Main property dispatcher — delegates to FormatUtils helper *)
TransmonPhysics[data_Association][key_String] :=
  iDispatchProperty[TransmonPhysics, $physicsPropertyFunctions, data, key, {}];

(* Property access with options: result["Plot", PlotRange -> All] *)
TransmonPhysics[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[TransmonPhysics, $physicsPropertyFunctions, data, key, {opts}];

(* Two-argument access: result["Solution", 3] or result["Fidelity", targetState] *)
TransmonPhysics[data_Association][key1_String, key2_?(!MatchQ[#, _Rule]&)] := Switch[key1,

  (* result["Solution", i] → i-th sweep point's ρ(t) *)
  "Solution",
    Module[{sols = Lookup[data, "Solutions", {}]},
      If[ListQ[sols] && IntegerQ[key2] && 1 <= key2 <= Length[sols],
        sols[[key2]],
        Missing["KeyAbsent", {"Solution", key2}]
      ]
    ],

  (* result["Fidelity", targetState] → state fidelity vs target per sweep point *)
  "Fidelity",
    With[{dms = Lookup[data, "FinalDensityMatrices", {}]},
      If[ListQ[dms] && Length[dms] > 0 && (MatrixQ[key2] || VectorQ[key2]),
        Module[{sigma = If[VectorQ[key2],
                  KroneckerProduct[key2, Conjugate[key2]], key2]},
          Table[
            Re[Tr[MatrixPower[
              MatrixPower[dm, 1/2] . sigma . MatrixPower[dm, 1/2],
              1/2]]^2],
            {dm, dms}
          ]
        ],
        Missing["InvalidTarget", key2]
      ]
    ],

  _,
    Module[{val = Lookup[data, key1, Missing["KeyAbsent", key1]]},
      If[MissingQ[val], val,
        If[AssociationQ[val], Lookup[val, key2, Missing["KeyAbsent", key2]],
          If[ListQ[val] && IntegerQ[key2] && 1 <= key2 <= Length[val],
            val[[key2]],
            Missing["KeyAbsent", {key1, key2}]
          ]
        ]
      ]
    ]
];

(* Three-argument access: result["Solution", i, t] → ρ at time t for sweep point i *)
TransmonPhysics[data_Association][key1_String, key2_Integer, key3_?NumericQ] :=
  Switch[key1,
    "Solution",
      Module[{sols = Lookup[data, "Solutions", {}]},
        If[ListQ[sols] && 1 <= key2 <= Length[sols] && sols[[key2]] =!= None,
          sols[[key2]][key3],
          Missing["KeyAbsent", {"Solution", key2, key3}]
        ]
      ],
    _,
      Missing["InvalidAccess", {key1, key2, key3}]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Auto Plot                                                                 *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iAutoPlotPhysics[data_Association, opts_List:{}] := Module[
  {pops, sweepValues, sweepKey, name, P1, P0, plotData},

  pops = Lookup[data, "Populations", <||>];
  sweepValues = Lookup[data, "SweepValues", {}];
  sweepKey = Lookup[data, "SweepKey", None];
  name = Lookup[data, "Name", "Physics"];

  If[!AssociationQ[pops] || !KeyExistsQ[pops, "1"],
    Return[Graphics[Text["No physics data"], ImageSize -> {400, 300}]];
  ];

  P1 = pops["1"];
  P0 = pops["0"];

  If[Length[P1] == 0,
    Return[Graphics[Text["No sweep data"], ImageSize -> {400, 300}]];
  ];

  plotData = If[Length[sweepValues] == Length[P1],
    {Transpose[{sweepValues, P0}], Transpose[{sweepValues, P1}]},
    {P0, P1}
  ];

  ListLinePlot[plotData,
    Sequence @@ opts,
    PlotLabel -> name,
    AxesLabel -> {
      If[StringQ[sweepKey], sweepKey, "Sweep index"],
      "Population"
    },
    PlotLegends -> {"|0\[RightAngleBracket]", "|1\[RightAngleBracket]"},
    Joined -> True,
    PlotMarkers -> Automatic
  ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: physics simulation — energy level diagram with transitions *)
$transmonPhysicsIcon = Graphics[{
  (* Light blue rounded background — matches TransmonSystem *)
  FaceForm[RGBColor[0.88, 0.93, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Energy levels — horizontal lines *)
  RGBColor[0.14, 0.22, 0.38], AbsoluteThickness[1.5],
  Line[{{0.20, 0.25}, {0.55, 0.25}}],  (* |0⟩ *)
  Line[{{0.20, 0.50}, {0.55, 0.50}}],  (* |1⟩ *)
  Line[{{0.20, 0.70}, {0.55, 0.70}}],  (* |2⟩ *)
  (* Transition arrow between |0⟩ and |1⟩ *)
  RGBColor[0.95, 0.65, 0.12], AbsoluteThickness[1.5],
  Line[{{0.68, 0.28}, {0.68, 0.47}}],
  Line[{{0.63, 0.42}, {0.68, 0.48}, {0.73, 0.42}}],
  (* Wavy photon line — sinusoidal *)
  RGBColor[0.30, 0.55, 0.90], AbsoluteThickness[1.2],
  Line[Table[{0.82 + 0.05 Sin[8 Pi y], y}, {y, 0.28, 0.47, 0.005}]]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

iCompactSci[0.] := "0"
iCompactSci[x_] := With[{e = Floor[Log10[Abs[x]]]},
  ToString[NumberForm[x / 10.^e, {2, 1}]] <> "e" <> ToString[e]]

TransmonPhysics /: MakeBoxes[phys : TransmonPhysics[data_Association], StandardForm] :=
  Module[{diag, maxTraceDev, traceStatus},
    diag = Lookup[data, "SolverDiagnostics", <||>];
    maxTraceDev = If[AssociationQ[diag] && KeyExistsQ[diag, "TraceDeviation"],
      Max[diag["TraceDeviation"]], 0.];
    traceStatus = If[maxTraceDev < 1.*^-6,
      "\[CheckmarkedBox] (max dev " <> iCompactSci[maxTraceDev] <> ")",
      "\[WarningSign] (max dev " <> iCompactSci[maxTraceDev] <> ")"
    ];

    BoxForm`ArrangeSummaryBox[TransmonPhysics,
      phys, $transmonPhysicsIcon,
      {
        {BoxForm`SummaryItem[{"Model: ", Lookup[data, "Model", "?"]}],
         BoxForm`SummaryItem[{"Sweep: ", ToString[Lookup[data, "SweepPoints", 1]] <> " pts"}]},
        {BoxForm`SummaryItem[{"Name: ", Lookup[data, "Name", "?"]}],
         BoxForm`SummaryItem[{"Time: ", ToString[NumberForm[N@Lookup[data, "ExecutionTime", 0], 3]] <> " s"}]},
        {BoxForm`SummaryItem[{"Trace: ", traceStatus}],
         SpanFromLeft}
      },
      {},
      StandardForm
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  PropertyGuide                                                             *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iPropertyGuidePhysics[] := {
  (* ── Stored properties (always available) ── *)
  <|"Property" -> "Model", "Type" -> "String",
    "Description" -> "Physics model: \"QubitOnly\", \"Dispersive\", or \"JaynesCummings\""|>,
  <|"Property" -> "Parameters", "Type" -> "Association",
    "Description" -> "All physics parameters (\[CapitalOmega]max, T1, T2, g, \[Chi], \[Kappa], ...)"|>,
  <|"Property" -> "Populations", "Type" -> "Association (per sweep point)",
    "Description" -> "State populations by level: keys \"0\", \"1\", each a numeric list"|>,
  <|"Property" -> "PredictedIQ", "Type" -> "Association (per sweep point)",
    "Description" -> "Predicted measurement: keys \"I\", \"Q\", each a numeric list"|>,
  <|"Property" -> "BlochTrajectories", "Type" -> "List[Association] (per sweep point)",
    "Description" -> "Bloch vector trajectories (QubitOnly). Empty for sweeps unless \"RetainTrajectories\" \[Rule] True"|>,
  <|"Property" -> "FinalDensityMatrices", "Type" -> "List[Matrix] (per sweep point)",
    "Description" -> "Final density matrix at readout time"|>,
  <|"Property" -> "CavityAlpha", "Type" -> "List[Complex] (per sweep point)",
    "Description" -> "Cavity field \[LeftAngleBracket]a\[RightAngleBracket] at readout (Dispersive and JaynesCummings)"|>,
  <|"Property" -> "Solutions", "Type" -> "List[InterpolatingFunction] (per sweep point)",
    "Description" -> "Raw \[Rho](t) solution \[LongDash] evaluate at any time"|>,
  <|"Property" -> "SolverDiagnostics", "Type" -> "Association (per sweep point)",
    "Description" -> "Keys: TraceDeviation (list), Warnings (list)"|>,
  <|"Property" -> "SweepValues", "Type" -> "List[Real]",
    "Description" -> "Sweep parameter values"|>,
  <|"Property" -> "SweepKey", "Type" -> "String | None",
    "Description" -> "Name of swept parameter"|>,
  <|"Property" -> "ExecutionTime", "Type" -> "Real (seconds)",
    "Description" -> "Wall-clock time for physics simulation"|>,
  <|"Property" -> "Timeline", "Type" -> "Association",
    "Description" -> "Raw timeline data (Association) from BuildTimeline used for this simulation"|>,
  (* ── Computed properties (lazy, on-demand) ── *)
  <|"Property" -> "Magnitude", "Type" -> "List[Real] (per sweep point)",
    "Description" -> "Computed: Sqrt(I\:00b2 + Q\:00b2) from predicted I/Q"|>,
  <|"Property" -> "Phase", "Type" -> "List[Real] (per sweep point)",
    "Description" -> "Computed: ArcTan(I, Q) from predicted I/Q"|>,
  <|"Property" -> "Purity", "Type" -> "List[Real] (per sweep point)",
    "Description" -> "Lazy: Tr[\[Rho]\:00b2] (1 = pure, <1 = mixed)"|>,
  <|"Property" -> "VonNeumannEntropy", "Type" -> "List[Real] (per sweep point)",
    "Description" -> "Lazy: -Tr[\[Rho] Log[\[Rho]]]"|>,
  <|"Property" -> "PhotonNumber", "Type" -> "List[Real] (per sweep point)",
    "Description" -> "Lazy: \[LeftAngleBracket]a\[Dagger]a\[RightAngleBracket] at readout (Dispersive and JaynesCummings)"|>,
  <|"Property" -> "MaxTime", "Type" -> "Real (seconds)",
    "Description" -> "Lazy: final simulation time in seconds (from Timeline duration)"|>,
  <|"Property" -> "Plot", "Type" -> "Graphics",
    "Description" -> "Computed: population plot vs sweep parameter"|>,
  <|"Property" -> "IQPlot", "Type" -> "Graphics",
    "Description" -> "Computed: I vs Q scatter plot"|>,
  (* ── Multi-argument access ── *)
  <|"Property" -> "Solution[i]", "Type" -> "InterpolatingFunction",
    "Description" -> "result[\"Solution\", i] \[LongDash] \[Rho](t) for sweep point i"|>,
  <|"Property" -> "Solution[i, t]", "Type" -> "Matrix",
    "Description" -> "result[\"Solution\", i, t] \[LongDash] \[Rho] at time t for sweep point i"|>,
  <|"Property" -> "Fidelity[target]", "Type" -> "List[Real] (per sweep point)",
    "Description" -> "result[\"Fidelity\", \[Sigma]] \[LongDash] state fidelity vs target"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};


