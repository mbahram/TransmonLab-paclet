(* ::Package:: *)
(* Bloch vector computation and Bloch sphere plotting. *)
(* Bloch-vector formulas: Nielsen & Chuang \[Section]1.2; Krantz19 Section 4.1. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[BlochVector]
PackageExport[BlochSpherePlot]

(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  BlochVector                                                               *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

BlochVector[{\[Alpha]_, \[Beta]_}?VectorQ] :=
  {2 Re[\[Beta] Conjugate[\[Alpha]]],
   2 Im[\[Beta] Conjugate[\[Alpha]]],
   Abs[\[Alpha]]^2 - Abs[\[Beta]]^2};

BlochVector[\[Rho]_?MatrixQ] :=
  Table[Re @ Chop @ Tr[\[Rho] . PauliMatrix[j]], {j, 3}];

BlochVector[arg_] /;
    ! MatchQ[arg, {_, _}?VectorQ] && ! MatchQ[arg, _?MatrixQ] :=
  (Message[BlochVector::badinput, arg]; $Failed);


(* ═══════════════════════════════════════════════════════════════════════════ *)
(*  BlochSpherePlot                                                           *)
(* ═══════════════════════════════════════════════════════════════════════════ *)

BlochVector::badinput =
  "argument `1` is not a 2-element state vector or a 2\[Times]2 density matrix.";

BlochSpherePlot::pointserr =
  "input points is not a list of vectors as {x,y,z} \[Element] \[DoubleStruckCapitalR]^3 or {\[Alpha],\[Beta]} \[Element] \[DoubleStruckCapitalC]^2, or a list of density matrices.";

BlochSpherePlot::possemidef =
  "input `1` is not a valid quantum state: the Bloch vector lies outside the unit sphere or the corresponding density matrix is not positive semidefinite.";

BlochSpherePlot::nottrace1 =
  "input `1` has trace `2` and is not a valid density matrix; trace must equal 1.";

BlochSpherePlot::ambiguous =
  "input is interpreted as a density matrix. Use the option \"ForceStateVector\" -> True to enforce the state-vector interpretation instead.";

Options[BlochSpherePlot] = Join[
  {"ForceStateVector" -> False,
   "NumberOfGreatCircles" -> 2,
   "NumberOfSmallCircles" -> 1,
   "LabelPositions" -> Automatic,
   "Labels" -> Automatic,
   "ShowLabels" -> True,
   "ShowGreatCircles" -> True,
   "ShowSmallCircles" -> True,
   "ShowAxes" -> True,
   PlotLegends -> None,
   PlotStyle -> {Gray, Thickness[0.0015]}},  (* default wireframe style *)
  Options[Graphics3D]
];

BlochSpherePlot[pnts___:{}, opts : OptionsPattern[]] :=
  Block[{points, numberOfGreatCircles, numberOfSmallCircles,
         smallCircles, greatCirclesPlot, smallCirclesPlot,
         greatCircles, referenceStates, labels, labelsPositions},

  points = If[pnts === Nothing, {}, pnts];

  (* Validate input format *)
  If[!MatchQ[points,
      {} |
      {_?NumericQ, _?NumericQ, _?NumericQ} |
      {{_?NumericQ, _?NumericQ, _?NumericQ} ..} |
      {_?NumericQ, _?NumericQ} |
      {{_?NumericQ, _?NumericQ} ..} |
      {{{_?NumericQ, _?NumericQ}, {_?NumericQ, _?NumericQ}} ..}],
    Message[BlochSpherePlot::pointserr];
    Return[$Failed]
  ];

  Which[
    MatchQ[points, {{_?NumericQ, _?NumericQ}, {_?NumericQ, _?NumericQ}}],
    Which[
      TrueQ[OptionValue["ForceStateVector"]],
        points = BlochVector /@ points,
      ! PositiveSemidefiniteMatrixQ[points],
        Message[BlochSpherePlot::possemidef, points];
        Return[$Failed],
      Chop[Tr[points] - 1] =!= 0,
        Message[BlochSpherePlot::nottrace1, points, Tr[points]];
        Return[$Failed],
      True,
        Message[BlochSpherePlot::ambiguous];
        points = BlochVector[points]
    ],

    MatchQ[points,
      {{_?NumericQ, _?NumericQ} ..} |
      {{{_?NumericQ, _?NumericQ}, {_?NumericQ, _?NumericQ}} ..}],
    points = BlochVector /@ points,

    MatchQ[points, {_?NumericQ, _?NumericQ}],
    points = BlochVector[points]
  ];

  (* Wrap single point in list *)
  If[MatchQ[points, {_?NumericQ, _?NumericQ, _?NumericQ}],
    points = {points}];

  (* Validate physicality: a point lies outside the ball when its squared
     length exceeds 1 by more than Chop's tolerance. The excess is taken
     numerically, since an exact length such as Cos[x]^2 + Sin[x]^2 that
     equals 1 cannot be ordered against 1 at any finite precision. *)
  With[{bad = SelectFirst[points, Chop[N[Total[Abs[#]^2] - 1]] > 0 &, None]},
    If[bad =!= None, Message[BlochSpherePlot::possemidef, bad]]
  ];

  (* Circle counts *)
  numberOfGreatCircles = If[NumericQ @ OptionValue["NumberOfGreatCircles"],
    OptionValue["NumberOfGreatCircles"], 2];
  numberOfSmallCircles = If[NumericQ @ OptionValue["NumberOfSmallCircles"],
    OptionValue["NumberOfSmallCircles"], 2];

  (* Generate circle curves *)
  greatCircles = Table[
    RotationTransform[\[Theta], {0, 0, 1}] @
      {0, Cos[\[FormalT]], Sin[\[FormalT]]},
    {\[Theta], 0, Pi, Pi / numberOfGreatCircles}
  ];
  smallCircles = Table[
    {Sqrt[1 - z^2] Cos[\[FormalT]], Sqrt[1 - z^2] Sin[\[FormalT]], z},
    {z, -1, 1, 2 / (numberOfSmallCircles + 1)}
  ];

  (* Plot circles *)
  greatCirclesPlot = If[TrueQ[OptionValue["ShowGreatCircles"]],
    ParametricPlot3D[greatCircles, {\[FormalT], 0, 2 Pi},
      PlotStyle -> ConstantArray[OptionValue[PlotStyle], Length @ greatCircles],
      PlotRange -> All, PlotRangePadding -> 0],
    Nothing
  ];
  smallCirclesPlot = If[TrueQ[OptionValue["ShowSmallCircles"]],
    ParametricPlot3D[smallCircles, {\[FormalT], 0, 2 Pi},
      PlotStyle -> ConstantArray[OptionValue[PlotStyle], Length @ smallCircles],
      PlotRange -> All, PlotRangePadding -> 0],
    Nothing
  ];

  (* Labels *)
  labels = If[OptionValue["Labels"] === "Optics",
    {{Ket[{"+"}], Ket[{"-"}]},
     {Ket[{"R"}], Ket[{"L"}]},
     {Ket[{0}], Ket[{1}]}},
    {{Ket[{Subscript["x", "+"]}], Ket[{Subscript["x", "-"]}]},
     {Ket[{Subscript["y", "+"]}], Ket[{Subscript["y", "-"]}]},
     {Ket[{0}], Ket[{1}]}}
  ];
  If[Dimensions[OptionValue["Labels"]] == Dimensions[labels],
    labels = OptionValue["Labels"]];

  labelsPositions = {{1.1, -1.1}, {1.1, -1.1}, {1.1, -1.1}};
  If[Dimensions[OptionValue["LabelPositions"]] == Dimensions[labelsPositions] &&
     AllTrue[Flatten @ OptionValue["LabelPositions"], NumericQ],
    labelsPositions = OptionValue["LabelPositions"]];
  labelsPositions = {
    {{#1, 0, 0}, {#2, 0, 0}},
    {{0, #3, 0}, {0, #4, 0}},
    {{0, 0, #5}, {0, 0, #6}}
  } & @@ Catenate[labelsPositions];

  (* Build reference sphere *)
  referenceStates = Graphics3D[{
    Opacity[0.3], LightGray, Sphere[],
    Black, Thickness[0.005], Opacity[1.0],

    If[TrueQ[OptionValue["ShowAxes"]],
      Splice @ {
        Line[{{0, 1, 0}, {0, -1, 0}}],
        Line[{{0, 0, 1}, {0, 0, -1}}],
        Line[{{1, 0, 0}, {-1, 0, 0}}]},
      Nothing],

    If[TrueQ[OptionValue["ShowLabels"]],
      Splice @ (Text[#1, #2] & @@@
        Transpose[Catenate /@ {labels, labelsPositions}]),
      Nothing],

    Which[
      points === {}, Nothing,
      VectorQ[points],
      Splice[{ColorData[97][1], Arrowheads[0.04],
        Arrow[Tube[{{0, 0, 0}, PadRight[points, 3]}, 0.02], {0, -0.01}]}],
      True,
      Table[
        Splice[{ColorData[97][j], Arrowheads[0.04],
          Arrow[Tube[{{0, 0, 0}, PadRight[points[[j]], 3]}, 0.02], {0, -0.01}]}],
        {j, Length[points]}]
    ]
  }];

  Block[{plot, legends},
    plot = Show[{greatCirclesPlot, smallCirclesPlot, referenceStates},
      FilterRules[{opts}, Options[Graphics3D]],
      PlotRange -> 1.12 {{-1, 1}, {-1, 1}, {-1, 1}},
      PlotRangePadding -> None,
      ViewPoint -> {1, .5, .5},
      SphericalRegion -> False,
      Method -> {"ShrinkWrap" -> True},
      Axes -> False,
      Boxed -> False
    ];
    legends = OptionValue[PlotLegends];
    If[legends =!= None && ListQ[points] && Length[points] > 0,
      Legended[plot,
        LineLegend[
          Table[ColorData[97][j], {j, Length[points]}],
          legends
        ]
      ],
      plot
    ]
  ]
];


