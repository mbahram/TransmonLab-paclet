---
Template: Symbol
Name: ChargeMatrixElement
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/ChargeMatrixElement
Keywords: [charge matrix element, dipole moment, Cooper-pair box, transmon, Rabi rate, selection rule, parity, Koch07, Bishop10, charge basis, qubit drive]
SeeAlso: [ChargeMatrixElementApprox, TransmonSpectrum, TransmonSystem, DispersiveShiftExact, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[ChargeMatrixElement]()[*spec*,*i*,*j*]</code> returns the exact charge-operator matrix element 〈i|n̂|j〉 between transmon eigenstates |i〉 and |j〉 in the TransmonSpectrum object spec.

## Details & Options

- ChargeMatrixElement returns \[LeftAngleBracket]i|n\:0302|j\[RightAngleBracket], where n\:0302 is the Cooper-pair number operator (the conjugate of the Josephson phase) and |i\[RightAngleBracket], |j\[RightAngleBracket] are exact charge-basis eigenstates of the Cooper-pair box Hamiltonian H = 4 E_C (n\:0302 - n_g)2 - E_J cos(\[Phi]) (Koch07 \[Section]2; Bishop10 Eq.2.32).
- Level indices are 0-based: i = 0 is the ground state |0\[RightAngleBracket], i = 1 is |1\[RightAngleBracket], and so on. The arguments i and j must satisfy 0 \[LessEqual] i, j < spec["NLevels"]; otherwise a ChargeMatrixElement::bounds message fires and $Failed is returned.
- The matrix is Hermitian, so \[LeftAngleBracket]i|n\:0302|j\[RightAngleBracket] = \[LeftAngleBracket]j|n\:0302|i\[RightAngleBracket]*. At the symmetric point n_g = 0 (or n_g = 1/2) the eigenstates have definite parity under n \[Rule] -n, so n\:0302 \, which is odd under that parity \, connects only states of opposite parity. As a consequence \[LeftAngleBracket]i|n\:0302|i\[RightAngleBracket] = 0 and \[LeftAngleBracket]even|n\:0302|even\[RightAngleBracket] = \[LeftAngleBracket]odd|n\:0302|odd\[RightAngleBracket] = 0 at the sweet spot.
- For large E_J/E_C the matrix element follows the harmonic-oscillator ladder |\[LeftAngleBracket]j|n\:0302|j+1\[RightAngleBracket]| \[TildeTilde] \[Sqrt]((j+1)/2) (E_J/8E_C)^{1/4} (Bishop10 Eq.2.41). This is the closed-form expression evaluated by ChargeMatrixElementApprox.
- The full matrix is precomputed once during the diagonalization in TransmonSpectrum and stored in spec["ChargeMatrixElements"]; ChargeMatrixElement[spec, i, j] reads it out in O(1). The equivalent property-dispatch form is spec["MatrixElement", {i, j}].
- The 0\[Rule]1 matrix element drives Rabi oscillations: the resonant Rabi rate is \[CapitalOmega]_R / 2\[Pi] = 2 g |\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]| (drive amplitude in n\:0302-coupled units). Same-parity off-diagonal terms (e.g. \[LeftAngleBracket]0|n\:0302|2\[RightAngleBracket]) drive two-photon leakage and vanish identically at the sweet spot.

## Basic Examples

Build a TransmonSpectrum at a typical transmon operating point E_J/E_C = 50:

```wl
spec = TransmonSpectrum[50.0, 4]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

Read out the exact 0\[Rule]1 charge matrix element \[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]:

```wl
ChargeMatrixElement[spec, 0, 1]
```
<!-- => 1.0878008049311179 -->

---

Wrap with Abs to drop any residual sign \, the convention enforced in TransmonSpectrum gives \[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket] \[GreaterEqual] 0 already:

```wl
Abs[ChargeMatrixElement[spec, 0, 1]]
```
<!-- => 1.0878008049311179 -->

---

The equivalent property-dispatch form, accessing the matrix element through the spectrum object:

```wl
spec["MatrixElement", {0, 1}]
```
<!-- => 1.0878008049311179 -->

## Scope

### 0 \[Rule] 1 transition (qubit drive)

This matrix element sets the resonant Rabi rate \[CapitalOmega]_R = 2 g |\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]| for a charge-coupled microwave drive at the qubit frequency:

```wl
Abs[ChargeMatrixElement[spec, 0, 1]]
```
<!-- => 1.0878008049311179 -->

### 0 \[Rule] 2 transition (leakage at the sweet spot)

At the symmetric n_g = 0 point, parity selection forces |\[LeftAngleBracket]0|n\:0302|2\[RightAngleBracket]| = 0 to machine precision:

```wl
spec5 = TransmonSpectrum[50.0, 5]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

Confirm the selection rule with a direct readout:

```wl
Abs[ChargeMatrixElement[spec5, 0, 2]]
```
<!-- => 7.393676889380076*^-16 -->

### 0 \[Rule] 3 transition (suppressed, opposite parity)

|0\[RightAngleBracket] and |3\[RightAngleBracket] have opposite parity, so \[LeftAngleBracket]0|n\:0302|3\[RightAngleBracket] is nonzero but ~30\[Times] smaller than \[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket] at E_J/E_C = 50:

```wl
Abs[ChargeMatrixElement[spec5, 0, 3]]
```
<!-- => 0.039505728732453706 -->

### Higher-level transitions

|\[LeftAngleBracket]j|n\:0302|j+1\[RightAngleBracket]| grows with j as \[Sqrt](j+1), tracking the harmonic-oscillator ladder. For 1 \[Rule] 2:

```wl
Abs[ChargeMatrixElement[spec5, 1, 2]]
```
<!-- => 1.4902731249183572 -->

---

And for 2 \[Rule] 3:

```wl
Abs[ChargeMatrixElement[spec5, 2, 3]]
```
<!-- => 1.7552448347173895 -->

### Charge-offset dependence

Move off the sweet spot to n_g = 0.25. The 0\[Rule]1 element is essentially unchanged at large E_J/E_C, but the parity-forbidden 0\[Rule]2 element acquires a small finite value:

```wl
specNg = TransmonSpectrum[50.0, 4, "ChargeOffset" -> 0.25]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

The 0\[Rule]1 element \, periodic in n_g with very small amplitude (charge dispersion):

```wl
Abs[ChargeMatrixElement[specNg, 0, 1]]
```
<!-- => 1.087800857310019 -->

---

The 0\[Rule]2 element \, no longer vanishes once parity is broken:

```wl
Abs[ChargeMatrixElement[specNg, 0, 2]]
```
<!-- => 0.000010295122402093863 -->

## Generalizations and Extensions

### Full charge-matrix

The complete (NLevels \[Times] NLevels) charge matrix is precomputed once during diagonalization and stored on the TransmonSpectrum object. Pull the raw matrix directly:

```wl
spec = TransmonSpectrum[50.0, 3]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

Read the full (numeric) matrix:

```wl
nMat = spec["ChargeMatrixElements"]
```
<!-- => {{-2.577484813831996*^-15, 1.0878008049311179, 7.393676889380076*^-16}, {1.0878008049311179, 1.4549895344243142*^-15, -1.4902731249183572}, \ {6.769814889103248*^-16, -1.4902731249183572, 7.801321922462747*^-15}} -->

### Sum-rule check

Completeness gives \[Sum]_j |\[LeftAngleBracket]0|n\:0302|j\[RightAngleBracket]|2 = \[LeftAngleBracket]0|n\:03022|0\[RightAngleBracket]. With six levels the truncated partial sum accounts for >99.9% of the full \[LeftAngleBracket]0|n\:03022|0\[RightAngleBracket] = 1.18488 expected from the ground-state charge variance at E_J/E_C = 50:

```wl
spec6 = TransmonSpectrum[50.0, 6]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

The partial sum:

```wl
Sum[Power[ChargeMatrixElement[spec6, 0, j], 2], {j, 0, 5}]
```
<!-- => 1.1848818284323004 -->

## Applications

### Dipole moment scaling with E_J/E_C

For a charge-coupled drive of strength g, the resonant Rabi rate is \[CapitalOmega]_R = 2 g |\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]|. The 0\[Rule]1 matrix element grows as (E_J/8E_C)^{1/4} \, tracking the harmonic-oscillator ladder:

```wl
Table[{ejec, 
  Abs[ChargeMatrixElement[TransmonSpectrum[ejec, 2], 0, 
    1]]}, {ejec, {1.0, 5.0, 10.0, 20.0, 50.0, 100.0}}]
```
<!-- => {{1., 0.16999356276389804}, {5., 0.5372380376027461}, {10., 0.6931962212696829}, {20., 0.8487336106113702}, {50., 1.0878008049311179}, {100., 1.3047875496582917}} -->

### Leakage suppression at the sweet spot

DRAG-style leakage suppression starts from the observation that 0\[Rule]2 transitions vanish identically at n_g = 0. At any finite n_g the 0\[Rule]2 element acquires a value proportional to charge dispersion \[Epsilon]_2, but at E_J/E_C = 50 the suppression is overwhelming:

```wl
Abs[ChargeMatrixElement[TransmonSpectrum[50.0, 4], 0, 2]]
```
<!-- => 7.393676889380076*^-16 -->

## Properties and Relations

### Hermiticity

\[LeftAngleBracket]i|n\:0302|j\[RightAngleBracket] = \[LeftAngleBracket]j|n\:0302|i\[RightAngleBracket] for the real eigenstates produced at the n_g = 0 sweet spot:

```wl
{ChargeMatrixElement[spec, 0, 1], ChargeMatrixElement[spec, 1, 0]}
```
<!-- => {1.0878008049311179, 1.0878008049311179} -->

### Ratio of exact to perturbative

At E_J/E_C = 50 the exact matrix element is 97% of the (E_J/8E_C)^{1/4} large-E_J asymptote:

```wl
Abs[ChargeMatrixElement[TransmonSpectrum[50.0, 3], 0, 1]]/
 ChargeMatrixElementApprox[50.0, 0]
```
<!-- => 0.9729586183219872 -->

---

The agreement degrades at lower E_J/E_C; at E_J/E_C = 5 the exact value is only 85% of the asymptote:

```wl
Abs[ChargeMatrixElement[TransmonSpectrum[5.0, 3], 0, 1]]/
 ChargeMatrixElementApprox[5.0, 0]
```
<!-- => 0.8544993713714322 -->

### Periodicity in n_g

|\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]| is periodic in n_g with period 1, and \, for E_J/E_C \[GreaterEqual] 20 \, essentially flat (its variation across a full period is the charge dispersion of the dipole element). At E_J/E_C = 50 the 1-period change is below 10\^-7:

```wl
Abs[ChargeMatrixElement[
   TransmonSpectrum[50.0, 3, "ChargeOffset" -> 0.5], 0, 1]] - 
 Abs[ChargeMatrixElement[
   TransmonSpectrum[50.0, 3, "ChargeOffset" -> 0.0], 0, 1]]
```
<!-- => 1.0476941625370273*^-7 -->

## Possible Issues

If the requested level indices exceed spec["NLevels"], ChargeMatrixElement fires the bounds message and returns $Failed:

```wl
ChargeMatrixElement[TransmonSpectrum[50.0, 2], 0, 5]
```
<!-- => $Failed -->

---

Same for negative level indices \, the dispatcher requires 0 \[LessEqual] i, j < spec["NLevels"]:

```wl
ChargeMatrixElement[TransmonSpectrum[50.0, 3], -1, 0]
```
<!-- => $Failed -->