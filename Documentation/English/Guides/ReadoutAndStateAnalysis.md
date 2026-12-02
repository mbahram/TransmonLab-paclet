---
Template: Guide
Name: ReadoutAndStateAnalysis
Title: Readout & State Analysis
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/ReadoutAndStateAnalysis
Keywords: [state tomography, IQ analysis, Bayesian tomography, Bloch sphere, Bloch vector, single-shot readout, blob fitting, EM algorithm, MLE, readout fidelity, synthetic data, calibration]
RelatedGuides: [TransmonLab, DispersiveReadout, ContinuousMeasurement]
Links: ["[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Gambetta et al., Protocols for optimal readout (arXiv:0709.4264)](https://arxiv.org/abs/0709.4264)", "[Blais et al., Circuit Quantum Electrodynamics (arXiv:2005.12667)](https://arxiv.org/abs/2005.12667)"]
---

## Abstract

Analyze single-shot IQ data and infer qubit states. Bayesian state tomography fits histogram blobs from IQ shots; ReadoutInference produces a posterior on physical parameters such as measurement efficiency, photon number, and gate fidelity. Visualization tools render Bloch vectors and IQ-derived states on the Bloch sphere.

## Functions

### IQ Shot Analysis

- `IQAnalysis` — histogram fitting and Bayesian tomography from raw single-shot IQ data

- `IQSyntheticData` — physics-faithful synthetic IQ data generator for testing and calibration

- `ReadoutInference` — backward inference of efficiency, photon number, dephasing rates, and gate fidelity from IQ data + TransmonSystem

### Bloch Sphere Visualization

- `BlochVector` — extract the Bloch vector {x, y, z} from a state vector or a 2x2 density matrix

- `BlochSpherePlot` — render points or vectors on a Bloch sphere with great-circle and axis annotations

- `IQBlochSpherePlot` — Bloch sphere directly from an IQAnalysis result, with shot clouds projected to the sphere

- `IQBlochVectorAround` — ensemble Bloch vector with uncertainty extracted around an IQAnalysis fit

<!-- #| style: GuideTutorial -->
[Dispersive Readout in Practice]()

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()