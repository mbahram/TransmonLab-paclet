(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`TransmonPhysicsFitImpl` \[LongDash] Physics-parameter fitting engine *)
(* Wraps NMinimize around TransmonPhysics predictor to recover parameters     *)
(* (Omega_max, T1, T2, g, Chi, Kappa, ...) from hardware-measured I/Q data.   *)
(* Pure Mathematica: no QUA, no Python, no hardware dependencies.             *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[TransmonPhysicsFit]


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  TransmonPhysicsFit \[LongDash] Public entry points                                   *)
(*                                                                             *)
(*  Generic signatures operating on pure TransmonLab objects (no QUA heads).   *)
(*  Hardware data `hw` is an Association: <|"I" -> {...}, "Q" -> {...},       *)
(*  "SweepValues" -> {...}|>.                                                  *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

Options[TransmonPhysicsFit] = {
  "FitParameters"   -> {"OmegaMax"},
  "Model"           -> "QubitOnly",
  "InitialGuess"    -> <||>,
  "FixedParameters" -> <||>,
  "Method"          -> "NelderMead",
  "Tolerance"       -> 10^-6,
  "MaxIterations"   -> 200,
  (* Readout calibration (QubitOnly model maps populations \[RightArrow] I/Q) *)
  "ICalibration"    -> <|"Ground" ->  1.0, "Excited" -> -1.0|>,
  "QCalibration"    -> <|"Ground" ->  0.0, "Excited" ->  0.0|>,
  "ShowProgress"    -> True
};

(* Pre-built Timeline entry \[LongDash] `tl["Data"]` exposes the underlying Association
   without coupling to the Timeline head's part-index shape. *)
TransmonPhysicsFit[hw_Association, tl_Timeline, opts : OptionsPattern[]] :=
  iConstructTransmonPhysicsFit[hw, tl["Data"], {opts}, <||>];

(* Build Timeline from TransmonSystem + PulseSequence (no sweep) *)
TransmonPhysicsFit[hw_Association, sys_TransmonSystem, seq_PulseSequence,
                   opts : OptionsPattern[]] :=
  iConstructTransmonPhysicsFit[hw, BuildTimeline[sys, seq]["Data"], {opts},
    iExtractSystemParams[sys]];

(* Build Timeline from TransmonSystem + PulseSequence + Sweep *)
TransmonPhysicsFit[hw_Association, sys_TransmonSystem, seq_PulseSequence,
                   sweep_Sweep, opts : OptionsPattern[]] :=
  iConstructTransmonPhysicsFit[hw, BuildTimeline[sys, seq, sweep]["Data"], {opts},
    iExtractSystemParams[sys]];

(* sys \[RightArrow] TransmonPhysics-compatible Association of base parameters.
   Without this, the predictor falls back to its own defaults for any
   parameter the fitter does not pass, which silently distorts the
   synthetic-data target when sys differs from those defaults. *)
iExtractSystemParams[sys_TransmonSystem] := <|
  "OmegaMax"      -> sys["OmegaMax"],
  "T1"            -> sys["T1"],
  "T2"            -> sys["T2"],
  "g"             -> sys["gRadPerSec"],
  "Chi"           -> sys["ChiRadPerSec"],
  "Kappa"         -> sys["KappaRadPerSec"],
  "EpsilonMax"    -> sys["EpsilonMax"],
  "NMax"          -> sys["NMax"],
  "DetuningQubit" -> 0,
  "Anharmonicity" -> 2 Pi * sys["Anharmonicity"]
|>;


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Construction pipeline                                                     *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

iConstructTransmonPhysicsFit[hw_Association, tlData_Association,
                              optsList_List,
                              sysParams_Association : <||>] := Module[
  {fitParamNames, model, initialGuess, fixedParams, method, tolerance, maxIter,
   iCal, qCal, showProgress, hardwareI, hardwareQ, startTime,
   paramScales, normalizedGuess, fitResult, bestFitNormalized,
   bestFitPhysical, rmsError, residuals, fittedPhys, finalParams,
   effectiveBase},

  startTime = AbsoluteTime[];

  (* OptionValue[fn, optList, "Key"] long form \[LongDash] required when reading options
     from an explicit rule list outside the function-with-OptionsPattern scope. *)
  fitParamNames = OptionValue[TransmonPhysicsFit, optsList, "FitParameters"];
  model         = OptionValue[TransmonPhysicsFit, optsList, "Model"];
  initialGuess  = OptionValue[TransmonPhysicsFit, optsList, "InitialGuess"];
  fixedParams   = OptionValue[TransmonPhysicsFit, optsList, "FixedParameters"];
  method        = OptionValue[TransmonPhysicsFit, optsList, "Method"];
  tolerance     = OptionValue[TransmonPhysicsFit, optsList, "Tolerance"];
  maxIter       = OptionValue[TransmonPhysicsFit, optsList, "MaxIterations"];
  iCal          = OptionValue[TransmonPhysicsFit, optsList, "ICalibration"];
  qCal          = OptionValue[TransmonPhysicsFit, optsList, "QCalibration"];
  showProgress  = TrueQ[OptionValue[TransmonPhysicsFit, optsList, "ShowProgress"]];

  hardwareI = Lookup[hw, "I", {}];
  hardwareQ = Lookup[hw, "Q", {}];

  If[Length[hardwareI] == 0,
    Return[TransmonPhysicsFit[<|
      "BestFit"        -> <||>,
      "RMSError"       -> Infinity,
      "Residuals"      -> {},
      "Converged"      -> False,
      "Iterations"     -> 0,
      "Message"        -> "No hardware data",
      "Model"          -> model,
      "FitParameters"  -> fitParamNames,
      "FixedParameters"-> fixedParams,
      "HardwareData"   -> hw,
      "Timeline"       -> tlData,
      "ExecutionTime"  -> AbsoluteTime[] - startTime
    |>]];
  ];

  (* Parameter scaling: normalize each parameter to O(1) for better optimizer
     conditioning.  Typical values become ~1.  Covers all 4 models. *)
  paramScales = <|
    "OmegaMax"      -> 2 Pi * 30 * 10^6,     (* ~30 MHz Rabi *)
    "T1"            -> 50 * 10^-6,           (* ~50 \[Mu]s *)
    "T2"            -> 30 * 10^-6,           (* ~30 \[Mu]s *)
    "DetuningQubit" -> 2 Pi * 1 * 10^6,      (* ~1 MHz *)
    "g"             -> 2 Pi * 100 * 10^6,    (* ~100 MHz *)
    "Chi"           -> 2 Pi * 2 * 10^6,      (* ~2 MHz *)
    "Kappa"         -> 2 Pi * 1 * 10^6,      (* ~1 MHz *)
    "EpsilonMax"    -> 2 Pi * 5 * 10^6,      (* ~5 MHz *)
    "Anharmonicity" -> 2 Pi * 220 * 10^6     (* ~220 MHz *)
  |>;

  (* Build initial guess in normalized coordinates *)
  normalizedGuess = Table[
    Module[{pName = fitParamNames[[k]], scale, guess},
      scale = Lookup[paramScales, pName, 1.0];
      guess = Lookup[initialGuess, pName, scale];  (* default: normalized 1 *)
      N[guess / scale]
    ],
    {k, Length[fitParamNames]}
  ];

  (* Run optimization. Pass sys-derived parameters as the predictor base so
     non-fit parameters do not silently fall back to TransmonPhysics defaults. *)
  effectiveBase = Join[sysParams, fixedParams];
  fitResult = iRunOptimization[
    fitParamNames, normalizedGuess, paramScales,
    effectiveBase, model, tlData,
    hardwareI, hardwareQ,
    iCal, qCal,
    method, tolerance, maxIter, showProgress
  ];

  (* Denormalize best-fit parameters *)
  bestFitNormalized = fitResult["BestNormalized"];
  bestFitPhysical = Association @ Table[
    fitParamNames[[k]] ->
      bestFitNormalized[[k]] * Lookup[paramScales, fitParamNames[[k]], 1.0],
    {k, Length[fitParamNames]}
  ];

  (* Final forward evaluation with sys base + fixed + best-fit + model/cal.
     "ShowProgress" -> False here because this is a single fast evaluation
     and the user already saw the fitting progress bar above. *)
  finalParams = Join[
    effectiveBase,
    bestFitPhysical,
    <|"Model" -> model,
      "ICalibration" -> iCal, "QCalibration" -> qCal,
      "ShowProgress" -> False|>
  ];
  fittedPhys = TransmonPhysics[tlData, Sequence @@ Normal[finalParams]];

  With[{predI = fittedPhys["PredictedIQ"]["I"],
        predQ = fittedPhys["PredictedIQ"]["Q"]},
    residuals = Sqrt[(hardwareI - predI)^2 + (hardwareQ - predQ)^2];
    rmsError = Sqrt[Mean[(hardwareI - predI)^2 + (hardwareQ - predQ)^2]];
  ];

  TransmonPhysicsFit[<|
    "BestFit"        -> bestFitPhysical,
    "FittedResult"   -> fittedPhys,
    "RMSError"       -> rmsError,
    "Residuals"      -> residuals,
    "Converged"      -> fitResult["Converged"],
    "Iterations"     -> fitResult["Iterations"],
    "FinalObjective" -> fitResult["FinalObjective"],
    "Model"          -> model,
    "FitParameters"  -> fitParamNames,
    "FixedParameters"-> fixedParams,
    "HardwareData"   -> hw,
    "Timeline"       -> tlData,
    "ExecutionTime"  -> AbsoluteTime[] - startTime
  |>]
];


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Optimization engine                                                       *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

iRunOptimization[fitParamNames_List, normalizedGuess_List,
                 paramScales_Association, fixedParams_Association,
                 model_String, tlData_Association,
                 hardwareI_List, hardwareQ_List,
                 iCal_Association, qCal_Association,
                 method_String, tolerance_, maxIter_Integer,
                 showProgress_: True] :=
  Module[{nParams, vars, objectiveFunc, result, bestVals,
          converged, iterations, finalObj,
          evalCount = 0, bestObjective = Infinity,
          runNMinimize},

  nParams = Length[fitParamNames];

  (* Objective: sum of squared I/Q residuals, with a large penalty on
     dimension mismatch to keep the optimizer feasible.
     "ShowProgress" -> False silences the inner NDSolve bar that would
     otherwise flicker for every one of the hundreds of objective evaluations
     NMinimize fires; the fit-level bar lives outside this loop. *)
  objectiveFunc[paramVec_?(VectorQ[#, NumericQ] &)] := Module[
    {physParams, phys, predI, predQ, cost},

    physParams = Join[
      fixedParams,
      Association @ Table[
        fitParamNames[[k]] ->
          paramVec[[k]] * Lookup[paramScales, fitParamNames[[k]], 1.0],
        {k, nParams}
      ],
      <|"Model" -> model,
        "ICalibration" -> iCal, "QCalibration" -> qCal,
        "ShowProgress" -> False|>
    ];

    phys = Block[{$iSkipDispersiveChecks = True},
      TransmonPhysics[tlData, Sequence @@ Normal[physParams]]];
    predI = phys["PredictedIQ"]["I"];
    predQ = phys["PredictedIQ"]["Q"];

    If[Length[predI] != Length[hardwareI],
      evalCount++;
      Return[10.^10];  (* dimension-mismatch penalty *)
    ];

    cost = N[Total[(hardwareI - predI)^2 + (hardwareQ - predQ)^2]];
    evalCount++;
    If[cost < bestObjective, bestObjective = cost];
    cost
  ];

  vars = Table[Symbol["p" <> ToString[k]], {k, nParams}];

  runNMinimize[] := NMinimize[
    {objectiveFunc[vars],
     And @@ Table[vars[[k]] > 0.01, {k, nParams}]},
    Table[{vars[[k]],
           Max[0.1, 0.5 * normalizedGuess[[k]]],
           Max[2.0, 2.0 * normalizedGuess[[k]]]},
          {k, nParams}],
    Method -> method,
    MaxIterations -> maxIter,
    AccuracyGoal -> -Log10[tolerance]
  ];

  (* Text-only progress: NMinimize has no fixed iteration count, so the bar
     is a labeled spinner with live evaluation count + best-objective so far.
     The objective function itself updates evalCount and bestObjective; the
     Progress association uses RuleDelayed so it re-reads those Module
     variables on each refresh. *)
  result = If[showProgress,
    Progress`EvaluateWithProgress[
      runNMinimize[],
      <|
        "Text" :> Row[{"Fitting transmon parameters (eval ", evalCount,
          ", best obj = ",
          If[bestObjective === Infinity, "\[Infinity]",
             NumberForm[bestObjective, 4]],
          ")"}],
        "ElapsedTime" -> Automatic
      |>
    ],
    runNMinimize[]
  ];

  If[ListQ[result] && Length[result] == 2,
    finalObj   = result[[1]];
    bestVals   = Table[vars[[k]], {k, nParams}] /. result[[2]];
    converged  = True;
    iterations = maxIter;   (* NMinimize does not report iteration count *)
    ,
    finalObj   = Infinity;
    bestVals   = normalizedGuess;
    converged  = False;
    iterations = 0;
  ];

  <|
    "BestNormalized" -> bestVals,
    "FinalObjective" -> finalObj,
    "Converged"      -> converged,
    "Iterations"     -> iterations
  |>
];


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Property access                                                           *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

TransmonPhysicsFit[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[Keys[data],
    {"Properties", "PropertyGuide", "Plot"}];

TransmonPhysicsFit[data_Association]["PropertyGuide"] :=
  Dataset[iPropertyGuideTransmonPhysicsFit[]];

TransmonPhysicsFit[data_Association][key_String] :=
  Switch[key,
    "Plot",
      iAutoPlotFit[data],
    _,
      If[KeyExistsQ[data, key], data[key], Missing["KeyAbsent", key]]
  ];


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Fit plot: hardware data + fitted prediction overlay                       *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

iAutoPlotFit[data_Association] := Module[
  {hw, fittedPhys, hwI, hwQ, hwMag, predMag, sweepValues,
   hwData, predData, bestFit, rms},

  hw = Lookup[data, "HardwareData", <||>];
  fittedPhys = Lookup[data, "FittedResult", None];

  If[fittedPhys === None || !AssociationQ[hw],
    Return[Graphics[Text["No fit data"], ImageSize -> {400, 300}]];
  ];

  hwI = Lookup[hw, "I", {}];
  hwQ = Lookup[hw, "Q", {}];
  hwMag = If[Length[hwI] > 0 && Length[hwQ] > 0,
    Sqrt[hwI^2 + hwQ^2], {}];
  predMag = fittedPhys["Magnitude"];
  sweepValues = Lookup[hw, "SweepValues", Range[Length[hwMag]]];
  bestFit = Lookup[data, "BestFit", <||>];
  rms = Lookup[data, "RMSError", 0.];

  hwData = If[Length[sweepValues] == Length[hwMag],
    Transpose[{sweepValues, hwMag}], hwMag];
  predData = If[Length[sweepValues] == Length[predMag],
    Transpose[{sweepValues, predMag}], predMag];

  ListLinePlot[{hwData, predData},
    PlotLabel -> Column[{
      "Physics Fit",
      Style[StringJoin[
        KeyValueMap[#1 <> "=" <> ToString[NumberForm[#2, 4]] <> "  " &, bestFit]
      ], FontSize -> 9, Gray],
      Style["RMS = " <> ToString[NumberForm[rms, 4]], FontSize -> 9, Gray]
    }, Alignment -> Center],
    AxesLabel -> {"Sweep", "Magnitude"},
    PlotLegends -> {"Hardware", "Fit"},
    PlotStyle -> {
      Automatic,
      Dashed
    },
    PlotRange -> All,
    Joined -> True,
    PlotMarkers -> {Automatic, None},
    GridLines -> Automatic
  ]
];


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  Property guide                                                            *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

iPropertyGuideTransmonPhysicsFit[] := {
  <|"Property" -> "BestFit", "Type" -> "Association",
    "Description" -> "Fitted parameter values in physical units"|>,
  <|"Property" -> "FittedResult", "Type" -> "TransmonPhysics",
    "Description" -> "TransmonPhysics object run with the best-fit + fixed parameters"|>,
  <|"Property" -> "RMSError", "Type" -> "Real",
    "Description" -> "Root-mean-square residual of the |I,Q| fit"|>,
  <|"Property" -> "Residuals", "Type" -> "List[Real]",
    "Description" -> "Per-sweep-point residuals \[Sqrt]((I_hw - I_pred)\[CupCap] + (Q_hw - Q_pred)\[CupCap])"|>,
  <|"Property" -> "Converged", "Type" -> "Boolean",
    "Description" -> "Whether NMinimize reported a solution"|>,
  <|"Property" -> "Iterations", "Type" -> "Integer",
    "Description" -> "MaxIterations value used (NMinimize does not report actual count)"|>,
  <|"Property" -> "FinalObjective", "Type" -> "Real",
    "Description" -> "Final value of the sum-of-squares cost"|>,
  <|"Property" -> "Model", "Type" -> "String",
    "Description" -> "Physics model used (\"QubitOnly\", \"Dispersive\", \"JaynesCummings\", \"Duffing\")"|>,
  <|"Property" -> "FitParameters", "Type" -> "List[String]",
    "Description" -> "Parameter names that were optimized"|>,
  <|"Property" -> "FixedParameters", "Type" -> "Association",
    "Description" -> "Parameters held constant during fitting"|>,
  <|"Property" -> "HardwareData", "Type" -> "Association",
    "Description" -> "Input {I, Q, SweepValues} observed data"|>,
  <|"Property" -> "Timeline", "Type" -> "Association",
    "Description" -> "Timeline data consumed by the TransmonPhysics predictor"|>,
  <|"Property" -> "ExecutionTime", "Type" -> "Real",
    "Description" -> "Total wall-clock seconds for the fit"|>,
  <|"Property" -> "Plot", "Type" -> "Graphics",
    "Description" -> "Computed: hardware |I,Q| vs fitted prediction overlay"|>,
  <|"Property" -> "Properties", "Type" -> "List[String]",
    "Description" -> "All available property names"|>,
  <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
    "Description" -> "This guide"|>
};


(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)
(*  MakeBoxes \[LongDash] Summary display                                               *)
(* \:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550\:2550 *)

(* Icon: rose-gold needle + target \[LongDash] parameter fitting *)
$transmonPhysicsFitIcon = Graphics[{
  FaceForm[RGBColor[0.98, 0.92, 0.94]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Concentric target circles *)
  RGBColor[0.85, 0.35, 0.50], AbsoluteThickness[1.0],
  Circle[{0.50, 0.50}, 0.35],
  Circle[{0.50, 0.50}, 0.22],
  Circle[{0.50, 0.50}, 0.10],
  (* Bullseye *)
  RGBColor[0.95, 0.65, 0.12], Disk[{0.50, 0.50}, 0.04],
  (* Hardware data points \[LongDash] blue dots scattered near the target *)
  RGBColor[0.30, 0.55, 0.90],
  Disk[{0.38, 0.48}, 0.025],
  Disk[{0.56, 0.58}, 0.025],
  Disk[{0.48, 0.38}, 0.025],
  Disk[{0.62, 0.42}, 0.025]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

TransmonPhysicsFit /: MakeBoxes[
    obj : TransmonPhysicsFit[data_Association], StandardForm] :=
  Module[{bestFit, rmsError, converged, model, fitParams,
          execTime, iterations, convergedDisplay,
          visibleFields, hiddenFields},

    bestFit    = Lookup[data, "BestFit", <||>];
    rmsError   = Lookup[data, "RMSError", Infinity];
    converged  = Lookup[data, "Converged", False];
    model      = Lookup[data, "Model", "?"];
    fitParams  = Lookup[data, "FitParameters", {}];
    execTime   = Lookup[data, "ExecutionTime", 0];
    iterations = Lookup[data, "Iterations", 0];

    convergedDisplay = If[converged,
      Row[{Style["\[Checkmark]", Darker[Green]], " Converged"}],
      Row[{Style["\[Cross]", Red], " Not converged"}]
    ];

    visibleFields = {
      {BoxForm`SummaryItem[{"Model: ", model}],
       BoxForm`SummaryItem[{"Status: ", convergedDisplay}]},
      {BoxForm`SummaryItem[{"RMS error: ",
         iFormatScientific[rmsError, 3]}]}
    };

    visibleFields = Join[visibleFields,
      Table[
        {BoxForm`SummaryItem[{pName <> ": ",
           With[{val = Lookup[bestFit, pName, 0]},
             Which[
               StringContainsQ[pName, "Omega" | "g" | "Chi" | "Kappa" | "Epsilon"],
                 iFormatFreq[val / (2 Pi)],
               StringContainsQ[pName, "T1" | "T2"],
                 iFormatTime[val],
               True,
                 NumberForm[N@val, 4]
             ]
           ]}]},
        {pName, fitParams}
      ]
    ];

    hiddenFields = {
      {BoxForm`SummaryItem[{"Fit parameters: ",
         StringRiffle[fitParams, ", "]}]},
      {BoxForm`SummaryItem[{"Iterations: ", iterations}],
       BoxForm`SummaryItem[{"Time: ", iFormatTime[execTime]}]}
    };

    BoxForm`ArrangeSummaryBox[TransmonPhysicsFit,
      obj, $transmonPhysicsFitIcon,
      visibleFields, hiddenFields, StandardForm
    ]
  ];


