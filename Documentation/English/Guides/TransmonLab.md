---
Template: Guide
Name: TransmonLab
Title: TransmonLab
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/TransmonLab
Keywords: [transmon, circuit QED, cQED, superconducting qubit, Cooper-pair box, dispersive readout, pulse design, DRAG, Lindblad master equation, Bloch sphere, quantum trajectory, 1/f noise, filter function, sweet spot, state tomography]
RelatedGuides: [PulseDesignAndSequences, ChargeBasisAndSpectrum, PhysicsSimulation, DispersiveReadout, ContinuousMeasurement, NoiseAndDecoherence, ReadoutAndStateAnalysis]
Links: ["[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Koch et al., Charge insensitive qubit design (arXiv:cond-mat/0703002)](https://arxiv.org/abs/cond-mat/0703002)", "[Rasmussen et al., Superconducting Circuit Companion (arXiv:2103.01225)](https://arxiv.org/abs/2103.01225)", "[Blais et al., Circuit quantum electrodynamics (RMP, arXiv:2005.12667)](https://arxiv.org/abs/2005.12667)"]
---

## Abstract

Pure Mathematica toolkit for transmon cQED simulation: pulse design, sequence building, parameter sweeps, dispersive readout, noise modeling, continuous measurement, and state inference.

## Functions

### System Definition

- `TransmonSystem` — transmon cQED system with qubit, resonator, coupling, and decoherence

- `TransmonCircuitPlot` — interactive transmon cQED circuit diagram

### [Pulse Design & Sequences](paclet:WolframQuantumComputation/TransmonLab/guide/PulseDesignAndSequences)

- `Pulse` — shaped microwave pulse (Gaussian, DRAG, FlatTop, Cosine, Square, custom)

- `ScaledPulse`, `Amplitude` — amplitude-scaled copy of a pulse

- `PulseSequence` — ordered sequence of quantum operations

---

<!-- #| style: InlineGuideFunctionListing -->
- `Drive` • `Readout` • `Delay` • `Sync` • `FrameRotation` • `SetFrequency`

- `BuildTimeline`, `Timeline` — compile a pulse sequence into a sampled, plot-ready timeline

- `PulseSequencePlot` — render a pulse sequence as a stacked time-domain diagram

- `Sweep` — parameter sweep specification over pulse or system properties

### [Charge-Basis & Spectrum Analytics](paclet:WolframQuantumComputation/TransmonLab/guide/ChargeBasisAndSpectrum)

- `CPBHamiltonian`, `TransmonSpectrum` — exact charge-basis Hamiltonian and diagonalized transmon spectrum

---

<!-- #| style: InlineGuideFunctionListing -->
- `TransmonFrequency` • `TransmonAnharmonicity` • `ChargeMatrixElement` • `ChargeDispersion` • `TransmonCoupling` • `DispersiveShiftExact`

- `TransmonFrequencyApprox`, `TransmonAnharmonicityApprox` — leading-order asymptotic expansions in EJ/EC

---

<!-- #| style: InlineGuideFunctionListing -->
- `ChargeMatrixElementApprox` • `ChargeDispersionWKB`

- `CPBSpectrumPlot`, `TransmonRegimePlot` — visualize the CPB-to-transmon crossover and the EJ/EC regime

### [Physics Simulation](paclet:WolframQuantumComputation/TransmonLab/guide/PhysicsSimulation)

- `TransmonPhysics` — quantum dynamics solver (Lindblad, Bloch, Duffing, Jaynes-Cummings)

- `TransmonPhysicsFit` — calibration and fitting engine for transmon parameters

### [Dispersive Readout](paclet:WolframQuantumComputation/TransmonLab/guide/DispersiveReadout)

- `DispersiveReadout` — semiclassical dispersive readout (pointer states, IQ trajectories, SNR)

- `IQPlot` — IQ-trajectory visualization in the readout phase plane

### [Continuous Measurement & Trajectories](paclet:WolframQuantumComputation/TransmonLab/guide/ContinuousMeasurement)

- `QuantumTrajectory` — stochastic-Lindblad quantum trajectory simulation

- `IQTrajectory` — IQ-readout-conditioned quantum trajectories

### [Noise & Decoherence](paclet:WolframQuantumComputation/TransmonLab/guide/NoiseAndDecoherence)

- `NoisePSD` — noise power-spectral-density model (1/f, white, Lorentzian, custom)

- `FilterFunction` — dynamical-decoupling filter functions (Ramsey, Echo, CPMG)

---

<!-- #| style: InlineGuideFunctionListing -->
- `T1FromNoise` • `TphiFromNoise` • `SweetSpotAnalysis`

### [Readout & State Analysis](paclet:WolframQuantumComputation/TransmonLab/guide/ReadoutAndStateAnalysis)

- `IQAnalysis` — IQ shot data analysis and Bayesian state tomography

- `IQSyntheticData` — synthetic IQ measurement data generator for testing tomography

- `ReadoutInference` — backward inference from readout data to qubit-state probabilities

---

<!-- #| style: InlineGuideFunctionListing -->
- `BlochVector` • `BlochSpherePlot` • `IQBlochSpherePlot` • `IQBlochVectorAround`

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()

<!-- #| style: GuideTutorial -->
[Pulse Design Cookbook]()

<!-- #| style: GuideTutorial -->
[From Cooper-Pair Box to Transmon]()

<!-- #| style: GuideTutorial -->
[Dispersive Readout in Practice]()

<!-- #| style: GuideTutorial -->
[Noise, T1/T2, and Filter Functions]()

<!-- #| style: GuideTutorial -->
[Quantum Trajectories & Continuous Measurement]()