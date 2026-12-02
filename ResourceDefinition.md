---
Template: Paclet
ResourceType: Paclet
Name: WolframQuantumComputation/TransmonLab
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
Description: Transmon cQED simulation: pulse design, pulse sequences, parameter sweeps and Lindblad/Bloch physics
ContributedBy: Mohammad Bahrami
Keywords: [transmon, circuit QED, cQED, superconducting qubit, Cooper-pair box, dispersive readout, pulse design, DRAG, Lindblad master equation, Bloch sphere, quantum trajectory, 1/f noise, filter function, sweet spot, state tomography]
MainGuide: Documentation/English/Guides/TransmonLab.nb
License: MIT
WolframVersion: 13.0+
Categories: [Scientific and Medical Data & Computation, Symbolic & Numeric Computation]
Sources: ["Koch et al., Charge-insensitive qubit design derived from the Cooper pair box, Phys. Rev. A 76, 042319 (2007)", "Krantz et al., A Quantum Engineer's Guide to Superconducting Qubits, Appl. Phys. Rev. 6, 021318 (2019)", "Blais et al., Circuit quantum electrodynamics, Rev. Mod. Phys. 93, 025005 (2021)"]
Links: ["[Krantz et al., A Quantum Engineer's Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Koch et al., Charge-insensitive qubit design (arXiv:cond-mat/0703002)](https://arxiv.org/abs/cond-mat/0703002)", "[Rasmussen et al., Superconducting Circuit Companion (arXiv:2103.01225)](https://arxiv.org/abs/2103.01225)", "[Blais et al., Circuit quantum electrodynamics (RMP, arXiv:2005.12667)](https://arxiv.org/abs/2005.12667)"]
---

## Details & Options

- [TransmonLab]() is a pure Wolfram Language toolkit with no external solvers or C libraries, so every result is reproducible from the notebook itself.
- The workflow layers cleanly: define a system with [TransmonSystem](), describe control with [Pulse]() and [PulseSequence](), compile to a sampled [Timeline]() with [BuildTimeline](), then run dynamics with [TransmonPhysics]().
- Charge-basis quantities ([TransmonSpectrum](), [ChargeDispersion](), [TransmonFrequency]()) are returned in units of the charging energy $E_C$; the system and pulse layers use physical units (Hz for frequencies, ns for pulse times, seconds for coherence times).
- Both an exact charge-basis diagonalization and the leading-order $E_J/E_C$ asymptotics are provided, so an approximation can be checked against the exact spectrum in the same session.
- Readout is modeled at two levels: the semiclassical [DispersiveReadout]() (pointer states, IQ trajectories, SNR) and the stochastic-master-equation [QuantumTrajectory]() and [IQTrajectory]() for single-shot conditioned dynamics.

## Usage

[TransmonSystem]() defines a transmon coupled to a readout resonator, carrying anharmonicity, coupling, and $T_1$/$T_2$. Control is written as [Pulse]() envelopes (Gaussian, DRAG, FlatTop, Cosine, Square, or a custom function) assembled into a [PulseSequence]() from [Drive](), [Readout](), [Delay](), [Sync](), [FrameRotation](), and [SetFrequency](); [BuildTimeline]() compiles a sequence into a [Timeline](), [PulseSequencePlot]() renders it, and [Sweep]() parameterizes a scan over amplitude, duration, wait, or frequency.

[TransmonPhysics]() runs Lindblad, Bloch, Duffing, or Jaynes-Cummings dynamics on a sequence, and [TransmonPhysicsFit]() calibrates parameters against measured IQ data. [TransmonSpectrum]() diagonalizes the Cooper-pair-box Hamiltonian ([CPBHamiltonian]()) in the charge basis and exposes [TransmonFrequency](), [TransmonAnharmonicity](), [ChargeDispersion](), [ChargeMatrixElement](), and [DispersiveShiftExact](), each paired with a perturbative counterpart such as [TransmonFrequencyApprox]().

[DispersiveReadout](), [QuantumTrajectory](), and [IQTrajectory]() model measurement from cavity pointer states to single-shot records; [NoisePSD](), [FilterFunction](), [T1FromNoise](), [TphiFromNoise](), and [SweetSpotAnalysis]() cover noise and decoherence; [IQAnalysis](), [IQSyntheticData](), and [ReadoutInference]() turn shot data into state estimates; and [BlochSpherePlot](), [CPBSpectrumPlot](), [TransmonRegimePlot](), and [TransmonCircuitPlot]() visualize states, spectra, and the circuit.

## Basic Examples

Define a transmon coupled to a readout resonator, with anharmonicity and coherence times:

```wl
TransmonSystem["QubitFrequency" -> 5.0*10^9, "ResonatorFrequency" -> 7.0*10^9, "Anharmonicity" -> -300.*10^6, "Coupling" -> 100.*10^6, "T1" -> 30.*10^-6, "T2" -> 20.*10^-6]
```

<!-- => a TransmonSystem summary object -->

---

The exact 0-to-1 transition frequency $\omega_{01}/E_C$ at $E_J/E_C = 50$, from charge-basis diagonalization:

```wl
TransmonSpectrum[50]["Frequency"]
```

<!-- => 18.9419 -->

---

The perturbative estimate $\sqrt{8 E_J/E_C} - 1$ for the same ratio, within a percent of the exact value:

```wl
TransmonFrequencyApprox[50]
```

<!-- => 19. -->

---

The anharmonicity $\alpha/E_C$ from the lowest three levels, near the transmon ideal of $-1$:

```wl
TransmonSpectrum[50, 3]["Anharmonicity"]
```

<!-- => -1.1492 -->

---

Charge dispersion (sensitivity to the offset charge) collapses as $E_J/E_C$ grows, the defining feature of the transmon:

```wl
Table[ChargeDispersion[ratio, 0], {ratio, {5, 20, 50, 80}}]
```

<!-- => {0.0767, 0.000427, 5.62*10^-7, 4.04*10^-9} -->

## Scope

### Cooper-pair-box to transmon crossover

Exact and perturbative $\omega_{01}/E_C$ agree once $E_J/E_C$ exceeds roughly 20 and diverge in the charge-qubit regime below it:

```wl
TransmonRegimePlot[]
```

### Pulse sequences

A Gaussian drive, a delay, and a readout window, rendered as a multi-lane waveform diagram:

```wl
PulseSequencePlot[PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[20], Readout["resonator", 200]]]
```

### Bloch-sphere visualization

The six cardinal single-qubit states on the Bloch sphere:

```wl
BlochSpherePlot[{{0, 0, 1}, {0, 0, -1}, {1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}}]
```

## Hero Image

The circuit TransmonLab simulates: a transmon (capacitance $C_\Sigma$ in parallel with a Josephson junction $E_J$) driven through $C_d$, coupled through $C_g$ to a readout resonator that is probed and digitized:

```wl
With[{img = Rasterize[TransmonCircuitPlot["Circuit", Background -> White, ImageSize -> 620], ImageResolution -> 170, Background -> White]},
 ImageCrop[img, {1, 1/2} First[ImageDimensions[img]], Padding -> White]]
```

## Author Notes

This paclet was developed with assistance from Claude (Opus 4.8, Anthropic) and reviewed and edited by Mohammad Bahrami. The conceptual design is the author's, and the core implementations (including the dynamical equations and physical models) were drawn from the author's existing notebooks. Claude was used primarily to organize and integrate these components into the paclet.

The physics follows Koch et al. (Phys. Rev. A 76, 042319, 2007) for the Cooper-pair-box spectrum, charge dispersion, and transmon asymptotics; Krantz et al. (Appl. Phys. Rev. 6, 021318, 2019) for pulse and readout conventions; and Blais et al. (Rev. Mod. Phys. 93, 025005, 2021) for circuit-QED dispersive readout.
