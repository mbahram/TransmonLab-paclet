---
Template: Guide
Name: DispersiveReadout
Title: Dispersive Readout
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/DispersiveReadout
Keywords: [dispersive readout, pointer state, IQ plane, coherent state, cavity ring-up, SNR, circuit QED, transmon, homodyne]
RelatedGuides: [TransmonLab, ContinuousMeasurement, ReadoutAndStateAnalysis]
Links: ["[Blais et al., Circuit Quantum Electrodynamics, RMP 93, 025005 (arXiv:2005.12667)](https://arxiv.org/abs/2005.12667)", "[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Gambetta et al., Protocols for optimal readout (arXiv:0709.4264)](https://arxiv.org/abs/0709.4264)"]
---

## Abstract

Simulate the semiclassical dispersive readout of a transmon qubit: solve the cavity ring-up ODEs for the qubit-state-dependent pointer states α0(t), α1(t), extract the IQ trajectories, integrated photon number, pointer separation, and signal-to-noise ratio.

## Functions

### Core Simulator

- `DispersiveReadout` — solves the cavity ring-up ODEs and returns pointer states, IQ, photon number, separation, and SNR

### Visualization

- `IQPlot` — IQ-plane trajectory visualization for the two pointer states

<!-- #| style: GuideTutorial -->
[Dispersive Readout in Practice]()

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()