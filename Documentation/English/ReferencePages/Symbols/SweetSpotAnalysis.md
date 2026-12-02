---
Template: Symbol
Name: SweetSpotAnalysis
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/SweetSpotAnalysis
Keywords: [sweet spot, flux bias, flux sensitivity, SQUID, junction asymmetry, Tphi, dephasing, transmon, flux-tunable qubit, Krantz]
SeeAlso: [NoisePSD, FilterFunction, T1FromNoise, TphiFromNoise, TransmonSystem, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[SweetSpotAnalysis]()[*sys*]</code> analyzes flux-sweet-spot operation for a flux-tunable TransmonSystem and returns an Association of diagnostic values.

## Details & Options

- SweetSpotAnalysis returns an Association with keys FluxSensitivity, AtSweetSpot, SecondDerivative, JunctionAsymmetry, and FluxBias.
- FluxSensitivity is ∂ω_q/∂ϕ_ext at the current flux bias (Hz per flux quantum). At a sweet spot, this is zero.
- AtSweetSpot is True when |FluxSensitivity| < 1.0 Hz/ϕ_0 - a numerical tolerance below which longitudinal flux noise no longer couples to first order.
- SecondDerivative is ∂^2ω_q/∂ϕ_ext^2 computed by central finite differences. Negative values mean ω_q has a local maximum (the symmetric sweet spot at ϕ_ext = 0).
- JunctionAsymmetry is the SQUID junction-asymmetry parameter d (0 for a symmetric SQUID, > 0 for asymmetric junctions). An asymmetric SQUID still has a sweet spot at ϕ_ext = 0 but additional structure near ϕ_ext = 1/2.
- FluxBias is the external flux ϕ_ext (in units of ϕ_0) at which the TransmonSystem is currently operated.
- For a TransmonSystem without an EJMax (i.e. not flux-tunable), SweetSpotAnalysis emits SweetSpotAnalysis::noejmax and returns <|"Error" -> "Requires EJMax"|>.
- Pair SweetSpotAnalysis with TphiFromNoise to predict T_ϕ across a flux sweep - the FluxSensitivity output goes directly into the susceptibility argument.

## Basic Examples

Build a flux-tunable TransmonSystem at the sweet spot ϕ_ext = 0:

```wl
sysFlux = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "ResonatorFrequency" -> 6.0*^9, "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[ Status : Flux - tunable] -->

---

Run SweetSpotAnalysis and inspect the result Association:

```wl
sa = SweetSpotAnalysis[sysFlux]
```
<!-- => <|"FluxSensitivity" -> 0.`, "AtSweetSpot" -> True, "SecondDerivative" -> -2.9607772827148438`*^10, "JunctionAsymmetry" -> 0, "FluxBias" -> 0|> -->

---

AtSweetSpot is True when the susceptibility is numerically zero:

```wl
sa["AtSweetSpot"]
```
<!-- => True -->

---

FluxSensitivity is exactly zero at ϕ_ext = 0 for a symmetric SQUID:

```wl
sa["FluxSensitivity"]
```
<!-- => 0.` -->

---

Move the bias away from the sweet spot:

```wl
sysAway = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "FluxBias" -> 0.3, "ResonatorFrequency" -> 6.0*^9, 
  "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[ Status : Off sweet spot] -->

---

FluxSensitivity is enormous (∼ 10^10 Hz/ϕ_0) and AtSweetSpot is False:

```wl
SweetSpotAnalysis[sysAway]
```
<!-- => <|"FluxSensitivity" -> -1.0002344109535217`*^10, "AtSweetSpot" -> False \[Ellipsis]|> -->

## Scope

### Symmetric junction

A symmetric SQUID (JunctionAsymmetry 0, the default) has a clean sweet spot at ϕ_ext = 0:

```wl
SweetSpotAnalysis[sysFlux]
```
<!-- => <|"FluxSensitivity" -> 0.`, "AtSweetSpot" -> True \[Ellipsis]|> -->

---

### Asymmetric junction

An asymmetric SQUID (d = 0.1) still has a sweet spot at ϕ_ext = 0:

```wl
sysAsym = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "JunctionAsymmetry" -> 0.1, "FluxBias" -> 0, 
  "ResonatorFrequency" -> 6.5*^9, "Coupling" -> 80*^6]
```
<!-- => TransmonSystem[ Status : Asymmetric SQUID at sweet spot] -->

---

```wl
SweetSpotAnalysis[sysAsym]
```
<!-- => <|"AtSweetSpot" -> True, "JunctionAsymmetry" -> 0.1 \[Ellipsis]|> -->

---

### Flux sensitivity sweep

Sample the sensitivity at ϕ_ext = 0.15 (between sweet spot and half-flux):

```wl
sysQuarter = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "FluxBias" -> 0.15, "ResonatorFrequency" -> 6.0*^9, 
  "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[ Status : Off sweet spot] -->

---

```wl
SweetSpotAnalysis[sysQuarter]
```
<!-- => <|"AtSweetSpot" -> False \[Ellipsis]|> -->

## Applications

### Identifying optimal flux bias

Compare the sensitivity at sweet spot and away - the sweet spot wins by ~10 orders of magnitude:

```wl
saSweet = SweetSpotAnalysis[sysFlux]
```
<!-- => <|"AtSweetSpot" -> True \[Ellipsis]|> -->

---

```wl
saAway = SweetSpotAnalysis[sysAway]
```
<!-- => <|"AtSweetSpot" -> False \[Ellipsis]|> -->

---

### Dephasing vs flux curve

Combine SweetSpotAnalysis with TphiFromNoise to predict T_ϕ across a flux sweep. At ϕ_ext = 0.3 the T_ϕ is in the 10 ns range - dominated by huge flux sensitivity:

```wl
n1f = NoisePSD["1/f", 1.*^-6]
```
<!-- => NoisePSD[ Type : 1/f] -->

---

```wl
TphiFromNoise[sysAway, n1f]
```
<!-- => 9.995313428869348`*^-9 -->

## Properties and Relations

### Relation to TransmonSystem flux properties

SweetSpotAnalysis reads the same FluxSensitivity exposed by TransmonSystem directly:

```wl
sysFlux["FluxSensitivity"]
```
<!-- => 0.` -->

---

It then augments with finite-difference SecondDerivative and JunctionAsymmetry context. The result is a one-stop dephasing diagnostic for a chosen flux bias.

---

### Second-derivative curvature

The SecondDerivative gives the local curvature ∂^2ω_q/∂ϕ^2. Negative at ϕ = 0 means ω_q has a local maximum (transmon turning point):

```wl
sa["SecondDerivative"]
```
<!-- => -2.9607772827148438`*^10 -->

## Possible Issues

Calling SweetSpotAnalysis on a TransmonSystem without an EJMax key fires SweetSpotAnalysis::noejmax and returns an Association with a single "Error" entry:

```wl
SweetSpotAnalysis[TransmonSystem[]]
```
<!-- => <|"Error" -> "Requires EJMax"|> -->
