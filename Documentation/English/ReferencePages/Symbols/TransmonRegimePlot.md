---
Template: Symbol
Name: TransmonRegimePlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonRegimePlot
Keywords: [transmon, Cooper pair box, crossover, regime, EJ/EC, anharmonicity, perturbation theory, Koch, Krantz, Rasmussen, circuit QED, spectrum, visualization]
SeeAlso: [TransmonSystem, TransmonSpectrum, CPBHamiltonian, CPBSpectrumPlot, TransmonRegimePlot, ChargeMatrixElement, TransmonFrequency, TransmonAnharmonicity, ChargeDispersion, TransmonCoupling, DispersiveShiftExact, TransmonFrequencyApprox, TransmonAnharmonicityApprox, ChargeMatrixElementApprox, ChargeDispersionWKB, ListLinePlot]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonRegimePlot]()[]</code> plots exact vs. perturbative comparison of a transmon observable as a function of EJ/EC, with default settings (Quantity = Frequency, EJECRange = {1, 100}).

<code>[TransmonRegimePlot]()[*opts*]</code> plots with named options Quantity, EJECRange, NPoints, plus any standard plot option.

## Details & Options

- The plot overlays two curves: the exact value from charge-basis diagonalization (via TransmonSpectrum) and the corresponding perturbative formula. Three observables are available via the "Quantity" option.
- "Quantity" \[Rule] "Frequency" plots \[Omega]_01/EC vs EJ/EC. The perturbative comparison is \[Sqrt](8 EJ/EC) \[Minus] 1; agreement is better than 1% above EJ/EC \[TildeTilde] 50.
- "Quantity" \[Rule] "Anharmonicity" plots \[Alpha]/EC = (\[Omega]_12 \[Minus] \[Omega]_01) / EC vs EJ/EC. The perturbative comparison is the constant \[Minus]1.
- "Quantity" \[Rule] "MatrixElement" plots the dimensionless |\[LeftAngleBracket]0|n̂|1\[RightAngleBracket]| vs EJ/EC. The perturbative comparison is \[Sqrt](1/2) \[CenterDot] (EJ/8EC)^(1/4).
- The crossover between Cooper-pair-box behavior (EJ/EC < 1) and transmon behavior (EJ/EC > 50) is the central organizing fact of transmon design. This plot is a quick visual diagnostic: above the threshold the exact and perturbative curves overlap; below, they diverge. The convention in the literature (Koch07, Krantz19, Rasmussen21) is to call EJ/EC \[GreaterEqual] 50 the transmon regime.
- The following options can be given:

|   |   |   |
|---|---|---|
| "Quantity" | "Frequency" | observable to compare: "Frequency" / "Anharmonicity" / "MatrixElement" |
| "EJECRange" | {1, 100} | {min, max} for the EJ/EC sweep axis |
| "NPoints" | 50 | number of sample points along the EJ/EC axis |
| Standard plot options | Inherited | ImageSize, PlotStyle, FrameLabel, etc. forwarded to ListLinePlot |

- See the Options ExampleSection for one rung per option. Plot styling options (PlotStyle, PlotLegends, FrameLabel, ImageSize, ...) inherit from ListLinePlot; only the three direct options are documented in the ladder.

## Basic Examples

Default call \, frequency \[Omega]_01/EC exact vs perturbative across EJ/EC \[Element] [1, 100]:

```wl
TransmonRegimePlot[]
```

---

Anharmonicity \[Alpha]/EC \- exact value compared to the constant \[Minus]1 EC asymptote:

```wl
TransmonRegimePlot["Quantity" -> "Anharmonicity"]
```

---

Charge matrix element |\[LeftAngleBracket]0|n̂|1\[RightAngleBracket]| against (EJ/8EC)^(1/4)/\[Sqrt]2:

```wl
TransmonRegimePlot["Quantity" -> "MatrixElement"]
```

## Scope

### vs anharmonicity

The exact anharmonicity stays close to its asymptote of \[Minus]1 EC across the transmon regime:

```wl
TransmonRegimePlot["Quantity" -> "Anharmonicity"]
```

---

### vs matrix element

|\[LeftAngleBracket]0|n̂|1\[RightAngleBracket]| grows as (EJ/8EC)^(1/4) in the deep transmon limit:

```wl
TransmonRegimePlot["Quantity" -> "MatrixElement"]
```

---

### across EJ/EC

Restrict the comparison to the low-EJ/EC regime where deviations are largest:

```wl
TransmonRegimePlot["EJECRange" -> {1, 20}]
```

## Options

### "Quantity"

"Quantity" selects which observable is plotted. The three accepted values mirror the three core derived quantities of the transmon spectrum:

```wl
TransmonRegimePlot["Quantity" -> "Frequency"]
```

```wl
TransmonRegimePlot["Quantity" -> "Anharmonicity"]
```

```wl
TransmonRegimePlot["Quantity" -> "MatrixElement"]
```

---

### "EJECRange"

"EJECRange" sets {ejmin, ejmax}. Default is {1, 100}. Narrow to the threshold:

```wl
TransmonRegimePlot["EJECRange" -> {30, 80}]
```

---

### "NPoints"

"NPoints" controls the density of the EJ/EC sweep (default 50). Coarse for speed:

```wl
TransmonRegimePlot["NPoints" -> 15]
```

And fine for smoother curves:

```wl
TransmonRegimePlot["NPoints" -> 200]
```

---

### Standard plot options

All non-named options pass through to the underlying ListLinePlot:

```wl
TransmonRegimePlot["EJECRange" -> {1, 50}, ImageSize -> 400, 
 GridLines -> Automatic]
```

## Applications

Identify the transmon-regime threshold visually \, above EJ/EC \[TildeTilde] 50 the exact and perturbative frequencies overlap to within 1%:

```wl
TransmonRegimePlot["EJECRange" -> {1, 80}, 
 GridLines -> {{50}, Automatic}]
```

---

Use the plot during design to argue that a candidate device sits firmly in the transmon regime. Numerical confirmation of the visual reading:

```wl
spec = TransmonSpectrum[50.0, 3]; 
relError = Abs[TransmonFrequency[spec] - TransmonFrequencyApprox[50.0]]/
 TransmonFrequency[spec]
```
<!-- => "0.003064" -->

## Properties and Relations

The exact frequency curve in the plot comes from TransmonFrequency applied to TransmonSpectrum[ej, 3] for each sample:

```wl
TransmonFrequency[TransmonSpectrum[50.0, 3]]
```
<!-- => "18.94" -->

---

The perturbative curve is TransmonFrequencyApprox \- the asymptotic expansion \[Sqrt](8 EJ/EC) \[Minus] 1:

```wl
TransmonFrequencyApprox[50.0]
```
<!-- => "19." -->

---

The anharmonicity perturbative comparison is identically \[Minus]1, independent of EJ/EC:

```wl
TransmonAnharmonicityApprox[]
```
<!-- => "-1." -->

## Possible Issues

Asking for an unknown Quantity fires a message:

```wl
TransmonRegimePlot["Quantity" -> "Bogus"]
```
<!-- => "TransmonRegimePlot::quantity: Unknown quantity " Bogus "." -->
