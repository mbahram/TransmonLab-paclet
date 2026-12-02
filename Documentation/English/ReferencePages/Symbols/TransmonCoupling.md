---
Template: Symbol
Name: TransmonCoupling
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonCoupling
Keywords: [transmon, coupling, g, vacuum Rabi, Jaynes-Cummings, qubit-resonator coupling, capacitive coupling, Bishop, circuit QED, dispersive shift, chi, Cooper-pair box]
SeeAlso: [TransmonSpectrum, TransmonFrequency, TransmonAnharmonicity, TransmonFrequencyApprox, TransmonAnharmonicityApprox, ChargeMatrixElement, DispersiveShiftExact, TransmonSystem, DispersiveReadout]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonCoupling]()[*spec*]</code> returns the dimensionless qubit-resonator coupling matrix element |〈0|n|1〉|..

<code>[TransmonCoupling]()[*spec*, *opts*…]</code> returns the physical coupling g (in Hz) when the options "CouplingRatio", "ResonatorFrequency", and "EC" are all supplied..

## Details & Options

- TransmonCoupling[spec] (no options) returns the dimensionless charge matrix element |〈0|n|1〉| between the ground and first excited state of the transmon spectrum. For a qubit at E_J/E_C = 50 this is ≈ 1.09 (close to the perturbative (E_J/8E_C)^(1/4) / √2).
- TransmonCoupling[spec, opts] with all three options "CouplingRatio", "ResonatorFrequency", "EC" supplied returns the dimensional Jaynes-Cummings coupling g (in Hz) via Bishop (2010) Eq. 2.47: g = (C_g/C_Σ) · √(ω_r ω_q / 2) · |〈0|n|1〉|, where ω_q = TransmonFrequency[spec] · E_C and ω_r is the supplied resonator frequency.
- The following options can be given:

|   |   |   |
|---|---|---|
| "CouplingRatio" | [None]() | Dimensionless ratio C_g/C_Σ of gate-to-total capacitance; sets the geometric coupling strength. |
| "ResonatorFrequency" | [None]() | Resonator frequency ω_r in Hz (ordinary, not angular). |
| "EC" | [None]() | Charging energy E_C in Hz (ordinary, not angular); needed to convert the dimensionless qubit transition into Hz. |

- All three options must be supplied together. Any of "CouplingRatio", "ResonatorFrequency", or "EC" left at None returns the dimensionless matrix element instead of g in Hz.
- Typical experimental values: C_g/C_Σ ≈ 0.01-0.1 for capacitive coupling; ω_r/(2π) ≈ 5-10 GHz; E_C/(2π) ≈ 200-400 MHz. These produce coupling g/(2π) ≈ 10-100 MHz.
- The dimensionless return is the same value as ChargeMatrixElement[spec, 0, 1] (absolute value).

## Basic Examples

Build a transmon spectrum at E_J/E_C = 50:

```wl
spec = TransmonSpectrum[50.0, 4]
```
<!-- => TransmonSpectrum[\[Ellipsis]] -->

---

The dimensionless charge matrix element |〈0|n|1〉|:

```wl
TransmonCoupling[spec]
```
<!-- => 1.0878008049311179 -->

---

With circuit parameters supplied, get the Jaynes-Cummings coupling g (here $C_{g}/C_{\Sigma }$ = 0.01, $\omega_{r}$ = 7 GHz, $E_{C}$ = 300 MHz):

```wl
TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
 "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]
```
<!-- => 4.851276321238625*^7 -->

## Scope

### Dimensionless geometry-free coupling

The dimensionless coupling grows as (E_J/8E_C)^(1/4) in the transmon limit. Compare at three E_J/E_C ratios:

```wl
Table[TransmonCoupling[
  TransmonSpectrum[ej, 3]], {ej, {10.0, 50.0, 100.0}}]
```
<!-- => {0.6931962212696829, 1.0878008049311179, 1.3047875496582917} -->

### Capacitive geometry (Bishop 2010 formula)

Doubling the geometric coupling ratio doubles g (linear scaling):

```wl
{TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
  "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6], 
 TransmonCoupling[spec, "CouplingRatio" -> 0.05, 
  "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]}
```
<!-- => {4.851276321238625*^7, 2.4256381606193128*^8} -->

### Coupling-to-shift forward pipeline

Compute g from circuit geometry via TransmonCoupling, then propagate through the exact multi-level dispersive shift via DispersiveShiftExact. The result is the chip-level prediction for χ = g^2 α / [Δ (Δ + α)] including beyond-two-level corrections:

```wl
With[{ec = 300*^6, omegaR = 7*^9, 
  g = TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
    "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]}, 
 DispersiveShiftExact[spec, g, omegaR, ec]]
```
<!-- => -374960.0 -->

## Options

### "CouplingRatio"

"CouplingRatio" sets the capacitive ratio C_g/C_Σ. Default None returns the dimensionless matrix element:

```wl
TransmonCoupling[spec]
```
<!-- => 1.0878008049311179 -->

---

With "CouplingRatio" = 0.01, "ResonatorFrequency" = 7 GHz, "EC" = 300 MHz, returns g in Hz. g scales linearly with the ratio:

```wl
TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
 "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]
```
<!-- => 4.851276321238625*^7 -->

### "ResonatorFrequency"

"ResonatorFrequency" sets the cavity frequency ω_r/(2π) in Hz. g scales as √ω_r through the Bishop10 formula. Compare 5 GHz vs 7 GHz:

```wl
{TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
  "ResonatorFrequency" -> 5*^9, "EC" -> 300*^6], 
 TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
  "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]}
```
<!-- => {4.10007682375853*^7, 4.851276321238625*^7} -->

### "EC"

"EC" sets the charging energy E_C in Hz. Lower E_C reduces ω_q = (√(8 E_J/E_C) - 1) E_C, so g ∼ √ω_q shrinks:

```wl
{TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
  "ResonatorFrequency" -> 7*^9, "EC" -> 200*^6], 
 TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
  "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]}
```
<!-- => {3.961050529426973*^7, 4.851276321238625*^7} -->

## Applications

Chip design: predict the dispersive shift χ = g^2 α/[Δ(Δ+α)] for a 50:1 transmon at E_C = 300 MHz, ω_r = 7 GHz, with C_g/C_Σ = 0.01. First compute g from TransmonCoupling:

```wl
g = TransmonCoupling[spec, "CouplingRatio" -> 0.01, 
  "ResonatorFrequency" -> 7*^9, "EC" -> 300*^6]
```
<!-- => 4.851276321238625*^7 -->

---

Compute the qubit frequency and anharmonicity (in Hz), then the dispersive shift χ via Koch formula:

```wl
omegaQ = TransmonFrequency[spec]*300*^6; alpha = 
 TransmonAnharmonicity[spec]*300*^6; d = omegaQ - 7*^9; chi = 
 g^2*alpha/(d*(d + alpha))
```
<!-- => -370536.44873607095 -->

---

The vacuum Rabi splitting in the Jaynes-Cummings model is 2g:

```wl
2 * g
```
<!-- => 9.70255264247725*^7 -->

## Properties and Relations

Without options, TransmonCoupling returns |〈0|n|1〉|, the same as ChargeMatrixElement[spec, 0, 1] in absolute value:

```wl
{TransmonCoupling[spec], Abs[ChargeMatrixElement[spec, 0, 1]]}
```
<!-- => {1.0878008049311179, 1.0878008049311179} -->

---

The dimensionless matrix element approaches the perturbative (E_J/8E_C)^(1/4) / √2 (ChargeMatrixElementApprox) at large E_J/E_C:

```wl
Table[{ej, TransmonCoupling[TransmonSpectrum[ej, 3]], 
  ChargeMatrixElementApprox[ej, 0]}, {ej, {50.0, 100.0, 500.0}}]
```
<!-- => {{50., 1.0878008049311179, 1.118033988749895}, {100., 1.3047875496582917, 1.3295739742362471}, {500., 1.972100116970692, 1.988176821917627}} -->

---

The dispersive shift via Koch formula uses \[Chi] = g^2 \[Alpha]/(\[CapitalDelta] (\[CapitalDelta] + \[Alpha])). With $E_{C}=300 MHz$, $\omega_{r}=7 GHz$, and ratio = 0.01:

```wl
g^2*alpha/(d*(d + alpha))
```
<!-- => -370536.44873607095 -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.
