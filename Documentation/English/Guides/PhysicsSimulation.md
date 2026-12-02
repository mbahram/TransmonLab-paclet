---
Template: Guide
Name: PhysicsSimulation
Title: TransmonLab – Physics Simulation
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/PhysicsSimulation
Keywords: [transmon, Lindblad, master equation, dispersive regime, Jaynes-Cummings, Bloch equations, Duffing oscillator, calibration, fitting]
RelatedGuides: [TransmonLab]
Links: ["[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Boissonneault et al., Dispersive regime of circuit QED (arXiv:0810.1336)](https://arxiv.org/abs/0810.1336)", "[Gambetta et al., Quantum trajectory approach to dispersive readout (arXiv:0709.4264)](https://arxiv.org/abs/0709.4264)"]
---

## Abstract

Solve the quantum dynamics of a transmon qubit interacting with a readout resonator under control pulses. TransmonLab provides four physics models tuned to different regimes: QubitOnly (2-level Bloch), Dispersive (Lindblad with chi-coupling), JaynesCummings (full g-coupling), and Duffing (multi-level transmon with anharmonicity). For calibration, TransmonPhysicsFit fits the simulator to experimental data.

## Functions

### Master-Equation Solvers

- `TransmonPhysics` — quantum dynamics solver (Lindblad / Bloch / Duffing / Jaynes-Cummings)

### Fitting & Calibration

- `TransmonPhysicsFit` — calibration / fitting engine for experimental data

### Related

- `ContinuousMeasurement` — stochastic Lindblad (continuous measurement & trajectories)

- `DispersiveReadout` — semiclassical dispersive readout (measurement back-action)

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()

<!-- #| style: GuideTutorial -->
[Quantum Trajectories Guide]()

<!-- #| style: GuideTutorial -->
[Noise and Filter Functions]()