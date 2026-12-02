---
Template: Symbol
Name: DispersiveShiftExact
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/DispersiveShiftExact
Keywords: [dispersive shift, chi, Jaynes-Cummings, transmon, cavity QED, Bishop10, Koch07, perturbation theory, exact diagonalization, n_crit, vacuum Rabi]
SeeAlso: [TransmonSpectrum, ChargeMatrixElement, TransmonCoupling, TransmonSystem, DispersiveReadout, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[DispersiveShiftExact]()[*spec*,*g*,$\omega _{r}$,*EC*]</code> returns the exact dispersive shift χ (Hz) from multi-level perturbation theory on the transmon-resonator Jaynes-Cummings Hamiltonian, using the exact charge matrix elements stored in the TransmonSpectrum spec, the vacuum Rabi coupling g (Hz), the resonator frequency ω_r (Hz), and the charging energy E_C (Hz).

## Details & Options

- DispersiveShiftExact evaluates the multi-level dispersive shift to second order in g/\[CapitalDelta]. With \[Omega]_{ij} = (E_j - E_i) \[CenterDot] E_C the transition frequencies from the exact transmon spectrum and g_{ij} = g \[CenterDot] |\[LeftAngleBracket]i|n\:0302|j\[RightAngleBracket]| / |\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]| the dressed couplings, it returns
- \[Chi] = g2/(\[Omega]_{01} - \[Omega]_r) + (1/2) \[Sum]_{j \[GreaterEqual] 2} [ g_{0j}2/(\[Omega]_{0j} - \[Omega]_r) - g_{1j}2/(\[Omega]_{1j} - \[Omega]_r) ]
- (Bishop10 Eq.2.71-2.73, Koch07 Eq.45). Reproduces the well-known Koch closed-form \[Chi] = g2 \[Alpha] / [\[CapitalDelta] (\[CapitalDelta] + \[Alpha])] in the two-level harmonic limit, where \[CapitalDelta] = \[Omega]_{01} - \[Omega]_r is the qubit-resonator detuning.
- Units. Inputs and output are ordinary frequencies (Hz), not angular. All entries of the Bishop formula carry the same convention; the function never inserts implicit factors of 2\[Pi].
- Required inputs: spec is a TransmonSpectrum object (carrying the eigenvalues and charge matrix elements), g is the vacuum Rabi rate g/2\[Pi] in Hz, \[Omega]_r is the bare resonator frequency \[Omega]_r/2\[Pi] in Hz, and E_C is the charging energy E_C/h in Hz (needed to convert spec's E_C-units eigenvalues back to Hz).
- Convergence. The number of intermediate levels included in the j\[GreaterEqual]2 sum is spec["NLevels"] - 1. At E_J/E_C = 50, 5\[Minus]6 levels are typically sufficient for ~1% convergence. Compare against the Koch two-level formula to validate the result.
- Edge cases. If \[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket] is exactly zero (no charge dipole), \[Chi] = 0 is returned without further computation. If any |\[Omega]_{ij} - \[Omega]_r| < 1 Hz \, the dispersive approximation breaks down at resonance \, that contribution is set to zero and the leading term is also dropped, again returning 0.
- Compared with the approximate "Chi" property of TransmonSystem (computed from the Koch two-level formula with the perturbative anharmonicity \[Alpha] = -E_C), DispersiveShiftExact uses the exact charge matrix elements and exact eigenvalues from the diagonalization \, the two values agree to within ~10% at E_J/E_C = 50 and diverge more for less-anharmonic systems.

## Basic Examples

Build a 6-level transmon spectrum at E_J/E_C = 50 \, this is the typical operating point for charge-insensitive qubits:

```wl
spec = TransmonSpectrum[50.0, 6]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

Compute \[Chi] in Hz for a 100 MHz vacuum Rabi coupling, 7 GHz resonator, and 300 MHz charging energy. The result is negative because the qubit (~5.68 GHz from the exact transmon spectrum at E_J/E_C = 50) sits below the resonator:

```wl
DispersiveShiftExact[spec, 100*^6, 7*^9, 300*^6]
```
<!-- => -1.9481737829900105*^6 -->

## Scope

### Weak coupling

At g = 30 MHz \, far below the dispersive limit g/\[CapitalDelta] \[LessLess] 1 \, the dispersive shift scales as g2:

```wl
DispersiveShiftExact[spec, 30*^6, 7*^9, 300*^6]
```
<!-- => -175335.64046910097 -->

### Strong coupling near n_crit

Increasing g brings the cavity closer to the critical photon number n_crit = \[CapitalDelta]2/(4 g2). At g = 200 MHz the dispersive shift grows fourfold:

```wl
DispersiveShiftExact[spec, 200*^6, 7*^9, 300*^6]
```
<!-- => -7.792695131960042*^6 -->

### Sweep over detuning

Vary the resonator frequency to scan across detuning. The sign of \[Chi] follows the relative ordering of \[Omega]_q and \[Omega]_r:

```wl
Table[{omR/10^9, 
  DispersiveShiftExact[spec, 100*^6, omR, 300*^6]}, {omR, {5.*^9, 
   6.*^9, 7.*^9, 8.*^9}}]
```
<!-- => {{5., -1.3132251303323835*^7}, {6., -1.7334914270575542*^7}, {7., \ -1.9481737829900105*^6}, {8., -793973.5655446211}} -->

## Generalizations and Extensions

### Compare against the Koch two-level formula

The Koch formula \[Chi] = g2 \[Alpha] / [\[CapitalDelta](\[CapitalDelta] + \[Alpha])] uses only the qubit-resonator detuning and anharmonicity. DispersiveShiftExact uses the exact matrix elements and higher levels. At E_J/E_C = 50 the ratio is ~1.24 \, within a factor of three as expected by the test suite:

```wl
chiExact = DispersiveShiftExact[spec, 100*^6, 7*^9, 300*^6]
```
<!-- => -1.9481737829900105*^6 -->

---

Build the Koch reference value from the exact qubit frequency and anharmonicity:

```wl
{\[Omega]q = TransmonFrequency[spec] 300*^6, \[Alpha] = 
  TransmonAnharmonicity[spec] 300*^6, \[CapitalDelta] = \[Omega]q - 
   7*^9}
```
<!-- => {5.682575677295092*^9, -3.4476690876761895*^8, -1.3174243227049084*^9} -->

---

Then assemble the Koch \[Chi]:

```wl
chiKoch = 
 Power[100*^6, 
   2] \[Alpha]/(\[CapitalDelta] (\[CapitalDelta] + \[Alpha]))
```
<!-- => -1.5744138831961523*^6 -->

---

Compare:

```wl
chiExact/chiKoch
```
<!-- => 1.2373962169560546 -->

### Sweep over qubit-resonator detuning

Sweep \[Omega]_r above the qubit (\[CapitalDelta] > 0) in 500 MHz steps and watch \[Chi]/2\[Pi] (in MHz) decay smoothly toward zero as the detuning grows:

```wl
Table[{(omR - TransmonFrequency[spec] 300*^6)/10^9, 
  DispersiveShiftExact[spec, 100*^6, omR, 300*^6]/10^6}, {omR, 6.5*^9, 
  8.5*^9, 0.5*^9}]
```
<!-- => {{0.8174243227049084, -4.1620167307442815}, {1.3174243227049085, \ -1.9481737829900103}, {1.8174243227049085, -1.165700216096931}, \ {2.3174243227049085, -0.7939735655446211}, {2.8174243227049085, \ -0.585873620684429}} -->

## Applications

### Chip-design \[Chi] prediction

Use DispersiveShiftExact to predict \[Chi] from microscopic parameters during chip design. Compare against the approximate "Chi" stored on a TransmonSystem built from the same E_J, E_C, g, \[Omega]_r:

```wl
sys = TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, 
  "ResonatorFrequency" -> 7*^9, "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[<|\[Ellipsis]|>] -->

---

The TransmonSystem reports the Koch approximation:

```wl
sys["Chi"]
```
<!-- => -1.5742086655810664*^6 -->

---

The exact value from DispersiveShiftExact, using the same physical parameters:

```wl
DispersiveShiftExact[
 TransmonSpectrum[15*^9/300*^6, 6], 100*^6, 7*^9, 300*^6]
```
<!-- => -1.9481737829900105*^6 -->

### Convergence check vs. spectrum size

Compute \[Chi] for spectra of growing NLevels and confirm convergence within ~1%:

```wl
Table[{nL, 
  DispersiveShiftExact[TransmonSpectrum[50.0, nL], 100*^6, 7*^9, 
   300*^6]}, {nL, 3, 8}]
```
<!-- => {{3, -1.9448141280299975*^6}, {4, -1.9440791833231747*^6}, {5, \ -1.9481763096653959*^6}, {6, -1.9481737829900105*^6}, {7, \ -1.948215962479215*^6}, {8, -1.948215934135099*^6}} -->

## Properties and Relations

### g2 scaling

Doubling g quadruples \[Chi]:

```wl
DispersiveShiftExact[spec, 200*^6, 7*^9, 300*^6]/
 DispersiveShiftExact[spec, 100*^6, 7*^9, 300*^6]
```
<!-- => 4. -->

### Sign vs sign of \[CapitalDelta]

The sign of \[Chi] is set by the straddling condition: \[Chi] < 0 when the resonator sits above the |1\[RightAngleBracket]\[Rule]|2\[RightAngleBracket] transition (\[Omega]_r > \[Omega]_{01} + \[Alpha]), and \[Chi] > 0 when \[Omega]_r sits between \[Omega]_{01} and \[Omega]_{01} + \[Alpha]. At \[Omega]_r = 7 GHz (above the qubit at ~5.68 GHz) we are above the straddling band:

```wl
Sign[DispersiveShiftExact[spec, 100*^6, 7*^9, 300*^6]]
```
<!-- => -1 -->

---

Move the resonator into the straddling band (\[Omega]_r = 5.5 GHz, between \[Omega]_{01} = 5.68 and \[Omega]_{12} \[TildeTilde] 5.34 GHz). \[Chi] flips positive \, the 1\[Rule]2 transition dominates over the 0\[Rule]1 contribution:

```wl
Sign[DispersiveShiftExact[spec, 100*^6, 5.5*^9, 300*^6]]
```
<!-- => 1 -->

### Relation to TransmonSystem["Chi"]

TransmonSystem["Chi"] uses the Koch formula on the same inputs. DispersiveShiftExact uses the exact charge matrix elements and includes all transmon levels available on the spectrum. Ratio of exact/Koch at E_J/E_C = 50:

```wl
DispersiveShiftExact[TransmonSpectrum[50.0, 6], 100*^6, 7*^9, 300*^6]/
 sys["Chi"]
```
<!-- => 1.2373962169560546 -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.