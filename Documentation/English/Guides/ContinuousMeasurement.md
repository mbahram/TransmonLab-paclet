---
Template: Guide
Name: ContinuousMeasurement
Title: Continuous Measurement & Trajectories
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/ContinuousMeasurement
Keywords: [quantum trajectory, stochastic master equation, homodyne, heterodyne, measurement back-action, Lindblad, Bloch sphere, circuit QED, weak measurement, SDE, tomography]
RelatedGuides: [TransmonLab, DispersiveReadout, PhysicsSimulation, ReadoutAndStateAnalysis]
Links: ["[Gambetta et al., Protocols for optimal readout of qubits (arXiv:0709.4264)](https://arxiv.org/abs/0709.4264)", "[Boissonneault et al., Dispersive regime of circuit QED (arXiv:0810.1336)](https://arxiv.org/abs/0810.1336)", "[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)"]
---

## Abstract

Stochastic quantum-trajectory simulation under continuous homodyne or heterodyne measurement. Single-shot dynamics reveal quantum jumps and back-action-induced diffusion; ensemble averages recover the Lindblad master equation. IQTrajectory adds the explicit measurement record and supports basis tomography.

## Functions

### Stochastic Solvers

- `QuantumTrajectory` — stochastic Lindblad trajectories from a Cartesian-Bloch SME, conditioned on continuous homodyne measurement

- `IQTrajectory` — IQ-readout-conditioned trajectories with explicit measurement record, supporting multi-basis tomography

<!-- #| style: GuideTutorial -->
[Quantum Trajectories Guide]()

<!-- #| style: GuideTutorial -->
[Dispersive Readout in Practice]()

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()