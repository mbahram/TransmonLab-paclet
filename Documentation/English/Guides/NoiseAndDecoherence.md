---
Template: Guide
Name: NoiseAndDecoherence
Title: Noise & Decoherence
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/NoiseAndDecoherence
Keywords: [noise, decoherence, 1/f noise, filter function, dynamical decoupling, CPMG, Hahn echo, Ramsey, T1, Tphi, sweet spot, flux noise, Fermi golden rule]
RelatedGuides: [TransmonLab]
Links: ["[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Bishop, Circuit Quantum Electrodynamics (arXiv:1007.3520)](https://arxiv.org/abs/1007.3520)"]
---

## Abstract

Connect microscopic noise sources to macroscopic decoherence times via Fermi’s golden rule and filter-function theory. Define noise power spectral densities, evaluate dynamical-decoupling filter functions for Ramsey, Hahn, and CPMG protocols, and predict $T_{1}$ and $T_{\varphi }$ from noise spectra. Identify flux sweet spots where first-order flux dephasing vanishes.

## Functions

### Noise Spectra

- `NoisePSD` — power spectral density (1/f, white, Lorentzian, custom)

### Filter Functions

- `FilterFunction` — dynamical-decoupling filter for Ramsey, Echo, and CPMG-N protocols

### Predicting Decoherence Rates

- `T1FromNoise` — Fermi’s-golden-rule relaxation rate from transverse noise

- `TphiFromNoise` — pure dephasing rate from longitudinal noise and frequency susceptibility

- `SweetSpotAnalysis` — flux sweet-spot diagnostics for a tunable transmon

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()

<!-- #| style: GuideTutorial -->
[Noise, T1/T2, and Filter Functions]()