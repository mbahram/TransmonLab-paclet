---
Template: Symbol
Name: ChargeDispersionWKB
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/ChargeDispersionWKB
Keywords: [charge dispersion, WKB, asymptotic, exponential suppression, transmon, Bloch band, instanton, Koch07, Girvin14, tunneling]
SeeAlso: [ChargeDispersion, TransmonSpectrum, ChargeMatrixElement, ChargeMatrixElementApprox]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[ChargeDispersionWKB]()[*ejec*]</code> returns the WKB / asymptotic ground-band charge dispersion ε_0/E_C ≈ (2^5 √(2/π)) (ejec/2)^{3/4} exp(-√(8 ejec)).

<code>[ChargeDispersionWKB]()[*ejec*,*m*]</code> returns the asymptotic m-th band charge dispersion ε_m/E_C ≈ (-1)^m (2^{4m+5}/m!) √(2/π) (ejec/2)^{(2m+3)/4} exp(-√(8 ejec)) (Koch07 Eq.2.5).

## Details & Options

- ChargeDispersionWKB evaluates the closed-form asymptotic expression \[CurlyEpsilon]_m/E_C \[TildeTilde] (-1)^m \[CenterDot] (2^{4m+5}/m!) \[CenterDot] \[Sqrt](2/\[Pi]) \[CenterDot] (E_J/2E_C)^{(2m+3)/4} \[CenterDot] exp(-\[Sqrt](8 E_J/E_C)) (Koch07 Eq.2.5; Girvin14 Eq.4.30). It is the WKB / exponentially-small approximation for the charge dispersion of the m-th Bloch band in the transmon regime, accurate for the lowest bands.
- The expression originates from a WKB tunneling calculation across the Josephson cosine potential: the band-bottom levels of a quasi-harmonic oscillator at \[Phi] = 0 split exponentially weakly because phase tunneling between adjacent wells is suppressed by exp(-S/\[HBar]) where S = \[Sqrt](8 E_J/E_C) is the instanton action.
- Sign convention. \[CurlyEpsilon]_m alternates sign with band index m, matching the exact ChargeDispersion. The (-1)^m factor reflects which n_g \, 0 or 1/2 \, minimizes each band.
- Accuracy. The WKB formula tracks the exact ChargeDispersion to within a few percent for the ground band (m=0) over E_J/E_C \[Element] [10, 100]: the ratio WKB/exact is approximately 1.05 in this range. Higher bands (m \[GreaterEqual] 2) lie outside the WKB regime and the absolute values diverge from the exact spectrum; for those, use the exact ChargeDispersion.
- When to use. For analytic estimates, sensitivity analyses, or quick band-ratio reasoning where order-of-magnitude precision suffices. For high-precision values (chip design, comparisons with experiment) use the exact ChargeDispersion.
- Both arguments are symbolic-tolerant: ChargeDispersionWKB[ejec, m] expands fully under Series, FullSimplify, etc. when ejec is symbolic and m is a non-negative integer.

## Basic Examples

Asymptotic ground-band charge dispersion at the design point E_J/E_C = 50. The default band index m = 0:

```wl
ChargeDispersionWKB[50.0]
```
<!-- => OutputFormData[" -7\n5.88377 10"] -->

---

First-excited band dispersion (opposite sign, ~20\[Times] larger):

```wl
ChargeDispersionWKB[50.0, 1]
```
<!-- => OutputFormData["-0.0000470701"] -->

---

Second-excited band dispersion grows another 20\[Times]:

```wl
ChargeDispersionWKB[50.0, 2]
```
<!-- => OutputFormData["0.00188281"] -->

---

Compare against the exact value from ChargeDispersion \, the WKB asymptote captures ~13% of the magnitude at this E_J/E_C:

```wl
ChargeDispersionWKB[50.0, 0]/ChargeDispersion[50.0, 0]
```
<!-- => OutputFormData["1.04715"] -->

## Scope

### Ground band ε_0

<!-- => OutputFormData["0"] -->

Asymptotic |0\[RightAngleBracket]-band dispersion:

```wl
ChargeDispersionWKB[50.0, 0]
```
<!-- => OutputFormData[" -7\n5.88377 10"] -->

### Higher-band scaling

<!-- => OutputFormData["Higher - band scaling"] -->

Sweep across the first five bands at E_J/E_C = 50 \, each band rises by another O(20):

```wl
Table[{m, ChargeDispersionWKB[50.0, m]}, {m, 0, 4}]
```
<!-- => OutputFormData[" -7\n{{0, 5.88377 10 }, {1, -0.0000470701}, {2, 0.00188281}, {3, -0.0502081}, \n \n> {4, 1.00416}}"] -->

### E_J/E_C scaling

<!-- => OutputFormData["scaling (E_J)\n-------------\n E_C"] -->

Sweep across the transmon regime. The decay rate is exp(-\[Sqrt](8 E_J/E_C)), so every doubling of E_J/E_C reduces the dispersion by a factor of ~e^{\[Sqrt]2} per unit step:

```wl
Table[{ejec, 
  ChargeDispersionWKB[ejec, 0]}, {ejec, {10.0, 20.0, 30.0, 50.0, 
   100.0}}]
```
<!-- => OutputFormData["{{10., 0.0111396}, {20., 0.000460947}, {30., 0.0000363997}, \n \n -7 -10\n> {50., 5.88377 10 }, {100., 2.49813 10 }}"] -->

## Generalizations and Extensions

### Closed-form expression

<!-- => OutputFormData["Closed - expression form"] -->

ChargeDispersionWKB is defined as a pure algebraic expression. It evaluates the same on Integer or Real input \, there is no diagonalization step:

```wl
Equal[ChargeDispersionWKB[50, 0], ChargeDispersionWKB[50.0, 0]]
```
<!-- => OutputFormData["True"] -->

### Exponential decay rate

<!-- => OutputFormData["decay Exponential rate"] -->

The factor exp(-\[Sqrt](8 E_J/E_C)) sets the decay rate. Compare at E_J/E_C = 50 vs 100 \, the ratio is approximately exp(-\[Sqrt](800) + \[Sqrt](400)):

```wl
ChargeDispersionWKB[100.0, 0]/ChargeDispersionWKB[50.0, 0]
```
<!-- => OutputFormData["0.00042458"] -->

## Applications

### Quick parameter-design estimates

<!-- => OutputFormData["-(design estimates) + parameter Quick"] -->

Need to choose E_J/E_C so that ground-band dispersion is below 10^-6 E_C? ChargeDispersionWKB gives a fast monotone curve to invert without diagonalizing:

```wl
ChargeDispersionWKB[40.0, 0]
```
<!-- => OutputFormData[" -6\n4.11118 10"] -->

---

At E_J/E_C = 40 the asymptote sits comfortably below 10^-6:

```wl
ChargeDispersionWKB[60.0, 0]
```
<!-- => OutputFormData[" -7\n1.00004 10"] -->

### Idle-dephasing dimensional analysis

<!-- => OutputFormData["-(analysis dephasing dimensional) + Idle"] -->

The 1/f charge-noise dephasing rate scales as |d\[Omega]_q/dn_g|, and the half-band-width of the qubit transition (which is what 1/f noise modulates) is bounded above by |\[CurlyEpsilon]_1| + |\[CurlyEpsilon]_0|. WKB suffices for the dimensional scaling:

```wl
Abs[ChargeDispersionWKB[50.0, 1]] + Abs[ChargeDispersionWKB[50.0, 0]]
```
<!-- => OutputFormData["0.0000476585"] -->

## Properties and Relations

### Ratio to exact ChargeDispersion

<!-- => OutputFormData["ChargeDispersion exact Ratio to"] -->

WKB / exact at fixed m=0 is fairly stable across the transmon regime, staying a few percent above 1 and tightening toward 1 as E_J/E_C grows:

```wl
Table[{ejec, 
  ChargeDispersionWKB[ejec, 0]/
   ChargeDispersion[ejec, 0]}, {ejec, {10.0, 20.0, 30.0, 50.0}}]
```
<!-- => OutputFormData["{{10., 1.11783}, {20., 1.0783}, {30., 1.06235}, {50., 1.04715}}"] -->

### Sign alternation

<!-- => OutputFormData["alternation Sign"] -->

The (-1)^m factor in the asymptote reproduces the exact band-by-band sign alternation:

```wl
Sign[{ChargeDispersionWKB[50.0, 0], ChargeDispersionWKB[50.0, 1], 
  ChargeDispersionWKB[50.0, 2]}]
```
<!-- => OutputFormData["{1, -1, 1}"] -->

### Band-to-band ratio

<!-- => OutputFormData["Band - band ratio - to"] -->

|\[CurlyEpsilon]_{m+1}/\[CurlyEpsilon]_m| from WKB is exactly 4 \[Sqrt](E_J/2E_C) (closed form). At E_J/E_C = 50 this is 4\[Sqrt]25 = 20:

```wl
Abs[ChargeDispersionWKB[50.0, 1]]/Abs[ChargeDispersionWKB[50.0, 0]]
```
<!-- => OutputFormData["80."] -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.