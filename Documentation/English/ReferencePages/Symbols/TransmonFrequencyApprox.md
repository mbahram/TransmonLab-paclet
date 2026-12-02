---
Template: Symbol
Name: TransmonFrequencyApprox
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonFrequencyApprox
Keywords: [transmon, qubit frequency, approximation, perturbation theory, Cooper-pair box, Koch, Josephson energy, charging energy, harmonic oscillator limit, circuit QED, anharmonic oscillator]
SeeAlso: [TransmonFrequency, TransmonAnharmonicity, TransmonAnharmonicityApprox, TransmonCoupling, TransmonSpectrum, TransmonSystem, ChargeDispersionWKB, Sqrt]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonFrequencyApprox]()[*ejec*]</code> returns the perturbative qubit transition frequency √(8 E_J/E_C) - 1 from the dimensionless ratio ejec E_J/E_C (in units of E_C)..

## Details & Options

- TransmonFrequencyApprox[ejec] returns the closed-form transmon transition energy in units of E_C: ω_01/E_C ≈ √(8 ejec) - 1. The formula is the leading-order result of harmonic-oscillator perturbation theory expanded around the bottom of the Josephson cosine potential.
- The argument ejec is the dimensionless ratio E_J/E_C of Josephson to charging energy. Real transmon devices typically operate at E_J/E_C = 50 to 100; below E_J/E_C ≈ 20 the perturbative expansion breaks down and one must use the exact TransmonFrequency.
- Multiply by E_C (in Hz) to obtain the physical qubit frequency in Hz: ω_01 = (√(8 E_J/E_C) - 1) E_C.
- The approximation accuracy improves as E_J/E_C grows: ~5% at E_J/E_C = 5, ~0.3% at E_J/E_C = 50, and ~0.02% at E_J/E_C = 500.

## Basic Examples

Perturbative qubit transition frequency at E_J/E_C = 50:

```wl
TransmonFrequencyApprox[50.0]
```
<!-- => 19. -->

---

Same approximation at E_J/E_C = 100:

```wl
TransmonFrequencyApprox[100.0]
```
<!-- => 27.284271247461902 -->

---

Multiply by $E_{C}$ in Hz to obtain the qubit frequency for E_J = 15 GHz, E_C = 300 MHz:

```wl
With[{ej = 15*^9, ec = 300*^6}, TransmonFrequencyApprox[ej/ec]*ec]
```
<!-- => 5.700000000000000*^9 -->

## Scope

### Large-E_J/E_C regime

Large-E_J/E_C regime: the approximation tracks the exact result tightly:

```wl
Table[TransmonFrequencyApprox[ej], {ej, {50.0, 100.0, 200.0, 500.0}}]
```
<!-- => {19., 27.284271247461902, 39., 62.245553203367585} -->

## Generalizations and Extensions

At E_J/E_C = 50 the exact and approximate frequencies agree to three significant figures:

```wl
{TransmonFrequencyApprox[50.0], 
 TransmonFrequency[TransmonSpectrum[50.0, 3]]}
```
<!-- => {19., 18.941918924316973} -->

---

Including a non-zero gate offset n_g has no effect on the perturbative formula √(8 E_J/E_C) - 1: charge-noise insensitivity in this limit is precisely what makes the transmon a transmon.

```wl
TransmonFrequencyApprox[50.0]
```
<!-- => 19. -->

## Applications

Hand-calc a target qubit frequency without building a TransmonSpectrum. For a 50:1 ratio with E_C = 250 MHz the qubit lands near 4.75 GHz:

```wl
TransmonFrequencyApprox[50] * 250*^6
```
<!-- => 4.75*^9 -->

---

Invert the formula to find the E_J/E_C ratio for a target qubit frequency. The qubit at 5.5 GHz with E_C = 300 MHz requires E_J/E_C ≈ (5.5e9/3e8 + 1)^2 / 8:

```wl
With[{f = 5.5*^9, ec = 300*^6}, (f/ec + 1)^2/8]
```
<!-- => 46.722222222222214 -->

## Properties and Relations

The ratio of exact to approximate frequency approaches 1 as the transmon limit is reached. At E_J/E_C = 500 the agreement is below 0.02%:

```wl
Table[{ej, 
  TransmonFrequency[TransmonSpectrum[ej, 3]]/
   TransmonFrequencyApprox[ej]}, {ej, {5.0, 20.0, 50.0, 100.0, 500.0}}]
```
<!-- => {{5., 1.0602862340856745}, {20., 0.9919078500225556}, {50., 0.9969431012798406}, {100., 0.9985661213706816}, {500., 0.9998447006226572}} -->

---

TransmonFrequencyApprox is a pure scaling formula and accepts symbolic input if Sqrt is left symbolic:

```wl
TransmonFrequencyApprox[ejec] /. ejec -> 50
```
<!-- => 19. -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.
