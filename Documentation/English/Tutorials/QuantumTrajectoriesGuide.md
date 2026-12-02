---
Template: TechNote
Name: QuantumTrajectoriesGuide
Title: Quantum Trajectories Guide
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/QuantumTrajectoriesGuide
Keywords: [quantum trajectory, continuous measurement, IQ record, Zeno effect, quantum jumps, weak measurement, measurement back-action, dispersive readout, homodyne, heterodyne, Lindblad equation, stochastic master equation, Bloch sphere SDE, quantum feedback, transmon]
RelatedGuides: [TransmonLab, PhysicsSimulation]
RelatedTutorials: [TransmonLabOverview, DispersiveReadoutInPractice, HowIQAnalysisWorks]
---

Continuous measurement, IQ-record conditioning, and the Zeno regime.

## Introduction

A quantum trajectory is a single conditional history of a continuously monitored qubit. The Lindblad master equation describes the ensemble-averaged density matrix $\rho(t)$ of an unconditioned system; a trajectory is one realization of the stochastic measurement record an ideal homodyne detector produces. Averaging over trajectories recovers the Lindblad solution, while a single trajectory reveals the jumps and diffusion that the average smooths away.

TransmonLab provides [QuantumTrajectory]() for the underlying Bloch-sphere stochastic differential equation and [IQTrajectory]() for the homodyne record driven by the same Wiener process. This note works through both on one system: strong measurement (quantum jumps), weak measurement (phase diffusion), the Zeno effect, IQ-record conditioning, and the trajectory-to-Lindblad equivalence.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

Every example uses a single dispersive transmon: 5 GHz qubit, 7 GHz resonator, 50 MHz coupling, 1 MHz cavity linewidth, 30 μs $T_1$, 20 μs $T_2$. Define it once and reuse it.

```wl
sys = TransmonSystem["QubitFrequency" -> 5*^9, "Anharmonicity" -> -200*^6,
   "T1" -> 30*^-6, "T2" -> 20*^-6, "ResonatorFrequency" -> 7*^9,
   "Coupling" -> 50*^6, "CavityLinewidth" -> 1*^6]
```

## The Three Rates

Continuous dispersive measurement is governed by three rates, all built from the cavity's pointer separation $\beta$ and the homodyne local-oscillator phase $\phi$. The total measurement rate is the bare rate at which the cavity carries which-state information out, $\Gamma_m = \kappa |\beta|^2$. The coherent-information rate is the fraction that survives finite detection efficiency $\eta$ and lands on the quadrature aligned with the discrimination axis, $\Gamma_\text{CI} = \eta\, \Gamma_m \cos^2(\phi - \theta_\beta)$; this is the rate at which the qubit collapses toward $\sigma_z$ eigenstates. The back-action rate is the orthogonal quadrature, which carries no state information but still randomizes the phase, $\Gamma_\text{BA} = \eta\, \Gamma_m \sin^2(\phi - \theta_\beta)$.

The two efficiency-scaled rates sum to $\eta\, \Gamma_m$, so the optimal local-oscillator phase $\phi = \theta_\beta$ zeroes $\Gamma_\text{BA}$ and channels all the information into $\Gamma_\text{CI}$.

Set up a strong readout and its trajectory ensemble:

```wl
roStrong = Pulse["FlatTop", 2000, "Amplitude" -> 0.40]
```

```wl
drStrong = DispersiveReadout[sys, roStrong]
```

```wl
qtStrong = QuantumTrajectory[sys, drStrong, "NTrajectories" -> 100,
   "NSteps" -> 2000, "Seed" -> 42, "InitialState" -> "Superposition"]
```

Read the three rates from the trajectory object:

```wl
Column[{"GammaM" -> qtStrong["GammaMeasurement"],
   "GammaCI" -> qtStrong["GammaCI"], "GammaBA" -> qtStrong["GammaBA"]}]
```

At the default `"LOPhase" -> Automatic` the phase is set to $\theta_\beta$, so the back-action rate is identically zero and all the measurement strength flows into $\Gamma_\text{CI}$. That coherent-information rate is far larger than the qubit linewidth $1/T_2$: this is the strong-measurement regime, where individual trajectories behave projectively.

## Simulating Quantum Jumps

When $\Gamma_\text{CI} \gg 1/T_2$, each trajectory collapses quickly to a $\sigma_z$ eigenstate and stays pinned there until measurement noise or $T_1$ moves it. The record is a nearly piecewise-constant $\langle\sigma_z\rangle$ with sharp transitions, the quantum-jump behavior first resolved in trapped ions and later in circuit QED.

Take three trajectories and confirm their shape: each is one realization of $\langle\sigma_z\rangle(t)$ sampled at NSteps+1 points.

```wl
tAxis = qtStrong["TimeAxis"];
Take[qtStrong["Trajectories"], 3] // Dimensions
```

Overlay those three sample trajectories with the ensemble mean:

```wl
ListLinePlot[Join[
    Transpose[{tAxis * 10^6, #}] & /@ Take[qtStrong["Trajectories"], 3],
    {Transpose[{tAxis * 10^6, qtStrong["EnsembleMean"]}]}],
   PlotStyle -> {{Thin, GrayLevel[0.7]}, {Thin, GrayLevel[0.6]},
     {Thin, GrayLevel[0.5]}, {Thick, Red}},
   PlotRange -> {{0, All}, {-1.05, 1.05}},
   FrameLabel -> {"t (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
   Frame -> True, Axes -> False,
   PlotLegends -> {"traj 1", "traj 2", "traj 3", "ensemble"}, ImageSize -> 360]
```

Each grey trace starts on the equator (the superposition state), is driven to $\pm 1$ within a measurement time of order $1/\Gamma_\text{CI}$, and then stays pinned, jittering under the measurement noise. The red ensemble mean is smooth: it follows the Lindblad evolution, the average that the individual collapses fluctuate around.

### Zero-crossings

The `"ZeroCrossings"` property records every sign change of $\langle\sigma_z\rangle(t)$ per trajectory, a diagnostic of how much the record moves through the equator.

```wl
zc = qtStrong["ZeroCrossings"];
{Length[zc], Max[Length /@ zc], Mean[N[Length /@ zc]]}
```

The counts are large, tens of crossings per trajectory, and they are not $T_1$ jumps: over this short readout window a 30 μs $T_1$ would produce a fraction of a jump on average. They are diffusive excursions of the continuous record, concentrated in the initial collapse, where the measurement noise $\sqrt{\Gamma_\text{CI}}\,(1 - z^2)$ is largest precisely because the state starts at $z = 0$. Counting genuine $T_1$ events instead means thresholding the pinned record, which is what the IQ-analysis pipeline does downstream.

## Weak-Measurement Diffusion

Lowering the readout amplitude lowers $|\beta|^2$ and so $\Gamma_m$. When $\Gamma_\text{CI}$ drops to the scale of a coherent Rabi rate, the trajectory no longer projects: it diffuses across the Bloch sphere under the joint action of unitary drive and stochastic back-action. This is the regime of quantum-feedback experiments.

Set up a weak readout, eight times smaller in amplitude, alongside a 1 MHz Rabi drive:

```wl
roWeak = Pulse["FlatTop", 2000, "Amplitude" -> 0.05]
```

```wl
drWeak = DispersiveReadout[sys, roWeak]
```

```wl
qtWeak = QuantumTrajectory[sys, drWeak, "NTrajectories" -> 100,
   "NSteps" -> 2000, "Seed" -> 42, "InitialState" -> "Superposition",
   "RabiFrequency" -> 2 Pi * 1*^6]
```

Check the new measurement rate:

```wl
qtWeak["GammaMeasurement"]
```

Because $\Gamma_m$ scales as the amplitude squared, the eightfold amplitude cut drops it by nearly two orders of magnitude, well below the coherent rotation rate. Each trajectory now shows continuous Rabi oscillation with stochastic phase diffusion on top.

```wl
ListLinePlot[Transpose[{qtWeak["TimeAxis"] * 10^6, #}] & /@
    Take[qtWeak["Trajectories"], 3],
   PlotStyle -> {{Thin, ColorData[97, 1]}, {Thin, ColorData[97, 2]},
     {Thin, ColorData[97, 3]}},
   PlotRange -> {{0, All}, {-1.05, 1.05}},
   FrameLabel -> {"t (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
   Frame -> True, Axes -> False, ImageSize -> 360]
```

The signature is smooth Rabi oscillation blurred by phase-diffusion noise, with no sharp jumps: the measurement is too weak to project but strong enough to add visible Wiener fluctuation.

## The Quantum Zeno Effect

Run the strong measurement alongside a coherent Rabi drive. The drive rotates the qubit at rate $\Omega$, while the measurement broadens the transverse decay to $\Gamma_2 = \gamma_2 + \Gamma_m/2$ and tends to pin the qubit at $\pm 1$. When $\Omega \ll \Gamma_2$ the measurement wins, and coherent rotation is replaced by a slow incoherent flip rate

$$\gamma_\text{jump} = \frac{\Omega^2}{2(\gamma_2 + \Gamma_m/2)}.$$

Each realization then looks like the strong-jump case, a slow Poissonian flip process in place of Rabi rotation. This is the continuous-measurement Zeno effect: $\gamma_\text{jump} \to 0$ as $\Gamma_m \to \infty$.

Take the weak case first (visible Rabi flopping):

```wl
qtRabiWeak = QuantumTrajectory[sys, drWeak, "NTrajectories" -> 100,
   "NSteps" -> 2000, "Seed" -> 42, "InitialState" -> "Ground",
   "RabiFrequency" -> 2 Pi * 2*^6]
```

Now the strongest available measurement at the same drive:

```wl
qtZeno = QuantumTrajectory[sys, drStrong, "NTrajectories" -> 100,
   "NSteps" -> 2000, "Seed" -> 42, "InitialState" -> "Ground",
   "RabiFrequency" -> 2 Pi * 2*^6]
```

Compare one realization from each side by side:

```wl
GraphicsRow[{
   ListLinePlot[Transpose[{qtRabiWeak["TimeAxis"] * 10^6, qtRabiWeak["Trajectories"][[1]]}],
     PlotRange -> {{0, All}, {-1.05, 1.05}},
     FrameLabel -> {"t (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
     Frame -> True, Axes -> False, PlotLabel -> "Weak: Rabi"],
   ListLinePlot[Transpose[{qtZeno["TimeAxis"] * 10^6, qtZeno["Trajectories"][[1]]}],
     PlotRange -> {{0, All}, {-1.05, 1.05}},
     FrameLabel -> {"t (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
     Frame -> True, Axes -> False, PlotLabel -> "Strong: Zeno"]},
   ImageSize -> 540]
```

On the left, continuous Rabi rotation with diffusive blurring. On the right, the stronger measurement disrupts the clean Rabi oscillation, breaking it into jumpy, measurement-perturbed excursions. This system sits near the crossover, its drive rate comparable to the measurement-broadened transverse rate $\Gamma_2$; pushing $\Gamma_m$ well past $\Omega$, through a stronger readout or a slower drive, is what freezes the qubit in place at the full Zeno limit.

## IQ-Readout Conditioning with IQTrajectory

[QuantumTrajectory]() tracks the qubit state alone. [IQTrajectory]() adds the homodyne IQ record, the voltage time series a detector produces on the same Wiener process that drives the qubit. The raw record and its running integral are only stored when `"TimeResolved" -> True` is requested.

```wl
iqt = IQTrajectory[sys, drStrong, "NShots" -> 500, "NSteps" -> 500,
   "Seed" -> 42, "Bases" -> {"z"}, "TimeResolved" -> True]
```

Plot the raw homodyne records, the photocurrent $J(t)$ for a handful of shots:

```wl
iqt["MeasurementRecordPlot", ImageSize -> 360]
```

Each trace is dominated by shot noise: a single record barely reveals the qubit state, which is why readout integrates over the window. Plot the integrated records $s(t) = \int_0^t \bar{J}(x)\, dx$:

```wl
iqt["IntegratedRecordPlot", ImageSize -> 360]
```

Integration is what separates the states: the running sums fan out into two groups, one per qubit state, and the gap between them grows with time. The endpoint of each integrated record is the demodulated $(I, Q)$ pair for that shot. Those pairs are what `"MeasurementData"` holds, in the format the IQAnalysis pipeline consumes:

```wl
data = iqt["MeasurementData"];
{Keys[data], Length[data["z"]["i"]], Length[data["z"]["q"]]}
```

One entry per basis, each an $(I, Q)$ list over the shots, ready for blob fitting, threshold finding, and fidelity estimation.

### Tomography via three bases

A single-axis `"z"` readout maps $\langle\sigma_z\rangle$ to a blob displacement. TransmonLab represents each measurement basis by the corresponding rotated preparation, so passing `"Bases" -> {"x", "y", "z"}` runs all three and returns one blob distribution per basis, the raw material for single-qubit state tomography:

```wl
iqt3 = IQTrajectory[sys, drStrong, "NShots" -> 2000, "NSteps" -> 500,
   "Seed" -> 42, "Bases" -> {"x", "y", "z"}]
```

```wl
Keys[iqt3["MeasurementData"]]
```

Each basis carries its own shot distribution. Feeding the whole association to IQAnalysis performs the self-calibrated linear inversion and maximum-likelihood reconstruction that return the inferred density matrix and its fidelity to the prepared state.

## Trajectory to Lindblad Equivalence

The ensemble average $E[\langle\sigma_z\rangle(t)]$ over infinitely many trajectories equals the Lindblad expectation value with the same decoherence rates, and the finite-ensemble error shrinks as $1/\sqrt{N_\text{traj}}$ by the central limit theorem. Verify it directly.

```wl
roEquiv = Pulse["FlatTop", 10000, "Amplitude" -> 0.02];
drEquiv = DispersiveReadout[sys, roEquiv];
qtFew = QuantumTrajectory[sys, drEquiv, "NTrajectories" -> 100,
    "NSteps" -> 1000, "Seed" -> 42, "InitialState" -> "Ground",
    "RabiFrequency" -> 2 Pi * 10^6];
qtFew["EnsembleMean"] // Dimensions
```

The 100-trajectory ensemble already traces a damped Rabi oscillation: $\sigma_z$ starts at $+1$ (ground), swings toward $-1$ each half period, and the envelope decays as relaxation and dephasing smear the coherent rotation. To say where the ensemble should sit, solve the Lindblad equation with the same drive. Build a flat-top drive on the qubit element:

```wl
qubitDrive = Pulse["FlatTop", 10000];
seq = PulseSequence[Drive[qubitDrive, "Qubit"]]
```

The measurement itself dephases the qubit at rate $\Gamma_m/2$, so fold that into the Lindblad $T_2$ before comparing:

```wl
T2eff = 1.0 / (1.0/sys["T2"] + qtFew["GammaD"]);
tp = TransmonPhysics[sys, seq, "Model" -> "QubitOnly",
   "InitialState" -> "Ground", "OmegaMax" -> 2 Pi * 10^6, "T2" -> T2eff]
```

The `"OmegaMax"` override matches the Lindblad Rabi rate to the trajectory's `"RabiFrequency"`, and `"T2" -> T2eff` absorbs the measurement-induced dephasing that a bare Lindblad solve would miss. Read the Z component at the end of the 10 μs window:

```wl
lindZ = First[tp["BlochTrajectories"]]["Z"];
lindZ[10*10^-6]
```

Now push the ensemble size up so its statistical noise falls below a percent:

```wl
qtMany = QuantumTrajectory[sys, drEquiv, "NTrajectories" -> 1000,
   "NSteps" -> 1000, "Seed" -> 42, "InitialState" -> "Ground",
   "RabiFrequency" -> 2 Pi * 10^6];
Last[qtMany["EnsembleMean"]]
```

The 1000-trajectory endpoint sits within the sampling noise of the Lindblad value: the stochastic average has reproduced the deterministic solution, measurement dephasing included. Overlay the two:

```wl
ListLinePlot[{Transpose[{qtMany["TimeAxis"] * 10^6, qtMany["EnsembleMean"]}],
   Transpose[{qtMany["TimeAxis"] * 10^6, lindZ /@ qtMany["TimeAxis"]}]},
   PlotStyle -> {Directive[Thick, ColorData[97, 1]],
     Directive[Thick, Dashed, ColorData[97, 3]]},
   PlotLegends -> Placed[{"trajectory ensemble (N=1000)", "Lindblad (T2eff)"}, Below],
   PlotRange -> {{0, All}, {-1.05, 1.05}},
   FrameLabel -> {"t (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
   Frame -> True, Axes -> False]
```

The solid ensemble and the dashed Lindblad curve lie on top of each other: the trajectory average reproduces the Lindblad evolution, the measurement-induced $\Gamma_m/2$ dephasing included.

A separate guarantee holds on every individual trajectory, not just the average: the Bloch radius stays at $r \le 1$. This follows from how the kernel integrates the dynamics. It advances the Bloch vector in Cartesian $\{x, y, z\}$ coordinates in Itô form, and the Bloch sphere is an invariant surface of that SDE (at $r = 1$ the radial drift is non-positive and the diffusion vanishes), so positivity is enforced by the geometry rather than by a post-hoc projection.

### Convergence with NTrajectories

Sweep $N_\text{traj}$ at fixed seed and watch the endpoint approach the Lindblad target:

```wl
AssociationMap[
   Function[n, Last[QuantumTrajectory[sys, drEquiv, "NTrajectories" -> n,
       "NSteps" -> 1000, "Seed" -> 42, "InitialState" -> "Ground",
       "RabiFrequency" -> 2 Pi * 10^6]["EnsembleMean"]]],
   {50, 100, 200, 500, 1000}]
```

The endpoints tighten toward the Lindblad value as $N_\text{traj}$ grows, with scatter across rows because each row averages a different number of the same seeded paths. The deviation follows the $1/\sqrt{N_\text{traj}}$ law on average, the central-limit rate for a Monte Carlo estimator.

## Continuous Feedback

When the IQ record drives a controller, for example $\pi/2$ pulses conditioned on the integrated signal crossing a threshold, the trajectory equation becomes the controlled SDE governing the pointer state. Continuous feedback in circuit QED was demonstrated by Vijay et al. (2012), and continuous single-trajectory measurement by Murch et al. (2013). Two protocol families dominate. Bayesian feedback estimates $\hat{\rho}(t)$ from the integrated record $s(t)$, a Kalman-like state estimator, then applies unitary corrections in real time: optimal, but it needs an FPGA running the estimator at the record's sampling rate. Markovian feedback drives proportional to the instantaneous photocurrent $J(t)$: simpler, with no state estimator, but sub-optimal for non-Markovian noise. The current [QuantumTrajectory]() and [IQTrajectory]() pair produces the open-loop records a controller would condition on; closing the loop amounts to wrapping the SDE step in a controller callback.

## References

[1] J. Gambetta, A. Blais, M. Boissonneault, A. A. Houck, D. I. Schuster, and S. M. Girvin. "Quantum trajectory approach to circuit QED: Quantum jumps and the Zeno effect." Phys. Rev. A 77, 012112 (2008). arXiv:0709.4264.

[2] M. Boissonneault, J. M. Gambetta, and A. Blais. "Dispersive regime of circuit QED: Photon-dependent qubit dephasing and relaxation rates." Phys. Rev. A 79, 013819 (2009). arXiv:0810.1336.

[3] P. Krantz, M. Kjaergaard, F. Yan, T. P. Orlando, S. Gustavsson, and W. D. Oliver. "A quantum engineer's guide to superconducting qubits." Appl. Phys. Rev. 6, 021318 (2019). arXiv:1904.06560.

[4] R. Vijay, C. Macklin, D. H. Slichter, S. J. Weber, K. W. Murch, R. Naik, A. N. Korotkov, and I. Siddiqi. "Stabilizing Rabi oscillations in a superconducting qubit by feedback." Nature 490, 77-80 (2012).

[5] K. W. Murch, S. J. Weber, C. Macklin, and I. Siddiqi. "Observing single quantum trajectories of a superconducting quantum bit." Nature 502, 211-214 (2013).
