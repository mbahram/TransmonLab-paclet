(* ::Package:: *)

(* WolframQuantumComputation`TransmonLab`TransmonSpectrumImpl` — Exact charge-basis diagonalization *)
(* Cooper-pair box / transmon Hamiltonian: H = 4EC(n - ng)^2 - EJ cos(phi) *)
(* Provides exact eigenvalues, eigenvectors, matrix elements, charge dispersion, *)
(* and analytic approximations for comparison. *)
(* References: Bishop10 (arXiv:1007.3520) §2.2–2.3, Girvin14 §4, Koch07 *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[TransmonSpectrum]
PackageExport[CPBHamiltonian]
PackageExport[ChargeMatrixElement]
PackageExport[TransmonFrequency]
PackageExport[TransmonAnharmonicity]
PackageExport[ChargeDispersion]
PackageExport[TransmonCoupling]
PackageExport[DispersiveShiftExact]
PackageExport[TransmonFrequencyApprox]
PackageExport[TransmonAnharmonicityApprox]
PackageExport[ChargeDispersionWKB]
PackageExport[ChargeMatrixElementApprox]
PackageExport[CPBSpectrumPlot]
PackageExport[TransmonRegimePlot]

TransmonSpectrum::undefprop = "property `` is undefined for this spectrum";

TransmonSpectrum::failprop = "property `` failed with ``";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer A: Core Numerical — Charge-Basis Diagonalization                    *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* CPBHamiltonian[ejec, ng, nmax]
   Builds the (2*nmax+1) × (2*nmax+1) tridiagonal Hamiltonian in the charge basis.
   Matrix elements in units of EC:
     diagonal: 4(m - ng)^2   for m = -nmax ... nmax
     off-diag: -(EJ/EC)/2    (Josephson tunneling)
   Returns a SparseArray (real, symmetric, tridiagonal). *)

CPBHamiltonian[ejec_?NumericQ, ng_ : 0, nmax_Integer : 20] :=
  Module[{dim = 2 nmax + 1, diag, offDiag},
    diag = Table[4.0 (m - ng)^2, {m, -nmax, nmax}];
    offDiag = ConstantArray[-N[ejec] / 2.0, dim - 1];
    SparseArray[{
      Band[{1, 1}] -> diag,
      Band[{1, 2}] -> offDiag,
      Band[{2, 1}] -> offDiag
    }, {dim, dim}]
  ];


(* TransmonSpectrum[ejec, nLevels, opts]
   Diagonalize the CPB Hamiltonian and return a spectrum object.
   Eigenvalues in units of EC, shifted so E0 = 0.
   Options:
     "ChargeOffset" -> 0      (gate offset charge ng)
     "ChargeMax"    -> 20     (charge-basis truncation nmax) *)

Options[TransmonSpectrum] = {
  "ChargeOffset" -> 0,    (* gate offset charge ng *)
  "ChargeMax"    -> 20    (* charge-basis truncation nmax *)
};

TransmonSpectrum[ejec_?NumericQ, nLevels_Integer : 4, opts : OptionsPattern[]] :=
  Module[{ng, nmax, ham, evals, evecs, sorted, kept, nMat, chargeNums, dim},
    ng   = OptionValue["ChargeOffset"];
    nmax = OptionValue["ChargeMax"];

    ham = CPBHamiltonian[ejec, ng, nmax];
    {evals, evecs} = Eigensystem[N[ham]];

    (* Sort by eigenvalue ascending *)
    sorted = SortBy[Transpose[{evals, evecs}], First];
    kept = sorted[[;; Min[nLevels, Length[sorted]]]];

    evals = kept[[All, 1]];
    evecs = kept[[All, 2]];

    (* Shift so E0 = 0 *)
    evals = evals - evals[[1]];

    (* Normalize eigenvectors (Eigensystem should already, but be safe) *)
    evecs = Normalize /@ evecs;

    (* Enforce sign convention: largest-magnitude component positive *)
    evecs = Map[
      Function[v, If[v[[First[Ordering[Abs[v], -1]]]] < 0, -v, v]],
      evecs
    ];

    (* Precompute charge matrix elements <i|n_hat|j> via matrix multiplication.
       n_hat is diagonal in charge basis: nMat_ij = evecs_i . diag(chargeNums) . evecs_j^T
       Broadcasting: Transpose[chargeNums * Transpose[evecs]] scales each row of evecs
       by chargeNums element-wise, then a single Dot replaces nLevels^2 dot products. *)
    dim = 2 nmax + 1;
    chargeNums = N[Range[-nmax, nmax]];
    nMat = Transpose[chargeNums * Transpose[evecs]] . Transpose[evecs];

    (* Enforce <0|n_hat|1> >= 0: flip sign of |1> if needed *)
    If[nLevels >= 2 && nMat[[1, 2]] < 0,
      evecs[[2]] = -evecs[[2]];
      (* Recompute row/column 2 of nMat — vectorized Part assignment *)
      With[{row2 = Table[evecs[[2]] . (chargeNums * evecs[[j]]), {j, nLevels}]},
        nMat[[2, All]] = row2;
        nMat[[All, 2]] = row2;
      ];
    ];

    TransmonSpectrum[<|
      "EJOverEC"             -> N[ejec],
      "NLevels"              -> nLevels,
      "ChargeOffset"         -> N[ng],
      "ChargeMax"            -> nmax,
      "Eigenvalues"          -> evals,
      "Eigenvectors"         -> evecs,
      "ChargeMatrixElements" -> nMat
    |>]
  ];


(* ChargeMatrixElement[spectrum, i, j]
   Returns <i|n_hat|j> from precomputed matrix.
   0-based indexing: i=0 is ground state. *)

ChargeMatrixElement[TransmonSpectrum[data_Association], i_Integer, j_Integer] :=
  Module[{nMat = data["ChargeMatrixElements"]},
    If[i < 0 || j < 0 || i >= data["NLevels"] || j >= data["NLevels"],
      Message[ChargeMatrixElement::bounds, i, j, data["NLevels"]];
      Return[$Failed]
    ];
    nMat[[i + 1, j + 1]]
  ];

ChargeMatrixElement::bounds = "Level indices `1`, `2` out of range for `3`-level spectrum.";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer B: Derived Quantities                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* TransmonFrequency[spec]  — returns omega_01 in units of EC *)
TransmonFrequency[TransmonSpectrum[data_Association]] :=
  data["Eigenvalues"][[2]];  (* E1 - E0, with E0 already shifted to 0 *)

(* TransmonAnharmonicity[spec]  — returns alpha = omega_12 - omega_01 in units of EC *)
TransmonAnharmonicity[TransmonSpectrum[data_Association]] :=
  Module[{evals = data["Eigenvalues"]},
    If[data["NLevels"] < 3,
      Message[TransmonAnharmonicity::levels];
      Return[$Failed]
    ];
    (evals[[3]] - evals[[2]]) - evals[[2]]
  ];

TransmonAnharmonicity::levels = "At least 3 levels required to compute anharmonicity.";

(* ChargeDispersion[spec, level]
   Returns epsilon_m = E_m(ng=1/2) - E_m(ng=0) in units of EC.
   Performs a fresh diagonalization at ng=1/2 if the spectrum was computed at ng=0. *)

ChargeDispersion[TransmonSpectrum[data_Association], level_Integer : 0] :=
  Module[{ejec, nmax, nLevels, rawEvals0, rawEvals12, ham0, ham12},
    ejec    = data["EJOverEC"];
    nmax    = data["ChargeMax"];
    nLevels = data["NLevels"];

    If[level < 0 || level >= nLevels,
      Message[ChargeDispersion::bounds, level, nLevels];
      Return[$Failed]
    ];

    (* Raw (unshifted) eigenvalues at ng = 0 and ng = 1/2 *)
    ham0  = CPBHamiltonian[ejec, 0, nmax];
    ham12 = CPBHamiltonian[ejec, 0.5, nmax];
    rawEvals0  = Sort[Eigenvalues[N[ham0]]][[;; nLevels]];
    rawEvals12 = Sort[Eigenvalues[N[ham12]]][[;; nLevels]];

    rawEvals12[[level + 1]] - rawEvals0[[level + 1]]
  ];

ChargeDispersion::bounds = "Level `1` out of range for `2`-level spectrum.";

(* Convenience: ChargeDispersion[ejec, level] without pre-built spectrum *)
ChargeDispersion[ejec_?NumericQ, level_Integer : 0] :=
  ChargeDispersion[TransmonSpectrum[ejec, level + 1], level];


(* TransmonCoupling[spec, opts]
   Returns the vacuum Rabi coupling g from exact matrix elements.
   If "CouplingRatio" (Cg/CΣ) and "ResonatorFrequency" (ωr in Hz) are given,
   returns g in Hz.  Otherwise returns the dimensionless |<0|n|1>|. *)

Options[TransmonCoupling] = {
  "CouplingRatio"      -> None,
  "ResonatorFrequency" -> None,
  "EC"                 -> None
};

TransmonCoupling[TransmonSpectrum[data_Association], opts : OptionsPattern[]] :=
  Module[{ratio, omegaR, nMat01, ec, omegaQ},
    nMat01 = Abs[data["ChargeMatrixElements"][[1, 2]]];

    ratio  = OptionValue["CouplingRatio"];
    omegaR = OptionValue["ResonatorFrequency"];
    ec     = OptionValue["EC"];

    If[ratio === None || omegaR === None || ec === None,
      (* Return dimensionless matrix element *)
      nMat01,
      (* g = (Cg/CΣ) · √(ωr · ωq / 2) · |⟨0|n̂|1⟩| — Bishop10 Eq.2.47
         All frequencies in Hz (ordinary).  ωq = E₁×EC from exact diag. *)
      omegaQ = data["Eigenvalues"][[2]] * ec;
      ratio * Sqrt[omegaR * omegaQ / 2.0] * nMat01
    ]
  ];


(* DispersiveShiftExact[spec, g, omegaR, EC]
   Multi-level dispersive shift from Bishop10 Eq.2.71-2.73:
     χ = Σ_j [ g_1j^2/(ω_1j - ωr) - g_0j^2/(ω_0j - ωr) ]
   where g_ij = g * |<i|n|j>| / |<0|n|1>|  and  ω_ij = (E_i - E_j) * EC.
   All inputs in Hz.  Returns χ in Hz. *)

DispersiveShiftExact[TransmonSpectrum[data_Association],
                     g_?NumericQ, omegaR_?NumericQ, ec_?NumericQ] :=
  Module[{evals, nMat, nLevels, n01, chi, omega01, delta},
    (* Multi-level dispersive shift from second-order perturbation theory
       (Bishop10 Eq.2.70-2.73, Koch07 Eq.45):

       The per-photon cavity frequency shift for qubit in state |j⟩ is:
         χ_j = g_{j-1,j}²/(ω_{j-1,j} − ωr) − g_{j,j+1}²/(ω_{j,j+1} − ωr)

       where ω_{ij} = E_{j} − E_{i} > 0 is the POSITIVE transition frequency.
       The dispersive shift χ = (χ₁ − χ₀)/2:
         χ = g²/(ω₀₁ − ωr) + (1/2) Σ_{j≥2} [ g₀ⱼ²/(ω₀ⱼ − ωr) − g₁ⱼ²/(ω₁ⱼ − ωr) ]

       where g_{ij} = g · |⟨i|n̂|j⟩| / |⟨0|n̂|1⟩|.
       Reproduces Koch formula χ = g²α/[Δ(Δ+α)] in the two-level harmonic limit.
       All inputs in Hz (ordinary frequency).  Returns χ in Hz. *)

    evals   = data["Eigenvalues"];          (* in units of EC *)
    nMat    = data["ChargeMatrixElements"]; (* dimensionless *)
    nLevels = data["NLevels"];
    n01     = Abs[nMat[[1, 2]]];            (* |⟨0|n̂|1⟩| *)

    If[n01 == 0., Return[0.]];

    (* Leading term: g²/(ω₀₁ − ωr) = g²/Δ *)
    omega01 = evals[[2]] * ec;  (* E₁ × EC, positive *)
    delta = omega01 - omegaR;
    If[Abs[delta] < 1., Return[0.]];  (* guard: on resonance *)
    chi = g^2 / delta;

    (* Higher-level corrections: (1/2) Σ_{j≥2} [...] — independent terms summed via Table *)
    chi += Total @ Table[
      Module[{omega0j, omega1j, g0j, g1j, c = 0.},
        omega0j = evals[[j + 1]] * ec;                       (* E_j × EC, positive *)
        omega1j = (evals[[j + 1]] - evals[[2]]) * ec;        (* (E_j − E_1) × EC, positive *)
        g0j = g * Abs[nMat[[1, j + 1]]] / n01;
        g1j = g * Abs[nMat[[2, j + 1]]] / n01;

        If[Abs[omega0j - omegaR] > 1.,
          c += g0j^2 / (2.0 * (omega0j - omegaR))];
        If[Abs[omega1j - omegaR] > 1.,
          c -= g1j^2 / (2.0 * (omega1j - omegaR))];
        c
      ],
      {j, 2, nLevels - 1}  (* physics levels 2 through nLevels-1 *)
    ];

    chi
  ];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer C: Analytic Approximations (for pedagogy / comparison)              *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* Perturbative transmon frequency: ω_01/EC ≈ √(8·EJ/EC) - 1 *)
TransmonFrequencyApprox[ejec_?NumericQ] := Sqrt[8.0 * ejec] - 1.0;

(* Perturbative anharmonicity: α/EC ≈ -1 (i.e. α ≈ -EC) *)
TransmonAnharmonicityApprox[] := -1.0;

(* WKB charge dispersion (Koch07 Eq.2.5):
   ε_m / EC ≈ (-1)^m · 2^{4m+5} / m! · √(2/π) · (EJ/2EC)^{m/2 + 3/4} · e^{-√(8 EJ/EC)} *)
ChargeDispersionWKB[ejec_?NumericQ, m_Integer : 0] :=
  (-1)^m * 2^(4 m + 5) / m! * Sqrt[2.0 / Pi] *
    (ejec / 2.0)^((2 m + 3) / 4.0) *
    Exp[-Sqrt[8.0 * ejec]];

(* Perturbative charge matrix element (Bishop10 Eq.2.41):
   |<j+1|n̂|j>| ≈ √((j+1)/2) · (EJ/8EC)^{1/4} *)
ChargeMatrixElementApprox[ejec_?NumericQ, j_Integer : 0] :=
  Sqrt[(j + 1.0) / 2.0] * (ejec / 8.0)^(1.0 / 4.0);


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Layer D: Visualization                                                    *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

(* CPBSpectrumPlot[ejec, opts]
   Energy levels vs gate offset charge ng.
   Options: "NLevels" -> 6, "NGPoints" -> 201, "ChargeMax" -> 20,
            plus standard plot options. *)

Options[CPBSpectrumPlot] = DeleteDuplicatesBy[First] @ Join[
  {"NLevels" -> 6, "NGPoints" -> 201, "ChargeMax" -> 20},
  Options[ListLinePlot]
];

CPBSpectrumPlot[ejec_?NumericQ, opts : OptionsPattern[]] :=
  Module[{nLevels, nPoints, nmax, ngRange, levelCurves, plotOpts, plotData,
          defaultOpts},
    nLevels = OptionValue["NLevels"];
    nPoints = OptionValue["NGPoints"];
    nmax    = OptionValue["ChargeMax"];

    ngRange = N[Range[0, 1, 1.0 / (nPoints - 1)]];

    (* Diagonalize at each ng — keep raw eigenvalues to show charge dispersion *)
    levelCurves = Table[
      Module[{ham, evals},
        ham = CPBHamiltonian[ejec, ng0, nmax];
        evals = Sort[Eigenvalues[N[ham]]];
        evals[[;; nLevels]]
      ],
      {ng0, ngRange}
    ];

    (* Rearrange: list of curves, each curve is {ng, E} pairs *)
    plotData = Table[
      Transpose[{ngRange, levelCurves[[All, k]]}],
      {k, nLevels}
    ];

    defaultOpts = {
      Frame -> True,
      FrameLabel -> {Row[{Subscript["n", "g"], " (gate offset charge)"}], "Energy / \!\(\*SubscriptBox[\(E\), \(C\)]\)"},
      PlotLabel -> Row[{"Cooper-pair box spectrum,  ",
        Subscript["E", "J"], "/", Subscript["E", "C"], " = ",
        If[ejec >= 1, NumberForm[ejec, 4], ScientificForm[ejec, 3]]}],
      PlotLegends -> Table[Subscript["E", j], {j, 0, nLevels - 1}]
    };

    (* Filter user plot options, removing our custom keys *)
    plotOpts = FilterRules[{opts},
      Except["NLevels" | "NGPoints" | "ChargeMax"]];

    ListLinePlot[plotData, Sequence @@ Join[plotOpts, defaultOpts]]
  ];


(* TransmonRegimePlot[opts]
   Exact vs perturbative comparison as function of EJ/EC.
   Options: "EJECRange" -> {1, 100}, "NPoints" -> 50,
            "Quantity" -> "Frequency" | "Anharmonicity" | "MatrixElement" *)

Options[TransmonRegimePlot] = DeleteDuplicatesBy[First] @ Join[
  {"EJECRange" -> {1, 100}, "NPoints" -> 50, "Quantity" -> "Frequency"},
  Options[ListLinePlot]
];

TransmonRegimePlot[opts : OptionsPattern[]] :=
  Module[{ejRange, nPts, quantity, ejVals, exactVals, approxVals, label,
          defaultOpts, plotOpts},
    ejRange  = OptionValue["EJECRange"];
    nPts     = OptionValue["NPoints"];
    quantity = OptionValue["Quantity"];

    ejVals = N[Range[ejRange[[1]], ejRange[[2]],
      (ejRange[[2]] - ejRange[[1]]) / (nPts - 1)]];

    Switch[quantity,
      "Frequency",
        exactVals = Table[
          TransmonFrequency[TransmonSpectrum[ej, 3]], {ej, ejVals}];
        approxVals = Table[TransmonFrequencyApprox[ej], {ej, ejVals}];
        label = "\!\(\*SubscriptBox[\(\[Omega]\), \(01\)]\) / \!\(\*SubscriptBox[\(E\), \(C\)]\)",

      "Anharmonicity",
        exactVals = Table[
          TransmonAnharmonicity[TransmonSpectrum[ej, 3]], {ej, ejVals}];
        approxVals = ConstantArray[-1.0, Length[ejVals]];
        label = "\[Alpha] / \!\(\*SubscriptBox[\(E\), \(C\)]\)",

      "MatrixElement",
        exactVals = Table[
          Abs[ChargeMatrixElement[TransmonSpectrum[ej, 2], 0, 1]],
          {ej, ejVals}];
        approxVals = Table[ChargeMatrixElementApprox[ej, 0], {ej, ejVals}];
        label = "|\[LeftAngleBracket]0|\!\(\*OverscriptBox[\(n\), \(^\)]\)|1\[RightAngleBracket]|",

      _,
        Message[TransmonRegimePlot::quantity, quantity];
        Return[$Failed]
    ];

    defaultOpts = {
      Frame -> True,
      FrameLabel -> {Subscript["E", "J"] / Subscript["E", "C"], label},
      PlotLabel -> "Exact vs perturbative: " <> quantity,
      PlotLegends -> {"Exact", "Perturbative"}
    };

    plotOpts = FilterRules[{opts},
      Except["EJECRange" | "NPoints" | "Quantity"]];

    ListLinePlot[
      {Transpose[{ejVals, exactVals}], Transpose[{ejVals, approxVals}]},
      Sequence @@ Join[plotOpts, defaultOpts]
    ]
  ];

TransmonRegimePlot::quantity =
  "Unknown quantity \"`1`\". Use \"Frequency\", \"Anharmonicity\", or \"MatrixElement\".";


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  Property Dispatch and Display                                             *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$spectrumPropertyFunctions = <|
  "Frequency" -> Function[data,
    data["Eigenvalues"][[2]]],

  "Anharmonicity" -> Function[data,
    If[data["NLevels"] < 3, $Failed,
      (data["Eigenvalues"][[3]] - data["Eigenvalues"][[2]]) -
        data["Eigenvalues"][[2]]]],

  "ChargeDispersion" -> Function[data,
    ChargeDispersion[TransmonSpectrum[data], 0]],

  "MatrixElement" -> Function[data,
    (* Default: |<0|n|1>| *)
    Abs[data["ChargeMatrixElements"][[1, 2]]]],

  "Plot" -> Function[{data, opts},
    CPBSpectrumPlot[data["EJOverEC"],
      "NLevels" -> data["NLevels"],
      "ChargeMax" -> data["ChargeMax"],
      Sequence @@ opts]],

  "Properties" -> Function[data,
    Sort @ DeleteDuplicates @ Join[
      Keys[data],
      {"Frequency", "Anharmonicity", "ChargeDispersion",
       "MatrixElement", "Plot", "Properties", "PropertyGuide"}]],

  "PropertyGuide" -> Function[data, Dataset[{
    <|"Property" -> "EJOverEC",     "Type" -> "Real",
      "Description" -> "Josephson\[Dash]to\[Dash]charging energy ratio"|>,
    <|"Property" -> "NLevels",      "Type" -> "Integer",
      "Description" -> "Number of transmon levels kept"|>,
    <|"Property" -> "Eigenvalues",  "Type" -> "List[Real]",
      "Description" -> Row[{"Energy levels in units of ", Subscript["E", "C"],
        " (", Subscript["E", "0"], " = 0)"}]|>,
    <|"Property" -> "Eigenvectors", "Type" -> "List[Vector]",
      "Description" -> "Eigenvectors in charge basis"|>,
    <|"Property" -> "ChargeMatrixElements", "Type" -> "Matrix",
      "Description" -> Row[{"Precomputed \[LeftAngleBracket]i|",
        OverHat["n"], "|j\[RightAngleBracket] matrix"}]|>,
    <|"Property" -> "Frequency",    "Type" -> "Real (computed)",
      "Description" -> Row[{Subscript["\[Omega]", "01"], "/", Subscript["E", "C"],
        " \[LongDash] exact transition frequency"}]|>,
    <|"Property" -> "Anharmonicity", "Type" -> "Real (computed)",
      "Description" -> Row[{"\[Alpha]/", Subscript["E", "C"],
        " \[LongDash] exact anharmonicity (needs \[GreaterEqual] 3 levels)"}]|>,
    <|"Property" -> "ChargeDispersion", "Type" -> "Real (computed)",
      "Description" -> Row[{Subscript["\[CurlyEpsilon]", "0"], "/", Subscript["E", "C"],
        " \[LongDash] ground\[Dash]state charge dispersion"}]|>,
    <|"Property" -> "MatrixElement", "Type" -> "Real (computed)",
      "Description" -> Row[{"|\[LeftAngleBracket]0|", OverHat["n"],
        "|1\[RightAngleBracket]| \[LongDash] 0\[Rule]1 charge matrix element"}]|>,
    <|"Property" -> "Plot",         "Type" -> "Graphics (computed)",
      "Description" -> Row[{"Energy levels vs ", Subscript["n", "g"], " plot"}]|>
  }]]
|>;

(* Main property dispatcher — delegates to FormatUtils helper *)
TransmonSpectrum[data_Association][key_String] :=
  iDispatchProperty[TransmonSpectrum, $spectrumPropertyFunctions, data, key, {}];

(* Two-argument property: spec["MatrixElement", {i, j}] *)
TransmonSpectrum[data_Association]["MatrixElement", {i_Integer, j_Integer}] :=
  With[{nMat = data["ChargeMatrixElements"]},
    If[i < 0 || j < 0 || i >= data["NLevels"] || j >= data["NLevels"],
      $Failed,
      nMat[[i + 1, j + 1]]
    ]
  ];

(* Property access with plot options *)
TransmonSpectrum[data_Association][key_String, opts__Rule] :=
  iDispatchProperty[TransmonSpectrum, $spectrumPropertyFunctions, data, key, {opts}];


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  MakeBoxes — TransmonSpectrum display                                      *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

$spectrumIcon = Graphics[{
  FaceForm[RGBColor[0.95, 0.92, 0.88]], EdgeForm[None],
  Rectangle[{0, 0}, {1, 1}, RoundingRadius -> 0.08],
  RGBColor[0.86, 0.67, 0.32], AbsoluteThickness[2],
  (* Anharmonic level diagram: 3 lines with decreasing spacing *)
  Line[{{0.2, 0.15}, {0.8, 0.15}}],
  Line[{{0.2, 0.48}, {0.8, 0.48}}],
  Line[{{0.2, 0.72}, {0.8, 0.72}}],
  Line[{{0.2, 0.88}, {0.8, 0.88}}],
  (* Arrow showing decreasing gap *)
  GrayLevel[0.5], AbsoluteThickness[1],
  Arrowheads[0.15],
  Arrow[{{0.12, 0.15}, {0.12, 0.48}}],
  Arrow[{{0.12, 0.48}, {0.12, 0.72}}]
}, ImageSize -> {35, 35}, PlotRange -> {{-0.05, 1.05}, {-0.05, 1.05}},
   Background -> None];

TransmonSpectrum /: MakeBoxes[
  s : TransmonSpectrum[data_Association], StandardForm] :=
  Module[{freq, alpha, nMat01},
    freq   = data["Eigenvalues"][[2]];
    alpha  = If[data["NLevels"] >= 3,
      (data["Eigenvalues"][[3]] - data["Eigenvalues"][[2]]) - data["Eigenvalues"][[2]],
      None];
    nMat01 = Abs[data["ChargeMatrixElements"][[1, 2]]];

    BoxForm`ArrangeSummaryBox[TransmonSpectrum,
      s, $spectrumIcon,
      (* Always visible *)
      {
        {BoxForm`SummaryItem[{Row[{Subscript["E", "J"], "/", Subscript["E", "C"], ": "}],
          NumberForm[N@data["EJOverEC"], 4]}]},
        {BoxForm`SummaryItem[{Row[{Subscript["\[Omega]", "01"], "/", Subscript["E", "C"], ": "}],
          NumberForm[N@freq, 5]}]}
      },
      (* Expandable *)
      {
        If[alpha =!= None,
          {BoxForm`SummaryItem[{Row[{"\[Alpha]/", Subscript["E", "C"], ": "}],
            NumberForm[N@alpha, 4]}]},
          Nothing
        ],
        {BoxForm`SummaryItem[{Row[{"|", "\[LeftAngleBracket]", "0", "|",
          OverHat["n"], "|", "1", "\[RightAngleBracket]", "|", ": "}],
          NumberForm[N@nMat01, 4]}]},
        {BoxForm`SummaryItem[{"Levels: ", data["NLevels"]}]},
        {BoxForm`SummaryItem[{Row[{Subscript["n", "g"], ": "}],
          data["ChargeOffset"]}]}
      },
      StandardForm
    ]
  ];


