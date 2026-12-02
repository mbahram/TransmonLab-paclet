---
Template: Symbol
Name: NoisePSD
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/NoisePSD
Keywords: [noise, noise spectral density, 1/f noise, white noise, Lorentzian, spectral density, PSD, decoherence, T1, Tphi, Krantz, flux noise, charge noise]
SeeAlso: [FilterFunction, T1FromNoise, TphiFromNoise, SweetSpotAnalysis, TransmonSystem, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[NoisePSD]()["1/f",*amplitude*,*exponent*]</code> constructs a 1/f^γ noise PSD with the given amplitude and exponent.

<code>[NoisePSD]()["White",*amplitude*]</code> constructs a white-noise PSD with constant amplitude.

<code>[NoisePSD]()["Lorentzian",*amplitude*,*cutoff*]</code> constructs a Lorentzian PSD with a roll-off cutoff frequency.

<code>[NoisePSD]()["Custom",*func*]</code> constructs a custom PSD whose value at ω is *func*[ω].

## Details & Options

- The result is wrapped in NoisePSD[…]. The object is callable: psd[ω] evaluates the spectral density at angular frequency ω (rad/s).
- Properties are accessed with psd["Key"]. Use psd["Properties"] to list every available key, and psd["PropertyGuide"] for a documented Dataset.
- 1/f noise follows S(ω) = A^2 (2π/|ω|)^γ, capturing flux-noise and charge-noise spectra in superconducting qubits with γ near 1.
- White noise is frequency-independent: S(ω) = A^2. It models thermal Johnson-Nyquist noise and amplifier noise floors.
- Lorentzian noise follows S(ω) = A^2/(1 + (ω/ω_c)^2) with a 3 dB point at ω = ω_c and a high-frequency roll-off of -20 dB/decade.
- Custom noise accepts any function of one variable. The argument is angular frequency ω (rad/s), not frequency in Hz.
- A NoisePSD object feeds into T1FromNoise, TphiFromNoise, and the filter-function integral that defines dephasing.
- Calling the PSD on a non-numeric frequency leaves it unevaluated; the constructor's down-value requires ω to be numeric. No message is emitted.
- Evaluating 1/f noise at ω = 0 invokes a built-in floor (1*10^-20 rad/s) to avoid division by zero, returning a finite but very large value.
- Custom PSDs are not validated for positivity. A spectrum that returns negative values produces unphysical T_1 and T_ϕ downstream; verify the supplied function before use.

## Basic Examples

Construct a 1/f noise PSD with amplitude A = 10^-6 and exponent γ = 1:

```wl
n1f = NoisePSD["1/f", 1.*^-6, 1]
```
<!-- => NoisePSD[ Type : 1/f, Amplitude : 1.00* 10^-6, Exponent : 1] -->

---

White noise has a constant spectral density A^2:

```wl
nW = NoisePSD["White", 1.*^-12]
```
<!-- => NoisePSD[ Type : White, Amplitude : 1.00* 10^-12] -->

---

A Lorentzian with a 3 dB point at f_c = 1 MHz:

```wl
nL = NoisePSD["Lorentzian", 1.*^-6, 2 \[Pi] 1.*^6]
```
<!-- => NoisePSD[ Type : Lorentzian, Amplitude : 1.00* 10^-6, Cutoff : 1.00 MHz] -->

---

The NoisePSD object is callable - evaluate at ω = 2π·100 Hz:

```wl
n1f[2 \[Pi] 100.]
```
<!-- => 1.`*^-14 -->

---

Access stored properties by name:

```wl
n1f["Type"]
```
<!-- => "1/f" -->

---

The computed Plot property returns a log-log spectrum:

```wl
n1f["Plot"]
```
<!-- => -Graphics - -->

## Scope

### 1/f noise

1/f noise is the dominant low-frequency noise in superconducting qubits, originating from flux and charge fluctuations:

```wl
NoisePSD["1/f", 1.*^-6, 0.9]
```
<!-- => NoisePSD[ Type : 1/f, Amplitude : 1.00* 10^-6, Exponent : 0.9] -->

---

### White noise

White noise has a flat spectral density across all frequencies - models Johnson-Nyquist thermal noise and amplifier noise floors:

```wl
NoisePSD["White", 3.*^-10]
```
<!-- => NoisePSD[ Type : White, Amplitude : 3.00* 10^-10] -->

---

### Lorentzian noise

Lorentzian noise rolls off above a cutoff angular frequency. The cutoff is supplied in rad/s:

```wl
NoisePSD["Lorentzian", 5.*^-7, 2 \[Pi] 2.*^5]
```
<!-- => NoisePSD[ Type : Lorentzian, Amplitude : 5.00* 10^-7, Cutoff : 200.00 kHz] -->

---

### Custom noise

Custom noise accepts an arbitrary function of angular frequency ω. Here, a Gaussian-band spectrum centered at DC with bandwidth 1 MHz:

```wl
nC = NoisePSD["Custom", 
  Function[\[Omega], 1.*^-18 * Exp[-(\[Omega] / (2 \[Pi] 1.*^6)) ^2]]]
```
<!-- => NoisePSD[ Type : Custom] -->

---

### Parametric noise

Build parametric spectra by closing over auxiliary constants in the Function body. Here, a 1/f spectrum scaled by an explicit coupling factor α = 0.5:

```wl
NoisePSD["Custom", Function[\[Omega], 0.5 * 1.*^-14 / \[Omega]]]
```
<!-- => NoisePSD[ Type : Custom] -->

## Generalizations and Extensions

### Combining noise sources

Combine independent noise sources by summing their power spectra. Wrap the sum in a Custom NoisePSD:

```wl
n1f = NoisePSD["1/f", 1.*^-6]
```
<!-- => NoisePSD[ Type : 1/f] -->

---

```wl
nW = NoisePSD["White", 1.*^-13]
```
<!-- => NoisePSD[ Type : White] -->

---

```wl
nTot = NoisePSD["Custom", 
  Function[\[Omega], n1f[\[Omega]] + nW[\[Omega]]]]
```
<!-- => NoisePSD[ Type : Custom] -->

---

### Frequency cutoffs

Impose explicit cutoffs by multiplying the spectrum by a smooth window. Here, a 1/f spectrum suppressed below ω = 2π Hz by a Gaussian roll-off:

```wl
nBand = NoisePSD["Custom", 
  Function[\[Omega], 
   1.*^-12 * 2 \[Pi] / \[Omega] * Exp[-(2 \[Pi] / \[Omega]) ^2]]]
```
<!-- => NoisePSD[ Type : Custom] -->

## Applications

### Feeding T1FromNoise

Pair a NoisePSD with a TransmonSystem and a matrix-element estimate to predict T1:

```wl
sys = TransmonSystem[]
```
<!-- => TransmonSystem[ Status : Default] -->

---

```wl
T1FromNoise[sys, nW, 1.*^4]
```
<!-- => 1.`*^16 -->

---

### Feeding TphiFromNoise

Pure dephasing time from a 1/f noise spectrum and an explicit susceptibility:

```wl
TphiFromNoise[sys, n1f, 1.*^6]
```
<!-- => 1.` -->

---

### Combining with FilterFunction

Total dephasing under a dynamical-decoupling protocol is the convolution ∫ S(ω) g(ω,τ) dω. Evaluate the product at a sample frequency:

```wl
gEcho = FilterFunction["Echo"]
```
<!-- => FilterFunction[ Protocol : Echo] -->

---

```wl
sVal = n1f[2 \[Pi] 1.*^4]
```
<!-- => 1.`*^-16 -->

---

```wl
gVal = gEcho[2 \[Pi] 1.*^4, 10.*^-6]
```
<!-- => 0.7568267223880655` -->

---

The integrand at this frequency is just the product:

```wl
sVal * gVal
```
<!-- => 7.568267223880655`*^-17 -->

## Properties and Relations

### Relation to FilterFunction integration

The dephasing rate from longitudinal noise under a DD protocol is Γ_ϕ = (∂ω_q/∂λ)^2 ∫_0^∞ S(ω) g(ω,τ) dω. The NoisePSD provides the S(ω) factor evaluated by FilterFunction:

```wl
n1f[2 \[Pi] 100.]
```
<!-- => 1.`*^-14 -->

---

### PSD plotting

The Plot property is a log-log spectrum from 1 Hz to 10 GHz; the abscissa is frequency in Hz (not ω in rad/s):

```wl
Head[n1f["Plot"]]
```
<!-- => Graphics -->

---

### PropertyGuide and Properties

Every NoisePSD exposes a Properties list and a PropertyGuide Dataset:

```wl
n1f["Properties"]
```
<!-- => {"Amplitude", "Exponent", "Function", "Plot", "Properties", \ "PropertyGuide", "Type"} -->

## Possible Issues

Accessing an undefined property fires NoisePSD::undefprop and returns Missing:

```wl
n1f["DoesNotExist"]
```
<!-- => (* NoisePSD::undefprop fires *) -->

---

A property whose computation itself fails (internal arithmetic error, malformed Function for Custom, etc.) fires NoisePSD::failprop with the underlying exception:

```wl
(* internal failures route through NoisePSD::failprop *)
```
<!-- => Null -->
