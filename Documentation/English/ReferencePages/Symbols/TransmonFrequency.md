---
Template: Symbol
Name: TransmonFrequency
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonFrequency
Keywords: [transmon, qubit frequency, omega_01, transition frequency, Cooper-pair box, Koch, charge-basis diagonalization, Josephson energy, charging energy, circuit QED, anharmonic oscillator, exact diagonalization]
SeeAlso: [TransmonFrequencyApprox, TransmonAnharmonicity, TransmonAnharmonicityApprox, TransmonCoupling, TransmonSpectrum, TransmonSystem, TransmonPhysics, Eigenvalues, Eigensystem]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonFrequency]()[*spec*]</code> returns the qubit transition frequency ω_01 of a transmon spectrum object (in units of E_C)..

## Details & Options

- TransmonFrequency[spec] returns the dimensionless first transition energy E_1/E_C - E_0/E_C, computed by exact charge-basis diagonalization of the Cooper-pair box Hamiltonian H = 4 E_C (n - n_g)^2 - E_J cos(ϕ). Multiply by E_C (in Hz) to obtain the physical frequency ω_01.
- The transmon spectrum object spec carries E_J/E_C, the charge-basis truncation n_max, the gate offset charge n_g, the eigenvalues (shifted so E_0 = 0), the eigenvectors, and the charge matrix elements. Build it with TransmonSpectrum[ejec, nLevels].
- TransmonFrequency requires at least two levels (the ground state plus the first excited state) in the spectrum object.
- For the large-E_J/E_C asymptotic estimate ω_01/E_C ∼ √(8 E_J/E_C) - 1, see TransmonFrequencyApprox.
- The exact and approximate frequencies agree to within ~1% at E_J/E_C = 50 and to within ~0.1% at E_J/E_C = 500. Below E_J/E_C ∼ 20 the perturbative formula breaks down.

## Basic Examples

Build a transmon spectrum object at E_J/E_C = 50 with four levels:

```wl
spec = TransmonSpectrum[50.0, 4]
```
<!-- => TransmonSpectrum[\[Ellipsis]] -->

---

Compute the dimensionless qubit transition frequency ω_01/E_C:

```wl
TransmonFrequency[spec]
```
<!-- => 18.94191892431697 -->

---

Multiply by $E_{C}$ (in Hz) to obtain the physical qubit frequency:

```wl
TransmonFrequency[spec]*300*^6
```
<!-- => 5.682575677295092*^9 -->

## Scope

### Explicit E_J/E_C

With E_J/E_C = 100 the qubit transition frequency increases as ∼√(8 E_J/E_C):

```wl
TransmonFrequency[TransmonSpectrum[100.0, 4]]
```
<!-- => 27.245135537145146 -->

### Gate offset charge

A non-zero gate offset charge n_g slightly shifts the transition. At E_J/E_C = 50 the charge dispersion is exponentially suppressed:

```wl
TransmonFrequency[TransmonSpectrum[50.0, 4, "ChargeOffset" -> 0.25]]
```
<!-- => 18.941899109088855 -->

### Charge-basis truncation

Increase the charge-basis truncation to verify convergence. At E_J/E_C = 50 the default n_max = 20 already saturates machine precision:

```wl
Table[TransmonFrequency[
  TransmonSpectrum[50.0, 3, "ChargeMax" -> nmax]], {nmax, {5, 10, 20, 
   30}}]
```
<!-- => {18.943657984972088, 18.941918924316973, 18.941918924316973, \ 18.941918924316955} -->

## Generalizations and Extensions

Compare the exact transition frequency with the large-E_J/E_C asymptotic approximation ω_01/E_C ∼ √(8 E_J/E_C) - 1:

```wl
Table[{ej, TransmonFrequency[TransmonSpectrum[ej, 3]], 
  TransmonFrequencyApprox[ej]}, {ej, {5.0, 10.0, 20.0, 50.0, 100.0}}]
```
<!-- => {{5., 5.645552708780704, 5.324555320336759}, {10., 7.8995064663381935,  7.944271909999159}, {20., 11.554821720701998, 11.649110640673518}, {50., 18.941918924316973, 19.0}, {100., 27.245135537145146, 27.284271247461902}} -->

## Applications

Predict the qubit frequency from chip design parameters E_J and E_C (both in Hz). With E_J = 15 GHz and E_C = 300 MHz the qubit lands near 5.7 GHz:

```wl
With[{ej = 15*^9, ec = 300*^6}, 
 TransmonFrequency[TransmonSpectrum[ej/ec, 3]]*ec]
```
<!-- => 5.682575677295092*^9 -->

---

Plot the qubit frequency versus E_J/E_C from the charge-qubit regime into the transmon regime:

```wl
ListLinePlot[
 Table[{ej, TransmonFrequency[TransmonSpectrum[ej, 3]]}, {ej, 2, 100, 
   2}], AxesLabel -> {"EJ/EC", "\[Omega]\_01/EC"}]
```
<!-- => Graphics[\[Ellipsis]] -->

## Properties and Relations

TransmonFrequency reads the second eigenvalue of the spectrum (the first eigenvalue is shifted to zero by construction):

```wl
spec  =  TransmonSpectrum[50.0, 3]
```
<!-- => TransmonSpectrum[\[Ellipsis]] -->

---

The same value appears as the second entry of the eigenvalue list and via the spec["Frequency"] property:

```wl
{TransmonFrequency[spec], spec["Frequency"], 
 spec["Eigenvalues"] [[ 2 ]]}
```
<!-- => {18.941918924316973, 18.941918924316973, 18.941918924316973} -->

---

The relative error of TransmonFrequencyApprox versus TransmonFrequency shrinks as the transmon limit is approached:

```wl
Table[{ej, 
  Abs[(TransmonFrequency[
       TransmonSpectrum[ej, 3]]  -  TransmonFrequencyApprox[
       ej])  /  TransmonFrequency[
     TransmonSpectrum[ej, 3]]]}, {ej, {10.0, 50.0, 100.0, 500.0}}]
```
<!-- => {{10., 0.005670}, {50., 0.003066}, {100., 0.001437}, {500., 0.0001553}} -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.
