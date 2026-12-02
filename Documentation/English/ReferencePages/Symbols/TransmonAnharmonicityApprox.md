---
Template: Symbol
Name: TransmonAnharmonicityApprox
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonAnharmonicityApprox
Keywords: [transmon, anharmonicity, alpha, perturbation theory, Cooper-pair box, Koch, leakage, charging energy, Duffing oscillator, circuit QED, harmonic oscillator limit]
SeeAlso: [TransmonAnharmonicity, TransmonFrequency, TransmonFrequencyApprox, TransmonCoupling, TransmonSpectrum, TransmonSystem]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonAnharmonicityApprox]()[]</code> returns the perturbative transmon anharmonicity -1 (in units of E_C)..

## Details & Options

- TransmonAnharmonicityApprox[] returns the constant -1, the leading-order transmon anharmonicity α/E_C ≈ -1, or equivalently α ≈ -E_C. This is the universal result of expanding the Josephson cosine to fourth order; the quartic term shifts the levels of the harmonic oscillator by -E_C per quantum of excitation.
- The function takes no arguments, the leading-order anharmonicity is universal in E_C units. To obtain the physical anharmonicity in Hz, multiply by E_C: α ≈ -E_C.
- For a typical transmon with E_C = 250-300 MHz the anharmonicity is ≈ -250 to -300 MHz. This sets the minimum drive pulse duration to suppress 12 leakage.
- Higher-order corrections scale as (E_C/E_J)^(1/2). At E_J/E_C = 50 the exact anharmonicity (TransmonAnharmonicity) is -1.149 E_C, about 15% larger in magnitude than this leading-order estimate; at E_J/E_C = 500 the difference is below 4%.

## Basic Examples

Leading-order transmon anharmonicity is the dimensionless constant -1:

```wl
TransmonAnharmonicityApprox[]
```
<!-- => -1. -->

---

Multiply by $E_{C}$ in Hz to obtain the physical anharmonicity (here -250 MHz):

```wl
TransmonAnharmonicityApprox[]*250*^6
```
<!-- => -2.5*^8 -->

## Scope

### Large-E_J/E_C regime

TransmonAnharmonicityApprox takes no arguments, the result is universal in units of E_C:

```wl
TransmonAnharmonicityApprox[]
```
<!-- => -1. -->

### Gate offset invariance

The estimate is independent of n_g, this matches the transmon's defining feature of insensitivity to charge noise in the leading order:

```wl
TransmonAnharmonicityApprox[]
```
<!-- => -1. -->

## Generalizations and Extensions

Compare with TransmonAnharmonicity, the exact value computed from diagonalization. The leading -E_C result improves as E_J/E_C grows:

```wl
Table[{ej, TransmonAnharmonicityApprox[], 
  TransmonAnharmonicity[TransmonSpectrum[ej, 3]]}, {ej, {20.0, 50.0, 
   100.0, 500.0}}]
```
<!-- => {{20., -1., -1.455293634965}, {50., -1., -1.149223029225}, {100., -1., \ -1.095494254524}, {500., -1., -1.038357822287}} -->

## Applications

Hand-calc a target anharmonicity from E_C (in ordinary Hz, the TransmonLab convention for the EC option): a desired |α| = 200 MHz requires E_C ≈ 200 MHz:

```wl
TransmonAnharmonicityApprox[] * 200*^6
```
<!-- => -2.*^8 -->

---

Estimate the minimum gate duration. To suppress 12 leakage the gate must be longer than the period of the 12 oscillation, 2π/|α_rad| = 1/|α_Hz|. For E_C = 300 MHz (ordinary Hz, so |α| ≈ 300 MHz):

```wl
1 / Abs[TransmonAnharmonicityApprox[] * 300*^6]
```
<!-- => 3.3333333333333335*^-9 -->

## Properties and Relations

The ratio of the approximation to the exact anharmonicity approaches 1 as the transmon limit is reached:

```wl
Table[{ej, 
  TransmonAnharmonicityApprox[]/
   TransmonAnharmonicity[TransmonSpectrum[ej, 3]]}, {ej, {20.0, 50.0, 
   100.0, 500.0}}]
```
<!-- => {{20., 0.6871465496540635}, {50., 0.8701531161223106}, {100., 0.9128299814172841}, {500., 0.9630591483366466}} -->

---

The leading correction to the perturbative -1 scales as (E_C/E_J)^(1/2). At E_J/E_C = 50 the relative residual is ~15%, consistent with Koch et al. (2007):

```wl
Table[{ej, 
  Abs[TransmonAnharmonicity[
     TransmonSpectrum[ej, 
      3]]  -  TransmonAnharmonicityApprox[]]}, {ej, {20.0, 50.0, 
   100.0, 500.0}}]
```
<!-- => {{20., 0.4552936349654075}, {50., 0.14922302922539643}, {100., 0.09549425452412663}, {500., 0.03835782228657081}} -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.
