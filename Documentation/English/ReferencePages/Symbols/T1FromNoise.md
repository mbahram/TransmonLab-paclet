---
Template: Symbol
Name: T1FromNoise
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/T1FromNoise
Keywords: [T1, relaxation, Fermi golden rule, decoherence, noise, matrix element, qubit, transmon, Krantz, longitudinal decay]
SeeAlso: [NoisePSD, FilterFunction, TphiFromNoise, SweetSpotAnalysis, TransmonSystem, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[T1FromNoise]()[*sys*,*noise*,*matrixElement*]</code> returns the relaxation time T1 of *sys* driven by *noise* with the given coupling matrix element.

## Details & Options

- T1FromNoise applies Fermi's golden rule: Γ_1 = |⋯M⋯|^2 S(ω_q), where S(ω_q) is the noise PSD evaluated at the qubit transition frequency and M is the coupling matrix element.
- T1 = 1/Γ_1 in seconds. If Γ_1 ≤ 0 (zero or negative noise spectrum), T1 Infinity.
- The matrix element argument has units consistent with S(ω) so that the product M^2 · S(ω) is a rate. For voltage noise on a transmon, M is the charge matrix element times bias coupling.
- The noise PSD is sampled at angular frequency ω = 2π·f_q, where f_q = sys["QubitFrequency"] in Hz.
- For 1/f noise (S ∼ 1/ω^γ), higher qubit frequencies give lower S(ω_q) and therefore longer T1. For white noise (S = const), T1 is frequency-independent.
- For an order-of-magnitude estimate, modern transmons have T1 ∼ 50 μs-1 ms with charge-noise amplitudes of order 10^-5-10^-6 (e^2/Hz) and matrix elements ∼ e.
- Boundary conditions: zero noise amplitude and zero matrix element both return Infinity (no decay channel and no coupling to the noise respectively). No message is emitted in either case.

## Basic Examples

Start with a default TransmonSystem:

```wl
sys = TransmonSystem[]
```
<!-- => TransmonSystem[ Status : Default] -->

---

Define a white-noise spectrum with amplitude A chosen so that the predicted T_1 lands in the modern-transmon range (50 μs for the canonical matrix element below). The amplitude has units such that A^2 carries the dimensions of the noise PSD (e.g. charge: e^2/Hz; voltage: V^2/Hz):

```wl
nW = NoisePSD["White", 1.4*^-2]
```
<!-- => NoisePSD[ Type : White] -->

---

Predict T_1 with a unit-normalized coupling matrix element M = 10^4. The product M^2 · A^2 gives the relaxation rate Γ_1; for these values T_1 ∼ 50 μs, consistent with a modern superconducting transmon:

```wl
T1FromNoise[sys, nW, 1.*^4]
```
<!-- => 5.10204081632653*^-5 -->

---

Increasing the matrix element by 10 (M = 10^5) drops T_1 by 100 (T_1 ∝ 1/M^2). The expected value is 0.5 μs:

```wl
T1FromNoise[sys, nW, 1.*^5]
```
<!-- => 5.10204081632653*^-7 -->

---

Switch to a 1/f noise spectrum. The amplitude is chosen so that at the qubit frequency the resulting T_1 lands in the modern-transmon range:

```wl
n1f = NoisePSD["1/f", 1.*^3]
```
<!-- => NoisePSD[ Type : 1/f] -->

---

1/f noise samples at the qubit frequency (5.1 GHz). With M = 10^4 the predicted T_1 is again in the 50 μs range:

```wl
T1FromNoise[sys, n1f, 1.*^4]
```
<!-- => 5.1*^-5 -->

## Scope

### From 1/f noise

Pass any 1/f exponent γ. Lower exponents flatten the spectrum and shorten T1:

```wl
T1FromNoise[sys, NoisePSD["1/f", 1.*^-6, 0.9], 1.*^4]
```
<!-- => 5.455231164732061`*^12 -->

---

### From white noise

White noise gives T1 = 1/(M^2 A^2), independent of qubit frequency:

```wl
T1FromNoise[sys, NoisePSD["White", 3.*^-10], 1.*^4]
```
<!-- => 1.1111111111111111`*^11 -->

---

### From a custom PSD

Any callable Function works - here, a Lorentzian-shape custom spectrum:

```wl
T1FromNoise[sys, 
 NoisePSD["Custom", 
  Function[\[Omega], 
   1.*^-15 / (1.0 + (\[Omega] / (2 \[Pi] 1.*^7)) ^2)]], 1.*^4]
```
<!-- => 2.6010099999999995`*^12 -->

## Applications

### Predicting T1 from measured noise spectra

Charge-noise measurements often give a 1/f^γ fit with γ = 1.1 and A = 3×10^-6. Feed those directly:

```wl
nMeas = NoisePSD["1/f", 3.*^-6, 1.1]
```
<!-- => NoisePSD[ Type : 1/f] -->

---

```wl
T1FromNoise[sys, nMeas, 1.*^4]
```
<!-- => 5.29766734484835`*^13 -->

## Properties and Relations

### Relation to Gamma1

Γ_1 = 1/T1 is the relaxation rate. Inverting T1FromNoise gives Γ_1 directly:

```wl
1.0 / T1FromNoise[sys, nW, 1.*^4]
```
<!-- => 1.`*^-16 -->

---

### Fermi's golden rule formula

T1FromNoise samples the PSD at ω_q = 2π·f_q. For a default qubit at 5.1 GHz with white noise A = 10^-12, the sampled value is 10^-24:

```wl
nW[2 \[Pi] 5.1*^9]
```
<!-- => 1.`*^-24 -->
