(* ::Package:: *)
(* Shared utilities: formatting, resampling, property dispatch. All       *)
(* PackageScope helpers, visible to sibling files under the WolframQuantumComputation`TransmonLab` *)
(* primary context.                                                      *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageScope["iFormatFreq"]
PackageScope["iFormatTime"]
PackageScope["iFormatScientific"]
PackageScope["iLinearResample"]
PackageScope["iDispatchProperty"]
PackageScope["iApplyPlotOptions"]

(* Numericalize first: integer-typed inputs (e.g. 5*^9, -200*^6) propagate as
   exact Rationals through derived quantities, and NumberForm on a Rational
   builds a FractionBox rather than a decimal string. *)
iFormatFreq[f_?NumericQ] := With[{x = N[f]}, Which[
  Abs[x] >= 10^9, ToString[NumberForm[x / 10^9, {4, 2}]] <> " GHz",
  Abs[x] >= 10^6, ToString[NumberForm[x / 10^6, {4, 2}]] <> " MHz",
  Abs[x] >= 10^3, ToString[NumberForm[x / 10^3, {4, 2}]] <> " kHz",
  True,           ToString[NumberForm[x, {4, 2}]] <> " Hz"
]];

(* The "s" branch covers x >= 1 so we never multiply a multi-second duration
   by 10^3 and run past the 4-integer-digit cap in NumberForm[..., {4, m}].
   {8, 2} on that branch fits up to ~11.5 days before the True branch kicks in. *)
iFormatTime[t_?NumericQ] := With[{x = N[t]}, Which[
  x >= 1,     ToString[NumberForm[x, {8, 2}]] <> " s",
  x >= 10^-3, ToString[NumberForm[x * 10^3, {4, 2}]] <> " ms",
  x >= 10^-6, ToString[NumberForm[x * 10^6, {4, 1}]] <> " \[Mu]s",
  x >= 10^-9, ToString[NumberForm[x * 10^9, {4, 1}]] <> " ns",
  True,       iFormatScientific[x, 3] <> " s"
]];

(* Single-baseline scientific format: returns a String with Unicode superscript
   exponent, so it has the same vertical extent as iFormatTime/iFormatFreq output.
   Using NumberForm here would emit a SuperscriptBox whose ascender forces
   BoxForm`SummaryItem rows to grow taller than their plain-String peers. *)
iFormatScientific[x_?NumericQ, sig_Integer: 3] := With[{n = N[x]},
  Module[{e, m, supMap},
    supMap = <|
      "0" -> "\:2070", "1" -> "\:00B9", "2" -> "\:00B2", "3" -> "\:00B3", "4" -> "\:2074",
      "5" -> "\:2075", "6" -> "\:2076", "7" -> "\:2077", "8" -> "\:2078", "9" -> "\:2079",
      "-" -> "\:207B", "+" -> "\:207A"
    |>;
    Which[
      n === 0. || n === 0, "0",
      n === Infinity || n === -Infinity || ! NumericQ[n], ToString[n],
      Abs[n] >= 10^-3 && Abs[n] < 10^4,
        ToString[NumberForm[n, sig]],
      True,
        e = Floor[Log10[Abs[n]]];
        m = n / 10^e;
        ToString[NumberForm[m, {sig, sig - 1}]] <> "\[Times]10" <>
          StringJoin[Lookup[supMap, Characters[ToString[e]], "?"]]
    ]
  ]
];
iFormatScientific[x_] := ToString[x];

(* Linear resampling via built-in Interpolation.
   Domain of Interpolation[list] is {1, n}; we map [0, newLen-1] → [1, origLen]
   for uniform resampling.  Edge cases: newLen <= 0 returns {}, origLen == 0
   returns zeros, origLen == 1 returns a constant repeated newLen times. *)
iLinearResample[origSamples_List, origLen_Integer, newLen_Integer] :=
  Which[
    newLen <= 0,
      {},
    origLen == 0,
      ConstantArray[0., newLen],
    origLen == 1,
      ConstantArray[N[First[origSamples]], newLen],
    newLen == origLen,
      N[origSamples],
    True,
      With[{interp = Interpolation[N[origSamples], InterpolationOrder -> 1]},
        Developer`ToPackedArray[
          Table[interp[1.0 + (origLen - 1) * i / Max[newLen - 1, 1]], {i, 0, newLen - 1}]]
      ]
  ];

(* Apply plot options to common Graphics-like containers.
   Used by property dispatchers and plot helpers to forward user options
   into a result that may be a Graphics, Graphics3D, Legended, Column, or Row.
   Non-matching inputs are returned unchanged (Graphics has no opts to apply
   to, but the user might pass in a String / number — pass them through). *)
iApplyPlotOptions[g_Graphics, opts___] := Show[g, opts];
iApplyPlotOptions[g_Graphics3D, opts___] := Show[g, opts];
iApplyPlotOptions[Legended[inner_, legend_], opts___] :=
  Legended[iApplyPlotOptions[inner, opts], legend];
iApplyPlotOptions[Column[items_List, rest___], opts___] :=
  Column[iApplyPlotOptions[#, opts] & /@ items, rest];
iApplyPlotOptions[Row[items_List, rest___], opts___] :=
  Row[iApplyPlotOptions[#, opts] & /@ items, rest];
(* Fallback: pass through anything we don't recognise as a plot container *)
iApplyPlotOptions[x_, opts___] := x;

(* Shared property dispatcher used by NoiseModel, FilterFunction, DispersiveReadout,
   TransmonSpectrum, QuantumTrajectory, IQTrajectory, ReadoutInference.

   propFunctions: Association[String -> handler], where each handler is either
     - a 2-arg Function: Function[{data, opts}, body]
     - a 1-arg Function: Function[data, body]                (extra opts silently ignored)
     - a bare symbol referring to a single-arg DownValue:    handler[data_] := …

   For bare DownValue handlers, the 2-arg call form does not match the rule,
   leaving the expression unevaluated.  We detect this and retry with the
   1-arg form so callers see the intended result, not a literal expression.

   We deliberately do NOT wrap the handler call in Check[…, $Failed]: that idiom
   turns *any* generated message — including informational ones like
   FindMinimum::lstol or NDSolve convergence notices — into a Missing[]
   placeholder, hiding real results behind cosmetic warnings.  Real failures
   are signalled by the handler returning $Failed explicitly. *)
iDispatchProperty[head_Symbol, propFunctions_Association, data_Association, key_String, opts_List] :=
  Module[{fn, raw, result, nMsg = Length[$MessageList]},
    fn = Lookup[propFunctions, key, None];
    If[fn === None,
      If[KeyExistsQ[data, key],
        data[key],
        Message[head::undefprop, key];
        Missing["KeyAbsent", key]
      ],
      raw = fn[data, opts];
      (* If 2-arg call did not reduce (bare DownValue with `fn[data_]` only),
         retry with the 1-arg form. *)
      result = If[Head[raw] === fn && Length[raw] == 2,
        fn[data],
        raw
      ];
      (* failprop names as the reason the first message the handler added to
         $MessageList; a message turned off with Off or cut off by General::stop is
         not recorded there, and the reason then says no message was given *)
      If[result === $Failed,
        Message[head::failprop, key,
          First[Drop[$MessageList, UpTo[nMsg]], "an error it gave no message for"]];
        Missing["PropertyError", key],
        result
      ]
    ]
  ];

