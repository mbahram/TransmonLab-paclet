---
Template: TechNote
Name: NoiseAndFilterFunctions
Title: Noise, T1/T2, and Filter Functions
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/NoiseAndFilterFunctions
Keywords: [noise, decoherence, 1/f noise, filter function, dynamical decoupling, CPMG, Hahn echo, Ramsey, T1, Tphi, T2, sweet spot, flux noise, Fermi golden rule, calibration]
RelatedGuides: [NoiseAndDecoherence, TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

From microscopic noise sources to predicted coherence times: filter-function theory for dynamical decoupling and sweet-spot operation.

## Introduction

A real qubit is never isolated. Its levels are dressed by the electromagnetic environment, the dielectric substrate, two-level fluctuators in oxides, magnetic-flux noise threading SQUID loops, amplifier noise on the control lines, and quasiparticles tunneling across junctions. Each couples to the qubit through a different operator and with a different frequency spectrum. A noise model compresses all of that into two ingredients: which qubit operator the noise couples to, and what its power spectral density looks like as a function of frequency.

Two regimes need different treatment. Noise at the qubit frequency $\omega_q$ drives real transitions: it causes $T_1$ relaxation, and Fermi's golden rule turns the transverse spectral density into a rate. Noise at low frequency, from DC out to roughly $1/\tau$ for an experiment of duration $\tau$, does not flip the qubit: it jitters its instantaneous frequency, accumulating random phase and producing pure dephasing $T_\varphi$.

Filter-function theory bridges the two. A pulse sequence acts as a frequency-selective filter $g(\omega, \tau)$ on the underlying noise spectrum $S(\omega)$. Ramsey samples DC; Hahn echo suppresses DC; CPMG-$N$ moves the passband up to near $N/(2\tau)$. The overlap integral $\int g(\omega, \tau)\, S(\omega)\, d\omega$ sets how much phase noise survives the protocol: the pulse sequence buys a several-fold gain, and moving to a flux sweet spot can extend coherence by orders of magnitude.

This note builds that machinery in code: the spectral densities and filter functions, then $T_1$ and $T_\varphi$ from them, the three protocols side by side, the filter-times-spectrum integral that ties them together, the sweet spot of a flux-tunable transmon, and a calibration loop that measures noise and predicts coherence.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## Noise Power Spectral Densities

A noise process is characterized by its power spectral density $S(\omega)$, the Fourier transform of the autocorrelation $\langle \delta\lambda(t)\, \delta\lambda(0)\rangle$. TransmonLab provides four canonical shapes through the [NoisePSD]() object, each callable on an angular frequency.

### 1/f noise

$1/f$ noise dominates the low-frequency spectrum of superconducting qubits. Two-level fluctuators in dielectric interfaces and magnetic flux noise in SQUID loops both produce $S(\omega) \propto 1/|\omega|^\gamma$ with $\gamma$ near 1. The amplitude is quoted as $A$ per $\sqrt{\text{Hz}}$ at 1 Hz.

Construct a $1/f$ flux-noise spectrum with the canonical $1\,\mu\Phi_0/\sqrt{\text{Hz}}$ amplitude:

```wl
psd1f = NoisePSD["1/f", 1.*^-6]
```

Evaluate the spectral density at 1 Hz and at 1 MHz:

```wl
{psd1f[2 Pi * 1.0], psd1f[2 Pi * 1.*^6]}
```

With $\gamma = 1$ the density falls in direct proportion to frequency: each decade higher in frequency drops $S(\omega)$ by a decade, so most of the noise power sits at the lowest frequencies. That concentration at DC is exactly why $1/f$ noise is a dephasing problem, not a relaxation problem, as the next sections make precise.

### White noise

White noise is frequency-independent. It models Johnson-Nyquist thermal noise on the control lines and the noise floor of cryogenic amplifiers, and it is the right effective spectrum for dielectric loss at the qubit frequency when the loss tangent is roughly flat across a few-hundred-MHz band.

Build a white spectrum whose amplitude is chosen so that a unit transverse matrix element yields a representative transmon lifetime:

```wl
psdWhite = NoisePSD["White", Sqrt[2.*^4]]
```

### Lorentzian and custom spectra

A single two-level fluctuator with switching rate $\omega_c$ produces a Lorentzian spectrum: flat below the corner and rolling off as $1/\omega^2$ above. For any other microscopic model, `NoisePSD["Custom", f]` accepts an arbitrary function of $\omega$.

A Lorentzian with corner frequency 1 MHz:

```wl
psdLor = NoisePSD["Lorentzian", 1.*^-3, 2 Pi * 1.*^6]
```

Plot the $1/f$ spectrum on log-log axes:

```wl
psd1f["Plot"]
```

On log-log axes the $1/f$ spectrum is a straight line of slope $-\gamma$. That straight-line signature, and its slope, is how a measured spectrum is classified as $1/f$, white (flat), or Lorentzian (flat then bending down at the corner).

## Fermi's Golden Rule and T1

When environmental noise couples through a transverse operator, one with off-diagonal matrix elements between $|0\rangle$ and $|1\rangle$, it can drive incoherent $|1\rangle \to |0\rangle$ transitions. Fermi's golden rule gives the rate as the squared transverse matrix element times the spectral density of the noise *at the qubit frequency*:

$$\Gamma_1 = \frac{1}{T_1} = |\langle 0|\hat{O}_\perp|1\rangle|^2\, S_\perp(\omega_q).$$

Two consequences follow. Only noise at $\omega_q$ matters, so DC noise is irrelevant to $T_1$. And $T_1$ is engineered either by lowering the spectral density at $\omega_q$ (better materials, lower temperature, Purcell filters) or by decoupling the qubit operator (sweet spots, decoherence-free subspaces).

Define a 5 GHz transmon and compute $T_1$ from the white dielectric-loss spectrum with a representative transverse matrix element of unity:

```wl
sysFixed = TransmonSystem["QubitFrequency" -> 5.*^9,
   "Anharmonicity" -> -200.*^6, "ResonatorFrequency" -> 7.*^9,
   "Coupling" -> 100.*^6];
T1FromNoise[sysFixed, psdWhite, 1.0]
```

The result is a representative transmon lifetime, obtained with no fitting: just a noise level and a matrix element. Because the golden rule samples the spectrum only at $\omega_q$, and white noise is the same at every frequency, sweeping the qubit frequency leaves $T_1$ unchanged.

Compute $T_1$ across a 3-7 GHz band under the white spectrum:

```wl
Table[{fq, T1FromNoise[
     TransmonSystem["QubitFrequency" -> fq * 10.^9,
       "Anharmonicity" -> -200.*^6, "ResonatorFrequency" -> 7.*^9,
       "Coupling" -> 100.*^6], psdWhite, 1.0] * 10.^6},
   {fq, 3., 7., 1.}]
```

The lifetime is flat across the band, as expected for a frequency-independent spectrum. A $1/f$ spectrum evaluated at a few GHz would instead be vanishingly small, giving effectively no relaxation at all: $1/f$ noise lives at low frequency, far below $\omega_q$. That is the physical reason $T_1$ is set by broadband channels like dielectric loss, while $1/f$ noise shows up only in dephasing, which we turn to next.

## Pure Dephasing from Longitudinal Noise

Longitudinal noise, which couples to $\sigma_z$ and modulates the qubit splitting without flipping it, drives no transitions. Instead it accumulates random phase. The dephasing rate is set by how fast the qubit frequency shifts per unit noise (the susceptibility) and by the low-frequency power of the noise:

$$\Gamma_\varphi = \frac{1}{T_\varphi} = \left(\frac{\partial\omega_q}{\partial\lambda}\right)^2 S_\parallel(\omega \to 0).$$

The susceptibility $\partial\omega_q/\partial\lambda$ is the slope of the qubit-frequency curve against the noisy parameter: flux for a SQUID transmon, gate charge for a Cooper-pair box, dielectric polarization for a charge two-level system. Two consequences: low-frequency noise (below the inverse experiment duration) is what matters, and operating where the susceptibility vanishes, a sweet spot, kills the first-order contribution entirely.

Predict $T_\varphi$ for this transmon under $1/f$ flux noise with an off-sweet-spot susceptibility of $2\pi \cdot 10$ MHz per $\Phi_0$:

```wl
TphiFromNoise[sysFixed, psd1f, 2 Pi * 1.*^7]
```

By default this evaluates the free-induction (Ramsey) coherence integral of Krantz19: the phase variance accumulates as $\chi(\tau) = \tau^2\, (\partial\omega_q/\partial\lambda)^2 \int g(\omega,\tau)\, S(\omega)\, d\omega$, the coherence decays as $e^{-\chi(\tau)}$, and $T_\varphi$ is the time where $\chi$ reaches unity. Because the entire spectrum enters through the filter $g(\omega,\tau)$, not a single point, both the shape of $S(\omega)$ and the pulse sequence change the answer; and because $1/f$ power diverges as $\omega \to 0$, the integral needs an infrared regulator, physically the inverse of the experiment duration.

Three options control the estimate: `"Protocol"` selects Ramsey, Hahn echo, or CPMG-$N$; `"InfraredCutoff"` sets that low-frequency regulator, defaulting to $2\pi \times 1$ Hz; and `Method -> "SinglePoint"` falls back to the older single-frequency proxy $\Gamma_\varphi = (\partial\omega_q/\partial\lambda)^2\, S(\omega \approx 0)$, a quick order-of-magnitude estimate that samples one point and so cannot tell noise shapes apart. The next sections open up the filter $g(\omega,\tau)$, then feed it back to watch the protocol choice move $T_\varphi$.

## Dynamical Decoupling Filter Functions

A pulse sequence can be read as a filter on the noise spectrum. Each refocusing pulse flips the sign of the accumulating phase; the resulting interference picks out some frequencies and suppresses others. The filter function $g(\omega, \tau)$ captures that response, with $\tau$ the total free-evolution time. Three canonical protocols cover most cases. All three are built through [FilterFunction]().

### Ramsey: no protection

The Ramsey filter is $\mathrm{sinc}^2(\omega\tau/2)$. It samples DC strongly and falls off as $1/(\omega\tau)^2$: broadband acceptance, no rejection anywhere. Ramsey measures the raw qubit linewidth with no mitigation.

Evaluate the Ramsey filter at a low frequency:

```wl
FilterFunction["Ramsey"][2 Pi * 1.*^3, 10.*^-6]
```

The value sits near unity: low-frequency noise passes almost untouched.

### Hahn echo: suppression at DC

A single $\pi$ pulse at $\tau/2$ refocuses static frequency offsets. The filter becomes $\sin^2(\omega\tau/4)\, \mathrm{sinc}^2(\omega\tau/4)$, which vanishes at DC and peaks at a frequency of order $1/\tau$. This is the standard first line of defense against $1/f$ noise.

Evaluate the echo filter at the same low frequency:

```wl
FilterFunction["Echo"][2 Pi * 1.*^3, 10.*^-6]
```

Now the value is small: the same low-frequency noise that Ramsey passed is strongly rejected.

### CPMG-N: narrowband filtering

CPMG-$N$ is a bandpass centered near $N/(2\tau)$, with an absolute width of order $1/\tau$ set by the total evolution time; only its fractional width narrows, as $\sim 1/N$. Increasing $N$ at fixed $\tau$ pushes the passband to higher frequency, where the $1/f$ spectrum is already small, which is the source of CPMG's coherence gain.

Evaluate CPMG-8 at its passband center $N/(2\tau)$:

```wl
FilterFunction["CPMG", 8][2 Pi * 4.*^5, 10.*^-6]
```

### Side by side

The contrast is clearest with all three filters on one set of axes:

```wl
Plot[Evaluate[{FilterFunction["Ramsey"][2 Pi * f, 10.*^-6],
    FilterFunction["Echo"][2 Pi * f, 10.*^-6],
    FilterFunction["CPMG", 8][2 Pi * f, 10.*^-6]}],
   {f, 1.*^3, 5.*^6},
   PlotLegends -> {"Ramsey", "Echo", "CPMG-8"}, Frame -> True,
   FrameLabel -> {"f (Hz)", "g(\[Omega], \[Tau])"},
   PlotRange -> {All, {0, 1.1}}, ImageSize -> 360]
```

Ramsey peaks at DC and lets low-frequency noise straight through. Echo is a single hump that has been pushed off DC to near $1/\tau$. CPMG-8's passband sits well above 100 kHz, right where a $1/f$ spectrum has already dropped by orders of magnitude. Reading these curves against the falling $1/f$ spectrum is the whole story of why more pulses buy more coherence.

## Filter times PSD equals Dephasing

The coherence under a spectrum $S(\omega)$ and a filter $g(\omega, \tau)$ decays as $e^{-\chi(\tau)}$, and the decoherence exponent $\chi(\tau)$ is built from the overlap integral $\int g(\omega, \tau)\, S(\omega)\, d\omega$. The integral is dominated by frequencies where $g\, S$ is large. Ramsey piles that weight at DC, where $1/f$ noise diverges; echo and CPMG move the support away from DC.

Integrate the echo filter against the $1/f$ spectrum at $\tau = 50\,\mu$s:

```wl
NIntegrate[FilterFunction["Echo"][w, 50.*^-6] * psd1f[w],
   {w, 2 Pi * 1., 2 Pi * 1.*^7},
   Method -> "GlobalAdaptive", MaxRecursion -> 12]
```

Repeat for Ramsey, same $\tau$ and same spectrum, over the same band:

```wl
NIntegrate[FilterFunction["Ramsey"][w, 50.*^-6] * psd1f[w],
   {w, 2 Pi * 1., 2 Pi * 1.*^7},
   Method -> "GlobalAdaptive", MaxRecursion -> 12]
```

The Ramsey integral is more than an order of magnitude larger, because its filter keeps the integrand's weight sitting on the $1/f$ divergence at DC while echo has moved it away. That ratio is the coherence gain echo buys for free, and it widens as $\tau$ grows. Pushing to CPMG and raising $N$ shifts the passband higher still and suppresses the integral further; for pure $1/f$ noise the coherence time grows roughly as $N^{1/2}$ at fixed $\tau$ (the $N^{\gamma/(\gamma+1)}$ law at $\gamma = 1$), a well-known scaling.

`TphiFromNoise` runs exactly this overlap integral and solves $\chi(T_\varphi) = 1$ for the coherence time, so the filter shape becomes a predicted $T_\varphi$. Compare the three protocols on the same $1/f$ spectrum, in microseconds:

```wl
Dataset[Association[
  "Ramsey" -> TphiFromNoise[sysFixed, psd1f, 2 Pi * 1.*^7] * 10.^6,
  "Echo" -> TphiFromNoise[sysFixed, psd1f, 2 Pi * 1.*^7, "Protocol" -> "Echo"] * 10.^6,
  "CPMG-8" -> TphiFromNoise[sysFixed, psd1f, 2 Pi * 1.*^7, "Protocol" -> {"CPMG", 8}] * 10.^6]]
```

So the filter ordering seen above now reads out as a predicted coherence time: echo multiplies the Ramsey $T_\varphi$ by a few, and CPMG-8 extends it further still.

## Flux Sweet Spots

A flux-tunable transmon is useful because its frequency depends on an external knob, but that same tunability is the leading dephasing channel. The frequency follows $\omega_q(\Phi) \propto \sqrt{E_J(\Phi)\, E_C}$ with $E_J(\Phi) = E_{J,\max}\sqrt{\cos^2(\pi\Phi/\Phi_0) + d^2 \sin^2(\pi\Phi/\Phi_0)}$. At integer and half-integer flux the derivative $\partial\omega_q/\partial\Phi$ vanishes, killing first-order flux-noise dephasing; only second-order curvature survives.

[SweetSpotAnalysis]() returns the susceptibility, the second derivative, and a flag for whether the operating point is sweet.

Build a SQUID transmon with realistic asymmetry and inspect the point $\Phi = 0$:

```wl
sysFlux = TransmonSystem["EJMax" -> 25.*^9, "EC" -> 250.*^6,
   "FluxBias" -> 0.0, "JunctionAsymmetry" -> 0.1,
   "ResonatorFrequency" -> 7.*^9, "Coupling" -> 100.*^6];
SweetSpotAnalysis[sysFlux] // Dataset
```

The susceptibility is zero at $\Phi = 0$ and the flag confirms the sweet spot, while the non-zero second derivative shows that second-order dephasing remains. Move a fraction of a flux quantum away and the first-order sensitivity climbs from zero.

Sample the susceptibility across the first lobe of the cosine:

```wl
Table[{phi, SweetSpotAnalysis[TransmonSystem["EJMax" -> 25.*^9,
      "EC" -> 250.*^6, "JunctionAsymmetry" -> 0.1, "FluxBias" -> phi,
      "ResonatorFrequency" -> 7.*^9, "Coupling" -> 100.*^6]]["FluxSensitivity"]},
   {phi, 0., 0.4, 0.1}]
```

The magnitude of the susceptibility grows monotonically from zero at the sweet spot to many GHz per flux quantum near the edge of the lobe, and since $T_\varphi$ scales as its inverse square, orders of magnitude of coherence ride on where you bias. The tradeoff is real: sitting sweet maximizes coherence but removes tunability (you cannot bring the qubit into resonance with anything), while detuning off the sweet spot restores tunability at the cost of a finite $\partial\omega_q/\partial\Phi$. Storage qubits and long-lived ancillas run sweet; frequency-tunable couplers and fast two-qubit gates run off-sweet.

## End-to-End Calibration

The pieces close into a calibration loop: measure noise, build the model, predict $T_1$ and $T_\varphi$, and compare against direct coherence measurements. Any disagreement points at a missing noise channel.

Build the flux-noise model from a Ramsey-versus-bias measurement (a realistic transmon SQUID sits near $1\,\mu\Phi_0/\sqrt{\text{Hz}}$, $\gamma \approx 1$):

```wl
fluxPSD = NoisePSD["1/f", 1.*^-6]
```

Predict $T_1$ (in μs) from a separate transverse-noise estimate, white for dielectric loss with a flat loss tangent across the band:

```wl
T1FromNoise[sysFixed, psdWhite, 1.0] * 10.^6
```

Predict $T_\varphi$ (in μs) from the flux-noise model and the off-sweet-spot susceptibility:

```wl
TphiFromNoise[sysFixed, fluxPSD, 2 Pi * 1.*^7] * 10.^6
```

Combine them into $T_2$ through $1/T_2 = 1/(2 T_1) + 1/T_\varphi$:

```wl
Module[{t1 = T1FromNoise[sysFixed, psdWhite, 1.0],
    tphi = TphiFromNoise[sysFixed, fluxPSD, 2 Pi * 1.*^7]},
   1. / (1. / (2. t1) + 1. / tphi) * 10.^6]
```

Here the filter-integral $T_\varphi$ runs to many tens of times $T_1$, so the relaxation term $1/(2 T_1)$ carries almost the entire $T_2$ budget and the combined coherence sits just under the $2 T_1$ ceiling. If a direct echo measurement reads back the same number, the noise model is complete; if it reads back less, an unmodeled channel is at work: quasiparticles, Purcell decay, or photon shot noise on the readout resonator. Each disagreement points at the next mechanism to add, and the loop closes.
