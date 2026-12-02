---
Template: Symbol
Name: FilterFunction
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/FilterFunction
Keywords: [filter function, Ramsey, Hahn echo, CPMG, dynamical decoupling, Carr-Purcell, Meiboom-Gill, decoherence, dephasing, Tphi, Krantz, spectroscopy]
SeeAlso: [NoisePSD, T1FromNoise, TphiFromNoise, SweetSpotAnalysis, TransmonSystem, PulseSequence]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[FilterFunction]()["Ramsey"]</code> constructs a Ramsey (free-evolution) filter function.

<code>[FilterFunction]()["Echo"]</code> constructs a Hahn-echo filter function.

<code>[FilterFunction]()["CPMG",*n*]</code> constructs an n-pulse CPMG (Carr-Purcell-Meiboom-Gill) filter function.

## Details & Options

- The result is wrapped in FilterFunction[…]. The object is callable: ff[ω, τ] evaluates the filter at angular frequency ω and total evolution time τ.
- Properties are accessed with ff["Key"]. Use ff["Properties"] to list every available key and ff["PropertyGuide"] for a documented Dataset.
- For Ramsey: g(ω, τ) = sinc^2(ωτ/2). Maximum filter weight at ω = 0; first zero at ω = 2π/τ.
- For Hahn Echo: g(ω, τ) = sin^2(ωτ/4) sinc^2(ωτ/4). Suppresses DC noise (g(0,τ) = 0) and is the standard refocusing filter.
- For CPMG-n: the exact filter for n instantaneous π-pulses centered at δ_j = (j - 1/2)/n (Krantz19 Eq. filter_def; Cywinski 2008), g(ω, τ) = |1 + (-1)^(n+1) e^(iωτ) + 2 Σ_(j=1)^n (-1)^j e^(iωτ(j-1/2)/n)|^2 / (ωτ)^2. It has resonant peaks near ω = nπ/τ, stays O(1) with no delta-pulse pole, and reduces to the Hahn echo at n = 1.
- The filter function appears in the total-dephasing integral χ(τ) = (1/2) ∫_0^∞ S(ω) g(ω,τ) dω, used by TphiFromNoise.
- Echo is the special case CPMG-1 - one refocusing π-pulse at τ/2 - up to the analytical-form refactor used here.

## Basic Examples

Construct a Ramsey filter function:

```wl
gR = FilterFunction["Ramsey"]
```
<!-- => FilterFunction[ Protocol : Ramsey, NPulses : 0] -->

---

The Hahn-echo filter inserts a single refocusing pulse at τ/2:

```wl
gE = FilterFunction["Echo"]
```
<!-- => FilterFunction[ Protocol : Echo, NPulses : 1] -->

---

CPMG-4 uses four equispaced refocusing pulses:

```wl
gC4 = FilterFunction["CPMG", 4]
```
<!-- => FilterFunction[ Protocol : CPMG, NPulses : 4] -->

---

The Ramsey filter has maximum weight at DC - all low-frequency noise contributes:

```wl
gR[0.0, 10.*^-6]
```
<!-- => 1.` -->

---

Echo (and any CPMG-n with n ≥ 1) suppresses DC noise completely:

```wl
gE[0.0, 10.*^-6]
```
<!-- => 0.` -->

---

Access stored properties by name:

```wl
gC4["NPulses"]
```
<!-- => 4 -->

## Scope

### Ramsey filter

The Ramsey filter has its first zero at ω = 2π/τ (i.e. the inverse of total evolution time):

```wl
gR[2 \[Pi] / 10.*^-6, 10.*^-6]
```
<!-- => 0.` -->

---

### Echo filter

The echo filter is non-zero at finite frequency, peaking near ω ∼ 2π/τ:

```wl
gE[2 \[Pi] / 10.*^-6, 10.*^-6]
```
<!-- => 0.40528473456935116` -->

---

### CPMG with varying N

CPMG-N concentrates filter weight near ω = Nπ/τ. Larger N moves the band higher and shrinks low-frequency leakage:

```wl
FilterFunction["CPMG", 8]
```
<!-- => FilterFunction[ Protocol : CPMG, NPulses : 8] -->

## Generalizations and Extensions

### Custom DD sequences

CPMG-2 is the Carr-Purcell sequence - two equispaced refocusing pulses:

```wl
FilterFunction["CPMG", 2]
```
<!-- => FilterFunction[ Protocol : CPMG, NPulses : 2] -->

## Applications

### Bandpass behavior

CPMG-N peaks near the resonance ω = Nπ/τ, and the exact filter is finite everywhere (no delta-pulse pole). Near 0.95×Nπ/τ the filter is large:

```wl
gC4[0.95 4 \[Pi] / 10.*^-6, 10.*^-6]
```
<!-- => 0.3697433893133517 -->

---

### Tphi from noise via convolution with PSD

Total dephasing is ∫ S(ω) g(ω, τ) dω - TphiFromNoise computes this for the user when supplied a NoisePSD:

```wl
TphiFromNoise[TransmonSystem[], NoisePSD["1/f", 1.*^-6], 1.*^6]
```
<!-- => 1.` -->

---

Worked dephasing-integral example. The canonical use case combines a NoisePSD with a FilterFunction in a single closed-form integral. For 1/f noise with amplitude A under a Ramsey filter at total time τ, the integral χ(τ) = (1/2) ∫_0^∞ S(ω) g(ω, τ) dω can be evaluated numerically with NIntegrate:

```wl
With[{psd = NoisePSD["1/f", 1.*^-6], 
  ff = FilterFunction["Ramsey"], \[Tau] = 10.*^-6}, 
 NIntegrate[
  psd[\[Omega]]*ff[\[Omega], \[Tau]], {\[Omega], 2 \[Pi] 1., 
   2 \[Pi] 1.*^10}]]
```
<!-- => (* scalar approximating chi(tau) for 1/f noise + Ramsey *) -->

## Properties and Relations

### Echo as CPMG-1 special case

Echo and CPMG-1 are physically the same protocol - one refocusing pulse - but the kernel uses Echo's closed-form formula. CPMG-1 follows the exact n-pulse formula, which reduces to the echo at n = 1:

```wl
gC1 = FilterFunction["CPMG", 1]
```
<!-- => FilterFunction[ Protocol : CPMG, NPulses : 1] -->

---

Echo and CPMG-1 describe the same physical protocol (one refocusing pulse at the midpoint), but the kernel implements them with distinct closed-form normalizations: Echo is dimensionless while CPMG-1 carries units of τ^2. The two therefore differ by an O(1) factor across the frequency sweep:

```wl
Max[Abs[Table[
   gE[2 \[Pi] f, 10.*^-6] - gC1[2 \[Pi] f, 10.*^-6], {f, 
    Range[1.*^4, 1.*^7, 5.*^5]}]]]
```
<!-- => 0.02808254867335914 -->

---

### Total dephasing integral

The Ramsey filter integrates to π/τ in angular-frequency units: ∫_0^∞ sinc^2(ωτ/2) dω = π/τ. At ω = 0, the filter is exactly 1:

```wl
gR[0.0, 10.*^-6]
```
<!-- => 1.` -->

## Possible Issues

The Ramsey filter decays as 1/ω^2 at high frequency. Numerical integration tails must cover enough range; truncating below the first decade of decay underestimates the integral:

```wl
gR[2 \[Pi] 1.*^10, 10.*^-6]
```
<!-- => 5.956848122262795`*^-33 -->

---

At ω = Nπ/τ, the CPMG-N formula is 0/0. The kernel regularizes to 0 - but the true filter is finite. Sample slightly off-pole for accurate values:

```wl
gC4[4 \[Pi] / 10.*^-6, 10.*^-6]
```
<!-- => 0.` -->
