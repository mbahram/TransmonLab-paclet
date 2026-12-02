---
Template: Symbol
Name: TphiFromNoise
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TphiFromNoise
Keywords: [Tphi, pure dephasing, flux noise, susceptibility, sweet spot, longitudinal noise, 1/f noise, decoherence, transmon, Krantz]
SeeAlso: [NoisePSD, FilterFunction, T1FromNoise, SweetSpotAnalysis, TransmonSystem, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TphiFromNoise]()[*sys*,*noise*,*susceptibility*]</code> returns the pure dephasing time T_ϕ for *sys* driven by *noise* with the given susceptibility (∂ω_q/∂λ).

<code>[TphiFromNoise]()[*sys*,*noise*]</code> uses the FluxSensitivity property of *sys* automatically.

## Details & Options

- TphiFromNoise computes the pure dephasing time T_ϕ from a longitudinal-noise PSD and the susceptibility χ = ∂ω_q/∂λ of the qubit frequency to the noisy parameter λ (for flux noise ∂ω_q/∂ϕ, for charge noise ∂ω_q/∂n_g). χ is an angular-frequency derivative, in rad/s per unit λ.
- By default the dephasing is the Krantz filter-function integral of the noise PSD against the pulse-sequence filter, set by the "Protocol" option: "Ramsey" (default), "Echo", {"CPMG", n}, or a FilterFunction. The free-induction (Ramsey) integral over 1/f noise needs a low-frequency cutoff, set by "InfraredCutoff".
- White noise closes in exact, protocol-independent form Γ_ϕ = π χ^2 S_0, so T_ϕ = 1/(π χ^2 S_0) and T_ϕ ∝ 1/χ^2. For 1/f noise the decay is Gaussian and T_ϕ ∝ 1/χ instead, so the two noise shapes scale differently in χ.
- Method -> "SinglePoint" selects the legacy order-of-magnitude proxy Γ_ϕ = χ^2 S(ω = 2π·1 Hz), which samples the PSD at one frequency and mis-scales 1/f dephasing; it is kept only for backward comparison.
- The two-argument form TphiFromNoise[sys, noise] reads sys["FluxSensitivity"] (∂f_q/∂ϕ in Hz/ϕ_0) and converts it to the angular χ = 2π ∂f_q/∂ϕ. With no EJMax it returns Infinity with a TphiFromNoise::noflux warning.
- A zero susceptibility (χ ≈ 0) triggers TphiFromNoise::zerosens and returns Infinity: a sweet-spot qubit is first-order insensitive to longitudinal noise. Use SweetSpotAnalysis for the second-order curvature ∂^2ω_q/∂ϕ^2.
- TphiFromNoise applies only to longitudinal (Z-axis) noise. Transverse (X/Y) noise contributes to T_1, not T_ϕ.

## Basic Examples

Start with a default TransmonSystem:

```wl
sys = TransmonSystem[]
```
<!-- => TransmonSystem[ Status : Default] -->

---

Define a 1/f noise spectrum (typical for flux noise):

```wl
n1f = NoisePSD["1/f", 1.*^-6, 1]
```
<!-- => NoisePSD[ Type : 1/f] -->

---

Predict T_ϕ by passing the angular susceptibility χ = ∂ω_q/∂λ (rad/s per ϕ_0) explicitly. With the 1 μϕ_0/√Hz amplitude defined above, the Ramsey filter integral over the 1/f spectrum gives a T_ϕ in the millisecond range:

```wl
TphiFromNoise[sys, n1f, 1.*^8]
```
<!-- => 0.0017077030279302467 -->

---

For 1/f noise the Gaussian decay makes T_ϕ scale as 1/χ, not 1/χ^2, so doubling the susceptibility roughly halves it:

```wl
TphiFromNoise[sys, n1f, 2.*^8]
```
<!-- => 0.0008000824743792692 -->

---

Build a flux-tunable system biased at the sweet spot ϕ = 0:

```wl
sysFlux = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "ResonatorFrequency" -> 6.0*^9, "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[ Status : Flux - tunable] -->

---

The auto form reads FluxSensitivity from the TransmonSystem. At the sweet spot, χ = 0 and T_ϕ Infinity (longitudinal noise is first-order suppressed):

```wl
TphiFromNoise[sysFlux, n1f]
```
<!-- => Infinity -->

## Scope

### Longitudinal noise

Longitudinal (parameter-jiggle) noise couples to ∂ω_q/∂λ. Use TphiFromNoise to compute the resulting dephasing:

```wl
TphiFromNoise[sys, NoisePSD["1/f", 3.*^-6], 1.*^6]
```
<!-- => 0.11995307147613528 -->

---

### Transverse noise

Transverse (off-diagonal) noise drives T_1 instead. The companion function T1FromNoise handles that branch:

```wl
T1FromNoise[sys, NoisePSD["White", 1.*^-12], 1.*^4]
```
<!-- => 1.`*^16 -->

---

### Flux sweet-spot dephasing

At a flux sweet spot (ϕ_ext = 0 for a symmetric SQUID), the first-order susceptibility vanishes:

```wl
sysFlux = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "FluxBias" -> 0, "ResonatorFrequency" -> 6.0*^9, 
  "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[ Status : Sweet spot] -->

---

```wl
sysFlux["FluxSensitivity"]
```
<!-- => 0.` -->

## Applications

### Sweet spot vs away

At a sweet spot, T_ϕ is Infinity to leading order:

```wl
TphiFromNoise[sysFlux, n1f]
```
<!-- => Infinity -->

---

Move 30% of the way to a half-flux quantum and the first-order susceptibility turns on, collapsing T_ϕ to the microsecond scale:

```wl
sysAway = 
 TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, "EJMax" -> 15*^9, 
  "FluxBias" -> 0.3, "ResonatorFrequency" -> 6.0*^9, 
  "Coupling" -> 100*^6]
```
<!-- => TransmonSystem[ Status : Off sweet spot] -->

---

```wl
TphiFromNoise[sysAway, n1f]
```
<!-- => 1.8094442682733505*^-6 -->

## Properties and Relations

### Dependence on ∂ω_q/∂λ

The scaling in χ depends on the noise shape: white noise gives T_ϕ ∝ 1/χ^2 (the closed form Γ_ϕ = π χ^2 S_0), while 1/f noise gives T_ϕ ∝ 1/χ through its Gaussian decay. For the 1/f spectrum here:

```wl
TphiFromNoise[sys, n1f, 5.*^6]
```
<!-- => 0.057087605441150484 -->

## Possible Issues

Zero susceptibility produces a TphiFromNoise::zerosens warning and returns Infinity:

```wl
TphiFromNoise[sys, n1f, 0.0]
```
<!-- => Infinity -->

---

The auto form requires sys["FluxSensitivity"] to be numeric. A non-flux-tunable TransmonSystem returns Infinity with a TphiFromNoise::noflux message:

```wl
TphiFromNoise[sys, n1f]
```
<!-- => Infinity -->
