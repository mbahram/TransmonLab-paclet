---
Template: Symbol
Name: TransmonSpectrum
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonSpectrum
Keywords: [transmon, Cooper pair box, charge basis, diagonalization, EJ/EC, anharmonicity, charge dispersion, Koch, spectrum, matrix elements, Bishop, Krantz, circuit QED]
SeeAlso: [TransmonSystem, TransmonSpectrum, CPBHamiltonian, CPBSpectrumPlot, TransmonRegimePlot, ChargeMatrixElement, TransmonFrequency, TransmonAnharmonicity, ChargeDispersion, TransmonCoupling, DispersiveShiftExact, TransmonFrequencyApprox, TransmonAnharmonicityApprox, ChargeMatrixElementApprox, ChargeDispersionWKB]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonSpectrum]()[*ejec*]</code> diagonalizes the Cooper-pair-box Hamiltonian exactly in the charge basis at EJ/EC = ejec and returns the four lowest transmon eigenstates.

<code>[TransmonSpectrum]()[*ejec*,*nLevels*]</code> keeps the lowest nLevels eigenstates.

<code>[TransmonSpectrum]()[*ejec*,*nLevels*,*opts*]</code> diagonalizes with the named options ChargeOffset and ChargeMax.

<code>[TransmonSpectrum]()[*data*]["prop"]</code> extracts a named property ("Frequency", "Anharmonicity", "ChargeDispersion", "MatrixElement", "Plot", "Properties").

## Details & Options

- The first argument ejec is the dimensionless Josephson-to-charging-energy ratio EJ/EC. All eigenvalues are returned in units of EC, shifted so the ground-state energy E_0 is zero.
- The CPB Hamiltonian in the charge basis is H/EC = 4(n \[Minus] n_g)^2 \[Minus] (EJ/EC) cos\[CenterDot]\[CurlyPhi]. With ng = 0 and a charge-basis truncation of \[PlusMinus]nmax Cooper pairs the Hamiltonian is a (2 nmax+1)\[Times](2 nmax+1) real tridiagonal sparse matrix \, see CPBHamiltonian for the explicit construction.
- Eigenvectors are normalized and given a deterministic sign convention: the largest-magnitude component is positive, and the sign of \[Psi]_1 is flipped so that \[LeftAngleBracket]0|n̂|1\[RightAngleBracket] \[GreaterEqual] 0.
- ChargeMatrixElements is a precomputed nLevels\[Times]nLevels matrix \[LeftAngleBracket]i|n̂|j\[RightAngleBracket]; ChargeMatrixElement[spec, i, j] reads from it without re-diagonalization. Index 0 is the ground state.
- Access properties with spec["PropertyName"]. Computed properties (Frequency, Anharmonicity, ChargeDispersion, MatrixElement, Plot) are derived from the stored eigenvalues / eigenvectors / matrix elements. spec["Properties"] lists every available key; spec["PropertyGuide"] returns a documented Dataset.
- TransmonSpectrum is the engine behind TransmonSystem's EJ/EC mode: when "EJ" and "EC" are both supplied, TransmonSystem stores a TransmonSpectrum[3] and replaces the perturbative \[Omega]_q \[TildeTilde] \[Sqrt](8 EJ EC) \[Minus] EC formula by exact diagonalization.
- The following options can be given:

|   |   |   |
|---|---|---|
| "ChargeOffset" | 0 | gate offset charge n_g (only the fractional part matters) |
| "ChargeMax" | 20 | charge-basis truncation: matrix dimension is (2 nmax+1) |

- See the Options ExampleSection below for an option-by-option ladder. See "Properties \[FilledVerySmallSquare] Relations" for relations to the helper functions TransmonFrequency, TransmonAnharmonicity, ChargeMatrixElement, ChargeDispersion, and the analytic approximations.

## Basic Examples

Diagonalize the transmon Hamiltonian at EJ/EC = 50 with the default four-level truncation \, the summary box reports the EJ/EC ratio, the 0\[Rule]1 transition frequency \[Omega]01/EC, the anharmonicity \[Alpha]/EC, and the number of levels kept:

```wl
TransmonSpectrum[50.0]
```
<!-- => TransmonSpectrum[  " EJ/EC: 50." " \[Omega]01/EC: 18.94" " \[Alpha]/EC: -1.149" " \ Levels: 4"] -->

---

Request more levels:

```wl
TransmonSpectrum[50.0, 6]
```
<!-- => TransmonSpectrum[  " EJ/EC: 50." " \[Omega]01/EC: 18.94" " \[Alpha]/EC: -1.149" " \ Levels: 6"] -->

---

Read the exact transition frequency \[Omega]01/EC and anharmonicity \[Alpha]/EC from the stored eigenvalues:

```wl
TransmonSpectrum[50.0, 4]["Frequency"]
```
<!-- => "18.941918924316973" -->

---

Anharmonicity \[Alpha]/EC = \[Omega]12 \[Minus] \[Omega]01:

```wl
TransmonSpectrum[50.0, 4]["Anharmonicity"]
```
<!-- => "-1.1492230292253964" -->

---

The full eigenvalue list, in units of EC with E_0 = 0:

```wl
TransmonSpectrum[50.0, 4]["Eigenvalues"]
```
<!-- => "{0., 18.94, 36.73, 53.24}" -->

## Scope

### Property guide

spec["PropertyGuide"] returns a Dataset that enumerates every property key the spectrum supports, with a one-line description and the underlying storage form. Use it to discover the API surface for a fresh spec:

```wl
TransmonSpectrum[50.0, 3]["PropertyGuide"]
```
<!-- => Dataset[\[Ellipsis]] -->

### Build directly from TransmonSystem

Supplying "EJ" and "EC" to TransmonSystem turns on EJ/EC mode \, a TransmonSpectrum object is stored on the system and used for QubitFrequency/Anharmonicity:

```wl
sys = TransmonSystem["EJ" -> 15.*^9, "EC" -> 300.*^6]
```
<!-- => TransmonSystem[" EJ/EC: 50." " QubitFrequency: 5.682 GHz"] -->

Retrieve the underlying TransmonSpectrum:

```wl
sys["TransmonSpectrum"]
```
<!-- => TransmonSpectrum[" EJ/EC: 50." " \[Omega]01/EC: 18.94" " Levels: 3"] -->

---

### From an explicit EJ/EC ratio

Diagonalize at a low ratio (charge-qubit regime):

```wl
TransmonSpectrum[1.0]
```
<!-- => TransmonSpectrum[" EJ/EC: 1." " \[Omega]01/EC: 4.101" " Levels: 4"] -->

And in the deep transmon regime:

```wl
TransmonSpectrum[100.0]
```
<!-- => TransmonSpectrum[  " EJ/EC: 100." " \[Omega]01/EC: 27.28" " Levels: 4"] -->

---

### Number-of-levels truncation

Asking for only two levels is the cheapest call \- no anharmonicity will be available because that needs \[GreaterEqual] 3 levels:

```wl
TransmonSpectrum[50.0, 2]
```
<!-- => TransmonSpectrum[" EJ/EC: 50." " \[Omega]01/EC: 18.94" " Levels: 2"] -->

Eight levels is plenty for multi-level dispersive shift calculations:

```wl
TransmonSpectrum[50.0, 8]["Eigenvalues"]
```
<!-- => "{0., 18.94, 36.73, 53.24, 68.45, 82.49, 95.35, 107.01}" -->

## Generalizations and Extensions

### Charge offset n_g

By default n_g = 0 (the sweet spot). At n_g = 1/2 the Hamiltonian is at the maximum-charge-dispersion point \, for a deep transmon the change in \[Omega]_01 is exponentially small:

```wl
TransmonSpectrum[50.0, 4, "ChargeOffset" -> 0.5]["Frequency"]
```
<!-- => "18.941879294018452" -->

At low EJ/EC the same shift is large \- this is the charge-qubit regime:

```wl
TransmonSpectrum[1.0, 4, "ChargeOffset" -> 0.5]["Frequency"]
```
<!-- => "0.7937005259840998" -->

---

### Flux-tunable EJ via a SQUID

Sweeping the flux bias of a symmetric SQUID transmon (asymmetry d = 0) modulates the effective EJ. Build a quick EJ\[Rule]flux map:

```wl
fluxBias = 0.25; ejEffective = 30.0*Abs[Cos[Pi*fluxBias]]
```
<!-- => "21.213203435596427" -->

Diagonalize at the flux-tuned ratio:

```wl
TransmonSpectrum[21.21, 4]
```
<!-- => TransmonSpectrum[  " EJ/EC: 21.21" " \[Omega]01/EC: 11.97" " Levels: 4"] -->

## Options

### "ChargeOffset"

"ChargeOffset" sets n_g \, zero is the sweet spot, 1/2 is the maximally dispersive point:

```wl
TransmonSpectrum[20.0, 3, "ChargeOffset" -> 0]["Frequency"]
```
<!-- => "11.535" -->

Move to the maximally dispersive charge bias:

```wl
TransmonSpectrum[20.0, 3, "ChargeOffset" -> 0.5]["Frequency"]
```
<!-- => "11.541" -->

---

### "ChargeMax"

"ChargeMax" sets the charge-basis truncation. For EJ/EC \[GreaterEqual] 20 the default nmax = 20 is more than enough \- increase only for shallow transmons or higher levels:

```wl
TransmonSpectrum[50.0, 4, "ChargeMax" -> 30]["Frequency"]
```
<!-- => "18.941918924316955" -->

And the default for comparison:

```wl
TransmonSpectrum[50.0, 4, "ChargeMax" -> 20]["Frequency"]
```
<!-- => "18.941918924316973" -->

## Applications

Identify the computational subspace \, the |0\[RightAngleBracket]\[Rule]|1\[RightAngleBracket] transition and its detuning from |1\[RightAngleBracket]\[Rule]|2\[RightAngleBracket]:

```wl
spec = TransmonSpectrum[50.0, 3]; {spec["Frequency"], 
 spec["Anharmonicity"]}
```
<!-- => "{18.94, -1.149}" -->

---

Anharmonicity sets the leakage budget: the smaller |\[Alpha]/EC|, the more vulnerable the gate is to leakage. Compare across EJ/EC:

```wl
Map[Function[
  ej, {ej, TransmonAnharmonicity[TransmonSpectrum[ej, 3]]}], {10.0, 
  20.0, 50.0, 100.0, 200.0}]
```
<!-- => "{{10., -2.55}, {20., -1.455}, {50., -1.149}, {100., -1.095}, {200., -1.064}}" -->

## Properties and Relations

TransmonFrequency[spec] and spec["Frequency"] are the same number:

```wl
spec = TransmonSpectrum[50.0, 4]; 
TransmonFrequency[spec] == spec["Frequency"]
```
<!-- => "True" -->

---

ChargeMatrixElement reads from the precomputed matrix; spec["MatrixElement", {i, j}] is the property-dispatch form:

```wl
ChargeMatrixElement[spec, 0, 1] == spec["MatrixElement", {0, 1}]
```
<!-- => "True" -->

---

The exact frequency agrees with the perturbative \[Sqrt](8 EJ/EC) \[Minus] 1 to better than 1% at EJ/EC = 50:

```wl
Abs[TransmonFrequency[spec] - TransmonFrequencyApprox[50.0]]/
 TransmonFrequency[spec]
```
<!-- => "0.003064" -->

---

And the exact anharmonicity converges to \[Minus]1 EC in the deep transmon limit:

```wl
TransmonAnharmonicity[TransmonSpectrum[500.0, 3]]
```
<!-- => "-1.04" -->

---

The diagonalization is built on top of CPBHamiltonian \- the matrix passed to Eigensystem:

```wl
Dimensions[CPBHamiltonian[50.0, 0, 20]]
```
<!-- => "{41, 41}" -->

## Possible Issues

Asking for a property not in the stored spectrum Association fires TransmonSpectrum::undefprop:

```wl
TransmonSpectrum[50.0, 3]["BogusKey"]
```
<!-- => "TransmonSpectrum::undefprop: property BogusKey is undefined for this \ spectrum." -->

---

TransmonSpectrum::failprop reports the failure mode when a property exists but its computation fails (for example, a derived property that depends on a spectrum constructed with insufficient levels). Asking for the anharmonicity of a two-level spectrum is the canonical trigger:

```wl
TransmonSpectrum[50.0, 2]["Anharmonicity"]
```
<!-- => "TransmonSpectrum::failprop: property Anharmonicity failed with \ TransmonAnharmonicity::levels." -->

## Neat Examples

Animate the CPB-to-transmon crossover \, each frame is the spectrum at a different EJ/EC:

```wl
Animate[CPBSpectrumPlot[ejec, "NLevels" -> 4, 
  ImageSize -> 360], {ejec, 1.0, 80.0, 5.0}]
```
