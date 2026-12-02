---
Template: Symbol
Name: TransmonAnharmonicity
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonAnharmonicity
Keywords: [transmon, anharmonicity, alpha, Cooper-pair box, Koch, charge-basis diagonalization, Josephson energy, charging energy, circuit QED, Duffing oscillator, leakage, exact diagonalization]
SeeAlso: [TransmonAnharmonicityApprox, TransmonFrequency, TransmonFrequencyApprox, TransmonCoupling, TransmonSpectrum, TransmonSystem, TransmonPhysics, Eigenvalues]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonAnharmonicity]()[*spec*]</code> returns the anharmonicity α = ω_12 - ω_01 of a transmon spectrum object (in units of E_C)..

## Details & Options

- TransmonAnharmonicity[spec] returns the dimensionless anharmonicity α/E_C = (E_2 - E_1) - (E_1 - E_0), computed by exact charge-basis diagonalization of the Cooper-pair box Hamiltonian. Multiply by E_C (in Hz) to obtain the physical anharmonicity in Hz.
- The spectrum must carry at least three levels (ground, first excited, second excited). With fewer levels the function returns $Failed and issues TransmonAnharmonicity::levels.
- For a typical transmon (E_J/E_C ≥ 50) the anharmonicity is close to -E_C: a single drive at frequency ω_01 only mildly excites the 12 transition, making the qubit subspace effectively two-dimensional. For the perturbative -E_C estimate, see TransmonAnharmonicityApprox.
- Anharmonicity is always negative for a transmon: higher levels sit closer together than the harmonic ladder would predict. The magnitude |α|/E_C is ∼ 4 at E_J/E_C = 1, drops to ∼ 1.5 at E_J/E_C = 20, and approaches 1 as E_J/E_C ∞.

## Basic Examples

Build a transmon spectrum at E_J/E_C = 50 with four levels:

```wl
spec = TransmonSpectrum[50.0, 4]
```
<!-- => TransmonSpectrum[\[Ellipsis]] -->

---

Compute the dimensionless anharmonicity α/E_C:

```wl
TransmonAnharmonicity[spec]
```
<!-- => -1.1492230292253964 -->

---

Multiply by $E_{C}$ in Hz to obtain the physical anharmonicity:

```wl
TransmonAnharmonicity[spec]*300*^6
```
<!-- => -3.4476690876761895*^8 -->

## Scope

### Explicit E_J/E_C

With E_J/E_C = 100 the anharmonicity moves closer to -1 (the infinite-E_J/E_C asymptote):

```wl
TransmonAnharmonicity[TransmonSpectrum[100.0, 4]]
```
<!-- => -1.0954942545241266 -->

### Gate offset charge

A non-zero gate offset n_g modifies the anharmonicity. At E_J/E_C = 50 the change between n_g = 0 and n_g = 0.5 is below the third digit:

```wl
{TransmonAnharmonicity[TransmonSpectrum[50.0, 3, "ChargeOffset" -> 0]], 
 TransmonAnharmonicity[
  TransmonSpectrum[50.0, 3, "ChargeOffset" -> 0.25]], 
 TransmonAnharmonicity[
  TransmonSpectrum[50.0, 3, "ChargeOffset" -> 0.5]]}
```
<!-- => {-1.1492230292253964, -1.1485721489617262, -1.1479211299741081} -->

### Charge-basis truncation

Increase the charge-basis truncation; at E_J/E_C = 50 the default n_max = 20 is already converged:

```wl
Table[TransmonAnharmonicity[
  TransmonSpectrum[50.0, 3, "ChargeMax" -> nmax]], {nmax, {5, 10, 20, 
   30}}]
```
<!-- => {-1.149205, -1.149223, -1.149223, -1.149223} -->

## Generalizations and Extensions

Compare the exact anharmonicity with the perturbative -E_C estimate (TransmonAnharmonicityApprox):

```wl
Table[{ej, TransmonAnharmonicity[TransmonSpectrum[ej, 3]], 
  TransmonAnharmonicityApprox[]}, {ej, {5.0, 20.0, 50.0, 100.0, 500.0}}]
```
<!-- => {{5., -3.524985990652, -1.}, {20., -1.455293634965, -1.}, {50., \ -1.149223029225, -1.}, {100., -1.095494254524, -1.}, {500., \ -1.038357822287, -1.}} -->

## Applications

For a transmon with E_C = 300 MHz at E_J/E_C = 50, the anharmonicity is ≈ -345 MHz, this sets the minimum pulse duration to suppress 12 leakage:

```wl
TransmonAnharmonicity[TransmonSpectrum[50.0, 3]]*300*^6
```
<!-- => -3.4476690876761895*^8 -->

---

Plot the anharmonicity (in units of E_C) versus E_J/E_C; it crosses into the |α| ~ 1 regime around E_J/E_C ~ 50:

```wl
ListLinePlot[
 Table[{ej, TransmonAnharmonicity[TransmonSpectrum[ej, 3]]}, {ej, 2, 
   100, 2}], AxesLabel -> {"EJ/EC", "\[Alpha]/EC"}]
```
<!-- => Graphics[\[Ellipsis]] -->

## Properties and Relations

TransmonAnharmonicity recovers from the third and second eigenvalues. The same value is exposed via the spec["Anharmonicity"] property:

```wl
spec = TransmonSpectrum[50.0, 3]
```
<!-- => TransmonSpectrum[\[Ellipsis]] -->

---

The two access paths agree, and equal $E_{2}-2\, E_{1}$ with E_0 = 0:

```wl
{TransmonAnharmonicity[spec], spec["Anharmonicity"], 
 spec["Eigenvalues"] [[ 3 ]]  -  2 * spec["Eigenvalues"] [[ 2 ]]}
```
<!-- => {-1.1492230292253964, -1.1492230292253964, -1.1492230292253964} -->

---

The absolute error against TransmonAnharmonicityApprox decreases monotonically with E_J/E_C, going as (E_C/E_J)^(1/2) at leading order:

```wl
Table[{ej, 
  Abs[TransmonAnharmonicity[
     TransmonSpectrum[ej, 
      3]]  -  TransmonAnharmonicityApprox[]]}, {ej, {20.0, 50.0, 
   100.0, 500.0}}]
```
<!-- => {{20., 0.4552936349654075}, {50., 0.14922302922539643}, {100., 0.09549425452412663}, {500., 0.03835782228657081}} -->

## Possible Issues

TransmonAnharmonicity requires a spectrum object with at least three levels. A two-level spectrum returns $Failed with a TransmonAnharmonicity::levels message:

```wl
TransmonAnharmonicity[TransmonSpectrum[50.0, 2]]
```
<!-- => $Failed -->

---

In the charge-qubit regime (E_J/E_C ≪ 1) the anharmonicity is large in magnitude and the perturbative -E_C estimate is meaningless. Always use TransmonAnharmonicity below E_J/E_C ≈ 20:

```wl
{TransmonAnharmonicity[TransmonSpectrum[1.0, 3]], 
 TransmonAnharmonicityApprox[]}
```
<!-- => {-3.9792433808833234, -1.} -->
