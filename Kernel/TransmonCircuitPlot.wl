(* ::Package:: *)
(* Interactive transmon cQED circuit diagram. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[TransmonCircuitPlot]

(* ─── File-level helpers extracted from the main Module ─── *)

(* y-axis flip: 290 - y *)
iYFlip[y_] := 290 - y;

(* Math typesetting wrappers — pure forms, no closure over palette *)
iHat[a_] := OverHat[a];
iDag[a_] := Superscript[OverHat[a], "\[Dagger]"];
iSub[a_, b_] := Subscript[a, b];
iSup[a_, b_] := Superscript[a, b];

(* iFrac is an inert tag — has no DownValues, just acts as a structural
   marker inside Row/Style trees.  iFlatStr matches it to emit a FractionBox. *)
SetAttributes[iFrac, {NumericFunction}];  (* prevent inadvertent eval *)

(* Flatten a typeset expression to a Wolfram boxes-encoded string. *)
iFlatStr[s_String] := s;
iFlatStr[Row[items_List]] := StringJoin[iFlatStr /@ items];
iFlatStr[Subscript[a_, b_]] :=
  "\!\(\*SubscriptBox[\(" <> iFlatStr[a] <> "\), \(" <> iFlatStr[b] <> "\)]\)";
iFlatStr[Superscript[a_, "\[Dagger]"]] := iFlatStr[a] <> "\[Dagger]";
iFlatStr[Superscript[a_, b_]] :=
  "\!\(\*SuperscriptBox[\(" <> iFlatStr[a] <> "\), \(" <> iFlatStr[b] <> "\)]\)";
iFlatStr[OverHat[a_]] := iFlatStr[a];
iFlatStr[OverTilde[Subscript[a_, b_]]] :=
  "\!\(\*OverscriptBox[\(\!\(\*SubscriptBox[\(" <> iFlatStr[a] <>
    "\), \(" <> iFlatStr[b] <> "\)]\)\), \(~\)]\)";
iFlatStr[OverTilde[a_]] :=
  "\!\(\*OverscriptBox[\(" <> iFlatStr[a] <> "\), \(~\)]\)";
iFlatStr[iFrac[a_, b_]] :=
  "\!\(\*FractionBox[\(" <> iFlatStr[a] <> "\), \(" <> iFlatStr[b] <> "\)]\)";
iFlatStr[Sqrt[a_]] := "\!\(\*SqrtBox[\(" <> iFlatStr[a] <> "\)]\)";
iFlatStr[x_] := ToString[x];

(* Ground symbol — depends on the ground color, which depends on theme,
   so we keep this as a parameterised helper. *)
iDrawGnd[cGnd_, x0_, y0_] := {cGnd,
  AbsoluteThickness[2],
  Line[{{x0 + 14, iYFlip[y0]}, {x0 + 14, iYFlip[y0 + 5]}}],
  AbsoluteThickness[2.2],
  Line[{{x0 + 3, iYFlip[y0 + 5]}, {x0 + 25, iYFlip[y0 + 5]}}],
  AbsoluteThickness[1.8],
  Line[{{x0 + 6, iYFlip[y0 + 10]}, {x0 + 22, iYFlip[y0 + 10]}}],
  AbsoluteThickness[1.4],
  Line[{{x0 + 9, iYFlip[y0 + 15]}, {x0 + 19, iYFlip[y0 + 15]}}]};

(* Math-label inset with consistent font *)
iMkL[expr_, col_, pos_] :=
  Inset[Style[expr, col, 14, FontFamily -> "Times New Roman"], pos];

Options[TransmonCircuitPlot] = Options[Graphics];

TransmonCircuitPlot[mode_String:"Full", opts:OptionsPattern[]] :=
Module[{
    cRes, cQub, cAnh, cCpl, cDrq, cDrr, cChi, cDec, cWire, cBg, cBox,
  cGnd, lightQ, userBg,
    cTextMain, cTextMuted, cTextSoft, cTextDim,
    cPanelBg, cPanelBorder, cBtnActive, cBtnInactive, cBtnBorder,
    graphicsOpts,
    yf = iYFlip, drawGnd, mkL = iMkL,
    staticWires, staticNodes, staticNodeLabels, groundPrims,
    termPrims, termLabels, termBgPrims, sectionCoords, sectionColors,
  sectionNames,
    absorbedPrims, tracedOutPrims, regimePrims,
    ghosted, showAbsorbed, showTracedOut, hoverTermMap, termToSect,
    allTerms,
    buildCircuit, circGfx,
    hamTermData, buildHamRow, extraLineData,
    paramData, levelTitles,
    findZone,
    hat = iHat, dag = iDag, sub = iSub, sup = iSup, plus, eq, hhat, spc,
    frac = iFrac, flatStr = iFlatStr
  },

 (* ---------- COLORS ---------- *)
 (* Muted jewel-tone palette \[LongDash] WCAG AA+ on dark bg, \
min hue gap 28\[Degree] *)
 cRes = RGBColor[0.38, 0.65, 0.88];   (* cerulean blue  208\[Degree] *)
 cQub = RGBColor[0.90, 0.50, 0.44];   (* soft vermillion  8\[Degree] *)
 cAnh = RGBColor[0.86, 0.67, 0.32];   (* warm amber  39\[Degree] *)
 cCpl = RGBColor[0.33, 0.74, 0.55];   (* jade green  152\[Degree] *)
 cDrq = RGBColor[0.82, 0.44, 0.64];   (* mauve rose  328\[Degree] *)
 cDrr = RGBColor[0.30, 0.76, 0.76];   (* ocean teal  180\[Degree] *)
 cChi = RGBColor[0.67, 0.56, 0.82];   (* amethyst  265\[Degree] *)
 cDec = GrayLevel[0.62];               (* mid gray *)
 cWire = RGBColor[0.44, 0.44, 0.56];  (* cool steel *)
 cBg = RGBColor[0.05, 0.05, 0.07];    (* near-black *)
 cBox = RGBColor[0.46, 0.46, 0.58];   (* muted steel *)
 cGnd = RGBColor[0.32, 0.32, 0.38];   (* dark gray *)

 (* ---------- LIGHT / DARK MODE ---------- *)
 userBg = OptionValue[Background];
 lightQ = MatchQ[userBg,
   White | GrayLevel[x_ /; x > 0.5] |
   (RGBColor[r_, g_, b_] /; (r + g + b)/3 > 0.5)];
 If[lightQ,
   cBg   = Replace[userBg, Automatic -> White];
   cWire = RGBColor[0.30, 0.30, 0.42];
   cBox  = RGBColor[0.55, 0.55, 0.65];
   cGnd  = RGBColor[0.38, 0.38, 0.45]];

 cTextMain    = If[lightQ, Black, White];
 cTextMuted   = If[lightQ, GrayLevel[0.35], GrayLevel[0.52]];
 cTextSoft    = If[lightQ, GrayLevel[0.25], GrayLevel[0.78]];
 cTextDim     = If[lightQ, GrayLevel[0.40], GrayLevel[0.55]];
 cPanelBg     = If[lightQ, GrayLevel[0.95], RGBColor[0.07, 0.07, 0.10]];
 cPanelBorder = If[lightQ, GrayLevel[0.75], GrayLevel[0.20]];
 cBtnActive   = If[lightQ, RGBColor[0.82, 0.88, 0.96],
                    RGBColor[0.13, 0.24, 0.44]];
 cBtnInactive = If[lightQ, GrayLevel[0.92], RGBColor[0.08, 0.08, 0.11]];
 cBtnBorder   = If[lightQ, GrayLevel[0.78], GrayLevel[0.22]];

 graphicsOpts = FilterRules[{opts}, Options[Graphics]];

 (* ---------- HELPERS ---------- *)
 (* yf, mkL, hat, dag, sub, sup, flatStr, frac: aliased to file-scope iYFlip,
    iMkL, iHat, iDag, iSub, iSup, iFlatStr, iFrac via the Module locals above.
    drawGnd needs the theme-aware cGnd, so it's defined inline. *)
 drawGnd[x0_, y0_] := iDrawGnd[cGnd, x0, y0];
 (* ---------- MATH TYPESETTING (theme-dependent styling only) ---------- *)
 plus = Style[" + ", cTextMuted, 20];
 eq = Style[" = ", cTextMuted, 20];
 hhat = Style[OverHat[Style["H", Italic]], cTextSoft, 20,
   FontFamily -> "Times New Roman"];
 spc = Style["\[ThinSpace]", 5];

 (* ---------- STATIC CIRCUIT ELEMENTS ---------- *)
 staticWires = {cWire, AbsoluteThickness[2.2],
     Line[{{30, yf[90]}, {864, yf[90]}}],
   Line[{{200, yf[240]}, {740, yf[240]}}],
     Line[{{290, yf[210]}, {290, yf[240]}}],
   Line[{{380, yf[210]}, {380, yf[240]}}],
     Line[{{610, yf[210]}, {610, yf[240]}}],
   Line[{{710, yf[210]}, {710, yf[240]}}],
     Line[{{290, yf[90]}, {290, yf[118]}}],
   Line[{{380, yf[90]}, {380, yf[118]}}],
     Line[{{610, yf[90]}, {610, yf[118]}}],
   Line[{{710, yf[90]}, {710, yf[118]}}]};

 staticNodes = {
     {cQub, Opacity[0.5], Disk[{290, yf[90]}, 4]}, {cQub, Opacity[0.5],
    Disk[{380, yf[90]}, 4]},
     {cCpl, Opacity[0.4], Disk[{510, yf[90]}, 4]},
     {cRes, Opacity[0.5], Disk[{610, yf[90]}, 4]}, {cRes, Opacity[0.5],
    Disk[{710, yf[90]}, 4]}};

 staticNodeLabels = {
     Text[
    Style["node q", 11, cWire, FontFamily -> "Courier"], {335, yf[78]}],
     Text[
    Style["node r", 11, cWire, FontFamily -> "Courier"], {660, yf[78]}]};

 groundPrims =
  Join @@ (drawGnd @@@ {{276, 240}, {366, 240}, {596, 240}, {696, 240},
    {866, 240}});

 regimePrims =
  Inset[Style[
    Row[{sub["E", "J"], "/", sub["E", "C"],
      " \[GreaterGreater] 1  (transmon regime)"}],
      RGBColor[0.88, 0.70, 0.36], 12,
    FontFamily -> "Times New Roman"], {360, yf[18]}, Center];

 (* ---------- SECTION BOXES (generated from coordinates) ---------- *)
 sectionCoords = {{22, 222}, {232, 424}, {434, 556}, {566, 748}, {758,
     960}};
 sectionNames = {"drive-q", "transmon", "coupling", "resonator",
   "drive-r"};
 sectionColors = {cDrq, cQub, cCpl, cRes, cDrr};

 (* ---------- CIRCUIT PRIMITIVES BY TERM ---------- *)
 termPrims = <|
     "drive-q" -> {cDrq, AbsoluteThickness[2.2],
         Line[{{65, yf[90]}, {65, yf[130]}}],
         Circle[{65, yf[152]}, 21],
         AbsoluteThickness[2],

     Line[Table[{54 + 22 t, yf[152 - 12 Sin[2 Pi t]]}, {t, 0, 1,
        1/20.}]],
         AbsoluteThickness[2.2],
         Line[{{65, yf[173]}, {65, yf[240]}}],
     Line[{{65, yf[240]}, {200, yf[240]}}],
         Line[{{65, yf[90]}, {135, yf[90]}}],
         AbsoluteThickness[2.8],
         Line[{{157, yf[72]}, {157, yf[108]}}],
     Line[{{169, yf[72]}, {169, yf[108]}}],
         AbsoluteThickness[2.2],
         Line[{{135, yf[90]}, {157, yf[90]}}],
     Line[{{169, yf[90]}, {210, yf[90]}}]},

     "qubit" -> {cQub,
         AbsoluteThickness[2.2], Line[{{290, yf[118]}, {290, yf[148]}}],
         AbsoluteThickness[3],
         Line[{{272, yf[148]}, {308, yf[148]}}],
     Line[{{272, yf[164]}, {308, yf[164]}}],
         AbsoluteThickness[2.2], Line[{{290, yf[164]}, {290, yf[210]}}]},

     "anharmonicity" -> {cAnh, AbsoluteThickness[2.2],
         Line[{{380, yf[118]}, {380, yf[140]}}],
         AbsoluteThickness[2.8],
         Line[{{364, yf[140]}, {396, yf[172]}}],
     Line[{{396, yf[140]}, {364, yf[172]}}],
         AbsoluteThickness[2.2], Line[{{380, yf[172]}, {380, yf[210]}}]},

     "coupling" -> {cCpl, AbsoluteThickness[2.5],
         Line[{{430, yf[90]}, {498, yf[90]}}],
     Line[{{522, yf[90]}, {560, yf[90]}}],
         AbsoluteThickness[3],
         Line[{{498, yf[70]}, {498, yf[110]}}],
     Line[{{522, yf[70]}, {522, yf[110]}}]},

     "resonator" -> {cRes,
         AbsoluteThickness[2.2], Line[{{610, yf[118]}, {610, yf[148]}}],
         AbsoluteThickness[3],
         Line[{{592, yf[148]}, {628, yf[148]}}],
     Line[{{592, yf[164]}, {628, yf[164]}}],
         AbsoluteThickness[2.2], Line[{{610, yf[164]}, {610, yf[210]}}],
         Line[{{710, yf[118]}, {710, yf[132]}}],

     Line[Module[{nLoops = 3, amp = 14, yTop = 134, yBot = 188, dy, r},
        dy = (yBot - yTop)/nLoops; r = dy/2;
        Flatten[Table[
          Table[{710 + amp Cos[th], yf[yTop + (k - 1/2) dy + r Sin[th]]},
            {th, -Pi/2, Pi/2, Pi/16}],
          {k, nLoops}], 1]]],
         Line[{{710, yf[190]}, {710, yf[210]}}]},

     "drive-r" -> {cDrr, AbsoluteThickness[2.2],
         Line[{{750, yf[90]}, {790, yf[90]}}],
         AbsoluteThickness[2.8],
         Line[{{790, yf[70]}, {790, yf[110]}}],
     Line[{{804, yf[70]}, {804, yf[110]}}],
         AbsoluteThickness[2.2],
         Line[{{804, yf[90]}, {864, yf[90]}}],
         (* circulator: probe in from below, reflection out to the right *)
         Circle[{880, yf[90]}, 16],
         AbsoluteThickness[1.6], Arrowheads[0.012],
         Arrow[Table[{880, yf[90]} + 9 {Cos[a], Sin[a]},
           {a, 7 Pi/4, Pi/4, -Pi/24}]],
         AbsoluteThickness[2.2],
         Line[{{896, yf[90]}, {935, yf[90]}}],
         Polygon[{{947, yf[90]}, {935, yf[84]}, {935, yf[96]}}],
         (* probe source *)
         Line[{{880, yf[150]}, {880, yf[118]}}],
         Polygon[{{880, yf[106]}, {874, yf[118]}, {886, yf[118]}}],
         Circle[{880, yf[171]}, 21],
         AbsoluteThickness[2],
         Line[Table[{869 + 22 t, yf[171 - 12 Sin[2 Pi t]]}, {t, 0, 1,
            1/20.}]],
         AbsoluteThickness[2.2],
         Line[{{880, yf[192]}, {880, yf[240]}}]}
   |>;

 termLabels = <|
     "drive-q" -> {mkL[Row[{sub["V", "drive"], "(t)"}],
      cDrq, {100, yf[200]}],
         mkL[sub["C", "d"], cDrq, {163, yf[52]}]},
     "qubit" -> {mkL[sub["C", "\[CapitalSigma]"], cQub, {248, yf[155]}]},
     "anharmonicity" -> {mkL[sub["E", "J"], cAnh, {345, yf[155]}]},
     "coupling" -> {mkL[sub["C", "g"], cCpl, {510, yf[52]}]},
     "resonator" -> {mkL[sub["C", "r"], cRes, {582, yf[155]}],
     mkL[sub["L", "r"], cRes, {688, yf[155]}]},
     "drive-r" -> {mkL[sub["C", "\[Kappa]"], cDrr, {797, yf[52]}],

     Text[Style["to ADC", 11, cDrr, FontFamily -> "Georgia"], {922,
       yf[74]}],

     Text[Style["(digitizer)", 10, GrayLevel[0.50], Italic,
       FontFamily -> "Georgia"], {922, yf[106]}],
     mkL["\[CurlyEpsilon](t)", cDrr, {836, yf[166]}],
     Text[Style["probe", 10, GrayLevel[0.50], Italic,
       FontFamily -> "Georgia"], {836, yf[186]}]}
   |>;

 (* Decorative background boxes \[LongDash] \
drawn separately so their Opacity doesn't override dimming *)
 termBgPrims = <|
     "qubit" -> {cQub, AbsoluteThickness[1.2],

     Line[{{267, yf[114]}, {313, yf[114]}, {313, yf[214]}, {267,
        yf[214]}, {267, yf[114]}}]},
     "anharmonicity" -> {cAnh, AbsoluteThickness[1.2],
     AbsoluteDashing[{4, 3}],

     Line[{{358, yf[135]}, {402, yf[135]}, {402, yf[177]}, {358,
        yf[177]}, {358, yf[135]}}],
         AbsoluteDashing[{}]},
     "resonator" -> {cRes, AbsoluteThickness[1.2],

     Line[{{587, yf[114]}, {633, yf[114]}, {633, yf[214]}, {587,
        yf[214]}, {587, yf[114]}}]}
   |>;

 (* ---------- OVERLAYS ---------- *)
 absorbedPrims = {
     EdgeForm[{cChi, AbsoluteThickness[1.2], AbsoluteDashing[{3, 2}]}],
   FaceForm[cBg],
     Rectangle[{455, yf[144]}, {545, yf[114]}],
     Inset[
    Style[Row[{"\[Rule] ", "\[Chi]", spc, dag["a"], hat["a"], spc,
       sub["\[Sigma]", "z"]}],
         cChi, 11, FontFamily -> "Times New Roman"], {500, yf[129]},
    Center]};

 tracedOutPrims = {
     RGBColor[0.85, 0.35, 0.35], Opacity[0.6], AbsoluteThickness[2.2],
   AbsoluteDashing[{8, 5}],
     Line[{{434, yf[50]}, {960, yf[250]}}],
   Line[{{960, yf[50]}, {434, yf[250]}}],
     Opacity[1], EdgeForm[{GrayLevel[0.48], AbsoluteThickness[1]}],
   FaceForm[cBg],
     Rectangle[{597, yf[267]}, {717, yf[245]}], AbsoluteDashing[{}],
     Text[
    Style["traced out \[Rule] T\:2081, T\:2082", 9.5, GrayLevel[0.55],
     FontFamily -> "Georgia"], {657, yf[256]}]};

 (* ---------- LEVEL CONFIGURATION ---------- *)
 allTerms = {"drive-q", "qubit", "anharmonicity", "coupling",
   "resonator", "drive-r"};

 ghosted = <|1 -> {}, 2 -> {},
   3 -> {"resonator", "coupling", "drive-r"}|>;
 showAbsorbed = <|1 -> False, 2 -> True, 3 -> False|>;
 showTracedOut = <|1 -> False, 2 -> False, 3 -> True|>;

 hoverTermMap = <|"drive-q" -> {"drive-q"},
   "transmon" -> {"qubit", "anharmonicity"},
     "coupling" -> {"coupling"}, "resonator" -> {"resonator"},
   "drive-r" -> {"drive-r"}, 0 -> {}|>;

 termToSect = <|"drive-q" -> "drive-q", "qubit" -> "transmon",
   "anharmonicity" -> "transmon",
     "coupling" -> "coupling", "resonator" -> "resonator",
   "drive-r" -> "drive-r"|>;

 levelTitles = <|1 -> "Rotating-Frame Hamiltonian (RWA)",
     2 -> "Dispersive Hamiltonian",
   3 -> "Effective Qubit Hamiltonian + Lindblad"|>;

 (* ---------- BUILD & PRECOMPUTE CIRCUIT GRAPHICS ---------- *)
 buildCircuit[lv_, hv_] :=
  Module[{gh, hTerms, hov},
     gh = ghosted[lv]; hTerms = hoverTermMap[hv]; hov = (hv =!= 0);

     Graphics[Flatten[Join[
       (* Background and wires *)
       {{cBg, Rectangle[{0, 0}, {980, 290}]}, staticWires},

       (* Section boxes and labels *)
       Flatten[MapThread[
         Function[{c, nm, sCol},
           Module[{secT, ag, act, op, labOp},
             secT = Select[allTerms, termToSect[#] === nm &];
             ag  = AllTrue[secT, MemberQ[gh, #] &];
             act = hov && AnyTrue[secT, MemberQ[hTerms, #] &];
             op    = Which[ag, 0.1, act, 0.9, hov, 0.25, True, 1];
             labOp = Which[ag, 0.15, act, 1, hov, 0.4, True, 1];
             {
               {Opacity[op], cBox, AbsoluteThickness[1.5],
                AbsoluteDashing[{8, 5}],
                Line[{{c[[1]], yf[38]}, {c[[2]], yf[38]}, {c[[2]],
                   yf[260]}, {c[[1]], yf[260]}, {c[[1]], yf[38]}}],
                AbsoluteDashing[{}], Opacity[1]},
               {Opacity[labOp],
                Text[Style[
                  ToUpperCase[
                   If[nm === "drive-r", "READOUT",
                    If[nm === "drive-q", "QUBIT DRIVE", nm]]],
                  12, sCol, Bold, FontFamily -> "Georgia"],
                 {Mean[c], yf[278]}],
                Opacity[1]}
             }
           ]
         ],
         {sectionCoords, sectionNames, sectionColors}
       ], 1],

       (* Circuit elements *)
       Flatten[Map[
         Function[t, Module[{isGh, isHi, op},
           isGh = MemberQ[gh, t]; isHi = MemberQ[hTerms, t];
           op = Which[isGh, 0.12, hov && isHi, 1.0, hov, 0.25, True, 1.0];
           Join[
             With[{bg = Lookup[termBgPrims, t, None]},
               If[bg =!= None,
                 With[{bgFactor = If[t === "anharmonicity", 0.35, 0.12]},
                   {{Opacity[op * bgFactor], bg, Opacity[1]}}],
                 {}]],
             {{Opacity[op], termPrims[t], Opacity[1]},
              {Opacity[op], termLabels[t], Opacity[1]}}
           ]
         ]],
         allTerms
       ], 1],

       (* Static elements *)
       {staticNodes, staticNodeLabels, groundPrims, {regimePrims}},
       If[showAbsorbed[lv], {absorbedPrims}, {}],
       If[showTracedOut[lv], {tracedOutPrims}, {}]
     ], 1],
        Sequence @@ graphicsOpts,
       PlotRange -> {{0, 980}, {0, 290}},
       ImageSize -> {860, Automatic},
       AspectRatio -> 290/980, ImagePadding -> None]
   ];

 circGfx = Association @@ Flatten[Table[
       {lv, hv} -> buildCircuit[lv, hv],
       {lv, {1, 2, 3}}, {hv, {0, "drive-q", "transmon", "coupling",
       "resonator", "drive-r"}}]];

 (* ---------- HAMILTONIAN DATA ---------- *)
 hamTermData = <|
     1 -> {
         {Row[{sub["\[CapitalDelta]", "r"], spc, dag["a"], hat["a"]}],
      "resonator", cRes},
         {Row[{sub["\[CapitalDelta]", "q"], spc, dag["b"], hat["b"]}],
      "transmon", cQub},
         {Row[{"\[Alpha]/2 ", dag["b"], hat["b"], "(", dag["b"],
        hat["b"], " \[Minus] 1)"}], "transmon", cAnh},
         {Row[{"g(", dag["a"], hat["b"], " + ", hat["a"], dag["b"], ")"}],
      "coupling", cCpl},
         {Row[{"\[CapitalOmega]/2 (", hat["b"], " + ", dag["b"], ")"}],
      "drive-q", cDrq},
         {Row[{"\[CurlyEpsilon]/2 (", hat["a"], " + ", dag["a"], ")"}],
      "drive-r", cDrr}},
     2 -> {
         {Row[{sub["\[Omega]", "r"], spc, dag["a"], hat["a"]}],
      "resonator", cRes},
         {Row[{"\[ThinSpace]", OverTilde[sub["\[Omega]", "q"]], "/2 ",
         sub["\[Sigma]", "z"]}], "transmon", cQub},
         {Row[{"\[Chi]", spc, dag["a"], hat["a"], spc,
        sub["\[Sigma]", "z"]}], "coupling", cChi},
         {Row[{"\[CapitalOmega]/2 ", sub["\[Sigma]", "x"]}],
      "drive-q", cDrq},
         {Row[{"\[CurlyEpsilon]/2 (", hat["a"], " + ", dag["a"], ")"}],
      "drive-r", cDrr}},
     3 -> {
         {Row[{"\[ThinSpace]", OverTilde[sub["\[Omega]", "q"]], "/2 ",
         sub["\[Sigma]", "z"]}], "transmon", cQub},
         {Row[{"\[CapitalOmega]/2 ", sub["\[Sigma]", "x"]}],
      "drive-q", cDrq}}
   |>;

 extraLineData = <|1 -> None, 2 -> None,
     3 -> {"Lindblad operators:", {
          {Row[{sub[hat["L"], "1"], " = ",
         Sqrt[sub["\[CapitalGamma]", "1"]], " ", sub["\[Sigma]", "-"]}],
       "transmon", cDec},
          {Row[{sub[hat["L"], "\[CurlyPhi]"], " = ",
         Sqrt[Row[{sub["\[CapitalGamma]", "\[CurlyPhi]"], "/2"}]], " ",
          sub["\[Sigma]", "z"]}], "transmon", cDec}}}
   |>;

 buildHamRow[lv_, hv_] :=
  Module[{terms, extra, hovS, isH, items, row, eitems},
     terms = hamTermData[lv]; hovS = If[hv === 0, {}, {hv}];
     isH = (hv =!= 0);
     items = Join[{hhat, eq}, Riffle[
       Map[Function[term,
         With[{expr = term[[1]], sec = term[[2]], col = term[[3]]},
           Style[expr, col,
             Opacity[If[isH, If[MemberQ[hovS, sec], 1.0, 0.35], 1.0]], 20,
             FontFamily -> "Times New Roman"]
         ]], terms],
       plus]];
     row = {Row[items, BaseStyle -> {20}]};
     extra = extraLineData[lv];
     If[extra =!= None,
        eitems = Join[
          {Style[extra[[1]], cTextDim, 16], "  "},
          Riffle[
            Map[Function[entry,
              With[{expr = entry[[1]], col = entry[[3]]},
                Style[expr, col, Opacity[If[isH, 0.5, 1.0]], 20,
                  FontFamily -> "Times New Roman"]
              ]], extra[[2]]],
            Style["  ,   ", cTextMuted, 20]]];
        row = Append[row, Row[eitems]]];
     Column[row, Alignment -> Center, Spacings -> 0.5]
   ];

 (* ---------- PARAMETERS ---------- *)
 paramData = <|
     1 -> {
         {Row[{sub["\[CapitalDelta]", "r"], " = ", sub["\[Omega]", "r"],
         " \[Minus] ", sub["\[Omega]", "p"]}], "resonator detuning",
      cRes},
         {Row[{"g \[Proportional] ",
        frac[sub["C", "g"], sub["C", "\[CapitalSigma]"]],
        "\[ThinSpace]",
        sup[Row[{"(", frac[sub["E", "J"], Row[{"8", sub["E", "C"]}]],
           ")"}], "1/4"], "\[ThinSpace]", Sqrt[sub["\[Omega]", "r"]]}],
      Row[{"vacuum Rabi coupling (\[Proportional] ", sub["C", "g"], ")"}],
      cCpl},
         {Row[{sub["\[CapitalDelta]", "q"], " = ", sub["\[Omega]", "q"],
         " \[Minus] ", sub["\[Omega]", "d"]}],
      "qubit detuning (= 0 on resonance)", cQub},
         {Row[{"\[CapitalOmega]"}], "qubit drive envelope", cDrq},
         {Row[{"\[Alpha] \[TildeTilde] \[Minus]", sub["E", "C"]}],
      "Josephson nonlinearity", cAnh},
         {Row[{"\[CurlyEpsilon]"}], "readout drive envelope", cDrr}},
     2 -> {
         {Row[{"\[Chi] \[TildeTilde] \[Minus]",
        frac[Row[{sup["g", "2"], "\[Alpha]"}],
         "\[CapitalDelta](\[CapitalDelta]+\[Alpha])"]}],
      Row[{"dispersive shift (\[CapitalDelta] = ", sub["\[Omega]", "q"],
         " \[Minus] ", sub["\[Omega]", "r"], ")"}], cChi},
         {Row[{OverTilde[sub["\[Omega]", "q"]], " = ",
        sub["\[Omega]", "q"], " + \[Chi]"}],
      "Lamb-shifted qubit frequency", cQub},
         {Row[{"\[Kappa] = ", frac[sub["\[Omega]", "r"], sub["Q", "r"]]}],
      Row[{"resonator linewidth (from ", sub["C", "\[Kappa]"], ")"}],
      cDrr},
         {Row[{"\[CapitalOmega]"}],
      Row[{"qubit drive \[Rule] ", sub["\[Sigma]", "x"], " rotation"}],
      cDrq},
         {Row[{sub["\[Omega]", "r"], " + \[Chi]"}],
      "readout freq when qubit in |0\[RightAngleBracket]", cRes},
         {Row[{sub["\[Omega]", "r"], " \[Minus] \[Chi]"}],
      "readout freq when qubit in |1\[RightAngleBracket]", cRes}},
     3 -> {
         {Row[{OverTilde[sub["\[Omega]", "q"]], " = ",
        sub["\[Omega]", "q"], " + \[Chi]"}], "dressed qubit frequency",
      cQub},
         {Row[{"\[CapitalOmega]"}],
      "drive envelope from control electronics", cDrq},
         {Row[{sub["\[CapitalGamma]", "1"], " = ",
        frac["1", sub["T", "1"]]}],
      "energy relaxation (Purcell + intrinsic)", cDec},
         {Row[{sub["\[CapitalGamma]", "2"], " = ",
        frac["1", sub["T", "2"]]}], "total decoherence rate", cDec},
         {Row[{sub["\[CapitalGamma]", "\[CurlyPhi]"], " = ",
        frac["1", sub["T", "2"]], " \[Minus] ",
        frac["1", Row[{"2", sub["T", "1"]}]]}], "pure dephasing rate",
      cDec},
         {Row[{"P(|1\[RightAngleBracket]) = ", sub["\[Rho]", "11"],
        "(t)"}], "measured excited-state population", cQub}}
   |>;

 findZone[pos_] := Module[{x, y},
     If[! MatchQ[pos, {_?NumericQ, _?NumericQ}], Return[0]];
     {x, y} = pos;
     FirstCase[Range[5],
       i_ /; sectionCoords[[i, 1]] <= x <= sectionCoords[[i, 2]] &&
              yf[260] <= y <= yf[38] :> sectionNames[[i]],
       0]
   ];

 (* ---------- BARE CIRCUIT MODE ---------- *)
 If[mode === "Circuit", Return[buildCircuit[1, 0]]];

 (* ---------- DYNAMIC UI ---------- *)
 DynamicModule[{level = 1, hover = 0},
    Framed[Column[{

     Style["Transmon Circuit QED", 22, cTextMain, FontFamily -> "Georgia"],

         (* Level selector \[LongDash] custom highlight, not text-
     selectable *)
         Dynamic[Row[MapThread[
              Function[{val, label},
                 Framed[
                    MouseAppearance[EventHandler[

            Deploy[Style[label, 13, FontFamily -> "Georgia",
                            If[level === val, cTextMain, GrayLevel[0.58]]]],
                        {"MouseClicked" :> (level = val; hover = 0)}],
           "LinkHand"],

          Background ->
           If[level === val, cBtnActive, cBtnInactive],

          FrameStyle ->
           Directive[cBtnBorder, AbsoluteThickness[1]],
                    RoundingRadius -> 6,
          FrameMargins -> {{14, 14}, {8, 8}}]],
              {{1, 2, 3},
                {"Level 1: Rotating Frame (RWA)",
          "Level 2: Dispersive", "Level 3: Effective Qubit"}}
            ], Spacer[2]], TrackedSymbols :> {level}],

         (* Circuit diagram *)
         EventHandler[

      Dynamic[circGfx[{level, hover}],
       TrackedSymbols :> {level, hover}],
            {"MouseMoved" :> Module[{nH},
                 nH = findZone[MousePosition["Graphics"]];
                 If[nH =!= 0 && nH =!= hover,

          If[AllTrue[hoverTermMap[nH], MemberQ[ghosted[level], #] &],
                       hover = 0, hover = nH]]],
              "MouseExited" :> (hover = 0)}],

         (* Hamiltonian panel *)
         Framed[Column[{


        Pane[Dynamic[buildHamRow[level, hover],
          TrackedSymbols :> {level, hover}],
                 ImageSize -> {960, Automatic}, Alignment -> Center],
              Spacer[8],
              Dynamic[Grid[Partition[Table[

            Row[{Style[flatStr[p[[1]]], p[[3]], 15,
               FontFamily -> "Times New Roman"],

              Style[Row[{" \[LongDash] ", flatStr[p[[2]]]}],
               cTextDim, 14, FontFamily -> "Georgia"]}],
                    {p, paramData[level]}], UpTo[3]],
                  Alignment -> Left, Spacings -> {2.5, 0.8}],
                 TrackedSymbols :> {level}]
            }, Alignment -> Center, Spacings -> 0.5],
            Background -> cPanelBg,

      FrameStyle -> Directive[cPanelBorder, AbsoluteThickness[1]],
            RoundingRadius -> 8, FrameMargins -> {{18, 18}, {14, 14}}]
       }, Alignment -> Center, Spacings -> 0.2],
       Background -> cBg, FrameStyle -> None,
       RoundingRadius -> 12, FrameMargins -> {{24, 24}, {10, 10}}],
    SynchronousInitialization -> True
  ]

 ]

