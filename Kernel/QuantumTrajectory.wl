(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`QuantumTrajectoryImpl` — Quantum trajectories via Cartesian-Bloch SME  *)
(* Simulates qubit-state trajectories conditioned on continuous homodyne measurement.  *)
(* Uses Cartesian Bloch coordinates {x, y, z} with correct H[σ_z] innovation on all   *)
(* components and D[σ_z] measurement dephasing.  The Bloch sphere r ≤ 1 is an          *)
(* invariant surface of the SDE: d(r²) ≤ 0 at r = 1, guaranteeing positive-            *)
(* semidefinite density matrices without projection.                                    *)
(* Reference: Gambetta07 (arXiv:0709.4264), Krantz19 Section 4.8                      *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[QuantumTrajectory]

QuantumTrajectory::undefprop = "property `` is undefined for this trajectory";

QuantumTrajectory::failprop = "property `` failed with ``";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Constructor from DispersiveReadout                                        *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Options[QuantumTrajectory] = {
  "MeasurementEfficiency" -> 1.0,
  "LOPhase" -> Automatic,
  "NTrajectories" -> 100,
  "NSteps" -> 1000,
  "InitialState" -> "Ground",
  "Seed" -> Automatic,
  "RabiFrequency" -> 0.0,
  "RecordHomodyne" -> False,
  "ShowProgress" -> True,
  Method -> "StochasticRungeKuttaScalarNoise"
};

(* Below this trajectory count the chunked progress wrapper is skipped:
   the per-chunk RandomFunction overhead dominates and the run is too short
   for a progress bar to be meaningful.  Tunable through "ShowProgress"
   (False forces the single-call path regardless of size). *)
$qtProgressThreshold = 50;

(* Number of chunks the trajectory ensemble is split into when progress is on.
   Each chunk fires a separate RandomFunction call; the progress bar advances
   one notch per chunk.  20 keeps the per-chunk amortized RandomFunction
   compilation cost negligible while still feeling live. *)
$qtProgressChunks = 20;

QuantumTrajectory[sys_TransmonSystem, dr_DispersiveReadout,
    opts : OptionsPattern[]] :=
  Module[
    {eta, loPhase, nTraj, nSteps, initialState, seed, omegaX,
     recordHomodyne, showProgress, sdeMethod,
     alpha0SS, alpha1SS, beta, thetaBeta, phi,
     kappa, gammaMeas, gammaCI, gammaBA, gamma1, gammaPhi, gammaD,
     r0, theta0, phi0, tFinal, dt,
     trajectoryData, zTrajs, rTrajs, sTrajs,
     ensembleMean, timeAxis,
     measTime, readoutFid, snr, data},

    (* ── Parse options ── *)
    eta          = OptionValue["MeasurementEfficiency"];
    loPhase      = OptionValue["LOPhase"];
    nTraj        = OptionValue["NTrajectories"];
    nSteps       = OptionValue["NSteps"];
    initialState = OptionValue["InitialState"];
    seed         = OptionValue["Seed"];
    omegaX       = OptionValue["RabiFrequency"];
    recordHomodyne = OptionValue["RecordHomodyne"];
    showProgress = TrueQ[OptionValue["ShowProgress"]];
    sdeMethod    = OptionValue[Method];

    (* ── Step 1: Extract measurement rates from pointer states ── *)
    alpha0SS = dr["SteadyState", "Alpha0"];
    alpha1SS = dr["SteadyState", "Alpha1"];
    beta = alpha0SS - alpha1SS;  (* full separation, Gambetta07 convention *)
    thetaBeta = Arg[beta];
    phi = If[loPhase === Automatic, thetaBeta, loPhase];

    kappa = N[dr["Kappa"]];  (* rad/s *)
    gammaMeas = kappa * Abs[beta]^2;
    gammaCI = eta * gammaMeas * Cos[phi - thetaBeta]^2;
    gammaBA = eta * gammaMeas * Sin[phi - thetaBeta]^2;
    gamma1 = sys["Gamma1"];  (* 1/s *)
    gammaPhi = sys["GammaPhi"];  (* pure dephasing: 1/T2 - gamma1/2 *)
    gammaD = gammaMeas / 2;  (* measurement-induced dephasing: Gamma_m/2 *)

    (* ── Step 2: Map initial state to spherical coordinates ── *)
    {r0, theta0, phi0} = Switch[initialState,
      "Ground",        {1.0, 0.001, 0.0},
      "Excited",       {1.0, Pi - 0.001, 0.0},
      "Superposition", {1.0, Pi/2, 0.0},
      _,               N[initialState]
    ];

    (* ── Step 3: Build and simulate the SDE ── *)
    tFinal = dr["ReadoutDuration"];  (* already in seconds *)
    dt = tFinal / nSteps;

    trajectoryData = iSimulateTrajectories[
      gammaCI, gammaBA, gammaD, gammaPhi, gamma1, omegaX,
      {r0, theta0, phi0}, tFinal, dt, nTraj, seed, recordHomodyne, sdeMethod,
      showProgress];

    (* ── Step 4: Extract z = r cos(theta) and r trajectories ──
       Read ValueList once and slice; saves three TemporalData accessor calls. *)
    With[{vals = trajectoryData["ValueList"]},
      zTrajs = Map[Developer`ToPackedArray[#[[All, 3]]] &, vals];
      rTrajs = Map[
        Developer`ToPackedArray[
          Sqrt[#[[All, 1]]^2 + #[[All, 2]]^2 + #[[All, 3]]^2]] &, vals];
      sTrajs = If[TrueQ[recordHomodyne],
        Map[Developer`ToPackedArray[#[[All, 4]]] &, vals],
        None];
    ];
    timeAxis = trajectoryData["Times"];

    (* ── Step 5: Compute derived quantities ── *)
    ensembleMean = Mean[zTrajs];
    measTime = If[gammaCI > 0, 0.851 / gammaCI, Infinity];
    readoutFid = If[gammaCI > 0, Erf[Sqrt[tFinal * gammaCI / 2]], 0.0];
    snr = If[gamma1 > 0, gammaCI / gamma1, Infinity];

    (* ── Assemble result ── *)
    data = <|
      "Trajectories"          -> zTrajs,
      "RTrajectories"         -> rTrajs,
      "SphericalTrajectories" -> trajectoryData,
      "EnsembleMean"          -> ensembleMean,
      "TimeAxis"              -> timeAxis,
      "NTrajectories"         -> nTraj,
      "NSteps"                -> nSteps,

      (* Measurement rates *)
      "GammaMeasurement"      -> gammaMeas,
      "GammaCI"               -> gammaCI,
      "GammaBA"               -> gammaBA,
      "GammaD"                -> gammaD,
      "GammaPhi"              -> gammaPhi,
      "MeasurementEfficiency"  -> eta,
      "LOPhase"               -> phi,
      "Beta"                  -> beta,

      (* Derived *)
      "MeasurementTime"       -> measTime,
      "IdealReadoutFidelity"  -> readoutFid,
      "MeasurementDecayRatio" -> snr,

      (* System info *)
      "Kappa"                 -> kappa,
      "Gamma1"                -> gamma1,
      "ReadoutDuration"       -> tFinal,
      "InitialState"          -> initialState,
      "RabiFrequency"         -> omegaX,

      (* Homodyne recording (optional, for IQTrajectory) *)
      "RecordHomodyne"        -> recordHomodyne,
      "IntegratedSignal"      -> sTrajs
    |>;

    QuantumTrajectory[data]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Simulation engine                                                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Simulate using ItoProcess + RandomFunction.
   Two paths: a single RandomFunction call (used when ShowProgress is False or
   the ensemble is below $qtProgressThreshold), or a chunked variant that
   surfaces percentage + ETA via Progress`EvaluateWithProgress.
   The chunked path uses a slightly different internal RNG sequence than the
   single-call path because each RandomFunction invocation may consume its
   own setup randomness; tests only check statistical properties (mean,
   variance, bounds), so either path is correct. *)
iSimulateTrajectories[gammaCI_, gammaBA_, gammaD_, gammaPhi_, gamma1_, omegaX_,
    {r0_, theta0_, phi0_}, tFinal_, dt_, nTraj_, seed_,
    recordHomodyne_: False, sdeMethod_String : "StochasticRungeKuttaScalarNoise",
    showProgress_: True] :=
  Module[{proc},
    proc = If[TrueQ[recordHomodyne],
      iBuildCartesianSDEWithHomodyne[gammaCI, gammaBA, gammaD, gammaPhi, gamma1, omegaX, {r0, theta0, phi0}],
      iBuildCartesianSDE[gammaCI, gammaBA, gammaD, gammaPhi, gamma1, omegaX, {r0, theta0, phi0}]
    ];
    If[TrueQ[showProgress] && nTraj >= $qtProgressThreshold,
      iSimulateTrajectoriesChunked[proc, tFinal, dt, nTraj, seed, sdeMethod],
      iSimulateTrajectoriesSingle[proc, tFinal, dt, nTraj, seed, sdeMethod]
    ]
  ];

(* Original single-call path — exact backward-compatible RNG behavior. *)
iSimulateTrajectoriesSingle[proc_, tFinal_, dt_, nTraj_, seed_, sdeMethod_] :=
  Module[{result},
    If[seed === Automatic,
      result = RandomFunction[proc, {0, tFinal, dt}, nTraj,
        Method -> sdeMethod];,
      BlockRandom[
        SeedRandom[seed];
        result = RandomFunction[proc, {0, tFinal, dt}, nTraj,
          Method -> sdeMethod];
      ];
    ];
    result
  ];

(* Chunked path: split the ensemble into $qtProgressChunks batches, fire one
   RandomFunction per batch, accumulate ValueLists, and rebuild a single
   TemporalData with the merged paths.  Wrapping the chunk loop in
   Progress`EvaluateWithProgress gives the front end a moving fraction and
   ETA while RandomFunction remains a black box. *)
iSimulateTrajectoriesChunked[proc_, tFinal_, dt_, nTraj_, seed_, sdeMethod_] :=
  Module[{nChunks, chunkSizes, runChunks, allValues, times, currentChunk = 0,
          fraction},
    nChunks = Min[$qtProgressChunks, nTraj];
    chunkSizes = iSplitEvenly[nTraj, nChunks];
    fraction := currentChunk / nChunks;

    runChunks[] := Progress`EvaluateWithProgress[
      Table[
        (currentChunk = k;
         RandomFunction[proc, {0, tFinal, dt}, chunkSizes[[k]],
           Method -> sdeMethod]),
        {k, nChunks}
      ],
      <|
        "Text" -> Row[{"Simulating ", nTraj, " quantum trajectories"}],
        "Progress" :> fraction,
        "Percentage" :> fraction,
        "ElapsedTime" -> Automatic,
        "RemainingTime" -> Automatic
      |>
    ];

    If[seed === Automatic,
      allValues = runChunks[];,
      BlockRandom[
        SeedRandom[seed];
        allValues = runChunks[];
      ];
    ];

    times = allValues[[1]]["Times"];
    TemporalData[
      Join @@ Map[#["ValueList"] &, allValues],
      {times}
    ]
  ];

(* Split n items into k chunks as evenly as possible — first (n mod k) chunks
   get one extra item so the sizes sum to n. *)
iSplitEvenly[n_Integer, k_Integer] :=
  Module[{base = Quotient[n, k], extra = Mod[n, k]},
    Join[
      ConstantArray[base + 1, extra],
      ConstantArray[base, k - extra]
    ]
  ];

(* Shared core for Cartesian Bloch SDE construction.
   Derived from Gambetta07 SME (Eqs. IV.8, IV.9, IV.12, IV.13) — homodyne
   measurement of σ_z with T1 decay, pure dephasing, and Rabi drive.
   The full Ito SDE is:

     dx = -(γ₁/2 + γ_φ + Γ_d) x dt  -  √Γ_CI x z dW  -  √Γ_BA y dW
     dy = -(γ₁/2 + γ_φ + Γ_d) y dt  -  Ω_x z dt  -  √Γ_CI y z dW  +  √Γ_BA x dW
     dz = γ₁(1-z) dt  +  Ω_x y dt  +  √Γ_CI (1-z²) dW

   where: Γ_d  = Γ_m/2   (measurement-induced dephasing)
          γ_φ            (pure dephasing from 1/T₂ - γ₁/2)
          Γ_CI = η Γ_m cos²(φ - θ_β)   (coherent information rate)
          Γ_BA = η Γ_m sin²(φ - θ_β)   (backaction dephasing rate)

   Key physics:
   • H[σ_z] innovation acts on ALL Bloch components (x, y, z diffusion)
   • D[σ_z] Lindblad from measurement dephases transverse at rate Γ_d = Γ_m/2
   • Pure dephasing γ_φ adds to transverse decay (from T₂ processes beyond T₁)
   • √Γ_BA cross-coupling in x,y diffusion: backaction from non-optimal LO phase
   • At optimal LO (φ = θ_β): Γ_BA = 0 and cross-terms vanish
   • At r=1: d(r²) drift ≤ 0 and noise = 0 → Bloch sphere is invariant
   Reference: Gambetta07 (arXiv:0709.4264) Eqs. IV.8, IV.9, IV.12, IV.13 *)
iCartesianSDECore[gammaCI_, gammaBA_, gammaD_, gammaPhi_, gamma1_, omegaX_,
    {r0_, theta0_, phi0_}] :=
  Module[{sqrtGCI = Sqrt[gammaCI], sqrtGBA = Sqrt[gammaBA],
          dephasingRate, xx, yy, zz, x0, y0, z0},
    xx = \[FormalX][t]; yy = \[FormalY][t]; zz = \[FormalZ][t];
    x0 = r0 Sin[theta0] Cos[phi0] // N;
    y0 = r0 Sin[theta0] Sin[phi0] // N;
    z0 = r0 Cos[theta0] // N;
    dephasingRate = gamma1/2 + gammaPhi + gammaD;
    <|
      "sqrtGCI" -> sqrtGCI,
      "Drift" -> {
        -dephasingRate xx,
        -dephasingRate yy - omegaX zz,
        gamma1*(1 - zz) + omegaX yy
      },
      "Diffusion" -> {
        {-sqrtGCI xx zz - sqrtGBA yy},
        {-sqrtGCI yy zz + sqrtGBA xx},
        {sqrtGCI*(1 - zz^2)}
      },
      "Init" -> {x0, y0, z0}
    |>
  ];

(* Build ItoProcess for Bloch coordinates only (no homodyne recording) *)
iBuildCartesianSDE[gammaCI_, gammaBA_, gammaD_, gammaPhi_, gamma1_, omegaX_,
    {r0_, theta0_, phi0_}] :=
  Module[{core = iCartesianSDECore[gammaCI, gammaBA, gammaD, gammaPhi, gamma1, omegaX,
      {r0, theta0, phi0}]},
    ItoProcess[
      {core["Drift"], core["Diffusion"],
       {\[FormalX][t], \[FormalY][t], \[FormalZ][t]}},
      {{\[FormalX], \[FormalY], \[FormalZ]}, core["Init"]},
      t
    ]
  ];

(* Build augmented ItoProcess with 4th state variable s(t) = integrated homodyne signal.
   ds = √Γ_CI z dt + dW, sharing the SAME Wiener process as {x, y, z}.
   Gambetta07 Eq. 4.11: J̄(t) = √Γ_CI ⟨σ_z⟩ + ξ(t)
   The same dW drives both qubit evolution and measurement record (Eq. 4.8). *)
iBuildCartesianSDEWithHomodyne[gammaCI_, gammaBA_, gammaD_, gammaPhi_, gamma1_, omegaX_,
    {r0_, theta0_, phi0_}] :=
  Module[{core = iCartesianSDECore[gammaCI, gammaBA, gammaD, gammaPhi, gamma1, omegaX,
      {r0, theta0, phi0}]},
    ItoProcess[
      {Append[core["Drift"], core["sqrtGCI"] * \[FormalZ][t]],
       Append[core["Diffusion"], {1}],
       {\[FormalX][t], \[FormalY][t], \[FormalZ][t], \[FormalS][t]}},
      {{\[FormalX], \[FormalY], \[FormalZ], \[FormalS]},
       Append[core["Init"], 0.0]},
      t
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Trajectory extraction helpers                                             *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Extract z from TemporalData — column 3 in Cartesian {x, y, z} layout *)
iExtractZ[td_TemporalData] := Module[{vals},
  vals = td["ValueList"];  (* nTraj list of nSteps x 3 (or 4) arrays *)
  Map[Developer`ToPackedArray[#[[All, 3]]] &, vals]
];

(* Extract Bloch radius r = Sqrt[x^2 + y^2 + z^2] from TemporalData *)
iExtractR[td_TemporalData] := Module[{vals},
  vals = td["ValueList"];
  Map[Developer`ToPackedArray[
    Sqrt[#[[All, 1]]^2 + #[[All, 2]]^2 + #[[All, 3]]^2]] &, vals]
];

(* Extract integrated homodyne signal s from TemporalData (4th state variable) *)
iExtractS[td_TemporalData] := Module[{vals},
  vals = td["ValueList"];  (* nTraj list of nSteps x 4 arrays *)
  Map[Developer`ToPackedArray[#[[All, 4]]] &, vals]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property access                                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Property dispatch Association — O(1) hash lookup *)
$qtPropertyFunctions = <|
  "Populations"       -> iPopulations,
  "ZeroCrossings"     -> iZeroCrossings,
  "Plot"              -> Function[{data, opts}, iTrajectoryPlot[data, opts]],
  "HistogramPlot"     -> Function[{data, opts}, iHistogramPlot[data, opts]],
  "BlochPlot"         -> Function[{data, opts}, iBlochPlot[data, opts]],
  "DynamicalEquation" -> iDynamicalEquation,
  "Properties"        -> iProperties,
  "PropertyGuide"     -> Function[data, iPropertyGuide[]]
|>;

(* Main property dispatcher — delegates to FormatUtils helper *)
QuantumTrajectory[data_Association][key_String] :=
  iDispatchProperty[QuantumTrajectory, $qtPropertyFunctions, data, key, {}];

(* Property access with options: qt["Plot", PlotRange -> All] *)
QuantumTrajectory[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[QuantumTrajectory, $qtPropertyFunctions, data, key, {opts}];

iProperties[data_] := Sort @ DeleteDuplicates @ Join[
  Keys[data],
  {"Populations", "ZeroCrossings", "Plot", "HistogramPlot", "BlochPlot",
   "DynamicalEquation", "Properties", "PropertyGuide"}
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Lazy computed properties                                                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Populations: p0 = (1 + z)/2 *)
iPopulations[data_] := Map[(1 + #)/2 &, data["Trajectories"]];

(* Zero-crossing detection: find sign changes in z(t).
   NOTE: These are zero-crossings of the DIFFUSIVE SME (continuous stochastic process),
   NOT quantum jumps in the jump-unraveling sense (Molmer et al.).
   For experimental quantum jump detection, use IQ record transitions in IQTrajectory. *)
iZeroCrossings[data_] := Module[{zTrajs, times},
  zTrajs = data["Trajectories"];
  times = data["TimeAxis"];
  Map[
    Function[z, Module[{signChanges},
      signChanges = Flatten @ Position[
        UnitStep[-(Most[z] * Rest[z])], 1];
      Map[
        Function[i, <|
          "Time"  -> (times[[i]] + times[[i + 1]]) / 2,
          "From"  -> If[z[[i]] > 0, "Ground", "Excited"],
          "To"    -> If[z[[i + 1]] > 0, "Ground", "Excited"],
          "Index" -> i
        |>],
        signChanges
      ]
    ]],
    zTrajs
  ]
];

(* Trajectory plot *)
iTrajectoryPlot[data_, opts_List:{}] := Module[
  {zTrajs, times, nPlot},
  zTrajs = data["Trajectories"];
  times = data["TimeAxis"] * 10^6;  (* convert to microseconds *)
  nPlot = Min[Length[zTrajs], 20];  (* plot at most 20 *)
  ListLinePlot[
    Join[
      Table[Transpose[{times, zTrajs[[k]]}], {k, nPlot}],
      {Transpose[{times, data["EnsembleMean"]}]}
    ],
    Sequence @@ opts,
    PlotLabel -> "Quantum Trajectories",
    Frame -> True,
    FrameLabel -> {"Time (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"}
  ]
];

(* Histogram of final z values *)
iHistogramPlot[data_, opts_List:{}] := Module[{zFinal},
  zFinal = Map[Last, data["Trajectories"]];
  Histogram[zFinal,
    {-1, 1, 0.05},
    "Probability",
    Sequence @@ opts,
    PlotLabel -> "Final z Distribution",
    AxesLabel -> {"z", "P(z)"},
    Frame -> True,
    FrameLabel -> {"z", "Probability"}
  ]
];

(* Bloch sphere plot (first few trajectories) *)
iBlochPlot[data_, opts_List:{}] := Module[
  {td, vals, nPlot, colors, lines, sphere},
  td = data["SphericalTrajectories"];
  vals = td["ValueList"];
  nPlot = Min[Length[vals], 5];
  colors = Table[
    Blend[{RGBColor[0.2, 0.4, 0.9], RGBColor[0.9, 0.2, 0.2]},
           (k - 1) / Max[nPlot - 1, 1]],
    {k, nPlot}];
  (* Data is already in Cartesian {x, y, z} — take columns 1-3 directly *)
  lines = Table[
    Module[{pts},
      pts = vals[[k, All, 1 ;; 3]];  (* {x, y, z} per timestep *)
      {colors[[k]], Line[pts]}
    ],
    {k, nPlot}
  ];
  sphere = {Opacity[0.1], Sphere[{0, 0, 0}, 1]};
  Graphics3D[
    Join[{sphere}, lines,
      {{PointSize[0.02], Blue, Point[{0, 0, 1}]},
       {PointSize[0.02], Red, Point[{0, 0, -1}]}}
    ],
    Sequence @@ opts,
    Axes -> True,
    AxesLabel -> {"x", "y", "z"},
    Boxed -> False,
    PlotLabel -> "Bloch Sphere Trajectories"
  ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  DynamicalEquation — display the solved SDE with parameter values          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iDynamicalEquation[data_] := Module[
  {gammaCI, gammaBA, gammaD, gammaPhi, gamma1, gammaMeas,
   eta, phi, beta, kappa, omegaX, tFinal,
   sdeSection, paramTable, rateSection, refLine},

  gammaCI   = data["GammaCI"];
  gammaBA   = data["GammaBA"];
  gammaD    = data["GammaD"];
  gammaPhi  = data["GammaPhi"];
  gamma1    = data["Gamma1"];
  gammaMeas = data["GammaMeasurement"];
  eta       = data["MeasurementEfficiency"];
  phi       = data["LOPhase"];
  beta      = data["Beta"];
  kappa     = data["Kappa"];
  omegaX    = data["RabiFrequency"];
  tFinal    = data["ReadoutDuration"];

  (* ── Section 1: SDE equations ── *)
  sdeSection = Column[{
    Style["Bloch SDE (Ito form, z = +1 = ground)", Bold, 13],
    "",
    Row[{"dx = \[Minus]", Subscript["\[Gamma]", "dep"],
      " x dt \[Minus] ", Sqrt[Subscript["\[CapitalGamma]", "CI"]],
      " x z dW \[Minus] ", Sqrt[Subscript["\[CapitalGamma]", "BA"]], " y dW"}],
    Row[{"dy = \[Minus]", Subscript["\[Gamma]", "dep"],
      " y dt \[Minus] ", Subscript["\[CapitalOmega]", "x"],
      " z dt \[Minus] ", Sqrt[Subscript["\[CapitalGamma]", "CI"]],
      " y z dW + ", Sqrt[Subscript["\[CapitalGamma]", "BA"]], " x dW"}],
    Row[{"dz = ", Subscript["\[Gamma]", "1"],
      "(1\[Minus]z) dt + ", Subscript["\[CapitalOmega]", "x"],
      " y dt + ", Sqrt[Subscript["\[CapitalGamma]", "CI"]], " (1\[Minus]", Superscript["z", "2"], ") dW"}],
    "",
    Row[{"where ", Subscript["\[Gamma]", "dep"], " = ",
      Subscript["\[Gamma]", "1"], "/2 + ", Subscript["\[Gamma]", "\[Phi]"],
      " + ", Subscript["\[CapitalGamma]", "d"],
      " = ", NumberForm[gamma1/2 + gammaPhi + gammaD, 6], " /s"}]
  }, Spacings -> 0.3];

  (* ── Section 2: Parameter table ── *)
  paramTable = Dataset[{
    <|"Parameter" -> Row[{"\[Beta] = ", Subscript["\[Alpha]", "0"],
        " \[Minus] ", Subscript["\[Alpha]", "1"]}],
      "Value" -> NumberForm[beta, 6],
      "Abs" -> NumberForm[Abs[beta], 6],
      "Definition" -> "Pointer state separation"|>,
    <|"Parameter" -> Subscript["\[CapitalGamma]", "m"],
      "Value" -> NumberForm[gammaMeas, 6],
      "Abs" -> Row[{NumberForm[gammaMeas / (2 Pi), 4], " Hz"}],
      "Definition" -> Row[{"\[Kappa]", Superscript["|\[Beta]|", "2"]}]|>,
    <|"Parameter" -> Subscript["\[CapitalGamma]", "d"],
      "Value" -> NumberForm[gammaD, 6],
      "Abs" -> Row[{NumberForm[gammaD / (2 Pi), 4], " Hz"}],
      "Definition" -> Row[{Subscript["\[CapitalGamma]", "m"], "/2"}]|>,
    <|"Parameter" -> Subscript["\[CapitalGamma]", "CI"],
      "Value" -> NumberForm[gammaCI, 6],
      "Abs" -> Row[{NumberForm[gammaCI / (2 Pi), 4], " Hz"}],
      "Definition" -> Row[{"\[Eta]", Subscript["\[CapitalGamma]", "m"],
        " ", Superscript["cos", "2"], "(\[Phi]\[Minus]", Subscript["\[Theta]", "\[Beta]"], ")"}]|>,
    <|"Parameter" -> Subscript["\[CapitalGamma]", "BA"],
      "Value" -> NumberForm[gammaBA, 6],
      "Abs" -> Row[{NumberForm[gammaBA / (2 Pi), 4], " Hz"}],
      "Definition" -> Row[{"\[Eta]", Subscript["\[CapitalGamma]", "m"],
        " ", Superscript["sin", "2"], "(\[Phi]\[Minus]", Subscript["\[Theta]", "\[Beta]"], ")"}]|>,
    <|"Parameter" -> Subscript["\[Gamma]", "1"],
      "Value" -> NumberForm[gamma1, 6],
      "Abs" -> Row[{NumberForm[gamma1 / (2 Pi), 4], " Hz"}],
      "Definition" -> "1/T\:2081"|>,
    <|"Parameter" -> Subscript["\[Gamma]", "\[Phi]"],
      "Value" -> NumberForm[gammaPhi, 6],
      "Abs" -> Row[{NumberForm[gammaPhi / (2 Pi), 4], " Hz"}],
      "Definition" -> Row[{"1/T\:2082 \[Minus] ", Subscript["\[Gamma]", "1"], "/2"}]|>,
    <|"Parameter" -> "\[Eta]",
      "Value" -> NumberForm[eta, 4],
      "Abs" -> "",
      "Definition" -> "Measurement efficiency"|>,
    <|"Parameter" -> "\[Phi]",
      "Value" -> NumberForm[phi, 6],
      "Abs" -> "",
      "Definition" -> "LO phase"|>,
    <|"Parameter" -> Subscript["\[CapitalOmega]", "x"],
      "Value" -> NumberForm[omegaX, 6],
      "Abs" -> Row[{NumberForm[omegaX / (2 Pi), 4], " Hz"}],
      "Definition" -> "Rabi frequency"|>
  }];

  (* ── Section 3: Rate identities ── *)
  rateSection = Column[{
    Style["Rate identities", Bold, 12],
    Row[{Subscript["\[CapitalGamma]", "CI"], " + ",
      Subscript["\[CapitalGamma]", "BA"], " = \[Eta]",
      Subscript["\[CapitalGamma]", "m"], " = ",
      NumberForm[gammaCI + gammaBA, 6]}],
    Row[{Subscript["t", "meas"], " \[CenterDot] ",
      Subscript["\[CapitalGamma]", "d"], " = 1/(2\[Eta]) = ",
      NumberForm[1.0 / (2.0 * eta), 4],
      "  (information\[Dash]dephasing bound)"}]
  }, Spacings -> 0.3];

  (* ── Section 4: Reference ── *)
  refLine = Style[
    "Gambetta07 (arXiv:0709.4264) Eqs. IV.8, IV.9, IV.12, IV.13",
    Italic, GrayLevel[0.4]];

  Column[{sdeSection, "", paramTable, "", rateSection, "", refLine},
    Spacings -> 1, Frame -> True, FrameStyle -> GrayLevel[0.85],
    Background -> GrayLevel[0.98]]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  PropertyGuide                                                              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iPropertyGuide[] := Dataset[{
  <|"Property" -> "Trajectories", "Type" -> "List[List[Real]]",
    "Description" -> "z(t) = r cos(\[Theta]) for each realization"|>,
  <|"Property" -> "RTrajectories", "Type" -> "List[List[Real]]",
    "Description" -> "Bloch radius r(t) for each realization"|>,
  <|"Property" -> "SphericalTrajectories", "Type" -> "TemporalData",
    "Description" -> "Raw {x, y, z} Cartesian Bloch data from RandomFunction"|>,
  <|"Property" -> "EnsembleMean", "Type" -> "List[Real]",
    "Description" -> "Mean z(t) across all trajectories"|>,
  <|"Property" -> "TimeAxis", "Type" -> "List[Real]",
    "Description" -> "Time values (seconds)"|>,
  <|"Property" -> "NTrajectories", "Type" -> "Integer",
    "Description" -> "Number of simulated trajectories"|>,
  <|"Property" -> "GammaMeasurement", "Type" -> "Real",
    "Description" -> Row[{"Maximum measurement rate \[Kappa]", Superscript["|\[Beta]|", "2"], " (1/s)"}]|>,
  <|"Property" -> "GammaCI", "Type" -> "Real",
    "Description" -> "Coherent information rate (1/s)"|>,
  <|"Property" -> "GammaBA", "Type" -> "Real",
    "Description" -> "Backaction dephasing rate (1/s)"|>,
  <|"Property" -> "MeasurementEfficiency", "Type" -> "Real",
    "Description" -> "\[Eta] \[Element] (0,1]"|>,
  <|"Property" -> "LOPhase", "Type" -> "Real",
    "Description" -> "Local oscillator phase used"|>,
  <|"Property" -> "Beta", "Type" -> "Complex",
    "Description" -> "Pointer state separation \[Alpha]0 - \[Alpha]1 (Gambetta07 convention)"|>,
  <|"Property" -> "GammaD", "Type" -> "Real",
    "Description" -> "Measurement-induced dephasing rate \[CapitalGamma]m/2 (1/s)"|>,
  <|"Property" -> "GammaPhi", "Type" -> "Real",
    "Description" -> "Pure dephasing rate 1/T2 - \[Gamma]1/2 (1/s)"|>,
  <|"Property" -> "MeasurementTime", "Type" -> "Real",
    "Description" -> "0.851/\[CapitalGamma]CI (seconds)"|>,
  <|"Property" -> "IdealReadoutFidelity", "Type" -> "Real",
    "Description" -> "Erf[\[Sqrt](tRead \[CenterDot] \[CapitalGamma]CI / 2)] — analytic upper bound ignoring T\[DownExclamation] during readout"|>,
  <|"Property" -> "MeasurementDecayRatio", "Type" -> "Real",
    "Description" -> "\[CapitalGamma]CI / \[Gamma]1 — measurement information rate vs T\[DownExclamation] decay rate"|>,
  <|"Property" -> "Populations", "Type" -> "List[List[Real]]",
    "Description" -> "p0(t) = (1+z)/2 per trajectory"|>,
  <|"Property" -> "ZeroCrossings", "Type" -> "List[List[Association]]",
    "Description" -> "Sign changes in z(t) — diffusive SME crossings, not quantum jumps (lazy)"|>,
  <|"Property" -> "Plot", "Type" -> "Graphics",
    "Description" -> "z trajectories + ensemble mean"|>,
  <|"Property" -> "HistogramPlot", "Type" -> "Graphics",
    "Description" -> "Final z distribution histogram"|>,
  <|"Property" -> "BlochPlot", "Type" -> "Graphics3D",
    "Description" -> "3D Bloch sphere trajectory plot"|>,
  <|"Property" -> "DynamicalEquation", "Type" -> "Column",
    "Description" -> "Solved SDE with parameter values and Gambetta07 reference"|>,
  <|"Property" -> "RecordHomodyne", "Type" -> "Boolean",
    "Description" -> "Whether integrated homodyne signal was recorded"|>,
  <|"Property" -> "IntegratedSignal", "Type" -> "List[List[Real]] | None",
    "Description" -> "s(t) = \[Integral]J\:0304(t')dt' per trajectory (None if RecordHomodyne\[Rule]False)"|>
}];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — Summary display                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$trajectoryIcon = Graphics[{
  FaceForm[RGBColor[0.88, 0.90, 0.98]], EdgeForm[None],
  Rectangle[{0, 0}, {1, 1}, RoundingRadius -> 0.08],
  RGBColor[0.3, 0.4, 0.8], AbsoluteThickness[1.5],
  Line[{{0.05, 0.8}, {0.15, 0.85}, {0.25, 0.3}, {0.35, 0.25},
        {0.45, 0.7}, {0.55, 0.75}, {0.65, 0.2}, {0.75, 0.15},
        {0.85, 0.5}, {0.95, 0.8}}],
  RGBColor[0.8, 0.3, 0.3], AbsoluteThickness[1.0],
  Line[{{0.05, 0.5}, {0.15, 0.55}, {0.25, 0.45}, {0.35, 0.4},
        {0.45, 0.5}, {0.55, 0.48}, {0.65, 0.42}, {0.75, 0.45},
        {0.85, 0.52}, {0.95, 0.55}}]
}, ImageSize -> {35, 35}, PlotRange -> {{-0.05, 1.05}, {-0.05, 1.05}},
   Background -> None];

QuantumTrajectory /: MakeBoxes[
    qt : QuantumTrajectory[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[QuantumTrajectory,
    qt, $trajectoryIcon,
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{Row[{Subscript["N", "traj"], ": "}],
        data["NTrajectories"]}],
       BoxForm`SummaryItem[{Row[{Subscript["\[CapitalGamma]", "CI"], "/", Subscript["\[Gamma]", "1"], ": "}],
        If[data["MeasurementDecayRatio"] === Infinity, "\[Infinity]",
           NumberForm[N@data["MeasurementDecayRatio"], 4]]}]},
      {BoxForm`SummaryItem[{"Ideal F: ",
        Row[{NumberForm[N[100 data["IdealReadoutFidelity"]], 4], "%"}]}],
       BoxForm`SummaryItem[{Row[{Subscript["T", "meas"], ": "}],
        iFormatTime[data["MeasurementTime"]]}]}
    },
    (* Collapsed *)
    {
      {BoxForm`SummaryItem[{
        Row[{Subscript["\[CapitalGamma]", "CI"], "/2\[Pi]: "}],
        iFormatFreq[data["GammaCI"] / (2 Pi)]}],
       BoxForm`SummaryItem[{
        Row[{Subscript["\[CapitalGamma]", "BA"], "/2\[Pi]: "}],
        iFormatFreq[data["GammaBA"] / (2 Pi)]}]},
      {BoxForm`SummaryItem[{"\[Eta]: ",
        NumberForm[N@data["MeasurementEfficiency"], 3]}],
       BoxForm`SummaryItem[{
        Row[{Subscript["T", "read"], ": "}],
        iFormatTime[data["ReadoutDuration"]]}]}
    },
    StandardForm
  ];


