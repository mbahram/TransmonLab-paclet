# TransmonLab

![TransmonLab](images/hero.png)

The circuit TransmonLab simulates: a transmon (capacitance $`C_\Sigma`$ in parallel with a Josephson junction $`E_J`$) driven through $`C_d`$, coupled through $`C_g`$ to a readout resonator that is probed and digitized.

Transmon cQED simulation: pulse design, pulse sequences, parameter sweeps and Lindblad/Bloch physics. A Wolfram Language paclet, version 1.0.0.

## Install

Install the latest release directly:

```wolfram
PacletInstall["https://wolfr.am/TransmonLab", ForceVersionInstall -> True]
Needs["WolframQuantumComputation`TransmonLab`"]
```

Or download the `.paclet` file from this repository's Releases page, then:

```wolfram
PacletInstall["/path/to/WolframQuantumComputation__TransmonLab-1.0.0.paclet"]
Needs["WolframQuantumComputation`TransmonLab`"]
```

Once the paclet is published in the Wolfram Paclet Repository it installs by name:

```wolfram
PacletInstall["WolframQuantumComputation/TransmonLab"]
```

It needs Wolfram Language 13.0 or later. The paclet includes reference pages for every function, guide pages and tutorials, which appear in the Wolfram documentation center after installation.

## What it does

`TransmonSystem` defines a transmon coupled to a readout resonator, carrying anharmonicity, coupling, and $`T_1`$/$`T_2`$. Control is written as `Pulse` envelopes (Gaussian, DRAG, FlatTop, Cosine, Square, or a custom function) assembled into a `PulseSequence` from `Drive`, `Readout`, `Delay`, `Sync`, `FrameRotation`, and `SetFrequency`; `BuildTimeline` compiles a sequence into a `Timeline`, `PulseSequencePlot` renders it, and `Sweep` parameterizes a scan over amplitude, duration, wait, or frequency.

`TransmonPhysics` runs Lindblad, Bloch, Duffing, or Jaynes-Cummings dynamics on a sequence, and `TransmonPhysicsFit` calibrates parameters against measured IQ data. `TransmonSpectrum` diagonalizes the Cooper-pair-box Hamiltonian (`CPBHamiltonian`) in the charge basis and exposes `TransmonFrequency`, `TransmonAnharmonicity`, `ChargeDispersion`, `ChargeMatrixElement`, and `DispersiveShiftExact`, each paired with a perturbative counterpart such as `TransmonFrequencyApprox`.

`DispersiveReadout`, `QuantumTrajectory`, and `IQTrajectory` model measurement from cavity pointer states to single-shot records; `NoisePSD`, `FilterFunction`, `T1FromNoise`, `TphiFromNoise`, and `SweetSpotAnalysis` cover noise and decoherence; `IQAnalysis`, `IQSyntheticData`, and `ReadoutInference` turn shot data into state estimates; and `BlochSpherePlot`, `CPBSpectrumPlot`, `TransmonRegimePlot`, and `TransmonCircuitPlot` visualize states, spectra, and the circuit.

## Examples

Define a transmon coupled to a readout resonator, with anharmonicity and coherence times:

```wolfram
TransmonSystem["QubitFrequency" -> 5.0*10^9, "ResonatorFrequency" -> 7.0*10^9, "Anharmonicity" -> -300.*10^6, "Coupling" -> 100.*10^6, "T1" -> 30.*10^-6, "T2" -> 20.*10^-6]
```

<img src="images/example-01.png" width="406" alt="output">

The exact 0-to-1 transition frequency $`\omega_{01}/E_C`$ at $`E_J/E_C = 50`$, from charge-basis diagonalization:

```wolfram
TransmonSpectrum[50]["Frequency"]
```

```
18.9419
```

The perturbative estimate $`\sqrt{8 E_J/E_C} - 1`$ for the same ratio, within a percent of the exact value:

```wolfram
TransmonFrequencyApprox[50]
```

```
19.0
```

The anharmonicity $`\alpha/E_C`$ from the lowest three levels, near the transmon ideal of $`-1`$:

```wolfram
TransmonSpectrum[50, 3]["Anharmonicity"]
```

```
-1.14922
```

Charge dispersion (sensitivity to the offset charge) collapses as $`E_J/E_C`$ grows, the defining feature of the transmon:

```wolfram
Table[ChargeDispersion[ratio, 0], {ratio, {5, 20, 50, 80}}]
```

```
{0.0767468, 4.275*10^-4, 5.619*10^-7, 4.038*10^-9}
```

### More examples

#### Cooper-pair-box to transmon crossover

Exact and perturbative $`\omega_{01}/E_C`$ agree once $`E_J/E_C`$ exceeds roughly 20 and diverge in the charge-qubit regime below it:

```wolfram
TransmonRegimePlot[]
```

<img src="images/example-02.png" width="473" alt="output">

#### Pulse sequences

A Gaussian drive, a delay, and a readout window, rendered as a multi-lane waveform diagram:

```wolfram
PulseSequencePlot[PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[20], Readout["resonator", 200]]]
```

<img src="images/example-03.png" width="520" alt="output">

#### Bloch-sphere visualization

The six cardinal single-qubit states on the Bloch sphere:

```wolfram
BlochSpherePlot[{{0, 0, 1}, {0, 0, -1}, {1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}}]
```

<img src="images/example-04.png" width="360" alt="output">

## Design

- `TransmonLab` is a pure Wolfram Language toolkit with no external solvers or C libraries, so every result is reproducible from the notebook itself.
- The workflow layers cleanly: define a system with `TransmonSystem`, describe control with `Pulse` and `PulseSequence`, compile to a sampled `Timeline` with `BuildTimeline`, then run dynamics with `TransmonPhysics`.
- Charge-basis quantities (`TransmonSpectrum`, `ChargeDispersion`, `TransmonFrequency`) are returned in units of the charging energy $`E_C`$; the system and pulse layers use physical units (Hz for frequencies, ns for pulse times, seconds for coherence times).
- Both an exact charge-basis diagonalization and the leading-order $`E_J/E_C`$ asymptotics are provided, so an approximation can be checked against the exact spectrum in the same session.
- Readout is modeled at two levels: the semiclassical `DispersiveReadout` (pointer states, IQ trajectories, SNR) and the stochastic-master-equation `QuantumTrajectory` and `IQTrajectory` for single-shot conditioned dynamics.

## References

- Koch et al., Charge-insensitive qubit design derived from the Cooper pair box, Phys. Rev. A 76, 042319 (2007)
- Krantz et al., A Quantum Engineer's Guide to Superconducting Qubits, Appl. Phys. Rev. 6, 021318 (2019)
- Blais et al., Circuit quantum electrodynamics, Rev. Mod. Phys. 93, 025005 (2021)

Further reading:

- [Krantz et al., A Quantum Engineer's Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)
- [Koch et al., Charge-insensitive qubit design (arXiv:cond-mat/0703002)](https://arxiv.org/abs/cond-mat/0703002)
- [Rasmussen et al., Superconducting Circuit Companion (arXiv:2103.01225)](https://arxiv.org/abs/2103.01225)
- [Blais et al., Circuit quantum electrodynamics (RMP, arXiv:2005.12667)](https://arxiv.org/abs/2005.12667)

## Author notes

This paclet was developed with assistance from Claude (Opus 4.8, Anthropic) and reviewed and edited by Mohammad Bahrami. The conceptual design is the author's, and the core implementations (including the dynamical equations and physical models) were drawn from the author's existing notebooks. Claude was used primarily to organize and integrate these components into the paclet.

The physics follows Koch et al. (Phys. Rev. A 76, 042319, 2007) for the Cooper-pair-box spectrum, charge dispersion, and transmon asymptotics; Krantz et al. (Appl. Phys. Rev. 6, 021318, 2019) for pulse and readout conventions; and Blais et al. (Rev. Mod. Phys. 93, 025005, 2021) for circuit-QED dispersive readout.

## License

MIT. See [LICENSE](LICENSE).

<sub>This README is generated from the paclet's `ResourceDefinition.md`; the example outputs were computed by version 1.0.0 of the paclet.</sub>