---
Template: TechNote
Name: EndToEndCalibration
Title: End-to-End Transmon Calibration
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/EndToEndCalibration
Keywords: [calibration, TransmonPhysicsFit, Power Rabi, T1, T2, Ramsey, NMinimize, parameter fitting, qubit characterization, transmon]
RelatedGuides: [TransmonLab, PulseDesignAndSequences]
RelatedTutorials: [TransmonLabOverview, PulseDesignCookbook]
---

Power Rabi, T1, and T2 calibration in one workflow: fit drive amplitude, relaxation time, and dephasing time from simulated (or real) I/Q data, then feed the recovered parameters back into a TransmonSystem for downstream simulation.

## Introduction

[TransmonPhysicsFit]() wraps NMinimize around the [TransmonPhysics]() forward predictor, so it can extract physical parameters from measured I/Q data: a Power Rabi sweep yields the drive amplitude OmegaMax, a $T_1$ decay sweep yields the relaxation time, and a Ramsey sweep yields the dephasing time. This note walks each step and closes the loop by building a fresh TransmonSystem from the recovered values.

Every step follows the same short pattern: build the PulseSequence for the protocol, run the forward predictor on a ground-truth system to make synthetic hardware data, then call TransmonPhysicsFit with an initial guess and read back the recovered value. We synthesize the digitizer record with TransmonPhysics so the examples run without hardware, but the fitter accepts the same record from any source: an Association with keys `"I"`, `"Q"`, and `"SweepValues"`. In a real experiment you build that Association from the digitizer output and pass it as the first argument; everything else is identical.

Throughout, units are angular frequencies in rad/s, coherence times in seconds, and pulse and wait-sweep times in nanoseconds.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## Setup

Define the target system with the values we will pretend not to know. The fit will recover OmegaMax, $T_1$, and $T_2$; the default frequencies and coupling keep the readout in its standard dispersive regime.

```wl
trueSys = TransmonSystem["OmegaMax" -> 2 Pi * 25 * 10^6,
   "T1" -> 10 * 10^-6, "T2" -> 6 * 10^-6]
```

Record the true values to anchor the comparison at the end:

```wl
{trueSys["OmegaMax"], trueSys["T1"], trueSys["T2"]}
```

A reusable sequence template: a Gaussian drive on the qubit, a sync point, then a 200 ns readout on the resonator. Each calibration step overrides part of it.

```wl
gaussDrive = Pulse["Gaussian", 40, "Sigma" -> 10]
```

```wl
seqRabi = PulseSequence[{Drive[gaussDrive, "Qubit"],
   Sync["Qubit", "Resonator"], Readout["Resonator", 200]}]
```

## Power Rabi: fitting OmegaMax

A Power Rabi sweep varies the drive amplitude from zero to one and measures the projected population after a fixed pulse. The fitted OmegaMax is the peak Rabi angular frequency, the Rabi rate at unit drive amplitude.

Build the amplitude sweep and generate synthetic hardware data by running the forward predictor on the true system. The resulting Association mirrors a digitizer's report: I and Q lists with a parallel sweep axis.

```wl
ampSweep = Sweep["Amplitude", Range[0., 1., 0.05]]
```

```wl
truePhysRabi = TransmonPhysics[trueSys, seqRabi, ampSweep];
hwRabi = <|"I" -> truePhysRabi["PredictedIQ"]["I"],
   "Q" -> truePhysRabi["PredictedIQ"]["Q"],
   "SweepValues" -> Range[0., 1., 0.05]|>;
```

Hand the data to the fitter, naming the parameter to optimize and giving a deliberately off-target initial guess so the optimizer has work to do:

```wl
fitRabi = TransmonPhysicsFit[hwRabi, trueSys, seqRabi, ampSweep,
   "FitParameters" -> {"OmegaMax"},
   "InitialGuess" -> <|"OmegaMax" -> 2 Pi * 15 * 10^6|>]
```

The returned object carries the recovered OmegaMax. Read it out and compare to the truth:

```wl
fitRabi["BestFit"]
```

The residual is small because the predictor is the same model that generated the data:

```wl
fitRabi["RMSError"]
```

The fitted curve should sit on the synthetic data:

```wl
fitRabi["Plot"]
```

## T1 relaxation: fitting T1

$T_1$ is the spontaneous decay from $|1\rangle$ to $|0\rangle$. The protocol prepares the excited state with a $\pi$-pulse, waits a variable time $\tau$, then measures; the population decays as $e^{-\tau/T_1}$. Build the sequence with a full-amplitude Gaussian, a near-$\pi$-pulse whose exact rotation angle does not affect the fitted decay constant, and a variable Delay before readout:

```wl
seqT1 = PulseSequence[{Drive[gaussDrive, "Qubit"], Delay[1],
   Sync["Qubit", "Resonator"], Readout["Resonator", 200]}]
```

```wl
waitSweep = Sweep["Wait", Range[0, 50000, 5000]]
```

Generate the data and fit, with an initial guess that overshoots so the fitter has to pull it back:

```wl
truePhysT1 = TransmonPhysics[trueSys, seqT1, waitSweep];
hwT1 = <|"I" -> truePhysT1["PredictedIQ"]["I"],
   "Q" -> truePhysT1["PredictedIQ"]["Q"],
   "SweepValues" -> Range[0, 50000, 5000]|>;
```

```wl
fitT1 = TransmonPhysicsFit[hwT1, trueSys, seqT1, waitSweep,
   "FitParameters" -> {"T1"}, "InitialGuess" -> <|"T1" -> 15. * 10^-6|>]
```

```wl
{fitT1["BestFit"]["T1"], trueSys["T1"]}
```

The recovered and true $T_1$ agree to fit tolerance. The relation $T_2 \le 2 T_1$ is checked at system-construction time, where a warning fires if $T_2 > 2 T_1$, so with $T_1$ known the next step's $T_2$ gets a sanity check.

## Ramsey: fitting T2

A Ramsey experiment prepares $(|0\rangle + |1\rangle)/\sqrt{2}$ with a $\pi/2$ pulse, lets it free-evolve, and measures with a second $\pi/2$ pulse; the fringe envelope decays as $e^{-\tau/T_2}$. A FrameRotation sets the phase of the second pulse so the protocol appears as a real signal modulation.

```wl
halfDrive = Amplitude[0.5] @ gaussDrive
```

```wl
seqT2 = PulseSequence[{Drive[halfDrive, "Qubit"], Delay[1],
   FrameRotation["Qubit", Pi/2], Drive[halfDrive, "Qubit"],
   Sync["Qubit", "Resonator"], Readout["Resonator", 200]}]
```

```wl
waitSweepRamsey = Sweep["Wait", Range[0, 20000, 2000]]
```

```wl
truePhysT2 = TransmonPhysics[trueSys, seqT2, waitSweepRamsey];
hwT2 = <|"I" -> truePhysT2["PredictedIQ"]["I"],
   "Q" -> truePhysT2["PredictedIQ"]["Q"],
   "SweepValues" -> Range[0, 20000, 2000]|>;
```

When fitting $T_2$ it is safer to hold $T_1$ fixed at its recovered value: the two are coupled through $\Gamma_\varphi = 1/T_2 - 1/(2 T_1)$, and a joint two-parameter fit on Ramsey data alone is poorly conditioned. A second subtlety: with a finite-width $\pi/2$ pulse rather than an instantaneous rotation, the early-time samples carry drive-interference structure independent of $T_2$, so the local optimizer sees a multi-modal cost surface and the recovered $T_2$ can land some ten to twenty percent off. For production work, calibrate the $\pi/2$ amplitude so the early samples are flat, extend the wait sweep so the late-time pure-decay region dominates, or switch to a global optimizer with `Method -> "DifferentialEvolution"`.

```wl
fitT2 = TransmonPhysicsFit[hwT2, trueSys, seqT2, waitSweepRamsey,
   "FitParameters" -> {"T2"},
   "FixedParameters" -> <|"T1" -> fitT1["BestFit"]["T1"]|>,
   "InitialGuess" -> <|"T2" -> 9. * 10^-6|>]
```

```wl
{fitT2["BestFit"]["T2"], trueSys["T2"]}
```

## Closing the Loop

The three fitted parameters build a fresh TransmonSystem carrying the recovered values. This is the system the rest of the pipeline should use; nothing downstream needs to know whether the values came from synthetic data or a real chip.

```wl
calibratedSys = TransmonSystem["OmegaMax" -> fitRabi["BestFit"]["OmegaMax"],
   "T1" -> fitT1["BestFit"]["T1"], "T2" -> fitT2["BestFit"]["T2"]]
```

```wl
{calibratedSys["OmegaMax"], calibratedSys["T1"], calibratedSys["T2"]}
```

A consistency check: rerun Power Rabi on the calibrated system and confirm the prediction lands on the original hardware data. Drift here would signal a model mismatch, usually a wrong fixed parameter (Coupling or EpsilonMax), not a failed fit.

```wl
checkRabi = TransmonPhysics[calibratedSys, seqRabi, ampSweep]["Magnitude"];
hwMag = Sqrt[hwRabi["I"]^2 + hwRabi["Q"]^2];
ListLinePlot[{Transpose[{Range[0., 1., 0.05], hwMag}],
   Transpose[{Range[0., 1., 0.05], checkRabi}]},
   PlotLegends -> {"Hardware", "Calibrated prediction"},
   Frame -> True, PlotMarkers -> {Automatic, None},
   FrameLabel -> {"Amplitude", "|I, Q|"}]
```

The calibrated prediction overlays the hardware trace across the sweep, so the recovered parameters reproduce the data they were fit from. With the calibrated system in hand, downstream simulation reflects the actual chip: <code>[DispersiveReadout]()[*calibratedSys*, *readoutPulse*]</code> predicts the pointer-state geometry, <code>[IQTrajectory]()[*calibratedSys*, *dr*]</code> generates single-shot I/Q traces for tomography, and <code>[ReadoutInference]()[*iqResult*, *calibratedSys*]</code> infers the measurement efficiency. Calibrate, build a new system, simulate: that loop is the central operation of a cQED experiment, and TransmonPhysicsFit makes each step a single call.

## References

[1] Krantz, P., et al. "A quantum engineer's guide to superconducting qubits." Applied Physics Reviews 6, 021318 (2019). arXiv:1904.06560.

[2] Bishop, L. S. "Circuit quantum electrodynamics." PhD thesis, Yale University, 2010. arXiv:1007.3520.

[3] Rasmussen, S. E., et al. "Superconducting circuit companion." PRX Quantum 2, 040204 (2021). arXiv:2103.01225.
