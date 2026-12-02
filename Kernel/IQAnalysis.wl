(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`IQAnalysisImpl` — Inverse pipeline: raw IQ shots → state tomography *)
(* Given single-shot IQ data from dispersive readout in X, Y, Z measurement bases, *)
(* extracts: blob parameters, readout characterization, assignment errors,          *)
(* Pauli expectations, Bloch vector, density matrix (linear + MLE), error bars.     *)
(* No external calibration runs needed — self-calibrates from blob geometry.         *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[IQAnalysis]
PackageExport[IQSyntheticData]
PackageExport[IQBlochSpherePlot]
PackageExport[IQBlochVectorAround]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Messages                                                                  *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

IQAnalysis::undefprop = "property `` is undefined for this analysis";

IQAnalysis::failprop = "property `` failed with ``";

IQSyntheticData::undefprop = "property `` is undefined for this synthetic dataset";

IQSyntheticData::failprop = "property `` failed with ``";

IQAnalysis::baddata =
  "Input must be an Association with keys from {\"x\", \"y\", \"z\"}, each mapping to <|\"i\" -> {list}, \"q\" -> {list}|>, or a Tabular with ExtendedKey[basis, \"i\"|\"q\"] columns.";

IQAnalysis::unequalshots =
  "Basis \"`1`\" has unequal I (`2`) and Q (`3`) shot counts.";

IQAnalysis::fewshots =
  "Basis \"`1`\" has only `2` shots. At least 50 are recommended for reliable blob fitting.";

IQAnalysis::nonphysical =
  "Linear inversion Bloch vector has |R| = `1` > 1. The state is unphysical; MLE result should be preferred.";

IQAnalysis::blobdrift =
  "Blob centroid separation varies by `1`% across measurement bases. This may indicate readout drift or poor calibration.";

IQAnalysis::emnoconverge =
  "EM algorithm did not converge for basis \"`1`\" after `2` iterations. Results may be unreliable.";

IQAnalysis::badcaldata =
  "CalibrationData must contain both \"ground\" and \"excited\" keys, each with \"i\" and \"q\" lists.";

IQAnalysis::nocaldatasign =
  "SignConvention \"Calibration\" requires CalibrationData option. Falling back to \"Majority\".";

IQAnalysis::lowsep =
  "Blob separation is only `1`\[Times] the noise width. EM may have split a single blob into sub-clusters.";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Constructor                                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

Options[IQAnalysis] = {
  "SignConvention"   -> "Majority",
  "TargetState"      -> None,
  "CalibrationData"  -> None,
  "DecodingMethod"   -> "Hard"
};

(* IQSyntheticData form: unwrap and forward *)
IQAnalysis[syn_IQSyntheticData, opts : OptionsPattern[]] :=
  With[{args = syn["ForIQAnalysis"]},
    IQAnalysis[First[args], opts, Sequence @@ Rest[args]]
  ];

(* Multi-basis form: <|"x" -> ..., "y" -> ..., "z" -> ...|> *)
IQAnalysis[data_Association, opts : OptionsPattern[]] :=
  iConstructIQAnalysis[data, {opts}] /;
    AnyTrue[Keys[data], MemberQ[{"x", "y", "z"}, #] &];

(* Fallback: Association with no valid basis keys and not a result Association → error *)
IQAnalysis[data_Association, opts : OptionsPattern[]] :=
  (Message[IQAnalysis::baddata]; $Failed) /;
    !AnyTrue[Keys[data], MemberQ[{"x", "y", "z"}, #] &] &&
    !KeyExistsQ[data, "Bases"];

(* Single-basis convenience: just Z *)
IQAnalysis[shots_Association, basis_String, opts : OptionsPattern[]] :=
  iConstructIQAnalysis[<|basis -> shots|>, {opts}] /; MemberQ[{"x", "y", "z"}, basis];

(* Tabular input form: columns are ExtendedKey[basis, "i"|"q"] (WL 14+) *)
IQAnalysis[tab_Tabular, opts : OptionsPattern[]] :=
  With[{converted = iTabularToIQData[tab]},
    If[converted === $Failed, $Failed,
      iConstructIQAnalysis[converted, {opts}]]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Tabular \[Rule] Association conversion (WL 14+)                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iTabularToIQData[tab_Tabular] := Module[
  {colKeys, validBases = {"x", "y", "z"}, bases},

  colKeys = tab["ColumnKeys"];

  bases = DeleteDuplicates[
    Cases[colKeys, ExtendedKey[b_String, "i" | "q"] /; MemberQ[validBases, b] :> b]
  ];

  If[bases === {},
    Message[IQAnalysis::baddata]; Return[$Failed]
  ];

  AssociationMap[
    <|"i" -> Normal[tab[All, ExtendedKey[#, "i"]]],
      "q" -> Normal[tab[All, ExtendedKey[#, "q"]]]|> &,
    bases]
];

(* Tabular \[Rule] Association conversion for CalibrationData (WL 14+) *)
iTabularToCalData[tab_Tabular] := <|
  "ground"  -> <|"i" -> Normal[tab[All, ExtendedKey["ground", "i"]]],
                 "q" -> Normal[tab[All, ExtendedKey["ground", "q"]]]|>,
  "excited" -> <|"i" -> Normal[tab[All, ExtendedKey["excited", "i"]]],
                 "q" -> Normal[tab[All, ExtendedKey["excited", "q"]]]|>
|>;


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Input validation                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iValidateIQInput[data_Association] :=
  With[{validBases = {"x", "y", "z"}, bases = Keys[data]},
    If[!AllTrue[bases, MemberQ[validBases, #] &],
      Message[IQAnalysis::baddata]; Return[False, With]
    ];
    (* Enclose/Confirm: ConfirmAssert short-circuits on violation, Enclose
       returns Failure[]; we map back to True/False at the boundary to
       preserve the caller's boolean contract. *)
    !FailureQ @ Enclose[
      Scan[Function[b,
        With[{basisData = data[b]},
          ConfirmAssert[
            AssociationQ[basisData] && KeyExistsQ[basisData, "i"] && KeyExistsQ[basisData, "q"],
            Message[IQAnalysis::baddata]];
          ConfirmAssert[
            Length[basisData["i"]] === Length[basisData["q"]],
            Message[IQAnalysis::unequalshots, b,
              Length[basisData["i"]], Length[basisData["q"]]]];
          If[Length[basisData["i"]] < 50,
            Message[IQAnalysis::fewshots, b, Length[basisData["i"]]]]
        ]], bases];
      True
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 1: Gaussian Mixture Fitting (EM algorithm, 2 components, 2D)       *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Vectorized multivariate normal PDF for 2D — operates on all n points at once *)
iMVNPDFBatch[points_, mu_, sigma_] := Module[{d, det, inv, mahal},
  d = Transpose[Transpose[points] - mu];
  det = sigma[[1, 1]] sigma[[2, 2]] - sigma[[1, 2]] sigma[[2, 1]];
  (* Clamp det: if non-positive-definite, use floor instead of Abs.
     Abs[det] would produce large spurious PDF values when det < 0;
     Max[det, floor] gives small but well-defined PDFs, letting the
     EM naturally move away from the degenerate region. *)
  det = Max[det, 1.0*^-30];
  inv = {{sigma[[2, 2]], -sigma[[1, 2]]}, {-sigma[[2, 1]], sigma[[1, 1]]}} / det;
  mahal = Total[d . inv * d, {2}];  (* row-wise quadratic form *)
  Exp[-0.5 mahal] / (2.0 Pi Sqrt[det])
];

(* EM algorithm for 2-component 2D Gaussian mixture *)
iEMGaussianMixture2D[points_?(MatrixQ[#, NumericQ] &), maxIter_Integer: 200, tol_Real: 1.0*^-8] :=
  Module[
    {n, mu, sigma, weights, resp, respSum, nk, diff, logLik, prevLogLik,
     idx0, idx1, dists, converged = False, iter},

    n = Length[points];

    (* Guard: fitting 10 parameters from < 10 points is meaningless.
       Return a degenerate fit that triggers cross-calibration downstream. *)
    If[n < 10,
      Return[<|
        "Mu" -> {Mean[points], Mean[points]},
        "Sigma" -> {DiagonalMatrix[Variance[points] + 0.01],
                    DiagonalMatrix[Variance[points] + 0.01]},
        "Weights" -> {0.5, 0.5},
        "LogLikelihood" -> -Infinity,
        "Converged" -> False,
        "Iterations" -> 0
      |>]
    ];

    (* Initialize: pick two points far apart (k-means++ style) *)
    idx0 = 1;
    dists = Total[Transpose[(Transpose[points] - points[[idx0]])]^2, {2}];
    idx1 = Ordering[dists, -1][[1]];

    mu = {N[points[[idx0]]], N[points[[idx1]]]};
    sigma = {
      DiagonalMatrix[Variance[points] + 1.0*^-12],
      DiagonalMatrix[Variance[points] + 1.0*^-12]
    };
    weights = {0.5, 0.5};

    prevLogLik = -Infinity;

    Do[
      (* E-step: vectorized responsibilities — no per-point loop *)
      resp = Transpose[{
        weights[[1]] * iMVNPDFBatch[points, mu[[1]], sigma[[1]]],
        weights[[2]] * iMVNPDFBatch[points, mu[[2]], sigma[[2]]]
      }];
      respSum = Total[resp, {2}] + 1.0*^-30;
      (* Log-likelihood from unnormalized responsibilities — no redundant PDF computation *)
      logLik = Total[Log[respSum]];
      resp = resp / respSum;

      (* M-step *)
      nk = Total[resp]; (* {n0, n1} *)

      {mu, sigma, weights} = Transpose @ Table[
        Module[{muK, diffK, sigmaK},
          muK = Total[resp[[All, k]] * points] / (nk[[k]] + 1.0*^-30);
          diffK = Transpose[Transpose[points] - muK];
          sigmaK = Transpose[resp[[All, k]] * diffK] . diffK / (nk[[k]] + 1.0*^-30)
                   + DiagonalMatrix[{1.0*^-14, 1.0*^-14}];
          {muK, sigmaK, nk[[k]] / n}
        ], {k, 2}
      ];

      If[Abs[logLik - prevLogLik] < tol,
        converged = True; iter = it; Break[]
      ];
      prevLogLik = logLik;
      iter = it;,
      {it, maxIter}
    ];

    <|
      "Mu" -> mu,              (* {mu0, mu1} each a 2-vector *)
      "Sigma" -> sigma,        (* {sigma0, sigma1} each 2x2 *)
      "Weights" -> weights,    (* {w0, w1} *)
      "LogLikelihood" -> logLik,
      "Converged" -> converged,
      "Iterations" -> iter
    |>
  ];


(* Cross-calibrate: given points + reference centroids, do hard assignment *)
(* Returns a blob fit Association compatible with iReadoutCharacterization   *)
(*                                                                           *)
(* Called only when EM produced a degenerate fit (single-blob data).          *)
(* Hard-assigns each shot to the nearest reference centroid.                  *)
(* For the minority cluster, Gaussian tail points that leak past the         *)
(* midpoint are NOT representative of the absent blob — their mean is        *)
(* typically ~0.5σ past the midpoint, nowhere near the physical centroid.    *)
(* We use the reference centroid unless the cluster has genuine population    *)
(* (>5% of total shots), which indicates a real mixture rather than tail     *)
(* leakage.                                                                  *)
iCrossCalibrateBlobFit[points_?(MatrixQ[#, NumericQ] &), refMu_List, refSigma_List] :=
  Module[{n, d0, d1, labels, idx0, idx1, pts0, pts1, w0, w1, mu0, mu1, s0, s1, minCount},
    n = Length[points];

    (* Minimum cluster size to trust computed statistics over reference.
       With sigma/D ~ 0.2, the Gaussian tail past the midpoint (~2.5σ)
       contributes ~0.6% of shots, so 5% safely excludes tail leakage. *)
    minCount = Max[Ceiling[0.05 * n], 10];

    (* Hard assignment: each point to the closest reference centroid *)
    d0 = Total[(points - Developer`ToPackedArray[ConstantArray[refMu[[1]], n]])^2, {2}];
    d1 = Total[(points - Developer`ToPackedArray[ConstantArray[refMu[[2]], n]])^2, {2}];
    labels = Boole[Thread[d0 > d1]];  (* 0 where d0 <= d1, 1 where d0 > d1 *)

    idx0 = Flatten[Position[labels, 0]];
    idx1 = Flatten[Position[labels, 1]];

    pts0 = If[Length[idx0] > 1, points[[idx0]], {}];
    pts1 = If[Length[idx1] > 1, points[[idx1]], {}];

    (* Centroids: use reference if cluster has < 5% of shots (tail leakage) *)
    mu0 = If[Length[pts0] >= minCount, Mean[pts0], refMu[[1]]];
    mu1 = If[Length[pts1] >= minCount, Mean[pts1], refMu[[2]]];

    (* Covariances: use reference if cluster is too small *)
    s0 = If[Length[pts0] >= minCount,
      Covariance[pts0] + DiagonalMatrix[{1.0*^-14, 1.0*^-14}],
      refSigma[[1]]
    ];
    s1 = If[Length[pts1] >= minCount,
      Covariance[pts1] + DiagonalMatrix[{1.0*^-14, 1.0*^-14}],
      refSigma[[2]]
    ];

    w0 = Length[idx0] / N[n];
    w1 = Length[idx1] / N[n];

    <|
      "Mu" -> {mu0, mu1},
      "Sigma" -> {s0, s1},
      "Weights" -> {w0, w1},
      "LogLikelihood" -> 0.0,
      "Converged" -> True,
      "Iterations" -> 0,
      "CrossCalibrated" -> True
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Empirical Calibration from Known-State Data                               *)
(*                                                                             *)
(*  Given calibration shots from known preparations (|0> and |1>), classify   *)
(*  using the same optimal axis/threshold from blob fitting, then extract     *)
(*  the empirical confusion matrix per basis. This captures T1 decay during   *)
(*  readout, gate errors, and asymmetric detector response — effects the      *)
(*  blob-Gaussian model cannot see.                                            *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iValidateCalibrationData[calData_] :=
  AssociationQ[calData] &&
  KeyExistsQ[calData, "ground"] && KeyExistsQ[calData, "excited"] &&
  AssociationQ[calData["ground"]] && AssociationQ[calData["excited"]] &&
  KeyExistsQ[calData["ground"], "i"] && KeyExistsQ[calData["ground"], "q"] &&
  KeyExistsQ[calData["excited"], "i"] && KeyExistsQ[calData["excited"], "q"] &&
  Length[calData["ground"]["i"]] > 0 && Length[calData["excited"]["i"]] > 0;

iCalibrateFromData[calData_Association, readoutParams_Association, bases_List] :=
  Module[{groundI, groundQ, excitedI, excitedQ,
          groundProj, excitedProj,
          axis, p0, threshold},

    groundI = N[calData["ground"]["i"]];
    groundQ = N[calData["ground"]["q"]];
    excitedI = N[calData["excited"]["i"]];
    excitedQ = N[calData["excited"]["q"]];

    (* Use the first basis's readout parameters for classification.
       All bases share the same physical readout; the optimal axis
       from the reference basis is the best discriminator. *)
    AssociationMap[
      Function[b,
        axis = readoutParams[b]["OptimalAxis"];
        p0 = readoutParams[b]["Projection0"];
        threshold = iComputeAssignmentErrors[readoutParams[b]]["Threshold"];

        groundProj = groundI * axis[[1]] + groundQ * axis[[2]];
        excitedProj = excitedI * axis[[1]] + excitedQ * axis[[2]];

        Module[{gLabels, eLabels, nGround, nExcited, eps0, eps1, fid},
          (* Classify: same logic as iClassifyShots *)
          gLabels = If[p0 < threshold,
            UnitStep[groundProj - threshold],
            1 - UnitStep[groundProj - threshold]];
          eLabels = If[p0 < threshold,
            UnitStep[excitedProj - threshold],
            1 - UnitStep[excitedProj - threshold]];

          nGround = Length[groundI];
          nExcited = Length[excitedI];

          (* eps0 = P(classify "1" | prepared ground) *)
          eps0 = N[Total[gLabels]] / nGround;
          (* eps1 = P(classify "0" | prepared excited) *)
          eps1 = N[nExcited - Total[eLabels]] / nExcited;

          fid = 1.0 - (eps0 + eps1) / 2.0;

          <|
            "Threshold" -> threshold,
            "Eps0" -> eps0,
            "Eps1" -> eps1,
            "AssignmentMatrix" -> {{1.0 - eps0, eps1}, {eps0, 1.0 - eps1}},
            "AssignmentMatrixInverse" -> Inverse[{{1.0 - eps0, eps1}, {eps0, 1.0 - eps1}}],
            "AssignmentFidelity" -> fid,
            "Source" -> "Calibration"
          |>
        ]
      ],
      bases
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 2: Readout Characterization                                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Compute readout parameters from blob fit *)
iReadoutCharacterization[blobFit_Association] := Module[
  {mu0, mu1, sigma0, sigma1, sepVec, sepNorm, axis, readoutAngle,
   proj0, proj1, sigma0Proj, sigma1Proj, snr, pooledSigma, mahal},

  {mu0, mu1} = blobFit["Mu"];
  {sigma0, sigma1} = blobFit["Sigma"];

  (* Separation vector and optimal axis *)
  sepVec = mu1 - mu0;
  sepNorm = Norm[sepVec];
  axis = If[sepNorm > 1.0*^-20, sepVec / sepNorm, {1.0, 0.0}];
  readoutAngle = ArcTan[sepVec[[1]], sepVec[[2]]];

  (* Project blob parameters onto separation axis *)
  proj0 = mu0 . axis;
  proj1 = mu1 . axis;
  sigma0Proj = Sqrt[Abs[axis . sigma0 . axis]];
  sigma1Proj = Sqrt[Abs[axis . sigma1 . axis]];

  (* SNR *)
  snr = Abs[proj1 - proj0] / Sqrt[(sigma0Proj^2 + sigma1Proj^2) / 2.0 + 1.0*^-30];

  (* Mahalanobis distance *)
  pooledSigma = (sigma0 + sigma1) / 2.0;
  mahal = With[{d = mu1 - mu0},
    Sqrt[Abs[d . Inverse[pooledSigma + DiagonalMatrix[{1.0*^-14, 1.0*^-14}]] . d]]
  ];

  <|
    "SeparationVector" -> sepVec,
    "SeparationNorm" -> sepNorm,
    "OptimalAxis" -> axis,
    "ReadoutAngle" -> readoutAngle,
    "Projection0" -> proj0,
    "Projection1" -> proj1,
    "Sigma0Projected" -> sigma0Proj,
    "Sigma1Projected" -> sigma1Proj,
    "SNR" -> snr,
    "MahalanobisDistance" -> mahal
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 3: Assignment Errors (self-calibration from blob overlap)           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iComputeAssignmentErrors[readoutParams_Association] := Module[
  {p0, p1, s0, s1, threshold, eps0, eps1, assignmentFidelity},

  p0 = readoutParams["Projection0"];
  p1 = readoutParams["Projection1"];
  s0 = readoutParams["Sigma0Projected"];
  s1 = readoutParams["Sigma1Projected"];

  (* Optimal threshold: where the two Gaussians cross *)
  (* For Gaussians with different sigmas, solve:
     (x - p0)^2 / (2 s0^2) - log(s1) = (x - p1)^2 / (2 s1^2) - log(s0)
     For simplicity, use the midpoint weighted by inverse variances *)
  threshold = If[Abs[s0 - s1] < 1.0*^-20,
    (p0 + p1) / 2.0,
    (* Weighted midpoint *)
    (p0 * s1^2 + p1 * s0^2) / (s0^2 + s1^2)
  ];

  (* Assignment errors from Gaussian tail integrals *)
  (* eps0 = P(classify as "1" | true state is "0") *)
  (* eps1 = P(classify as "0" | true state is "1") *)
  {eps0, eps1} = If[p0 < p1,
    (* Normal ordering: blob 0 is to the left *)
    {0.5 Erfc[(threshold - p0) / (s0 Sqrt[2.0] + 1.0*^-30)],
     0.5 Erfc[(p1 - threshold) / (s1 Sqrt[2.0] + 1.0*^-30)]},
    (* Reversed ordering *)
    {0.5 Erfc[(p0 - threshold) / (s0 Sqrt[2.0] + 1.0*^-30)],
     0.5 Erfc[(threshold - p1) / (s1 Sqrt[2.0] + 1.0*^-30)]}];

  assignmentFidelity = 1.0 - (eps0 + eps1) / 2.0;

  <|
    "Threshold" -> threshold,
    "Eps0" -> eps0,   (* P(classify 1 | true 0) *)
    "Eps1" -> eps1,   (* P(classify 0 | true 1) *)
    "AssignmentMatrix" -> {{1.0 - eps0, eps1}, {eps0, 1.0 - eps1}},
    "AssignmentMatrixInverse" -> Inverse[{{1.0 - eps0, eps1}, {eps0, 1.0 - eps1}}],
    "AssignmentFidelity" -> assignmentFidelity
  |>
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 4: Single-Shot Classification                                       *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Classify each shot as 0 or 1 by projecting onto optimal axis *)
iClassifyShots[iData_List, qData_List, axis_List, threshold_?NumericQ, p0_?NumericQ] :=
  Module[{projections, labels},
    projections = iData * axis[[1]] + qData * axis[[2]];
    labels = If[p0 < threshold,
      (* Blob 0 is below threshold *)
      UnitStep[projections - threshold],  (* 0 below, 1 above *)
      (* Blob 0 is above threshold *)
      1 - UnitStep[projections - threshold]
    ];
    <|
      "Projections" -> projections,
      "Labels" -> labels,
      "N0" -> Length[labels] - Total[labels],
      "N1" -> Total[labels]
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layers 5-6: Populations, Expectations, Linear Inversion                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Compute raw and corrected populations for one basis *)
iComputePopulationsOneBasis[classification_Association, assignmentParams_Association] :=
  Module[{n, n0, n1, p0Raw, p1Raw, pCorrected, p0Corr, p1Corr},
    n0 = classification["N0"];
    n1 = classification["N1"];
    n = n0 + n1;
    p0Raw = N[n0] / n;
    p1Raw = N[n1] / n;

    (* Apply readout correction: P_true = M^-1 . P_raw *)
    pCorrected = assignmentParams["AssignmentMatrixInverse"] . {p0Raw, p1Raw};
    (* Clip to [0, 1] *)
    p0Corr = Clip[pCorrected[[1]], {0.0, 1.0}];
    p1Corr = Clip[pCorrected[[2]], {0.0, 1.0}];
    (* Renormalize *)
    With[{s = p0Corr + p1Corr},
      If[s > 0,
        p0Corr = p0Corr / s; p1Corr = p1Corr / s;
      ]
    ];

    <|
      "P0Raw" -> p0Raw, "P1Raw" -> p1Raw,
      "P0Corrected" -> p0Corr, "P1Corrected" -> p1Corr,
      "SigmaRaw" -> p0Raw - p1Raw,
      "SigmaCorrected" -> p0Corr - p1Corr
    |>
  ];

(* Linear inversion: Bloch vector and density matrix *)
iLinearInversion[sigmaX_?NumericQ, sigmaY_?NumericQ, sigmaZ_?NumericQ] :=
  Module[{r, bloch, rho, physical},
    bloch = {sigmaX, sigmaY, sigmaZ};
    r = Norm[bloch];
    physical = (r <= 1.0 + 0.01);  (* small tolerance for shot noise *)

    rho = {
      {(1.0 + sigmaZ) / 2.0, (sigmaX - I sigmaY) / 2.0},
      {(sigmaX + I sigmaY) / 2.0, (1.0 - sigmaZ) / 2.0}
    };

    <|
      "BlochVector" -> bloch,
      "BlochVectorMagnitude" -> r,
      "DensityMatrix" -> rho,
      "Physical" -> physical
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Soft Decoding (Continuous IQ Likelihood)                                  *)
(*                                                                             *)
(*  Instead of hard-classifying each shot as 0 or 1, compute soft posterior   *)
(*  probabilities gamma_k(i) = p(state=k|IQ_i) from the Gaussian mixture.    *)
(*  The fractional "soft counts" are sufficient statistics for the multinomial *)
(*  likelihood and preserve continuous IQ information, especially at low SNR. *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Compute per-shot soft posteriors from blob fit *)
iSoftPosteriors[iData_List, qData_List, blobFit_Association] :=
  Module[{points, pdf0, pdf1, gamma0, gamma1, denom},
    points = Transpose[{N[iData], N[qData]}];
    pdf0 = blobFit["Weights"][[1]] * iMVNPDFBatch[points, blobFit["Mu"][[1]], blobFit["Sigma"][[1]]];
    pdf1 = blobFit["Weights"][[2]] * iMVNPDFBatch[points, blobFit["Mu"][[2]], blobFit["Sigma"][[2]]];
    denom = pdf0 + pdf1 + 1.0*^-30;
    gamma0 = pdf0 / denom;
    gamma1 = pdf1 / denom;
    <|
      "Gamma0" -> gamma0,
      "Gamma1" -> gamma1,
      "SoftN0" -> Total[gamma0],
      "SoftN1" -> Total[gamma1],
      (* Also provide hard-equivalent counts for display *)
      "N0" -> Round[Total[gamma0]],
      "N1" -> Round[Total[gamma1]]
    |>
  ];

(* Compute corrected populations from soft counts *)
iSoftPopulationsOneBasis[softCounts_Association, assignmentParams_Association] :=
  Module[{n, softN0, softN1, p0Raw, p1Raw, pCorrected, p0Corr, p1Corr},
    softN0 = softCounts["SoftN0"];
    softN1 = softCounts["SoftN1"];
    n = softN0 + softN1;
    p0Raw = softN0 / n;
    p1Raw = softN1 / n;

    (* Apply readout correction: P_true = M^-1 . P_raw *)
    pCorrected = assignmentParams["AssignmentMatrixInverse"] . {p0Raw, p1Raw};
    p0Corr = Clip[pCorrected[[1]], {0.0, 1.0}];
    p1Corr = Clip[pCorrected[[2]], {0.0, 1.0}];
    With[{s = p0Corr + p1Corr},
      If[s > 0, p0Corr = p0Corr / s; p1Corr = p1Corr / s]
    ];

    <|
      "P0Raw" -> p0Raw, "P1Raw" -> p1Raw,
      "P0Corrected" -> p0Corr, "P1Corrected" -> p1Corr,
      "SigmaRaw" -> p0Raw - p1Raw,
      "SigmaCorrected" -> p0Corr - p1Corr
    |>
  ];

(* Neg log-likelihood using soft (fractional) counts *)
iSoftNegLogLikelihood[t1_, t2_, t3_, t4_,
    softCounts_Association, assignmentPerBasis_Association] :=
  With[{rho = iCholeskyToRho[t1, t2, t3, t4]},
    -Total @ KeyValueMap[
      Function[{b, counts},
        With[{povm = iPOVMElements[b,
                assignmentPerBasis[b]["Eps0"], assignmentPerBasis[b]["Eps1"]]},
          Module[{p0, p1},
            p0 = Clip[Re[Tr[povm[[1]] . rho]], {1.0*^-12, 1.0 - 1.0*^-12}];
            p1 = Clip[Re[Tr[povm[[2]] . rho]], {1.0*^-12, 1.0 - 1.0*^-12}];
            counts["SoftN0"] Log[p0] + counts["SoftN1"] Log[p1]]]],
      softCounts]
  ];

(* MLE tomography with soft counts *)
iSoftMLETomography[softCounts_Association, assignmentPerBasis_Association, linearRho_] :=
  Module[
    {t1Init, t2Init, t3Init, t4Init, nllFunc, result, bestResult,
     bestNLL = Infinity, rhoMLE, tOpt, nRestarts = 2, converged},

    With[{a = Re[linearRho[[1, 1]]], b = Re[linearRho[[2, 2]]],
          cR = Re[linearRho[[2, 1]]], cI = Im[linearRho[[2, 1]]]},
      t1Init = Sqrt[Clip[a, {0.01, 0.99}]];
      t2Init = Sqrt[Clip[b - (cR^2 + cI^2) / Clip[a, {0.01, 1.0}], {0.01, 0.99}]];
      t3Init = Clip[cR / Clip[t1Init, {0.01, 1.0}], {-1.0, 1.0}];
      t4Init = Clip[cI / Clip[t1Init, {0.01, 1.0}], {-1.0, 1.0}];
    ];

    nllFunc[t1_?NumericQ, t2_?NumericQ, t3_?NumericQ, t4_?NumericQ] :=
      iSoftNegLogLikelihood[Abs[t1], Abs[t2], t3, t4, softCounts, assignmentPerBasis];

    Do[
      With[{
        t1s = If[trial == 1, t1Init, RandomReal[{0.1, 0.9}]],
        t2s = If[trial == 1, t2Init, RandomReal[{0.1, 0.9}]],
        t3s = If[trial == 1, t3Init, RandomReal[{-0.5, 0.5}]],
        t4s = If[trial == 1, t4Init, RandomReal[{-0.5, 0.5}]]
      },
        result = FindMinimum[
          nllFunc[t1, t2, t3, t4],
          {{t1, t1s}, {t2, t2s}, {t3, t3s}, {t4, t4s}},
          Method -> "QuasiNewton",
          MaxIterations -> 500,
          AccuracyGoal -> 6,
          PrecisionGoal -> 4
        ];
        If[ListQ[result] && Length[result] >= 2 && NumericQ[result[[1]]] && result[[1]] < bestNLL,
          bestNLL = result[[1]];
          bestResult = result;
        ];
      ],
      {trial, nRestarts}
    ];

    converged = (bestResult =!= Null);

    If[converged,
      tOpt = {t1, t2, t3, t4} /. bestResult[[2]];
      rhoMLE = iCholeskyToRho[Abs[tOpt[[1]]], Abs[tOpt[[2]]], tOpt[[3]], tOpt[[4]]];,
      rhoMLE = linearRho;
    ];

    <|
      "DensityMatrix" -> rhoMLE,
      "NegLogLikelihood" -> bestNLL,
      "CholeskyParameters" -> If[converged, tOpt, {}],
      "Converged" -> converged
    |>
  ];

(* Bayesian posterior using soft counts *)
iSoftBlochPosterior[softCounts_Association, readoutErrors_Association,
    nSamples_Integer: 5000] :=
  Module[{joint, rawSamples, physicalSamples, physFrac, nDraw,
          bvMean, bvCov, eigsys, purSamples},

    (* Per-basis posterior with fractional counts *)
    joint = ProductDistribution[
      iBlochComponentPosterior[
        Round[softCounts["x"]["SoftN0"]], Round[softCounts["x"]["SoftN1"]],
        readoutErrors["x"]["Eps0"], readoutErrors["x"]["Eps1"]],
      iBlochComponentPosterior[
        Round[softCounts["y"]["SoftN0"]], Round[softCounts["y"]["SoftN1"]],
        readoutErrors["y"]["Eps0"], readoutErrors["y"]["Eps1"]],
      iBlochComponentPosterior[
        Round[softCounts["z"]["SoftN0"]], Round[softCounts["z"]["SoftN1"]],
        readoutErrors["z"]["Eps0"], readoutErrors["z"]["Eps1"]]
    ];

    rawSamples = RandomVariate[joint, nSamples];
    physicalSamples = Select[rawSamples, #.# <= 1.0 &];
    physFrac = N[Length[physicalSamples] / nSamples];

    If[Length[physicalSamples] < nSamples,
      nDraw = Ceiling[nSamples / Max[physFrac, 0.01]];
      rawSamples = RandomVariate[joint, nDraw];
      physicalSamples = Join[physicalSamples, Select[rawSamples, #.# <= 1.0 &]];
    ];

    If[Length[physicalSamples] > nSamples,
      physicalSamples = physicalSamples[[;; nSamples]]];

    bvMean = Mean[physicalSamples];
    bvCov = Covariance[physicalSamples];
    eigsys = Eigensystem[bvCov];
    purSamples = (1.0 + Total[physicalSamples^2, {2}]) / 2.0;

    <|
      "Valid" -> True,
      "UnconstrainedJoint" -> joint,
      "PhysicalFraction" -> physFrac,
      "Samples" -> physicalSamples,
      "PuritySamples" -> purSamples,
      "PosteriorMean" -> bvMean,
      "PosteriorCovariance" -> bvCov,
      "EllipsoidCenter" -> bvMean,
      "EllipsoidAxes" -> eigsys[[2]],
      "SemiAxes95" -> Sqrt[7.815 * Abs[eigsys[[1]]]],
      "MeanRadius" -> Mean[Norm /@ physicalSamples]
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 7: Maximum Likelihood Tomography (MLE)                              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Cholesky parameterization: rho = T^dag T / Tr[T^dag T] *)
(* T = {{t1, 0}, {t3 + I t4, t2}} with t1, t2 >= 0 *)
iCholeskyToRho[t1_?NumericQ, t2_?NumericQ, t3_?NumericQ, t4_?NumericQ] :=
  Module[{tMat, rhoUnnorm, tr},
    tMat = {{t1, 0.0}, {t3 + I t4, t2}};
    rhoUnnorm = ConjugateTranspose[tMat] . tMat;
    tr = Re[Tr[rhoUnnorm]];
    If[tr < 1.0*^-30, Return[{{0.5, 0.0}, {0.0, 0.5}}]];
    rhoUnnorm / tr
  ];

(* POVM elements for basis b including readout errors *)
(* For Z basis: |0><0| and |1><1| *)
(* For X basis: |+><+| and |-><-| *)
(* For Y basis: |+i><+i| and |-i><-i| *)
iPOVMElements[basis_String, eps0_?NumericQ, eps1_?NumericQ] :=
  Module[{proj0, proj1, povm0, povm1},
    (* Ideal projectors in computational basis *)
    Switch[basis,
      "z",
        proj0 = {{1.0, 0.0}, {0.0, 0.0}};
        proj1 = {{0.0, 0.0}, {0.0, 1.0}};,
      "x",
        proj0 = {{0.5, 0.5}, {0.5, 0.5}};
        proj1 = {{0.5, -0.5}, {-0.5, 0.5}};,
      "y",
        proj0 = {{0.5, -0.5 I}, {0.5 I, 0.5}};
        proj1 = {{0.5, 0.5 I}, {-0.5 I, 0.5}};
    ];
    (* Include readout errors *)
    povm0 = (1.0 - eps0) proj0 + eps1 proj1;
    povm1 = eps0 proj0 + (1.0 - eps1) proj1;
    {povm0, povm1}
  ];

(* Negative log-likelihood for MLE *)
iNegLogLikelihood[t1_, t2_, t3_, t4_, countsPerBasis_Association, assignmentPerBasis_Association] :=
  With[{rho = iCholeskyToRho[t1, t2, t3, t4]},
    -Total @ KeyValueMap[
      Function[{b, counts},
        With[{povm = iPOVMElements[b, assignmentPerBasis[b]["Eps0"], assignmentPerBasis[b]["Eps1"]]},
          Module[{p0, p1},
            p0 = Clip[Re[Tr[povm[[1]] . rho]], {1.0*^-12, 1.0 - 1.0*^-12}];
            p1 = Clip[Re[Tr[povm[[2]] . rho]], {1.0*^-12, 1.0 - 1.0*^-12}];
            counts["N0"] Log[p0] + counts["N1"] Log[p1]]]],
      countsPerBasis]
  ];

(* Run MLE optimization *)
iMLETomography[countsPerBasis_Association, assignmentPerBasis_Association, linearRho_] :=
  Module[
    {t1Init, t2Init, t3Init, t4Init, nllFunc, result, bestResult,
     bestNLL = Infinity, rhoMLE, tOpt, nRestarts = 2, converged},

    (* Initial guess from linear inversion via Cholesky decomposition *)
    (* rho ~ {{a, c}, {c*, b}} -> T = {{sqrt(a), 0}, {c*/sqrt(a), sqrt(b - |c|^2/a)}} *)
    With[{a = Re[linearRho[[1, 1]]], b = Re[linearRho[[2, 2]]],
          cR = Re[linearRho[[2, 1]]], cI = Im[linearRho[[2, 1]]]},
      t1Init = Sqrt[Clip[a, {0.01, 0.99}]];
      t2Init = Sqrt[Clip[b - (cR^2 + cI^2) / Clip[a, {0.01, 1.0}], {0.01, 0.99}]];
      t3Init = Clip[cR / Clip[t1Init, {0.01, 1.0}], {-1.0, 1.0}];
      t4Init = Clip[cI / Clip[t1Init, {0.01, 1.0}], {-1.0, 1.0}];
    ];

    (* Objective function *)
    nllFunc[t1_?NumericQ, t2_?NumericQ, t3_?NumericQ, t4_?NumericQ] :=
      iNegLogLikelihood[Abs[t1], Abs[t2], t3, t4, countsPerBasis, assignmentPerBasis];

    (* Multi-start optimization *)
    Do[
      With[{
        t1s = If[trial == 1, t1Init, RandomReal[{0.1, 0.9}]],
        t2s = If[trial == 1, t2Init, RandomReal[{0.1, 0.9}]],
        t3s = If[trial == 1, t3Init, RandomReal[{-0.5, 0.5}]],
        t4s = If[trial == 1, t4Init, RandomReal[{-0.5, 0.5}]]
      },
        result = FindMinimum[
          nllFunc[t1, t2, t3, t4],
          {{t1, t1s}, {t2, t2s}, {t3, t3s}, {t4, t4s}},
          Method -> "QuasiNewton",
          MaxIterations -> 500,
          AccuracyGoal -> 6,
          PrecisionGoal -> 4
        ];
        If[ListQ[result] && Length[result] >= 2 && NumericQ[result[[1]]] && result[[1]] < bestNLL,
          bestNLL = result[[1]];
          bestResult = result;
        ];
      ],
      {trial, nRestarts}
    ];

    converged = (bestResult =!= Null);

    If[converged,
      tOpt = {t1, t2, t3, t4} /. bestResult[[2]];
      rhoMLE = iCholeskyToRho[Abs[tOpt[[1]]], Abs[tOpt[[2]]], tOpt[[3]], tOpt[[4]]];,
      (* Fallback to linear inversion *)
      rhoMLE = linearRho;
    ];

    <|
      "DensityMatrix" -> rhoMLE,
      "NegLogLikelihood" -> bestNLL,
      "CholeskyParameters" -> If[converged, tOpt, {}],
      "Converged" -> converged
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 8: Derived Quantities                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iDerivedQuantities[rho_, blochVec_] := Module[
  {purity, evals, entropy, r, theta, phi},

  purity = Re[Tr[rho . rho]];

  evals = Clip[Re[Eigenvalues[rho]], {1.0*^-15, 1.0}];
  entropy = -Total[evals * Log[2, evals + 1.0*^-30]];

  r = Norm[blochVec];
  theta = If[r > 1.0*^-10, ArcCos[Clip[blochVec[[3]] / r, {-1.0, 1.0}]], 0.0];
  phi = ArcTan[blochVec[[1]] + 1.0*^-30, blochVec[[2]]];

  <|
    "Purity" -> purity,
    "VonNeumannEntropy" -> entropy,
    "StateAngle" -> theta,
    "StatePhase" -> phi,
    "BlochRadius" -> r
  |>
];

(* Fidelity to a target state (pure state vector or density matrix).
   Uhlmann fidelity: F(\[Rho], \[Sigma]) = (Tr[\[Sqrt](\[Sqrt]\[Rho] \[CenterDot] \[Sigma] \[CenterDot] \[Sqrt]\[Rho])])\.b2.
   Reference: Nielsen & Chuang, Eq. (9.53). *)
iStateFidelity[rho_, target_] := Module[{rhoTarget},
  If[MatrixQ[target],
    (* Density-matrix target *)
    rhoTarget = target;
    Re[Tr[MatrixPower[
      MatrixPower[rho, 1/2] . rhoTarget . MatrixPower[rho, 1/2],
      1/2
    ]]]^2,
    (* Target is state vector: F = <psi|rho|psi> *)
    Re[Conjugate[target] . rho . target]
  ]
];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 9: Error Analysis                                                   *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Shot noise on expectation values *)
iShotNoiseUncertainty[sigmaVals_Association, nShots_Association] :=
  Association @@ Table[
    b -> Sqrt[(1.0 - sigmaVals[b]^2) / nShots[b]],
    {b, Keys[sigmaVals]}
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Bayesian State Distribution                                                *)
(*                                                                             *)
(*  Physics: for a qubit rho = (I + r.sigma)/2, measurement in basis b with   *)
(*  readout errors eps0, eps1 gives outcome-0 probability                      *)
(*    q_b(r_b) = (1-eps0)(1+r_b)/2 + eps1(1-r_b)/2                            *)
(*                                                                             *)
(*  With counts (n0, n1), the conjugate posterior for q_b is                    *)
(*    u_b ~ BetaDistribution[n0+1, n1+1]                                       *)
(*  and the Bloch component r_b is the linear inverse:                         *)
(*    r_b = (2*u_b - 1 + eps0 - eps1) / (1 - eps0 - eps1)                     *)
(*                                                                             *)
(*  The full posterior on the Bloch ball is the product of per-basis            *)
(*  posteriors, restricted to |r| <= 1 (physicality).                          *)
(*                                                                             *)
(*  References: Di Giovanni et al. 2025 (POVM-in-likelihood QST);             *)
(*  Aasen et al. 2023 (detector-tomography-based readout-error-mitigated QST); *)
(*  Maciejewski et al. 2019 (classical-noise inversion on POVMs).              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Per-basis posterior on one Bloch component: TransformedDistribution of Beta *)
iBlochComponentPosterior[n0_Integer, n1_Integer, eps0_, eps1_] :=
  With[{eta = 1.0 - eps0 - eps1},
    TransformedDistribution[
      (2 u - 1.0 + eps0 - eps1) / eta,
      u \[Distributed] BetaDistribution[n0 + 1, n1 + 1]
    ]
  ];

(* Unconstrained joint: product of three independent per-basis posteriors *)
iUnconstrainedBlochJoint[counts_Association, readoutErrors_Association] :=
  ProductDistribution[
    iBlochComponentPosterior[
      counts["x"]["N0"], counts["x"]["N1"],
      readoutErrors["x"]["Eps0"], readoutErrors["x"]["Eps1"]],
    iBlochComponentPosterior[
      counts["y"]["N0"], counts["y"]["N1"],
      readoutErrors["y"]["Eps0"], readoutErrors["y"]["Eps1"]],
    iBlochComponentPosterior[
      counts["z"]["N0"], counts["z"]["N1"],
      readoutErrors["z"]["Eps0"], readoutErrors["z"]["Eps1"]]
  ];

(* Full Bayesian state distribution: joint + samples + diagnostics.
   Physical fraction is estimated empirically via Monte Carlo rather than
   NProbability, which cannot numerically integrate the spherical constraint
   over TransformedDistribution objects (returns 0 with NIntegrate::izero). *)
iBlochPosterior[counts_Association, readoutErrors_Association, nSamples_Integer: 5000] :=
  Module[{joint, rawSamples, physicalSamples, physFrac, nDraw,
          bvMean, bvCov, eigsys, purSamples},

    joint = iUnconstrainedBlochJoint[counts, readoutErrors];

    (* Pass 1: draw nSamples from the unconstrained posterior and
       estimate the physical fraction empirically. *)
    rawSamples = RandomVariate[joint, nSamples];
    physicalSamples = Select[rawSamples, #.# <= 1.0 &];
    physFrac = N[Length[physicalSamples] / nSamples];

    (* Pass 2: if the pilot batch didn't yield enough physical samples,
       draw more using the empirical acceptance rate. *)
    If[Length[physicalSamples] < nSamples,
      nDraw = Ceiling[nSamples / Max[physFrac, 0.01]];
      rawSamples = RandomVariate[joint, nDraw];
      physicalSamples = Join[physicalSamples, Select[rawSamples, #.# <= 1.0 &]];
    ];

    (* Trim to requested sample size *)
    If[Length[physicalSamples] > nSamples,
      physicalSamples = physicalSamples[[;; nSamples]]];

    bvMean = Mean[physicalSamples];
    bvCov = Covariance[physicalSamples];
    eigsys = Eigensystem[bvCov];
    purSamples = (1.0 + Total[physicalSamples^2, {2}]) / 2.0;

    <|
      "Valid" -> True,
      "UnconstrainedJoint" -> joint,
      "PhysicalFraction" -> physFrac,
      "Samples" -> physicalSamples,
      "PuritySamples" -> purSamples,
      "PosteriorMean" -> bvMean,
      "PosteriorCovariance" -> bvCov,
      "EllipsoidCenter" -> bvMean,
      "EllipsoidAxes" -> eigsys[[2]],
      "SemiAxes95" -> Sqrt[7.815 * Abs[eigsys[[1]]]],  (* chi^2_3(0.95) *)
      "MeanRadius" -> Mean[Norm /@ physicalSamples]
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Bloch Distribution Visualization                                           *)
(*                                                                             *)
(*  Renders posterior samples on the Bloch sphere.                             *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iBlochDistributionPlot[dist_Association] :=
  Module[{samples, purSamples, basePlot, cloud, ellipsoidGraphic,
          margPlots, radPlot, purPlot, bvMean,
          mahalDists, dScale, coloredPts, covMat},

    If[!TrueQ[dist["Valid"]], Return[$Failed]];

    samples = dist["Samples"];
    purSamples = dist["PuritySamples"];
    bvMean = dist["PosteriorMean"];
    covMat = dist["PosteriorCovariance"];

    basePlot = BlochSpherePlot[bvMean];

    (* Mahalanobis-colored scatter cloud *)
    mahalDists = Sqrt[Total[((samples - ConstantArray[bvMean, Length[samples]]) /
                  ConstantArray[Sqrt[Diagonal[covMat]], Length[samples]])^2, {2}]];
    dScale = Quantile[mahalDists, 0.95];

    coloredPts = MapThread[
      With[{t = Clip[#2 / dScale, {0, 1.5}]},
        {Opacity[0.7 * Max[1 - 0.5 t, 0.1]],
         ColorData["SunsetColors"][Clip[1 - t / 1.5, {0, 1}]],
         PointSize[0.006 * Max[1 - 0.3 t, 0.4]],
         Point[#1]}] &,
      {samples[[;; Min[1500, Length[samples]]]], mahalDists[[;; Min[1500, Length[samples]]]]}
    ];
    cloud = Graphics3D[coloredPts];

    (* 95% credible ellipsoid *)
    ellipsoidGraphic = Graphics3D[{
      FaceForm[Directive[Opacity[0.04], RGBColor[1, 0.85, 0.7]]],
      EdgeForm[Directive[Thin, Opacity[0.25], RGBColor[0.9, 0.4, 0.1]]],
      Ellipsoid[bvMean, 7.815 * covMat]
    }];

    (* Per-component marginal histograms *)
    margPlots = AssociationThread[
      {"\[Sigma]x", "\[Sigma]y", "\[Sigma]z"},
      MapThread[
        SmoothHistogram[#1,
          PlotLabel -> #2,
          AxesLabel -> {Automatic, "PDF"}] &,
        {Transpose[samples],
         {"P(\!\(\*SubscriptBox[\(\[Sigma]\), \(x\)]\))",
          "P(\!\(\*SubscriptBox[\(\[Sigma]\), \(y\)]\))",
          "P(\!\(\*SubscriptBox[\(\[Sigma]\), \(z\)]\))"}}
      ]];

    radPlot = SmoothHistogram[Norm /@ samples,
      PlotLabel -> "P(r)",
      AxesLabel -> {Automatic, "PDF"}];
    purPlot = SmoothHistogram[purSamples,
      PlotLabel -> "P(Purity)",
      AxesLabel -> {Automatic, "PDF"}];

    <|
      "BlochSphere" -> Labeled[
        Show[basePlot, cloud, ellipsoidGraphic,
          SphericalRegion -> False, PlotRangePadding -> None],
        Style[StringForm["Bayesian Posterior (physical fraction: ``)",
          NumberForm[dist["PhysicalFraction"], {3, 2}]], FontSize -> 12],
        Top],
      "MahalanobisScale" -> dScale,
      "Marginals" -> margPlots,
      "RadialDistribution" -> radPlot,
      "PurityDistribution" -> purPlot
    |>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Analytical Bloch Sphere Visualizations (from shot-noise Gaussian)         *)
(*                                                                            *)
(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer 10: Self-Consistency Checks                                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iSelfConsistencyCheck[blobFits_Association, linearResult_Association] :=
  Module[{bases, separations, meanSep, maxDev, relDev, warnings},

    bases = Keys[blobFits];

    warnings = Flatten @ Last @ Reap[
      (* Check blob separation consistency across bases *)
      If[Length[bases] > 1,
        separations = Norm[blobFits[#]["Mu"][[2]] - blobFits[#]["Mu"][[1]]] & /@ bases;
        meanSep = Mean[separations];
        maxDev = Max[Abs[separations - meanSep]];
        relDev = If[meanSep > 1.0*^-20, 100.0 maxDev / meanSep, 0.0];
        If[relDev > 20.0,
          Sow["BlobSeparationDrift: " <> ToString[NumberForm[relDev, {3, 1}]] <> "% variation"];
          Message[IQAnalysis::blobdrift, NumberForm[relDev, {3, 1}]]]];

      (* Check physicality *)
      If[linearResult["BlochVectorMagnitude"] > 1.01,
        Sow["NonPhysical: |R| = " <> ToString[NumberForm[linearResult["BlochVectorMagnitude"], {4, 3}]]];
        Message[IQAnalysis::nonphysical, NumberForm[linearResult["BlochVectorMagnitude"], {4, 3}]]];

      (* Check EM convergence *)
      Scan[If[!blobFits[#]["Converged"],
        Sow["EMNotConverged: basis " <> #];
        Message[IQAnalysis::emnoconverge, #, blobFits[#]["Iterations"]]] &,
        bases];

      (* Note: blob weights in X/Y bases reflect the state's projection
         onto that basis, not a sign-assignment error. A state near |0> will
         naturally show unequal blob weights in all bases. *)
    ];

    <|"Warnings" -> warnings|>
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Sign Convention (blob identity resolution)                                *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Apply sign convention to resolve which blob is |0> vs |1> *)
(* Two-argument form: "Majority" and "Higher" heuristics *)
iApplySignConvention[blobFit_Association, convention_String] :=
  iApplySignConvention[blobFit, convention, None];

(* Three-argument form: includes optional calibration data for "Calibration" convention *)
iApplySignConvention[blobFit_Association, convention_String, calData_] :=
  Module[{mu0, mu1, w0, w1, sigma0, sigma1, swap = False},

    {mu0, mu1} = blobFit["Mu"];
    {w0, w1} = blobFit["Weights"];
    {sigma0, sigma1} = blobFit["Sigma"];

    Switch[convention,
      "Majority",
        (* Assign the blob with larger weight as |0> (ground state) *)
        swap = (w1 > w0);,
      "Higher",
        (* Assign the blob with higher I value as |0> *)
        swap = (mu1[[1]] > mu0[[1]]);,
      "Calibration",
        (* Use ground-state calibration shots to identify blob 0 *)
        If[calData =!= None && AssociationQ[calData] && KeyExistsQ[calData, "ground"],
          Module[{gPts, d0, d1, n0closer},
            gPts = Transpose[{N[calData["ground"]["i"]], N[calData["ground"]["q"]]}];
            d0 = Total[(gPts - ConstantArray[mu0, Length[gPts]])^2, {2}];
            d1 = Total[(gPts - ConstantArray[mu1, Length[gPts]])^2, {2}];
            n0closer = Count[Thread[d0 < d1], True];
            (* If majority of ground-state shots are closer to blob 1, swap *)
            swap = (n0closer < Length[gPts] / 2);
          ],
          (* No calibration data: fall back to Majority.
             Warning already issued in iConstructIQAnalysis. *)
          swap = (w1 > w0);
        ];,
      _,
        swap = False;
    ];

    If[swap,
      (* Join preserves all existing keys (CrossCalibrated, etc.)
         while overwriting only the swapped entries *)
      Join[blobFit, <|
        "Mu" -> {mu1, mu0},
        "Sigma" -> {sigma1, sigma0},
        "Weights" -> {w1, w0},
        "Swapped" -> True
      |>],
      Append[blobFit, "Swapped" -> False]
    ]
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Main Constructor                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

iConstructIQAnalysis[data_Association, optsList_List] :=
  Module[
    {bases, signConvention, targetState, calData, decodingMethod,
     blobFits, readoutParams, assignmentParams, calSource,
     classifications, populations, softCounts,
     sigmaExpectations, nShotsPerBasis,
     linearResult, mleResult, derived, consistency,
     shotNoise, stateDistribution, countsPerBasis,
     hasTomography, result},

    (* Parse options (long-form OptionValue for explicit rule-list source) *)
    signConvention = OptionValue[IQAnalysis, optsList, "SignConvention"];
    targetState    = OptionValue[IQAnalysis, optsList, "TargetState"];
    calData        = OptionValue[IQAnalysis, optsList, "CalibrationData"];
    decodingMethod = OptionValue[IQAnalysis, optsList, "DecodingMethod"];

    (* Convert Tabular CalibrationData to Association if needed *)
    If[MatchQ[calData, _Tabular], calData = iTabularToCalData[calData]];

    (* Validate calibration data if provided *)
    If[calData =!= None && !iValidateCalibrationData[calData],
      Message[IQAnalysis::badcaldata];
      calData = None;
    ];

    (* Early fallback: "Calibration" sign convention without data *)
    If[signConvention === "Calibration" && calData === None,
      Message[IQAnalysis::nocaldatasign];
      signConvention = "Majority";
    ];

    (* Validate *)
    If[!iValidateIQInput[data], Return[$Failed]];

    bases = Keys[data];
    hasTomography = (Length[bases] == 3);

    (* ── Layer 1: Blob fitting per basis ── *)
    nShotsPerBasis = AssociationMap[Length[data[#]["i"]] &, bases];
    blobFits = AssociationMap[
      iApplySignConvention[
        iEMGaussianMixture2D[Transpose[{N[data[#]["i"]], N[data[#]["q"]]}]],
        signConvention, calData] &,
      bases];

    (* ── Layer 1.5: Cross-calibration for degenerate EM fits ── *)
    (* When most shots fall in one blob (e.g., |+> measured in X basis),  *)
    (* EM either cannot find the minority blob or places its centroid at  *)
    (* a spurious location within the majority blob. Detect this via:     *)
    (*   (a) Separation < 70% of the best-fit basis (sub-cluster split)   *)
    (*   (b) Minority blob weight < 5% (degenerate population)            *)
    (*   (c) EM did not converge                                          *)
    (* Then re-fit using centroids from the most reliable basis.           *)
    With[{
      seps = AssociationMap[
        Norm[blobFits[#]["Mu"][[1]] - blobFits[#]["Mu"][[2]]] &, bases]
    },
      Module[{refBasis, maxSep, refMu, refSigma},
        maxSep = Max[Values[seps]];
        refBasis = First[Select[bases, seps[#] == maxSep &]];
        If[maxSep > 0,
          refMu = blobFits[refBasis]["Mu"];
          refSigma = blobFits[refBasis]["Sigma"];

          (* Absolute separation floor: if the best basis has separation
             less than half the average blob width, the EM likely found
             sub-clusters within a single physical blob. This catches
             single-basis degenerate fits that the relative 70% check
             cannot detect. *)
          Module[{avgWidth},
            avgWidth = Mean[Sqrt[{
              Tr[blobFits[refBasis]["Sigma"][[1]]] / 2.0,
              Tr[blobFits[refBasis]["Sigma"][[2]]] / 2.0
            }]];
            If[maxSep < 0.5 * avgWidth,
              Message[IQAnalysis::lowsep, NumberForm[maxSep / avgWidth, {3, 2}]]];
          ];

          blobFits = AssociationMap[
            Module[{needsXcal},
              needsXcal = (seps[#] < 0.7 * maxSep ||
                Min[blobFits[#]["Weights"]] < 0.05 ||
                !blobFits[#]["Converged"]);
              If[needsXcal,
                iApplySignConvention[
                  iCrossCalibrateBlobFit[
                    Transpose[{N[data[#]["i"]], N[data[#]["q"]]}], refMu, refSigma],
                  signConvention, calData],
                blobFits[#]
              ]
            ] &,
            bases];
        ];
      ]
    ];

    (* ── Layer 2: Readout characterization per basis ── *)
    readoutParams = AssociationMap[iReadoutCharacterization[blobFits[#]] &, bases];

    (* ── Layer 3: Assignment errors per basis ── *)
    (* Use empirical calibration if CalibrationData provided, else self-calibrate *)
    If[calData =!= None,
      assignmentParams = iCalibrateFromData[calData, readoutParams, bases];
      calSource = "Calibration";,
      assignmentParams = AssociationMap[iComputeAssignmentErrors[readoutParams[#]] &, bases];
      calSource = "SelfCalibrated";
    ];

    (* ── Layer 4: Classification and populations ── *)
    (* Branch on decoding method: Hard (threshold) vs Soft (Gaussian posteriors) *)
    If[decodingMethod === "Soft",
      (* ── Soft decoding path ── *)
      softCounts = AssociationMap[
        iSoftPosteriors[N[data[#]["i"]], N[data[#]["q"]], blobFits[#]] &,
        bases];
      (* Use soft counts as classifications for downstream *)
      classifications = softCounts;
      populations = AssociationMap[
        iSoftPopulationsOneBasis[softCounts[#], assignmentParams[#]] &,
        bases];,
      (* ── Hard decoding path (default) ── *)
      classifications = AssociationMap[
        iClassifyShots[
          N[data[#]["i"]], N[data[#]["q"]],
          readoutParams[#]["OptimalAxis"],
          assignmentParams[#]["Threshold"],
          readoutParams[#]["Projection0"]] &,
        bases];
      populations = AssociationMap[
        iComputePopulationsOneBasis[classifications[#], assignmentParams[#]] &,
        bases];
    ];
    sigmaExpectations = AssociationMap[populations[#]["SigmaCorrected"] &, bases];

    (* ── Layer 5-6: Linear inversion (if 3 bases) ── *)
    linearResult = If[hasTomography,
      iLinearInversion[sigmaExpectations["x"], sigmaExpectations["y"], sigmaExpectations["z"]],
      (* Single or two bases: partial result *)
      <|
        "BlochVector" -> Table[Lookup[sigmaExpectations, b, 0.0], {b, {"x", "y", "z"}}],
        "BlochVectorMagnitude" -> Norm[Values[sigmaExpectations]],
        "DensityMatrix" -> {{0.5, 0.0}, {0.0, 0.5}},
        "Physical" -> True
      |>
    ];

    (* ── Layer 7: MLE tomography (if 3 bases) ── *)
    mleResult = If[hasTomography,
      If[decodingMethod === "Soft",
        (* Soft MLE: use soft counts *)
        countsPerBasis = softCounts;
        iSoftMLETomography[countsPerBasis, assignmentParams, linearResult["DensityMatrix"]],
        (* Hard MLE: use integer counts *)
        countsPerBasis = Association @@ Table[
          b -> <|"N0" -> classifications[b]["N0"], "N1" -> classifications[b]["N1"]|>,
          {b, bases}
        ];
        iMLETomography[countsPerBasis, assignmentParams, linearResult["DensityMatrix"]]
      ],
      (* No MLE without full tomography data *)
      <|"DensityMatrix" -> linearResult["DensityMatrix"], "Converged" -> False,
        "NegLogLikelihood" -> Infinity, "CholeskyParameters" -> {}|>
    ];

    (* ── Layer 8: Derived quantities ── *)
    derived = iDerivedQuantities[
      mleResult["DensityMatrix"],
      linearResult["BlochVector"]
    ];

    (* ── Layer 9: Error analysis ── *)
    shotNoise = iShotNoiseUncertainty[sigmaExpectations, nShotsPerBasis];

    (* ── Layer 9b: Bayesian state distribution ── *)
    stateDistribution = If[hasTomography,
      If[decodingMethod === "Soft",
        iSoftBlochPosterior[softCounts, assignmentParams],
        iBlochPosterior[countsPerBasis, assignmentParams]
      ],
      <|"Valid" -> False|>
    ];

    (* ── Layer 10: Self-consistency ── *)
    consistency = iSelfConsistencyCheck[blobFits, linearResult];

    (* ── Assemble result ── *)
    result = <|
      (* Metadata *)
      "Bases" -> bases,
      "NShots" -> nShotsPerBasis,
      "HasTomography" -> hasTomography,
      "SignConvention" -> signConvention,
      "CalibrationSource" -> calSource,
      "DecodingMethod" -> decodingMethod,

      (* Layer 1: Blob fits *)
      "BlobFits" -> blobFits,
      "BlobCentroids" -> Association @@ Table[b -> blobFits[b]["Mu"], {b, bases}],
      "BlobCovariances" -> Association @@ Table[b -> blobFits[b]["Sigma"], {b, bases}],
      "BlobWeights" -> Association @@ Table[b -> blobFits[b]["Weights"], {b, bases}],

      (* Layer 2: Readout characterization *)
      "ReadoutParams" -> readoutParams,
      "ReadoutAngle" -> Association @@ Table[b -> readoutParams[b]["ReadoutAngle"], {b, bases}],
      "SNR" -> Association @@ Table[b -> readoutParams[b]["SNR"], {b, bases}],
      "MahalanobisDistance" -> Association @@ Table[b -> readoutParams[b]["MahalanobisDistance"], {b, bases}],

      (* Layer 3: Assignment errors *)
      "AssignmentParams" -> assignmentParams,
      "AssignmentErrors" -> Association @@ Table[
        b -> {assignmentParams[b]["Eps0"], assignmentParams[b]["Eps1"]},
        {b, bases}
      ],
      "AssignmentFidelity" -> Association @@ Table[
        b -> assignmentParams[b]["AssignmentFidelity"],
        {b, bases}
      ],
      "AssignmentMatrix" -> If[Length[bases] > 0,
        assignmentParams[bases[[1]]]["AssignmentMatrix"],
        {{1.0, 0.0}, {0.0, 1.0}}
      ],

      (* Layer 4: Populations *)
      "PopulationsRaw" -> Association @@ Table[
        b -> {populations[b]["P0Raw"], populations[b]["P1Raw"]},
        {b, bases}
      ],
      "PopulationsCorrected" -> Association @@ Table[
        b -> {populations[b]["P0Corrected"], populations[b]["P1Corrected"]},
        {b, bases}
      ],

      (* Layer 5: Pauli expectations *)
      "SigmaX" -> Lookup[sigmaExpectations, "x", Missing["NoBasis", "x"]],
      "SigmaY" -> Lookup[sigmaExpectations, "y", Missing["NoBasis", "y"]],
      "SigmaZ" -> Lookup[sigmaExpectations, "z", Missing["NoBasis", "z"]],
      "SigmaExpectations" -> If[hasTomography,
        {sigmaExpectations["x"], sigmaExpectations["y"], sigmaExpectations["z"]},
        Values[sigmaExpectations]
      ],

      (* Layer 6: Linear inversion *)
      "BlochVector" -> linearResult["BlochVector"],
      "BlochVectorMagnitude" -> linearResult["BlochVectorMagnitude"],
      "DensityMatrixLinear" -> linearResult["DensityMatrix"],
      "PhysicalityFlag" -> linearResult["Physical"],

      (* Layer 7: MLE *)
      "DensityMatrixMLE" -> mleResult["DensityMatrix"],
      "MLEConverged" -> mleResult["Converged"],
      "MLENegLogLikelihood" -> mleResult["NegLogLikelihood"],
      "MLECholeskyParameters" -> mleResult["CholeskyParameters"],

      (* Layer 8: Derived quantities *)
      "Purity" -> derived["Purity"],
      "VonNeumannEntropy" -> derived["VonNeumannEntropy"],
      "StateAngle" -> derived["StateAngle"],
      "StatePhase" -> derived["StatePhase"],
      "BlochRadius" -> derived["BlochRadius"],

      (* Layer 9: Error analysis *)
      "ShotNoiseUncertainty" -> shotNoise,
      "StateDistribution" -> stateDistribution,

      (* Layer 10: Consistency *)
      "Warnings" -> consistency["Warnings"],

      (* Layer 11: Target fidelity (optional) *)
      If[targetState =!= None,
        "FidelityToTarget" -> iStateFidelity[mleResult["DensityMatrix"], targetState],
        Nothing
      ]
    |>;

    IQAnalysis[result]
  ];




(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property Dispatch                                                         *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Simple property lookup — delegates to FormatUtils helper *)
IQAnalysis[data_Association][key_String] :=
  iDispatchProperty[IQAnalysis, $iqPropertyFunctions, data, key, {}];

(* Property access with options: iq["IQPlot", PlotRange -> All] *)
IQAnalysis[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[IQAnalysis, $iqPropertyFunctions, data, key, {opts}];

(* Nested property access *)
IQAnalysis[data_Association][key1_String, key2_String] :=
  With[{val = Lookup[data, key1, Missing["KeyAbsent", key1]]},
    If[AssociationQ[val], Lookup[val, key2, Missing["KeyAbsent", key2]],
      Missing["NotNested", key1]
    ]
  ];

(* Properties list *)
IQAnalysis[data_Association]["Properties"] :=
  Sort @ DeleteDuplicates @ Join[Keys[data],
    {"Properties", "PropertyGuide", "Diagnostics",
     "Summary", "IQPlot",
     "BlochDistribution", "BlochRadialDistribution",
     "BlochMarginals", "PurityDistribution", "BlochCredibleRegion",
     "BlochVectorAround", "PurityAround",
     "PosteriorSamples", "PosteriorPurities", "PhysicalFraction",
     "BlochDistributionPlot"}];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Computed Property Functions                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$iqPropertyFunctions = <|

  "Summary" -> Function[data,
    StringJoin[{
      "IQAnalysis: ",
      ToString[Length[data["Bases"]]], " bases (", StringRiffle[data["Bases"], ", "], ")",
      If[data["CalibrationSource"] === "Calibration" || data["DecodingMethod"] === "Soft",
        StringJoin[{
          If[data["CalibrationSource"] === "Calibration", ", calibrated", ""],
          If[data["DecodingMethod"] === "Soft", ", soft-decoded", ""]
        }],
        ""
      ],
      If[data["HasTomography"],
        StringJoin[{
          "\n  Bloch vector: (",
          StringRiffle[ToString[Round[#, 0.001]] & /@ data["BlochVector"], ", "],
          ")",
          ", |R| = ", ToString[Round[data["BlochVectorMagnitude"], 0.001]],
          "\n  Purity: ", ToString[Round[data["Purity"], 0.001]],
          "  MLE converged: ", ToString[data["MLEConverged"]],
          "\n  theta = ", ToString[Round[data["StateAngle"] 180.0 / Pi, 0.1]], " deg",
          ", phi = ", ToString[Round[data["StatePhase"] 180.0 / Pi, 0.1]], " deg"
        }],
        ""
      ],
      If[TrueQ[data["StateDistribution"]["Valid"]],
        With[{d = data["StateDistribution"]},
          With[{bvStd = Sqrt[Diagonal[d["PosteriorCovariance"]]],
                pStd = StandardDeviation[d["PuritySamples"]],
                nSamp = Length[d["Samples"]]},
            StringJoin[{
              "\n  Posterior (", ToString[nSamp], " samples, ",
              "physical fraction: ", ToString[NumberForm[d["PhysicalFraction"], {3, 2}]], "):",
              "\n    Bloch: (",
              StringRiffle[
                MapThread[
                  ToString[Round[#1, 0.001]] <> "\[PlusMinus]" <> ToString[Round[#2, 0.001]] &,
                  {d["PosteriorMean"], bvStd}], ", "],
              ")",
              "\n    Purity: ", ToString[Round[Mean[d["PuritySamples"]], 0.001]],
              "\[PlusMinus]", ToString[Round[pStd, 0.001]]
            }]
          ]
        ],
        ""
      ],
      If[Length[data["Warnings"]] > 0,
        StringJoin[{"\n  Warnings: ", StringRiffle[data["Warnings"], "; "]}],
        ""
      ]
    }]
  ],

  "IQPlot" -> Function[{data, opts},
    Row[
      Table[
        With[{bf = data["BlobFits"][b]},
          ListPlot[
            bf["Mu"],
            Sequence @@ opts,
            PlotLabel -> "Basis: " <> ToUpperCase[b],
            AxesLabel -> {"I", "Q"},
            PlotMarkers -> {"\[FilledCircle]", 12}]],
        {b, data["Bases"]}],
      Spacer[10]]
  ],

  (* ── Distribution properties ── *)
  (* Bayesian posterior over the Bloch ball.                                    *)
  (* The Bloch ball constraint |r|<=1 couples the components, so the true      *)
  (* posterior is NOT a product distribution. We return a 3D KDE built from    *)
  (* the rejection-sampled physical posterior.                                  *)

  "BlochDistribution" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         SmoothKernelDistribution[d["Samples"]],
         Missing["InsufficientBases", "Need 3 bases for BlochDistribution"]]]],

  "BlochRadialDistribution" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         SmoothKernelDistribution[Norm /@ d["Samples"]],
         Missing["InsufficientBases"]]]],

  "BlochMarginals" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         <|"SigmaX" -> SmoothKernelDistribution[d["Samples"][[All, 1]]],
           "SigmaY" -> SmoothKernelDistribution[d["Samples"][[All, 2]]],
           "SigmaZ" -> SmoothKernelDistribution[d["Samples"][[All, 3]]]|>,
         Missing["InsufficientBases"]]]],

  "PurityDistribution" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         SmoothKernelDistribution[d["PuritySamples"]],
         Missing["InsufficientBases"]]]],

  "BlochCredibleRegion" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         <|"Center" -> d["EllipsoidCenter"],
           "Axes" -> d["EllipsoidAxes"],
           "SemiAxes95" -> d["SemiAxes95"],
           "Covariance" -> d["PosteriorCovariance"]|>,
         Missing["InsufficientBases"]]]],

  "BlochVectorAround" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         MapThread[Around, {d["PosteriorMean"],
           Sqrt[Diagonal[d["PosteriorCovariance"]]]}],
         Missing["InsufficientBases"]]]],

  "PurityAround" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]],
         Around[Mean[d["PuritySamples"]], StandardDeviation[d["PuritySamples"]]],
         Missing["InsufficientBases"]]]],

  "PosteriorSamples" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]], d["Samples"],
         Missing["InsufficientBases"]]]],

  "PosteriorPurities" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]], d["PuritySamples"],
         Missing["InsufficientBases"]]]],

  "PhysicalFraction" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]], d["PhysicalFraction"],
         Missing["InsufficientBases"]]]],

  "BlochDistributionPlot" -> Function[data,
    With[{d = data["StateDistribution"]},
      If[TrueQ[d["Valid"]], iBlochDistributionPlot[d],
         Missing["InsufficientBases", "Need 3 bases for distribution plot"]]]],

  "Diagnostics" -> Function[data,
    Module[{readoutRows, blobRows, stateRows, qualityRows, bases, sn},
      bases = data["Bases"];
      sn = data["ShotNoiseUncertainty"];

      (* ── Section 1: Per-basis readout quality ── *)
      readoutRows = Flatten[
        Table[
          With[{snr = data["SNR"][b], n = data["NShots"][b],
                fid = data["AssignmentFidelity"][b]},
            {<|"Section" -> "Readout",
               "Metric" -> "SNR (" <> b <> ")",
               "Value" -> Around[snr, snr / Sqrt[2.0 n]],
               "Notes" -> ToString[n] <> " shots"|>,
             <|"Section" -> "Readout",
               "Metric" -> "Fidelity (" <> b <> ")",
               "Value" -> NumberForm[fid, {4, 3}],
               "Notes" -> "\[Epsilon]=" <> ToString[NumberForm[1 - fid, {2, 3}]]|>}
          ],
          {b, bases}
        ], 1];

      (* ── Section 1b: Blob fit details ── *)
      blobRows = Flatten[
        Table[
          With[{mu = data["BlobCentroids"][b],
                w = data["BlobWeights"][b],
                angle = data["ReadoutAngle"][b],
                mah = data["MahalanobisDistance"][b],
                eps = data["AssignmentErrors"][b],
                pRaw = data["PopulationsRaw"][b],
                pCorr = data["PopulationsCorrected"][b]},
            {<|"Section" -> "BlobFit",
               "Metric" -> "\[Mu]\:2080 (" <> b <> ")",
               "Value" -> NumberForm[mu[[1]], 4],
               "Notes" -> "I,Q centroid"|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "\[Mu]\:2081 (" <> b <> ")",
               "Value" -> NumberForm[mu[[2]], 4],
               "Notes" -> "I,Q centroid"|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "Separation (" <> b <> ")",
               "Value" -> NumberForm[Norm[mu[[2]] - mu[[1]]], 4],
               "Notes" -> "Euclidean"|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "Weights (" <> b <> ")",
               "Value" -> NumberForm[w, 3],
               "Notes" -> "{w\:2080, w\:2081}"|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "Readout angle (" <> b <> ")",
               "Value" -> NumberForm[angle * 180.0 / Pi, {4, 1}],
               "Notes" -> "deg, IQ separation axis"|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "Mahalanobis (" <> b <> ")",
               "Value" -> NumberForm[mah, {4, 2}],
               "Notes" -> ""|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "\[Epsilon]\:2080 (" <> b <> ")",
               "Value" -> ScientificForm[eps[[1]], 3],
               "Notes" -> "P(1|true 0)"|>,
             <|"Section" -> "BlobFit",
               "Metric" -> "\[Epsilon]\:2081 (" <> b <> ")",
               "Value" -> ScientificForm[eps[[2]], 3],
               "Notes" -> "P(0|true 1)"|>,
             <|"Section" -> "Populations",
               "Metric" -> "P\:2080,P\:2081 raw (" <> b <> ")",
               "Value" -> NumberForm[pRaw, {4, 3}],
               "Notes" -> ""|>,
             <|"Section" -> "Populations",
               "Metric" -> "P\:2080,P\:2081 corr (" <> b <> ")",
               "Value" -> NumberForm[pCorr, {4, 3}],
               "Notes" -> "readout-corrected"|>}
          ],
          {b, bases}
        ], 1];

      (* ── Section 2: State reconstruction ── *)
      stateRows = If[TrueQ[data["HasTomography"]],
        With[{bv = data["BlochVector"],
              sigVals = {sn["x"], sn["y"], sn["z"]},
              r = data["BlochVectorMagnitude"],
              purity = data["Purity"],
              theta = data["StateAngle"],
              phi = data["StatePhase"]},
          With[{rPerp = Sqrt[bv[[1]]^2 + bv[[2]]^2],
                rUncert = If[r > 1.0*^-10,
                  Sqrt[Total[(bv * sigVals)^2]] / r,
                  Sqrt[Total[sigVals^2]]],
                pUncert = Sqrt[Total[(bv * sigVals)^2]]},
            With[{thetaUncert = If[r > 1.0*^-10 && rPerp > 1.0*^-10,
                    (180.0 / Pi) * Sqrt[
                      bv[[3]]^2 * (bv[[1]]^2 * sigVals[[1]]^2 + bv[[2]]^2 * sigVals[[2]]^2) +
                      rPerp^4 * sigVals[[3]]^2
                    ] / (r^2 * rPerp), 0.0],
                  phiUncert = If[rPerp > 1.0*^-10,
                    (180.0 / Pi) * Sqrt[
                      bv[[2]]^2 * sigVals[[1]]^2 + bv[[1]]^2 * sigVals[[2]]^2
                    ] / rPerp^2, 0.0]},
              {<|"Section" -> "Cartesian",
                 "Metric" -> "\[LeftAngleBracket]\[Sigma]x\[RightAngleBracket]",
                 "Value" -> Around[bv[[1]], sn["x"]],
                 "Notes" -> ""|>,
               <|"Section" -> "Cartesian",
                 "Metric" -> "\[LeftAngleBracket]\[Sigma]y\[RightAngleBracket]",
                 "Value" -> Around[bv[[2]], sn["y"]],
                 "Notes" -> ""|>,
               <|"Section" -> "Cartesian",
                 "Metric" -> "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]",
                 "Value" -> Around[bv[[3]], sn["z"]],
                 "Notes" -> ""|>,
               <|"Section" -> "Spherical",
                 "Metric" -> "Purity",
                 "Value" -> Around[purity, pUncert],
                 "Notes" -> "Tr[\[Rho]\:00b2]"|>,
               <|"Section" -> "Spherical",
                 "Metric" -> "|R|",
                 "Value" -> Around[r, rUncert],
                 "Notes" -> If[r > 0.99, "near pure", If[r < 0.5, "highly mixed", ""]]|>,
               <|"Section" -> "Spherical",
                 "Metric" -> "\[Theta]",
                 "Value" -> Around[theta * 180.0 / Pi, thetaUncert],
                 "Notes" -> "deg, polar"|>,
               <|"Section" -> "Spherical",
                 "Metric" -> "\[Phi]",
                 "Value" -> Around[phi * 180.0 / Pi, phiUncert],
                 "Notes" -> "deg, azimuthal"|>,
               <|"Section" -> "Spherical",
                 "Metric" -> "S(VN)",
                 "Value" -> NumberForm[data["VonNeumannEntropy"], {4, 3}],
                 "Notes" -> "-Tr(\[Rho] log\:2082 \[Rho])"|>}
            ]
          ]
        ],
        {}
      ];

      (* ── Section 3: Quality flags ── *)
      qualityRows = Join[
        If[TrueQ[data["HasTomography"]],
          {<|"Section" -> "Quality",
             "Metric" -> "MLE",
             "Value" -> If[TrueQ[data["MLEConverged"]], "converged", "not converged"],
             "Notes" -> ""|>,
           <|"Section" -> "Quality",
             "Metric" -> "Physical",
             "Value" -> data["PhysicalityFlag"],
             "Notes" -> If[!TrueQ[data["PhysicalityFlag"]],
               "|R|=" <> ToString[NumberForm[data["BlochVectorMagnitude"], {4, 3}]], ""]|>},
          {}
        ],
        {<|"Section" -> "Quality",
           "Metric" -> "Calibration",
           "Value" -> data["CalibrationSource"],
           "Notes" -> If[data["CalibrationSource"] === "Calibration",
             "empirical from known states", "Gaussian tail integrals"]|>},
        If[data["DecodingMethod"] === "Soft",
          {<|"Section" -> "Quality",
             "Metric" -> "Decoding",
             "Value" -> "Soft",
             "Notes" -> "continuous IQ likelihood"|>},
          {}
        ],
        With[{sd = data["StateDistribution"]},
          If[MatchQ[sd, _Association] && TrueQ[sd["Valid"]],
            {<|"Section" -> "Quality",
               "Metric" -> "Posterior",
               "Value" -> ToString[Length[sd["Samples"]]] <> " samples",
               "Notes" -> ToString[NumberForm[100.0 * sd["PhysicalFraction"], {3, 1}]] <> "% physical"|>},
            {}
          ]
        ]
      ];

      Dataset[Join[readoutRows, blobRows, stateRows, qualityRows]]
    ]
  ],

  "PropertyGuide" -> Function[data,
    Dataset[{
      <|"Property" -> "BlobCentroids", "Type" -> "Association", "Description" -> "Per-basis {mu0, mu1} centroid pairs"|>,
      <|"Property" -> "BlobCovariances", "Type" -> "Association", "Description" -> "Per-basis {Sigma0, Sigma1} covariance matrices"|>,
      <|"Property" -> "BlobWeights", "Type" -> "Association", "Description" -> "Per-basis {w0, w1} mixture weights"|>,
      <|"Property" -> "ReadoutAngle", "Type" -> "Association", "Description" -> "Optimal readout angle per basis (rad)"|>,
      <|"Property" -> "SNR", "Type" -> "Association", "Description" -> "Signal-to-noise ratio per basis"|>,
      <|"Property" -> "MahalanobisDistance", "Type" -> "Association", "Description" -> "Mahalanobis distance between blobs per basis"|>,
      <|"Property" -> "AssignmentErrors", "Type" -> "Association", "Description" -> "{eps0, eps1} per basis from blob overlap"|>,
      <|"Property" -> "AssignmentFidelity", "Type" -> "Association", "Description" -> "1 - (eps0 + eps1)/2 per basis"|>,
      <|"Property" -> "AssignmentMatrix", "Type" -> "Matrix", "Description" -> "2x2 readout assignment matrix M"|>,
      <|"Property" -> "PopulationsRaw", "Type" -> "Association", "Description" -> "{P0, P1} raw counts per basis"|>,
      <|"Property" -> "PopulationsCorrected", "Type" -> "Association", "Description" -> "{P0, P1} after M^-1 correction"|>,
      <|"Property" -> "SigmaX", "Type" -> "Real", "Description" -> "<sigma_x> corrected expectation"|>,
      <|"Property" -> "SigmaY", "Type" -> "Real", "Description" -> "<sigma_y> corrected expectation"|>,
      <|"Property" -> "SigmaZ", "Type" -> "Real", "Description" -> "<sigma_z> corrected expectation"|>,
      <|"Property" -> "SigmaExpectations", "Type" -> "List", "Description" -> "{<sx>, <sy>, <sz>}"|>,
      <|"Property" -> "BlochVector", "Type" -> "List", "Description" -> "{Rx, Ry, Rz} Bloch vector"|>,
      <|"Property" -> "BlochVectorMagnitude", "Type" -> "Real", "Description" -> "|R| (1.0 = pure)"|>,
      <|"Property" -> "PhysicalityFlag", "Type" -> "Boolean", "Description" -> "True if |R| <= 1"|>,
      <|"Property" -> "DensityMatrixLinear", "Type" -> "Matrix", "Description" -> "rho from linear inversion"|>,
      <|"Property" -> "DensityMatrixMLE", "Type" -> "Matrix", "Description" -> "rho from maximum likelihood"|>,
      <|"Property" -> "MLEConverged", "Type" -> "Boolean", "Description" -> "MLE optimization converged"|>,
      <|"Property" -> "Purity", "Type" -> "Real", "Description" -> "Tr(rho^2)"|>,
      <|"Property" -> "VonNeumannEntropy", "Type" -> "Real", "Description" -> "-Tr(rho log2 rho)"|>,
      <|"Property" -> "StateAngle", "Type" -> "Real", "Description" -> "theta (rad) from Bloch vector"|>,
      <|"Property" -> "StatePhase", "Type" -> "Real", "Description" -> "phi (rad) from Bloch vector"|>,
      <|"Property" -> "ShotNoiseUncertainty", "Type" -> "Association", "Description" -> "delta<sigma> per basis"|>,
      <|"Property" -> "Warnings", "Type" -> "List", "Description" -> "Self-consistency warnings"|>,
      (* Calibration and decoding metadata *)
      <|"Property" -> "CalibrationSource", "Type" -> "String", "Description" -> "\"Calibration\" (empirical from known states) or \"SelfCalibrated\" (Gaussian tail integrals)"|>,
      <|"Property" -> "DecodingMethod", "Type" -> "String", "Description" -> "\"Hard\" (threshold classification) or \"Soft\" (continuous IQ likelihood)"|>,
      (* Distribution properties — Bayesian posterior P(r|data) on Bloch ball *)
      <|"Property" -> "BlochDistribution", "Type" -> "DataDistribution", "Description" -> "Constrained posterior: 3D SmoothKernelDistribution from physical (|r|\[LessEqual]1) posterior samples. Supports PDF, RandomVariate, Mean, etc."|>,
      <|"Property" -> "BlochRadialDistribution", "Type" -> "DataDistribution", "Description" -> "1D KDE of |R| from physical posterior samples"|>,
      <|"Property" -> "BlochMarginals", "Type" -> "Association", "Description" -> "<|SigmaX->dist, ...|> per-basis marginals via MarginalDistribution"|>,
      <|"Property" -> "PurityDistribution", "Type" -> "DataDistribution", "Description" -> "1D KDE of Tr(rho^2) from physical posterior samples"|>,
      <|"Property" -> "BlochCredibleRegion", "Type" -> "Association", "Description" -> "95% credible ellipsoid from posterior covariance"|>,
      <|"Property" -> "BlochVectorAround", "Type" -> "List", "Description" -> "{Around[rx,drx], ...} posterior mean +/- posterior std"|>,
      <|"Property" -> "PurityAround", "Type" -> "Around", "Description" -> "Around[purity, dpurity] from posterior samples"|>,
      <|"Property" -> "PosteriorSamples", "Type" -> "Matrix", "Description" -> "n x 3 physical posterior samples (all |r|<=1)"|>,
      <|"Property" -> "PosteriorPurities", "Type" -> "List", "Description" -> "Purity values from posterior samples"|>,
      <|"Property" -> "PhysicalFraction", "Type" -> "Real", "Description" -> "Fraction of unconstrained posterior inside Bloch ball — physicality diagnostic"|>,
      <|"Property" -> "BlochDistributionPlot", "Type" -> "Association", "Description" -> "<|BlochSphere->..., Marginals->..., RadialDistribution->..., PurityDistribution->...|>"|>,
      <|"Property" -> "Diagnostics", "Type" -> "Dataset", "Description" -> "Key metrics with Around uncertainties: SNR, fidelity, Bloch, purity, angles, quality flags"|>
    }]
  ]

|>;


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Format / Display                                                          *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Icon: Bloch sphere projection with state vector arrow *)
iIQAnalysisIcon[data_Association] := Graphics[{
  (* Light purple rounded background *)
  FaceForm[RGBColor[0.90, 0.88, 0.98]], EdgeForm[None],
  Rectangle[{-0.08, 0.02}, {1.08, 0.98}, RoundingRadius -> 0.10],
  (* Unit circle *)
  RGBColor[0.45, 0.40, 0.65], AbsoluteThickness[1],
  Circle[{0.50, 0.50}, 0.35],
  (* Cross-hairs (dashed) *)
  GrayLevel[0.65], AbsoluteThickness[0.5], AbsoluteDashing[{2, 2}],
  Line[{{0.15, 0.50}, {0.85, 0.50}}],
  Line[{{0.50, 0.15}, {0.50, 0.85}}],
  (* Bloch vector arrow *)
  If[TrueQ[data["HasTomography"]],
    With[{bv = data["BlochVector"]},
      {RGBColor[0.20, 0.40, 0.85], AbsoluteThickness[2],
       Arrowheads[0.14],
       Arrow[{{0.50, 0.50}, {0.50 + 0.32 bv[[1]], 0.50 + 0.32 bv[[3]]}}]}
    ],
    {}
  ]
}, ImageSize -> {35, 35},
   PlotRange -> {{-0.15, 1.15}, {-0.05, 1.05}},
   Background -> None];

IQAnalysis /: MakeBoxes[obj : IQAnalysis[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[IQAnalysis,
    obj, iIQAnalysisIcon[data],
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"bases: ", StringRiffle[data["Bases"], ", "]}],
       BoxForm`SummaryItem[{"shots: ",
         With[{nv = Values[data["NShots"]]},
           If[Equal @@ nv,
             Row[{First[nv], "\[Times]", Length[nv]}],
             StringRiffle[ToString /@ nv, ", "]]]}]},
      If[TrueQ[data["HasTomography"]],
        {BoxForm`SummaryItem[{"|R|: ", NumberForm[N@data["BlochVectorMagnitude"], {3, 3}]}],
         BoxForm`SummaryItem[{"purity: ", NumberForm[N@data["Purity"], {3, 3}]}]},
        Nothing
      ]
    },
    (* Expanded (click to open) *)
    {
      If[TrueQ[data["HasTomography"]],
        {BoxForm`SummaryItem[{Row[{Subscript["\[Sigma]", "x"], ": "}],
           NumberForm[N@data["SigmaX"], {4, 3}]}],
         BoxForm`SummaryItem[{Row[{Subscript["\[Sigma]", "y"], ": "}],
           NumberForm[N@data["SigmaY"], {4, 3}]}]},
        Nothing
      ],
      If[TrueQ[data["HasTomography"]],
        {BoxForm`SummaryItem[{Row[{Subscript["\[Sigma]", "z"], ": "}],
           NumberForm[N@data["SigmaZ"], {4, 3}]}],
         BoxForm`SummaryItem[{"MLE: ",
           If[TrueQ[data["MLEConverged"]], "converged", "not converged"]}]},
        Nothing
      ],
      If[TrueQ[data["HasTomography"]],
        {BoxForm`SummaryItem[{"\[Theta]: ",
           Row[{NumberForm[data["StateAngle"] 180.0 / Pi, {4, 1}], "\[Degree]"}]}],
         BoxForm`SummaryItem[{"\[Phi]: ",
           Row[{NumberForm[data["StatePhase"] 180.0 / Pi, {4, 1}], "\[Degree]"}]}]},
        Nothing
      ],
      {BoxForm`SummaryItem[{"warnings: ",
         If[data["Warnings"] === {}, "none",
            StringRiffle[data["Warnings"], "; "]]}]}
    },
    StandardForm
  ] /; AssociationQ[data];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  IQBlochSpherePlot — convenience accessor                                 *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* IQAnalysis options are string-keyed; plot options are symbol-keyed *)
iSplitOptions[opts___Rule] :=
  Module[{all = {opts}, iqOpts, plotOpts},
    iqOpts = Select[all, StringQ[First[#]] &];
    plotOpts = Select[all, !StringQ[First[#]] &];
    {iqOpts, plotOpts}
  ];

IQBlochSpherePlot::bases = "IQBlochSpherePlot needs measurements in all three bases x, y and z; the data has `1`.";

IQBlochSpherePlot[iq_IQAnalysis, opts___Rule] :=
  Module[{legendOpt, rest, dist, blochLabeled, innerGraphics, label, plot},
    legendOpt = PlotLegends /. {opts} /. {PlotLegends -> None};
    rest = FilterRules[{opts}, Except[PlotLegends]];
    dist = iq["BlochDistributionPlot"];
    If[MissingQ[dist],
      Message[IQBlochSpherePlot::bases, iq["Bases"]];
      Return[$Failed, Module]];
    blochLabeled = dist["BlochSphere"];
    (* Extract inner Graphics3D and label from Labeled wrapper *)
    innerGraphics = First[blochLabeled];
    label = blochLabeled[[2]];
    plot = Labeled[
      Show[innerGraphics, Sequence @@ rest,
        SphericalRegion -> False, PlotRangePadding -> None,
        ImagePadding -> 1, Method -> {"ShrinkWrap" -> True},
        ImageSize -> Medium],
      label, Top];
    If[legendOpt === Automatic,
      Legended[plot, BarLegend[
        {ColorData["SunsetColors"][1 - # / 1.5] &, {0, dist["MahalanobisScale"]}},
        LegendLabel -> "Mahalanobis d",
        LabelStyle -> {FontSize -> 10}]],
      plot
    ]
  ];

IQBlochSpherePlot[data : _Association | _Tabular | _IQSyntheticData, opts___Rule] :=
  With[{split = iSplitOptions[opts]},
    IQBlochSpherePlot[IQAnalysis[data, Sequence @@ split[[1]]], Sequence @@ split[[2]]]
  ];

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  IQBlochVectorAround — convenience accessor                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

IQBlochVectorAround[iq_IQAnalysis] := iq["BlochVectorAround"];
IQBlochVectorAround[data : _Association | _Tabular | _IQSyntheticData, opts___Rule] := IQBlochVectorAround[IQAnalysis[data, opts]];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  IQSyntheticData — Synthetic IQ shot generator for testing IQAnalysis     *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* ── Messages ── *)

IQSyntheticData::badbloch =
  "Bloch vector `1` has magnitude `2` > 1. Must satisfy |r| \[LessEqual] 1.";

IQSyntheticData::badopts =
  "Invalid value for \"`1`\": `2`.";

IQSyntheticData::unknownopt =
  "Unknown option(s) `1`. Valid options: `2`.";

IQSyntheticData::badrho =
  "Input must be a 2\[Times]2 Hermitian, positive-semidefinite matrix with trace 1.";


(* ── Defaults ── *)

$iqSyntheticDefaults = <|
  (* Sampling *)
  "NShots"                       -> 2000,
  "NCalibrationShots"            -> 1000,
  "Bases"                        -> {"x", "y", "z"},
  "IncludeCalibration"           -> True,
  "RandomSeed"                   -> None,

  (* Stage 3: Blob geometry (readout hardware) *)
  "BlobSeparation"               -> 1.0,
  "SNR"                          -> 4.0,
  "ReadoutAngle"                 -> 0.0,
  "ExcitedBroadening"            -> 1.2,
  "CovarianceShape"              -> "Circular",

  (* Stage 1: State preparation errors *)
  "ResetError"                   -> 0.0,
  "GateDepolarization"           -> 0.015,
  "IdleDephasing"                -> 0.0,

  (* Stage 2: Readout dynamics *)
  "T1DecayProbability"           -> 0.03,
  "T1DecayModel"                 -> "WeightedCentroid",
  "MeasurementInducedExcitation" -> 0.0
|>;


(* ── Internal helpers ── *)

iValidateSyntheticBlochVector[r : {rx_, ry_, rz_}] :=
  Module[{mag = Norm[r]},
    If[mag > 1.0 + 1.0*^-10,
      Message[IQSyntheticData::badbloch, r, mag]; False,
      True
    ]
  ];

(* Apply Stage 1 errors to Bloch vector before computing populations.
   Physics chain: Reset -> Gate -> Idle dephasing.
   - ResetError p_r: fraction of shots that start in |1> instead of |0>.
     Effective: rz -> rz * (1 - 2*p_r)  (mixes toward maximally mixed along z).
     Also scales rx, ry by (1 - 2*p_r) since reset error is a partial
     depolarization toward |0><0| which destroys coherence.
   - GateDepolarization eps: depolarizing channel r -> (1 - 2*eps) * r.
   - IdleDephasing f in [0,1]: T2* factor. rx -> f*rx, ry -> f*ry, rz unchanged. *)
iApplyPreparationErrors[{rx_, ry_, rz_}, resetErr_, gateDepol_, idleDephasing_] :=
  Module[{r1, r2, r3},
    (* Reset error: partial depolarization *)
    r1 = (1.0 - 2.0 * resetErr) * {rx, ry, rz};
    (* Gate depolarization *)
    r2 = (1.0 - 2.0 * gateDepol) * r1;
    (* Idle dephasing: only transverse components decay *)
    r3 = {(1.0 - idleDephasing) * r2[[1]],
           (1.0 - idleDephasing) * r2[[2]],
           r2[[3]]};
    r3
  ];

(* Pure Bloch-to-population converter (no error model — errors already applied) *)
iBlochToPopulations[{rx_, ry_, rz_}, basis_String] :=
  Module[{comp, p0, p1},
    comp = Switch[basis, "x", rx, "y", ry, "z", rz];
    p0 = (1.0 + comp) / 2.0;
    p1 = 1.0 - p0;
    {p0, p1}
  ];

iComputeSyntheticCentroids[separation_, angle_] :=
  Module[{rot = RotationMatrix[angle]},
    {rot . {-separation / 2.0, 0.0}, rot . {separation / 2.0, 0.0}}
  ];

iComputeSyntheticCovariances[separation_, snr_, broadening_, shape_] :=
  Module[{sigmaWidth, sigma0, sigma1},
    sigmaWidth = separation / (Sqrt[2.0] * snr);
    sigma0 = Switch[shape,
      "Circular",
        sigmaWidth^2 * IdentityMatrix[2],
      _List, (* {"Elliptical", aspectRatio} *)
        With[{ar = shape[[2]]},
          DiagonalMatrix[{sigmaWidth^2, (sigmaWidth * ar)^2}]
        ],
      _,
        sigmaWidth^2 * IdentityMatrix[2]
    ];
    sigma1 = broadening^2 * sigma0;
    {sigma0, sigma1}
  ];

(* Generate synthetic IQ shots with physics-based readout dynamics.
   t1Model: "BinaryFlip" | "WeightedCentroid"

   WeightedCentroid physics:
   The final IQ value = (1/T) integral_0^T alpha_cond(t) dt + noise.
   If qubit decays from |1> to |0> at time t_j during readout:
     Signal = (t_j/T) * mu1 + (1 - t_j/T) * mu0
   where t_j ~ truncated Exp(1/T1) on [0, T_read].
   This creates the characteristic asymmetric tail between blobs.

   BinaryFlip: decayed shots collapse entirely to mu0 (no intermediate
   integration — useful for the simplest hard-classification benchmark). *)

iGenerateSyntheticShots[n_, p0_, p1_, mu0_, mu1_, sigma0_, sigma1_,
                         t1Decay_, mie_, t1Model_String] :=
  Module[{labels, pts, initialLabels,
          idx0, idx1, n0, n1,
          decayedMask, mieMask, jumpFracs,
          sig0Width, sig1Width},

    (* Draw ideal state labels from populations *)
    labels = RandomChoice[{p0, p1} -> {0, 1}, n];
    initialLabels = labels;  (* save pre-readout labels *)

    (* Initialize per-shot tracking *)
    decayedMask = ConstantArray[0, n];  (* 1 = T1 decay occurred *)
    mieMask     = ConstantArray[0, n];  (* 1 = MIE occurred *)
    jumpFracs   = ConstantArray[-1.0, n]; (* fraction of T in |1>, -1 = not applicable *)

    pts = ConstantArray[{0., 0.}, n];

    (* Extract scalar sigma widths for interpolation *)
    sig0Width = Sqrt[sigma0[[1, 1]]];
    sig1Width = Sqrt[sigma1[[1, 1]]];

    (* --- Process |1> shots: T1 decay during readout --- *)
    idx1 = Flatten @ Position[labels, 1];
    n1 = Length[idx1];
    If[n1 > 0 && t1Decay > 0,
      Module[{coins, decayIdx, nDecay, stayIdx, nStay},
        coins = RandomReal[1, n1];
        decayIdx = Pick[Range[n1], UnitStep[t1Decay - coins], 1];
        nDecay = Length[decayIdx];
        stayIdx = Complement[Range[n1], decayIdx];
        nStay = Length[stayIdx];

        (* Mark decayed shots *)
        If[nDecay > 0, decayedMask[[idx1[[decayIdx]]]] = 1];

        (* Non-decayed |1> shots: standard draw from excited blob *)
        If[nStay > 0,
          pts[[idx1[[stayIdx]]]] =
            RandomVariate[MultinormalDistribution[mu1, sigma1], nStay];
          jumpFracs[[idx1[[stayIdx]]]] = 1.0;  (* full time in |1> *)
        ];

        (* Decayed |1> shots *)
        If[nDecay > 0,
          Switch[t1Model,
            "BinaryFlip",
              (* BinaryFlip: all decayed shots collapse to the ground blob *)
              pts[[idx1[[decayIdx]]]] =
                RandomVariate[MultinormalDistribution[mu0, sigma0], nDecay];
              jumpFracs[[idx1[[decayIdx]]]] = 0.0;
            ,
            "WeightedCentroid",
              (* Draw jump times from truncated exponential.
                 CDF inversion: t_j = -T1 * Log(1 - u * (1 - Exp(-Tread/T1)))
                 Since we work with probabilities (not absolute times), we use
                 p_decay = 1 - Exp(-Tread/T1) and normalize:
                 fraction f = t_j / T_read in [0, 1] *)
              Module[{u, fracs, centroids, sigWidths, noise},
                u = RandomReal[1, nDecay];
                (* Inverse CDF of truncated exponential, mapped to [0,1] fraction.
                   Edge case: t1Decay >= 1.0 means T1/T_read -> 0, all jumps at t=0 *)
                fracs = If[t1Decay >= 1.0,
                  ConstantArray[0.0, nDecay],
                  With[{pSurv = 1.0 - t1Decay},
                    Log[1.0 - u * t1Decay] / Log[pSurv]
                  ]
                ];
                fracs = Clip[fracs, {0.0, 1.0}];
                jumpFracs[[idx1[[decayIdx]]]] = fracs;

                (* Per-shot centroid: f*mu1 + (1-f)*mu0 *)
                centroids = Outer[Times, fracs, mu1] +
                            Outer[Times, (1.0 - fracs), mu0];

                (* Per-shot noise width: interpolated *)
                sigWidths = Sqrt[fracs * sig1Width^2 + (1.0 - fracs) * sig0Width^2];

                (* Draw standard normal, scale per-shot *)
                noise = RandomVariate[NormalDistribution[], {nDecay, 2}];
                pts[[idx1[[decayIdx]]]] = centroids + noise * Transpose[{sigWidths, sigWidths}];
              ];
          ];
        ];
      ];,
      (* No T1 decay: all |1> shots go to excited blob *)
      If[n1 > 0,
        pts[[idx1]] = RandomVariate[MultinormalDistribution[mu1, sigma1], n1];
        jumpFracs[[idx1]] = 1.0;
      ];
    ];

    (* --- Process |0> shots: measurement-induced excitation --- *)
    idx0 = Flatten @ Position[labels, 0];
    n0 = Length[idx0];
    If[n0 > 0 && mie > 0,
      Module[{coins, excIdx, nExc, stayIdx, nStay},
        coins = RandomReal[1, n0];
        excIdx = Pick[Range[n0], UnitStep[mie - coins], 1];
        nExc = Length[excIdx];
        stayIdx = Complement[Range[n0], excIdx];
        nStay = Length[stayIdx];

        (* Mark MIE shots *)
        If[nExc > 0, mieMask[[idx0[[excIdx]]]] = 1];

        (* Non-excited |0> shots: standard ground blob *)
        If[nStay > 0,
          pts[[idx0[[stayIdx]]]] =
            RandomVariate[MultinormalDistribution[mu0, sigma0], nStay];
          jumpFracs[[idx0[[stayIdx]]]] = 0.0;
        ];

        (* MIE shots: mirror of T1 decay *)
        If[nExc > 0,
          Switch[t1Model,
            "BinaryFlip",
              pts[[idx0[[excIdx]]]] =
                RandomVariate[MultinormalDistribution[mu1, sigma1], nExc];
              jumpFracs[[idx0[[excIdx]]]] = 1.0;
            ,
            "WeightedCentroid",
              Module[{u, fracs, centroids, sigWidths, noise},
                u = RandomReal[1, nExc];
                fracs = If[mie >= 1.0,
                  ConstantArray[0.0, nExc],
                  With[{pSurv = 1.0 - mie},
                    Log[1.0 - u * mie] / Log[pSurv]
                  ]
                ];
                fracs = Clip[fracs, {0.0, 1.0}];
                (* f = fraction of time in |1> after excitation *)
                jumpFracs[[idx0[[excIdx]]]] = fracs;

                (* Centroids: start at mu0, move toward mu1 *)
                centroids = Outer[Times, (1.0 - fracs), mu0] +
                            Outer[Times, fracs, mu1];
                sigWidths = Sqrt[(1.0 - fracs) * sig0Width^2 + fracs * sig1Width^2];
                noise = RandomVariate[NormalDistribution[], {nExc, 2}];
                pts[[idx0[[excIdx]]]] = centroids + noise * Transpose[{sigWidths, sigWidths}];
              ];
          ];
        ];
      ];,
      (* No MIE: all |0> shots go to ground blob *)
      If[n0 > 0,
        pts[[idx0]] = RandomVariate[MultinormalDistribution[mu0, sigma0], n0];
        jumpFracs[[idx0]] = 0.0;
      ];
    ];

    <|
      "i"            -> pts[[All, 1]],
      "q"            -> pts[[All, 2]],
      "labels"       -> initialLabels,     (* pre-readout labels *)
      "DecayedMask"  -> decayedMask,       (* which |1> shots decayed *)
      "MIEMask"      -> mieMask,           (* which |0> shots got excited *)
      "JumpFractions" -> jumpFracs         (* fraction of T_read in |1> *)
    |>
  ];


(* ── Main constructor ── *)

iConstructIQSyntheticData[blochVec : {rx_, ry_, rz_}, opts_Association] :=
  Module[
    {nShots, nCal, snr, angle, t1Decay, resetErr, gateDepol, idleDephasing,
     t1Model, mie, broadening, sep, covShape, bases, inclCal,
     effBloch, effRx, effRy, effRz,
     mu0, mu1, sigma0, sigma1,
     measData, calData, groundTruth,
     idealPops, effectivePops, trueLabels, decayedMasks, mieMasks, jumpFracs,
     rho},

    (* Extract resolved options *)
    nShots         = opts["NShots"];
    nCal           = opts["NCalibrationShots"];
    snr            = opts["SNR"];
    angle          = opts["ReadoutAngle"];
    t1Decay        = opts["T1DecayProbability"];
    resetErr       = opts["ResetError"];
    gateDepol      = opts["GateDepolarization"];
    idleDephasing  = opts["IdleDephasing"];
    t1Model        = opts["T1DecayModel"];
    mie            = opts["MeasurementInducedExcitation"];
    broadening     = opts["ExcitedBroadening"];
    sep            = opts["BlobSeparation"];
    covShape       = opts["CovarianceShape"];
    bases          = opts["Bases"];
    inclCal        = opts["IncludeCalibration"];

    (* Stage 1: Apply preparation errors to Bloch vector *)
    effBloch = iApplyPreparationErrors[{rx, ry, rz}, resetErr, gateDepol, idleDephasing];
    {effRx, effRy, effRz} = effBloch;

    (* Compute blob geometry *)
    {mu0, mu1}       = iComputeSyntheticCentroids[sep, angle];
    {sigma0, sigma1}  = iComputeSyntheticCovariances[sep, snr, broadening, covShape];

    (* Generate shots per basis *)
    {idealPops, effectivePops, trueLabels, decayedMasks, mieMasks, jumpFracs, measData} = Module[
      {idealComp = <|"x" -> rx, "y" -> ry, "z" -> rz|>,
       effComp   = <|"x" -> effRx, "y" -> effRy, "z" -> effRz|>},
      Transpose @ Map[
        Function[b, Module[{p0p1, p0, p1, result, rIdeal},
          rIdeal = idealComp[b];
          p0p1 = iBlochToPopulations[effBloch, b];
          {p0, p1} = p0p1;
          result = iGenerateSyntheticShots[nShots, p0, p1, mu0, mu1,
                     sigma0, sigma1, t1Decay, mie, t1Model];
          {b -> {(1.0 + rIdeal) / 2.0, (1.0 - rIdeal) / 2.0},
           b -> {p0, p1},
           b -> result["labels"],
           b -> result["DecayedMask"],
           b -> result["MIEMask"],
           b -> result["JumpFractions"],
           b -> <|"i" -> result["i"], "q" -> result["q"]|>}
        ]],
        bases
      ] // Map[Association]
    ];

    (* Generate calibration data.
       Calibration uses pure ground/excited states with only readout errors
       (no gate depolarization — calibration pulses are separate). *)
    calData = If[TrueQ[inclCal],
      Module[{gnd, exc},
        gnd = iGenerateSyntheticShots[nCal, 1.0, 0.0, mu0, mu1,
                sigma0, sigma1, t1Decay, mie, t1Model];
        exc = iGenerateSyntheticShots[nCal, 0.0, 1.0, mu0, mu1,
                sigma0, sigma1, t1Decay, mie, t1Model];
        <|
          "ground"  -> <|"i" -> gnd["i"], "q" -> gnd["q"]|>,
          "excited" -> <|"i" -> exc["i"], "q" -> exc["q"]|>
        |>
      ],
      None
    ];

    (* Density matrix from original (ideal) Bloch vector *)
    rho = (IdentityMatrix[2] +
            rx * PauliMatrix[1] + ry * PauliMatrix[2] + rz * PauliMatrix[3]) / 2.0;

    (* Assemble ground truth *)
    groundTruth = <|
      "BlochVector"            -> blochVec,
      "EffectiveBlochVector"   -> effBloch,
      "DensityMatrix"          -> rho,
      "Populations"            -> idealPops,
      "EffectivePopulations"   -> effectivePops,
      "TrueLabels"             -> trueLabels,
      "DecayedMask"            -> decayedMasks,
      "MIEMask"                -> mieMasks,
      "JumpFractions"          -> jumpFracs,
      "Centroids"              -> {mu0, mu1},
      "Covariances"            -> {sigma0, sigma1},
      "ReadoutAngle"           -> angle,
      "SNR"                    -> snr,
      "BlobSeparation"         -> sep,
      "T1DecayModel"           -> t1Model
    |>;

    IQSyntheticData[<|
      "MeasurementData"  -> measData,
      If[calData =!= None, "CalibrationData" -> calData, Nothing],
      "GroundTruth"      -> groundTruth,
      "Parameters"       -> opts,
      "Bases"            -> bases
    |>]
  ];


(* ── Public entry points ── *)

(* Primary form: Bloch vector *)
IQSyntheticData[blochVec : {_?NumericQ, _?NumericQ, _?NumericQ}, opts___Rule] :=
  Module[{resolved, unknown},
    If[!iValidateSyntheticBlochVector[blochVec], Return[$Failed]];
    (* Validate option keys *)
    unknown = Complement[Keys[Association[{opts}]], Keys[$iqSyntheticDefaults]];
    If[unknown =!= {},
      Message[IQSyntheticData::unknownopt, unknown,
              Keys[$iqSyntheticDefaults]];
      Return[$Failed]
    ];
    resolved = Join[$iqSyntheticDefaults, Association[{opts}]];
    With[{seed = resolved["RandomSeed"]},
      If[seed === None,
        iConstructIQSyntheticData[N[blochVec], resolved],
        BlockRandom[
          iConstructIQSyntheticData[N[blochVec], resolved],
          RandomSeeding -> seed
        ]
      ]
    ]
  ];

(* Physics-derived form: TransmonSystem + DispersiveReadout.
   Derives blob geometry, SNR, T1 decay, and readout angle from physics.
   Accepts optional "MeasurementEfficiency" -> eta (default 1.0). *)
IQSyntheticData[blochVec : {_?NumericQ, _?NumericQ, _?NumericQ},
                sys_TransmonSystem, dr_DispersiveReadout, opts___Rule] :=
  Module[{t1, kappa, tRead, alpha0SS, alpha1SS,
          separation, readoutAngle, eta, sigmaWidth, snr,
          t1DecayProb, derivedOpts, userOpts},
    t1       = sys["T1"];
    kappa    = dr["Kappa"];
    tRead    = dr["ReadoutDuration"];
    alpha0SS = dr["SteadyState", "Alpha0"];
    alpha1SS = dr["SteadyState", "Alpha1"];

    (* Blob geometry from pointer states *)
    separation   = Abs[alpha1SS - alpha0SS];
    readoutAngle = Arg[alpha1SS - alpha0SS];

    (* Measurement efficiency: user-provided or quantum-limited *)
    userOpts = Association[{opts}];
    eta = Lookup[userOpts, "MeasurementEfficiency", 1.0];

    (* SNR from physics: SNR = D \[CenterDot] Sqrt[\[Kappa] \[Eta] T_read / 2]  with D = |\[Alpha]_e \[Minus] \[Alpha]_g|.
       Krantz19 Eq. (RO-signal) / Gambetta07 Eq. (signal); the matched-filter
       integrated signal accumulates as Sqrt[\[CapitalGamma]_ci T] and \[CapitalGamma]_ci = \[Eta] \[Kappa] D\.b2 / 2. *)
    snr = If[kappa * eta * tRead > 0,
      separation * Sqrt[kappa * eta * tRead / 2.0],
      4.0  (* fallback *)
    ];

    (* T1 decay probability during readout *)
    t1DecayProb = 1.0 - Exp[-tRead / t1];

    (* Build derived options — user opts override *)
    derivedOpts = <|
      "BlobSeparation"    -> separation,
      "SNR"               -> snr,
      "ReadoutAngle"      -> readoutAngle,
      "T1DecayProbability" -> t1DecayProb
    |>;

    (* Forward to primary constructor, user opts take precedence *)
    IQSyntheticData[blochVec,
      Sequence @@ Normal @ Join[derivedOpts,
        KeyDrop[userOpts, "MeasurementEfficiency"]]]
  ];

(* TransmonSystem-only form: pull T1 and use DR readout duration if available *)
IQSyntheticData[blochVec : {_?NumericQ, _?NumericQ, _?NumericQ},
                sys_TransmonSystem, opts___Rule] :=
  Module[{t1, readoutDur, decayProb},
    t1 = sys["T1"];
    readoutDur = 1.0*^-6;  (* default 1 us *)
    decayProb = 1.0 - Exp[-readoutDur / t1];
    IQSyntheticData[blochVec, "T1DecayProbability" -> decayProb, opts]
  ];

(* Density matrix form *)
IQSyntheticData[rho_?MatrixQ, opts___Rule] :=
  Module[{r},
    If[!MatchQ[Dimensions[rho], {2, 2}] || Abs[Tr[rho] - 1.0] > 0.01,
      Message[IQSyntheticData::badrho]; Return[$Failed]
    ];
    r = {
      Re[Tr[rho . PauliMatrix[1]]],
      Re[Tr[rho . PauliMatrix[2]]],
      Re[Tr[rho . PauliMatrix[3]]]
    };
    IQSyntheticData[r, opts]
  ];


(* ── Property Dispatch ── *)

$iqSyntheticPropertyFunctions = <|
  "MeasurementData" -> Function[data,
    Module[{md = data["MeasurementData"], bases, cols},
      bases = Keys[md];
      cols = Flatten[
        {ExtendedKey[#, "i"] -> md[#, "i"],
         ExtendedKey[#, "q"] -> md[#, "q"]} & /@ bases];
      ToTabular[cols, "Columns"]
    ]
  ],
  "CalibrationData" -> Function[data,
    Module[{cd = data["CalibrationData"]},
      If[!AssociationQ[cd], Return[Missing["NotAvailable"]]];
      ToTabular[{
        ExtendedKey["ground", "i"]  -> cd["ground", "i"],
        ExtendedKey["ground", "q"]  -> cd["ground", "q"],
        ExtendedKey["excited", "i"] -> cd["excited", "i"],
        ExtendedKey["excited", "q"] -> cd["excited", "q"]
      }, "Columns"]
    ]
  ],
  "ForIQAnalysis" -> Function[data,
    Module[{calOpt},
      calOpt = If[KeyExistsQ[data, "CalibrationData"],
        {"CalibrationData" -> data["CalibrationData"],
         "SignConvention" -> "Calibration"},
        {}
      ];
      Prepend[calOpt, data["MeasurementData"]]
    ]
  ],
  "RunIQAnalysis" -> Function[data,
    Module[{args},
      args = $iqSyntheticPropertyFunctions["ForIQAnalysis"][data];
      IQAnalysis[First[args], Sequence @@ Rest[args]]
    ]
  ],
  "Properties" -> Function[data,
    Sort @ DeleteDuplicates @ Join[Keys[data],
      {"Properties", "PropertyGuide", "ForIQAnalysis", "RunIQAnalysis"}
    ]
  ],
  "PropertyGuide" -> Function[data,
    Dataset[{
      <|"Property" -> "MeasurementData", "Type" -> "Tabular",
        "Description" -> "Tabular with ExtendedKey[basis, \"i\"|\"q\"] columns, IQAnalysis-ready"|>,
      <|"Property" -> "CalibrationData", "Type" -> "Tabular",
        "Description" -> "Tabular with ExtendedKey[state, \"i\"|\"q\"] columns (if IncludeCalibration->True)"|>,
      <|"Property" -> "GroundTruth", "Type" -> "Association",
        "Description" -> "Known parameters: BlochVector, DensityMatrix, Populations, Centroids, Covariances, SNR, etc."|>,
      <|"Property" -> "Parameters", "Type" -> "Association",
        "Description" -> "Resolved option values used to generate the data"|>,
      <|"Property" -> "Bases", "Type" -> "List",
        "Description" -> "Measurement bases included (subset of {\"x\",\"y\",\"z\"})"|>,
      <|"Property" -> "ForIQAnalysis", "Type" -> "List",
        "Description" -> "Arguments suitable for IQAnalysis[]: {measData, opts...}"|>,
      <|"Property" -> "RunIQAnalysis", "Type" -> "IQAnalysis",
        "Description" -> "Run IQAnalysis on the synthetic data; accepts extra opts: syn[\"RunIQAnalysis\", opts]"|>,
      <|"Property" -> "Properties", "Type" -> "List",
        "Description" -> "List of available property names"|>,
      <|"Property" -> "PropertyGuide", "Type" -> "Dataset",
        "Description" -> "This guide"|>
    }]
  ]
|>;

IQSyntheticData[data_Association][key_String] :=
  With[{fn = Lookup[$iqSyntheticPropertyFunctions, key, None]},
    If[fn === None,
      Lookup[data, key, Missing["KeyAbsent", key]],
      (* No Check[]: informational messages (FindMinimum::lstol, etc.) must
         not be misinterpreted as failures. Real failures return $Failed. *)
      With[{result = fn[data]},
        If[result === $Failed, Missing["PropertyError", key], result]
      ]
    ]
  ];

(* Multi-key accessor for MeasurementData/CalibrationData: bypass Tabular conversion,
   access internal Association directly so syn["MeasurementData","z","i"] returns a list *)
IQSyntheticData[data_Association][key : ("MeasurementData" | "CalibrationData"), rest__String] :=
  Module[{top = data[key]},
    If[!AssociationQ[top], Missing["KeyAbsent", key], top[rest]]
  ];

(* Multi-key accessor: syn["GroundTruth", "Centroids"], etc. *)
IQSyntheticData[data_Association][key_String, rest__String] :=
  Module[{top},
    top = IQSyntheticData[data][key];
    If[MatchQ[top, _Missing], top, top[rest]]
  ];

(* RunIQAnalysis with extra options forwarded to IQAnalysis *)
IQSyntheticData[data_Association]["RunIQAnalysis", opts__Rule] :=
  Module[{args},
    args = $iqSyntheticPropertyFunctions["ForIQAnalysis"][data];
    IQAnalysis[First[args], Sequence @@ Rest[args], opts]
  ];


(* ── Format Box ── *)

iIQSyntheticIcon[data_] := Graphics[
  {EdgeForm[GrayLevel[0.7]], FaceForm[GrayLevel[0.95]],
   Rectangle[{0, 0}, {1, 1}, RoundingRadius -> 0.1],
   (* Two blobs *)
   {RGBColor[0.3, 0.6, 0.9], Opacity[0.7], Disk[{0.3, 0.55}, 0.15]},
   {RGBColor[0.9, 0.4, 0.3], Opacity[0.7], Disk[{0.7, 0.45}, 0.15]}
  },
  ImageSize -> {35, 35},
  PlotRange -> {{-0.05, 1.05}, {-0.05, 1.05}},
  Background -> None
];

IQSyntheticData /: MakeBoxes[obj : IQSyntheticData[data_Association], StandardForm] :=
  BoxForm`ArrangeSummaryBox[IQSyntheticData,
    obj, iIQSyntheticIcon[data],
    (* Always visible *)
    {
      {BoxForm`SummaryItem[{"Bloch: ",
         Row[NumberForm[N@#, {3, 2}] & /@ data["GroundTruth", "BlochVector"],
             ", "]}]},
      {BoxForm`SummaryItem[{"bases: ", StringRiffle[data["Bases"], ", "]}],
       BoxForm`SummaryItem[{"shots: ",
         data["Parameters", "NShots"]}]}
    },
    (* Expanded *)
    {
      {BoxForm`SummaryItem[{"SNR: ", data["Parameters", "SNR"]}],
       BoxForm`SummaryItem[{"angle: ",
         Row[{NumberForm[data["Parameters", "ReadoutAngle"] * 180.0 / Pi, {4, 1}],
              "\[Degree]"}]}]},
      {BoxForm`SummaryItem[{"T1 decay: ", data["Parameters", "T1DecayProbability"]}],
       BoxForm`SummaryItem[{"gate depol: ", data["Parameters", "GateDepolarization"]}]},
      {BoxForm`SummaryItem[{"T1 model: ", data["Parameters", "T1DecayModel"]}],
       If[data["Parameters", "MeasurementInducedExcitation"] > 0,
         BoxForm`SummaryItem[{"MIE: ", data["Parameters", "MeasurementInducedExcitation"]}],
         Nothing
       ]},
      If[KeyExistsQ[data, "CalibrationData"],
        {BoxForm`SummaryItem[{"cal shots: ", data["Parameters", "NCalibrationShots"]}]},
        Nothing
      ]
    },
    StandardForm
  ] /; AssociationQ[data];


