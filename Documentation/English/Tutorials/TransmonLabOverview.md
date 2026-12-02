---
Template: TechNote
Name: TransmonLabOverview
Title: TransmonLab Overview
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/TransmonLabOverview
Keywords: [transmon, circuit QED, overview, tutorial, dispersive readout, Rabi, DRAG, T1, Ramsey, Purcell, noise spectroscopy, quantum trajectory, quantum Zeno]
RelatedGuides: [TransmonLab]
RelatedTutorials: [DispersiveReadoutInPractice, PulseDesignCookbook, EndToEndCalibration, NoiseAndFilterFunctions, QuantumTrajectoriesGuide]
---

A pure Wolfram Language toolkit for transmon circuit-QED simulation.

## Introduction

TransmonLab simulates a single transmon qubit coupled to a readout resonator in the dispersive regime. You supply the numbers that define a real chip, qubit frequency, anharmonicity, coupling, coherence times, and the pulse sequences you would program on control hardware. TransmonLab builds the corresponding equations of motion, solves them, and returns every observable as a first-class Wolfram Language object.

The narrative is computation-first: each idea is stated, then immediately demonstrated by code whose output you can read and modify. This overview walks the full arc once, from defining a system to watching individual quantum trajectories.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## System Definition

A transmon is a weakly anharmonic oscillator. Its Hamiltonian is $H = 4 E_C (\hat{n} - n_g)^2 - E_J \cos\hat{\varphi}$, where $E_C$ is the charging energy, $E_J$ the Josephson energy, and $\hat{n}$, $\hat{\varphi}$ the charge and phase. In the transmon regime $E_J / E_C \gg 1$, the low levels are nearly harmonic: the qubit frequency is $\omega_{01} \simeq \sqrt{8 E_J E_C} - E_C$ and the anharmonicity is $\alpha \simeq -E_C$.

The negative anharmonicity is what makes the transmon a usable qubit: the $|1\rangle \to |2\rangle$ transition sits below $|0\rangle \to |1\rangle$, so a drive resonant with the qubit is off-resonant from the next transition.

[TransmonSystem]() accepts either direct frequencies or the fundamental $E_J$ and $E_C$ energies. Given $E_J$ and $E_C$ it finds $\omega_{01}$ and $\alpha$ by exact charge-basis diagonalization, then derives every downstream quantity of the coupled qubit-resonator system: the dispersive shift $\chi$, the critical photon number $n_\text{crit}$, the Purcell rate, and the self-Kerr nonlinearity.

### Defining a Transmon from EJ and EC

Define a transmon from $E_J$ and $E_C$, together with its resonator, coupling, linewidth, coherence times, and drive strengths:

```wl
sys = TransmonSystem["EJ" -> 15 10^9, "EC" -> 250 10^6,
  "ResonatorFrequency" -> 6.50 10^9, "Coupling" -> 120 10^6,
  "CavityLinewidth" -> 2 10^6, "T1" -> 80 10^-6, "T2" -> 50 10^-6,
  "OmegaMax" -> 2 Pi 80 10^6, "EpsilonMax" -> 2 Pi 5 10^6]
```

The returned object gathers the chip parameters together with the quantities derived from them: the dispersive shift, anharmonicity, cavity linewidth, coherence times, critical photon number, detuning, and Purcell rate. Every one of those derived numbers came from the inputs above.

Read any derived quantity as a property. Collect the ones that govern dispersive readout into a table:

```wl
KeyTake[sys["Parameters"],
   {"QubitFrequency", "Anharmonicity", "Detuning", "Chi",
    "CriticalPhotonNumber", "PurcellRate", "SelfKerr"}] // Dataset
```

The qubit frequency and anharmonicity here were not supplied: they were computed from $E_J$ and $E_C$. The detuning $\Delta = \omega_q - \omega_r$ then sets the sign and size of the dispersive shift $\chi = g^2 \alpha / [\Delta(\Delta + \alpha)]$, the qubit-state-dependent cavity pull that makes readout possible and that every later section builds on.

## Pulse Design and Sequences

Control is a sequence of shaped microwave pulses that rotate the qubit and probe the resonator, laid out in time. [Pulse]() sets a waveform's shape and duration, [PulseSequence]() orders the operations ([Drive](), [Readout](), [Sync](), [Delay]()) across the hardware lanes, [Sweep]() varies one parameter across a run, and [TransmonPhysics]() solves the resulting dynamics.

### Power Rabi Oscillations

A resonant microwave pulse rotates the qubit on the Bloch sphere. The rotation angle grows with the pulse area, $\theta = \Omega_\text{max}\, a \int \varepsilon(t)\, dt$, where $\varepsilon(t)$ is the normalized envelope and $a$ the amplitude. Starting from the ground state, the excited-state population follows $P(|1\rangle) = \sin^2(\theta / 2)$. Sweeping the amplitude therefore traces out Rabi oscillations, and the first population maximum marks the $\pi$-pulse.

Define a Gaussian envelope of duration 40 ns with $\sigma = 10$ ns:

```wl
gaussPulse = Pulse["Gaussian", 40, "Sigma" -> 10]
```

Assemble the experiment: play the Gaussian on the qubit drive line, align the qubit and resonator timelines, then apply a 200 ns readout tone to the resonator:

```wl
seq = PulseSequence[Drive[gaussPulse, "Qubit"],
  Sync["Qubit", "Resonator"], Readout["Resonator", 200]]
```

Sweep the drive amplitude from 0 to 1:

```wl
ampSweep = Sweep["Amplitude", Range[0, 1, 0.01]]
```

Solve. At each amplitude, the two-level `"QubitOnly"` model integrates the Bloch equations under the scaled drive, including $T_1$ and $T_2$ decoherence, and records the qubit state at readout time:

```wl
result = TransmonPhysics[sys, seq, ampSweep, "Model" -> "QubitOnly"]
```

Plot the populations of $|0\rangle$ and $|1\rangle$ against amplitude:

```wl
result["Plot", PlotMarkers -> None]
```

The excited-state population oscillates between 0 and 1 as the amplitude grows, each full period being one $2\pi$ rotation. The first crossing to full inversion is the $\pi$-pulse; beyond it the qubit is being over-rotated. This is exactly the power-Rabi calibration an experimenter runs to fix a gate amplitude.

Find the sweep point of maximum $|1\rangle$ population:

```wl
piIdx = First @ Ordering[result["Populations"]["1"], -1]
```

Read back the amplitude at that point. This is the $\pi$-pulse amplitude, the drive that produces a full $|0\rangle \to |1\rangle$ inversion:

```wl
piAmp = result["SweepValues"][[piIdx]]
```

### DRAG Pulses and Leakage

The transmon's third level $|2\rangle$ sits at $\omega_q + \alpha$ above $|1\rangle$. A fast pulse is spectrally broad, so it has weight near the $|1\rangle \to |2\rangle$ transition and drives population out of the computational subspace. DRAG (Derivative Removal by Adiabatic Gate) adds a quadrature envelope proportional to the time-derivative of the main envelope, $\varepsilon_Q(t) = \beta\, \dot\varepsilon(t)$, designed to cancel that transition to first order. The knob $\beta$ (`"DRAGBeta"`) sets the correction strength.

Define a plain 40 ns Gaussian as the baseline, an in-phase pulse with no correction:

```wl
gaussPulse40 = Pulse["Gaussian", 40, "Sigma" -> 10]
```

Define a DRAG pulse with the same Gaussian in phase and the derivative correction in quadrature:

```wl
dragPulse = Pulse["DRAG", 40, "Sigma" -> 10, "DRAGBeta" -> 0.3]
```

Run the amplitude sweep for the plain Gaussian in the two-level model:

```wl
resGauss = TransmonPhysics[sys,
  PulseSequence[Drive[gaussPulse40, "Qubit"],
    Sync["Qubit", "Resonator"], Readout["Resonator", 200]],
  ampSweep, "Model" -> "QubitOnly"]
```

Run the same sweep for the DRAG pulse. The `"QubitOnly"` solver does feed the quadrature envelope into the Bloch equations, where it drives a $\sigma_y$ rotation alongside the $\sigma_x$ rotation from the in-phase envelope:

```wl
resDRAG = TransmonPhysics[sys,
  PulseSequence[Drive[dragPulse, "Qubit"], Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]], ampSweep, "Model" -> "QubitOnly"]
```

Overlay the two Rabi curves:

```wl
ListLinePlot[{Transpose[{ampSweep["Values"], resGauss["Populations"]["1"]}],
  Transpose[{ampSweep["Values"], resDRAG["Populations"]["1"]}]},
 PlotLegends -> {"Gaussian", "DRAG (\[Beta] = 0.3)"},
 PlotLabel -> "Power Rabi: Gaussian vs DRAG", Frame -> True,
 PlotStyle -> {Automatic, Dashed}]
```

The two curves nearly coincide, with only a slight shift from the quadrature drive. That is the point: a two-level model has no $|2\rangle$ to leak into, so leakage is invisible to it by construction. To see the leakage at all, we have to add the level it hides in.

The three-level solve carries the cavity as well as the extra transmon level, so it is much heavier than the Bloch model. Sample the amplitude on a coarser grid:

```wl
leakSweep = Sweep["Amplitude", Range[0, 1, 0.05]]
```

Rerun the Gaussian sweep in the three-level `"Duffing"` model, which keeps $|0\rangle$, $|1\rangle$, and $|2\rangle$:

```wl
resGauss3 = TransmonPhysics[sys,
  PulseSequence[Drive[gaussPulse40, "Qubit"],
    Sync["Qubit", "Resonator"], Readout["Resonator", 200]], leakSweep,
  "Model" -> "Duffing", "NLevels" -> 3]
```

Rerun the DRAG sweep in the same three-level model:

```wl
resDRAG3 = TransmonPhysics[sys,
  PulseSequence[Drive[dragPulse, "Qubit"], Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]], leakSweep, "Model" -> "Duffing",
  "NLevels" -> 3]
```

Collect the $|2\rangle$ population of each run, which is the leakage:

```wl
amps = leakSweep["Values"];
leakGauss = resGauss3["Populations"]["2"];
leakDRAG = resDRAG3["Populations"]["2"];
```

Plot the leakage against amplitude for both pulses:

```wl
ListLinePlot[{Transpose[{amps, leakGauss}], Transpose[{amps, leakDRAG}]},
 PlotLegends -> {"Gaussian", "DRAG (\[Beta] = 0.3)"},
 PlotLabel -> "Leakage into |2\[RightAngleBracket]",
 FrameLabel -> {"Drive amplitude (a.u.)", "P(|2\[RightAngleBracket])"},
 Frame -> True, GridLines -> Automatic]
```

Both curves rise as the drive strengthens: the three-level model tracks the population spilling into $|2\rangle$, which the two-level model reported as zero by construction. The two pulses stay close here, because for a 40 ns pulse and an anharmonicity this large the leakage is small to begin with and the first-order correction has little to cancel. This sweep also compares the pulses at equal drive amplitude, which is not quite the right question: raising the correction slightly changes the rotation angle, so a fair comparison holds the $\pi$ rotation fixed and varies the amplitude to reach it.

To make DRAG's payoff visible, drop to a fast 8 ns pulse and compare the two envelopes at equal rotation. The leakage-optimal coefficient scales with the anharmonicity as $\beta^\star = \lambda/(2\pi|\alpha|)$ with $\lambda = 1$; for $\alpha = -2\pi \times 200$ MHz that is $\beta^\star \approx 0.8$. A fast pulse needs a strong drive, so give the system a larger peak Rabi rate to keep the $\pi$-pulse below the DAC ceiling:

```wl
fastSys = TransmonSystem["QubitFrequency" -> 5.0 10^9,
  "ResonatorFrequency" -> 6.5 10^9, "Anharmonicity" -> -200 10^6,
  "Coupling" -> 1 10^6, "T1" -> 80 10^-6, "T2" -> 50 10^-6,
  "OmegaMax" -> 2 Pi 200 10^6, "EpsilonMax" -> 0]
```

Build the plain Gaussian and its DRAG counterpart at $\beta = 0.8$, and sweep amplitude finely enough to bracket each pulse's own $\pi$-amplitude:

```wl
fastGauss = PulseSequence[Drive[Pulse["Gaussian", 8, "Sigma" -> 2], "Qubit"],
   Sync["Qubit", "Resonator"], Readout["Resonator", 20]];
fastDRAG = PulseSequence[Drive[Pulse["DRAG", 8, "Sigma" -> 2, "DRAGBeta" -> 0.8], "Qubit"],
   Sync["Qubit", "Resonator"], Readout["Resonator", 20]];
calSweep = Sweep["Amplitude", Range[0.2, 0.9, 0.02]];
```

```wl
rG = TransmonPhysics[fastSys, fastGauss, calSweep, "Model" -> "Duffing", "NLevels" -> 3];
rD = TransmonPhysics[fastSys, fastDRAG, calSweep, "Model" -> "Duffing", "NLevels" -> 3];
```

The $\pi$-pulse is the amplitude that maximizes the $|1\rangle$ population. Read the $|2\rangle$ leakage there for each pulse:

```wl
piG = First @ Ordering[rG["Populations"]["1"], -1];
piD = First @ Ordering[rD["Populations"]["1"], -1];
{rG["Populations"]["2"][[piG]], rD["Populations"]["2"][[piD]]}
```
<!-- => {0.013305633469821923`, 0.006319417410222611`} -->

At its own $\pi$-amplitude the plain Gaussian leaves a percent-level population in $|2\rangle$; the DRAG pulse cuts that roughly in half, while reaching a slightly cleaner inversion. That is the effect DRAG is built for. It shows up only once the pulse is fast enough to carry real spectral weight at the $|1\rangle \to |2\rangle$ transition, and only when the comparison holds the rotation angle fixed instead of the drive amplitude. This is a first-order, single-quadrature correction, so it buys a factor of a few here rather than the orders of magnitude a fully optimized pulse with a matched frequency detuning can reach.

## Dispersive Readout

In the dispersive regime the cavity frequency shifts by $\pm\chi$ depending on the qubit state. Probing the cavity at its bare frequency then produces two distinct coherent states, the pointer states, whose separation carries the qubit information without the drive ever exciting the qubit. [DispersiveReadout]() solves the cavity ring-up equations of motion and returns the time-dependent pointer amplitudes $\alpha_0(t)$ and $\alpha_1(t)$, their IQ decomposition, the intracavity photon number, and the pointer separation.

### Pointer States and IQ Trajectories

With the qubit projected onto an energy eigenstate, each computational state drives a damped cavity oscillator whose detuning is shifted by $\pm\chi$. The amplitudes obey $\dot\alpha_k(t) = -(\kappa/2 \pm i\chi)\, \alpha_k(t) - i\, \varepsilon_\text{max}\, \varepsilon(t)/2$, so the two states fill the same cavity but settle at different phases in the IQ plane. Their separation there is the measurement signal.

Define a transmon whose detuning keeps it comfortably dispersive:

```wl
sys = TransmonSystem["QubitFrequency" -> 5.10 10^9,
  "ResonatorFrequency" -> 6.50 10^9, "Anharmonicity" -> -220 10^6,
  "Coupling" -> 40 10^6, "CavityLinewidth" -> 2 10^6,
  "T1" -> 80 10^-6, "T2" -> 50 10^-6, "EpsilonMax" -> 2 Pi 5 10^6]
```

Define a 1 μs flat-top readout pulse with a 20 ns rise:

```wl
readoutPulse = Pulse["FlatTop", 1000, "RiseTime" -> 20]
```

Solve the cavity ring-up to obtain the time-dependent pointer states:

```wl
dr = DispersiveReadout[sys, readoutPulse]
```

Read the steady-state separation between the $|0\rangle$ and $|1\rangle$ pointer states:

```wl
dr["SNR"]
```

This number is the distance $|\alpha_0 - \alpha_1|$ between the two settled pointer states in the IQ plane, in units of $\sqrt{\text{photons}}$. It is the per-photon measurement strength: the farther apart the pointers, the fewer photons a shot needs to tell the states apart. It grows with $\chi/\kappa$, the ratio of the state-dependent pull to the cavity linewidth.

Sample the two complex amplitudes across the readout window:

```wl
tRead = dr["ReadoutDuration"];
tVals = Table[t, {t, 0, tRead, tRead/500}];
alpha0Vals = dr["Alpha0"] /@ tVals;
alpha1Vals = dr["Alpha1"] /@ tVals;
```

Trace the two amplitudes in the IQ plane:

```wl
ListLinePlot[{Transpose[{Re[alpha0Vals], Im[alpha0Vals]}],
   Transpose[{Re[alpha1Vals], Im[alpha1Vals]}]},
  PlotLegends -> {"|0\[RightAngleBracket]", "|1\[RightAngleBracket]"},
  Frame -> True, FrameLabel -> {"Re[\[Alpha]]", "Im[\[Alpha]]"},
  PlotLabel -> "Pointer States in Phase Space", AspectRatio -> 1,
  GridLines -> Automatic]
```

Both trajectories start at the origin, when the cavity is empty, and spiral outward as it fills, ending at two separated steady-state points. The angle between those endpoints is set by $\chi$: the state-dependent detuning rotates one pointer clockwise and the other counterclockwise, and the gap between them is the signal a homodyne detector integrates.

### Readout Fidelity vs Duration

There is a tension in how long to measure. A longer readout integrates more signal photons and separates the pointer states better, but $T_1$ decay during the readout returns excited qubits to the ground state and corrupts the assignment. The combined fidelity is $F = (1 - \epsilon_\text{sep})\,(1 + e^{-\tau_\text{ro}/T_1})/2$, where the separation error $\epsilon_\text{sep} = \tfrac{1}{2}\operatorname{erfc}(\text{SNR}_\text{int}/2)$ falls with the time-integrated signal $\text{SNR}_\text{int}^2 = \kappa \int |\alpha_0(t) - \alpha_1(t)|^2\, dt$.

Pull the two rates that enter the formula:

```wl
t1 = sys["T1"];
kappa = 2 Pi sys["CavityLinewidth"];
```

Sweep the readout duration from just above the cavity ring-up time toward several microseconds:

```wl
tValues = Range[200, 5000, 100] * 10^-9;
```

For each duration, solve the readout, integrate the squared pointer separation into a discrimination error, and fold in the $T_1$ decay factor:

```wl
fidVsTime = Table[
   Module[{drT, sepFun, snrInt, epsSep},
     drT = DispersiveReadout[sys,
       Pulse["FlatTop", Round[tR 10^9], "RiseTime" -> 20]];
     sepFun = drT["Separation"];
     snrInt = Sqrt[kappa NIntegrate[sepFun[t]^2, {t, 0, tR}, MaxRecursion -> 12]];
     epsSep = 0.5 Erfc[snrInt/2];
     (1 - epsSep) (1 + Exp[-tR/t1])/2],
   {tR, tValues}];
```

Locate the duration that maximizes the fidelity:

```wl
optIdx = First @ Ordering[fidVsTime, -1];
```

Plot fidelity against readout duration, marking the optimum:

```wl
ListLinePlot[Transpose[{tValues 10^6, 100 fidVsTime}], Frame -> True,
 FrameLabel -> {"Readout duration (\[Mu]s)", "Fidelity (%)"},
 PlotLabel -> "Readout Fidelity vs Duration",
 PlotRange -> {All, {90, 100}}, GridLines -> Automatic,
 Epilog -> {Red, PointSize[0.02],
   Point[{tValues[[optIdx]] 10^6, 100 fidVsTime[[optIdx]]}]}]
```

The curve rises steeply as the pointer states pull apart, reaches a broad maximum where added signal no longer outweighs the accumulating $T_1$ error, then declines as decay takes over at long durations. The red marker sits at that optimum. The peak is broad, so the exact choice of readout time is forgiving: this is the tradeoff every readout calibration navigates.

## Qubit Characterization

The standard coherence measurements share one machinery: a state-preparation pulse, a swept wait time, and a fit at the end. This section runs the two simplest, $T_1$ relaxation and Ramsey interferometry; Hahn echo and its multi-pulse relatives return in the noise section, where their filtering of the noise spectrum is the whole point.

### T1 Energy Relaxation

After a $\pi$-pulse leaves the qubit in $|1\rangle$, the excited-state population decays exponentially, $P(\tau) = A\, e^{-\tau/T_1} + c$. Sweeping the wait time before readout and fitting the exponential recovers $T_1$.

Define the transmon for the experiment:

```wl
sys = TransmonSystem["EJ" -> 15 10^9, "EC" -> 250 10^6,
  "ResonatorFrequency" -> 6.50 10^9, "Coupling" -> 120 10^6,
  "CavityLinewidth" -> 2 10^6, "T1" -> 80 10^-6, "T2" -> 50 10^-6,
  "OmegaMax" -> 2 Pi 80 10^6, "EpsilonMax" -> 2 Pi 5 10^6]
```

Use one Gaussian both to calibrate the $\pi$-pulse and as the $\pi$-pulse itself:

```wl
gaussPulse = Pulse["Gaussian", 40, "Sigma" -> 10]
```

Calibrate the $\pi$-pulse amplitude with a coarse Rabi sweep:

```wl
rabiResult = TransmonPhysics[sys,
  PulseSequence[Drive[gaussPulse, "Qubit"], Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]],
  Sweep["Amplitude", Range[0, 1, 0.05]], "Model" -> "QubitOnly"]
```

Take the amplitude that maximizes the excited-state population:

```wl
piAmp = rabiResult["SweepValues"][[
   First @ Ordering[rabiResult["Populations"]["1"], -1]]]
```

Build the $T_1$ sequence: $\pi$-pulse, then a variable wait, then readout. The [Delay]() duration is the placeholder that the wait sweep overwrites:

```wl
t1Seq = PulseSequence[Drive[Amplitude[piAmp] @ gaussPulse, "Qubit"],
  Delay[100], Readout["Resonator", 200]]
```

Sweep the wait time out to several hundred microseconds, with the amplitude-sweep accelerator turned off (`"ChebyshevNodes" -> None`) so it does not rescale the drive on a wait sweep:

```wl
waitSweep = Sweep["Wait", Range[100, 400000, 2000]]
```

```wl
t1Result = TransmonPhysics[sys, t1Seq, waitSweep,
  "Model" -> "QubitOnly", "ChebyshevNodes" -> None]
```

Pack the wait times (in μs) with the excited-state population:

```wl
t1Data = Transpose[{t1Result["SweepValues"]/1000.,
    t1Result["Populations"]["1"]}];
```

Fit the exponential:

```wl
t1Fit = NonlinearModelFit[t1Data, A Exp[-t/\[Tau]] + c,
   {{A, 1}, {\[Tau], 80}, {c, 0}}, t];
```

Read the fitted parameters, where $\tau$ is the extracted $T_1$:

```wl
t1Fit["BestFitParameters"]
```

The fitted decay constant recovers the $T_1$ that was programmed into the system: the simulation returns what you put in, which is the consistency check any characterization pipeline relies on.

Overlay the data and the fit:

```wl
Show[ListPlot[t1Data, PlotStyle -> Blue, PlotMarkers -> {Automatic, 4}],
 Plot[t1Fit[t], {t, 0, 400}, PlotStyle -> Red, PlotPoints -> 200],
 Frame -> True, FrameLabel -> {"Wait (\[Mu]s)", "P(|1\[RightAngleBracket])"},
 PlotLabel -> "T1 Relaxation", GridLines -> Automatic]
```

The points fall on a clean exponential and the red fit passes through them. The decay envelope is the qubit forgetting its excitation to the environment at rate $1/T_1$, the simplest and most fundamental coherence measurement.

### Ramsey Interferometry (T2*)

Two $\pi/2$ pulses separated by a free-evolution interval $\tau$ form a Ramsey interferometer. If the drive is detuned from the qubit by $\Delta$, the two half-rotations interfere and the population oscillates as $P(\tau) = \tfrac{1}{2}[1 - \cos(\Delta \tau)\, e^{-\tau/T_2}]$. The fringe frequency reads out the detuning; the decay envelope reads out the transverse coherence time, which in the lab is the Ramsey $T_2^*$.

Define the transmon:

```wl
sys = TransmonSystem["EJ" -> 15 10^9, "EC" -> 250 10^6,
  "ResonatorFrequency" -> 6.50 10^9, "Coupling" -> 120 10^6,
  "CavityLinewidth" -> 2 10^6, "T1" -> 80 10^-6, "T2" -> 50 10^-6,
  "OmegaMax" -> 2 Pi 80 10^6, "EpsilonMax" -> 2 Pi 5 10^6]
```

Calibrate the $\pi$-pulse amplitude with the same coarse Rabi sweep:

```wl
gaussPulse = Pulse["Gaussian", 40, "Sigma" -> 10]
```

```wl
rabiResult = TransmonPhysics[sys,
  PulseSequence[Drive[gaussPulse, "Qubit"], Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]],
  Sweep["Amplitude", Range[0, 1, 0.05]], "Model" -> "QubitOnly"]
```

```wl
piAmp = rabiResult["SweepValues"][[
   First @ Ordering[rabiResult["Populations"]["1"], -1]]]
```

Build the Ramsey sequence, two $\pi/2$ pulses (half the $\pi$-amplitude) around a variable wait:

```wl
ramseySeq = PulseSequence[
  Drive[Amplitude[piAmp/2] @ gaussPulse, "Qubit"], Delay[100],
  Drive[Amplitude[piAmp/2] @ gaussPulse, "Qubit"],
  Sync["Qubit", "Resonator"], Readout["Resonator", 200]]
```

Sweep the free-evolution time:

```wl
waitSweep = Sweep["Wait", Range[20, 60000, 300]]
```

Solve with a 1 MHz drive-qubit detuning so the fringes are explicit:

```wl
ramseyResult = TransmonPhysics[sys, ramseySeq, waitSweep,
  "Model" -> "QubitOnly", "DetuningQubit" -> 2 Pi 1 10^6,
  "ChebyshevNodes" -> None]
```

Plot the population against the free-evolution time:

```wl
ramseyResult["Plot", AspectRatio -> 1/3, PlotMarkers -> None, ImageSize -> 500]
```

The population oscillates as a decaying cosine. The oscillation period is set by the detuning, so a Ramsey fringe measurement is how the drive frequency is trimmed onto the qubit. The envelope decays on the transverse coherence time, so the same trace, fit for its decay, delivers $T_2^*$.

## Decoherence and Noise

What limits the qubit? TransmonLab connects microscopic noise sources to the macroscopic decoherence rates they cause, through Fermi's golden rule for relaxation and filter-function theory for dephasing.

### The Purcell Effect

Coupling to the readout cavity is a two-way street: the same coupling that lets the cavity measure the qubit also lets the qubit decay through the cavity's photon-loss port. This Purcell channel has rate $\Gamma_\kappa = (g/\Delta)^2 \kappa$, so the Purcell-limited lifetime $T_{1,\text{Purcell}} = 1/\Gamma_\kappa$ collapses as the qubit is tuned toward the cavity and the detuning $\Delta$ shrinks.

Sweep the qubit frequency from well below the cavity up to just under it:

```wl
fqValues = Range[4.0, 6.36, 0.02] * 10^9;
```

At each frequency, build a fresh system and read off its Purcell-limited $T_1$ in μs:

```wl
purcellData = Table[
   Module[{s},
     s = TransmonSystem["QubitFrequency" -> fq,
       "ResonatorFrequency" -> 6.5 10^9, "Anharmonicity" -> -220 10^6,
       "Coupling" -> 120 10^6, "CavityLinewidth" -> 2 10^6,
       "T1" -> 80 10^-6, "T2" -> 50 10^-6, "OmegaMax" -> 2 Pi 30 10^6];
     {fq/10^9, 1/(2 Pi s["PurcellRate"]) 10^6}],
   {fq, fqValues}];
```

Plot the Purcell-limited $T_1$ on a logarithmic axis, marking the cavity:

```wl
ListLogPlot[purcellData, Joined -> True, Frame -> True,
 FrameLabel -> {"\[Omega]q / 2\[Pi] (GHz)", "T1,Purcell (\[Mu]s)"},
 PlotLabel -> "Purcell-Limited T1 vs Qubit Frequency",
 PlotRange -> {{Automatic, 7}, Automatic}, GridLines -> Automatic,
 Epilog -> {Dashed, Red, Line[{{6.5, Log10[10^-2]}, {6.5, Log10[10^3]}}],
   Text[Style["\[Omega]r (cavity)", Red, 11], {7, Log10[10]}, {1, 0}]}]
```

The Purcell lifetime falls by orders of magnitude as the qubit frequency approaches the cavity, plunging toward the red line where the detuning vanishes. This is the design tension behind every readout: strong coupling gives fast, high-fidelity measurement but opens a fast decay channel, which is why real devices add a Purcell filter to block the qubit frequency while passing the cavity.

### Noise Spectroscopy

Pure dephasing comes from low-frequency noise on the qubit frequency, here $1/f$ flux noise. Its effect on a given protocol is the overlap of the noise spectrum with that protocol's filter function, $\chi(\tau) = \dfrac{\tau^2}{4\pi}\,(2\pi\, \partial\omega_q/\partial\Phi)^2 \displaystyle\int_0^\infty S_\Phi(\omega)\, g(\omega, \tau)\, d\omega$, and the coherence envelope is $C(\tau) = e^{-\chi(\tau)/2}$.

Each dynamical-decoupling protocol carries a different filter $g(\omega, \tau)$: Ramsey passes low frequencies, Hahn echo is a band-pass peaked near $1/\tau$ that rejects the slowest noise, and CPMG-$N$ is a sharper band-pass peaked near $N/(2\tau)$. Because the protocols weight the noise differently, comparing the coherence times they yield is itself a spectroscopy of the noise. This is the meaning of $\chi(\tau)$ here: it is the decoherence exponent, distinct from the dispersive shift of the same name.

Bias a flux-tunable transmon a quarter of the way toward the next sweet spot, where its frequency is sensitive to flux and dephasing is visible:

```wl
sys = TransmonSystem["EJ" -> 20 10^9, "EC" -> 230 10^6,
  "EJMax" -> 20 10^9, "JunctionAsymmetry" -> 0.05, "FluxBias" -> 0.15,
  "ResonatorFrequency" -> 7 10^9, "Coupling" -> 100 10^6,
  "CavityLinewidth" -> 1 10^6, "T1" -> 60 10^-6, "T2" -> 40 10^-6,
  "OmegaMax" -> 2 Pi 30 10^6]
```

Read the flux sensitivity $\partial\omega_q/\partial\Phi$ at this operating point:

```wl
fluxSens = sys["FluxSensitivity"]
```

This is how many hertz the qubit frequency moves per flux quantum of bias. It is nonzero here precisely because we sit off the sweet spot; at the sweet spot it vanishes to first order and flux dephasing is suppressed.

Model the flux noise as a $1/f$ spectrum at a typical shielded-transmon amplitude:

```wl
fluxNoise = NoisePSD["1/f", 1 10^-6]
```

Build the four protocols' filter functions:

```wl
ffRamsey = FilterFunction["Ramsey"]
```

```wl
ffEcho = FilterFunction["Echo"]
```

```wl
ffCPMG4 = FilterFunction["CPMG", 4]
```

```wl
ffCPMG16 = FilterFunction["CPMG", 16]
```

Ramsey passes down to DC, so it is fully exposed to slow $1/f$ noise; echo and CPMG move the passband up to $1/\tau$ and beyond, where the $1/f$ spectrum is weaker, and add more pulses to sharpen the rejection.

Define the decoherence exponent as a function of the protocol filter, integrating over the resolvable noise band:

```wl
chi[ff_, tau_] := (tau^2/(4 Pi)) (2 Pi fluxSens)^2 *
   NIntegrate[fluxNoise[omega] ff[omega, tau], {omega, 2 Pi, 200.0/tau},
     Method -> {"GlobalAdaptive", "MaxErrorIncreases" -> 1000},
     MaxRecursion -> 20, AccuracyGoal -> 4, PrecisionGoal -> 3];
```

Sample the free-evolution time on a logarithmic grid:

```wl
tauValues = 10.0^Range[-7, -3, 0.10];
```

Build the coherence envelope $C(\tau)$ for each protocol, with $\tau$ in μs:

```wl
cohRamsey = Table[{tau 10^6, Exp[-chi[ffRamsey, tau]/2]}, {tau, tauValues}];
cohEcho   = Table[{tau 10^6, Exp[-chi[ffEcho, tau]/2]}, {tau, tauValues}];
cohCPMG4  = Table[{tau 10^6, Exp[-chi[ffCPMG4, tau]/2]}, {tau, tauValues}];
cohCPMG16 = Table[{tau 10^6, Exp[-chi[ffCPMG16, tau]/2]}, {tau, tauValues}];
```

Plot the four coherence curves, with the dashed line marking the $1/e$ level that defines $T_2$:

```wl
ListLinePlot[{cohRamsey, cohEcho, cohCPMG4, cohCPMG16},
 PlotLegends -> {"Ramsey (T2*)", "Hahn Echo", "CPMG-4", "CPMG-16"},
 Frame -> True,
 FrameLabel -> {"Free evolution \[Tau] (\[Mu]s)", "Coherence C(\[Tau])"},
 PlotLabel -> "Noise Spectroscopy: 1/f Flux Noise vs DD Protocol",
 ScalingFunctions -> {"Log10", Identity},
 PlotRange -> {{0.1, 1000}, {0, 1.02}}, GridLines -> Automatic,
 Epilog -> {Dashed, Gray, Line[{{Log10[0.1], 1/E}, {Log10[1000], 1/E}}],
   Text[Style["1/e", Gray, 10], {Log10[0.12], 1/E + 0.03}, {-1, 0}]}]
```

The four envelopes decay at visibly different rates: Ramsey collapses first, echo holds coherence longer, and the CPMG curves longer still, in order of pulse number. Reading each curve's crossing of the $1/e$ line off the horizontal axis gives that protocol's $T_2$. The ordering is the spectroscopic fingerprint of $1/f$ noise: because its weight piles up at low frequency, every pulse that pushes the passband higher buys more coherence.

Extract $T_2$ from each curve by interpolating $\chi(\tau)$ and solving $\chi(T_2) = 2$:

```wl
findT2[ff_] := Module[{chis, interp},
   chis = chi[ff, #] & /@ tauValues;
   interp = Interpolation[Transpose[{Log[10, chis], Log[10, tauValues]}],
     InterpolationOrder -> 3];
   10^interp[Log[10, 2.0]]];
```

Collect the four coherence times, in μs:

```wl
{"T2 Ramsey (\[Mu]s)" -> findT2[ffRamsey] 10^6,
 "T2 Echo (\[Mu]s)" -> findT2[ffEcho] 10^6,
 "T2 CPMG-4 (\[Mu]s)" -> findT2[ffCPMG4] 10^6,
 "T2 CPMG-16 (\[Mu]s)" -> findT2[ffCPMG16] 10^6} // Column
```

These four times make the visual ordering quantitative. Their spacing is fixed entirely by where the noise sits in frequency, so the mapping runs both ways: a set of $T_2$ values measured across protocols reconstructs the spectrum that produced them, which is the inverse problem noise spectroscopy solves.

## Quantum Trajectories

Everything so far averaged over the measurement. When the cavity output is instead monitored continuously by homodyne detection, the qubit state conditioned on the measurement record follows a stochastic quantum trajectory. [QuantumTrajectory]() integrates these trajectories, and their statistics reproduce the ensemble results while exposing what a single run of the experiment actually does.

Three rates govern the conditioned dynamics: the total measurement rate $\Gamma_m = \kappa\, |\beta|^2$, where $\beta = \alpha_0 - \alpha_1$ is the pointer separation, sets how fast qubit information leaves the cavity; the coherent-information rate $\Gamma_\text{CI} = \eta\, \Gamma_m \cos^2(\phi - \theta_\beta)$ is the part the homodyne local oscillator actually extracts; and the backaction rate $\Gamma_\text{BA} = \eta\, \Gamma_m \sin^2(\phi - \theta_\beta)$ is the dephasing from the quadrature it does not measure. At the optimal local-oscillator phase $\phi = \theta_\beta$, used by default, $\Gamma_\text{BA}$ vanishes and all the detected measurement strength flows into $\Gamma_\text{CI}$.

### Simulating Quantum Jumps

With strong measurement on an initially excited qubit, each $T_1$ decay event is caught in the act. We use a short $T_1 = 10$ μs so several events fit inside the readout window:

```wl
sysQT = TransmonSystem["QubitFrequency" -> 5.10 10^9,
  "ResonatorFrequency" -> 6.50 10^9, "Anharmonicity" -> -220 10^6,
  "Coupling" -> 120 10^6, "CavityLinewidth" -> 2 10^6,
  "T1" -> 10 10^-6, "T2" -> 8 10^-6, "EpsilonMax" -> 2 Pi 8 10^6,
  "OmegaMax" -> 2 Pi 30 10^6]
```

Drive the cavity at moderate amplitude, strong enough that the measurement rate dominates $T_1$ but gentle enough for the stochastic solver:

```wl
drQT = DispersiveReadout[sysQT,
  Amplitude[0.5] @ Pulse["FlatTop", 30000, "RiseTime" -> 50]]
```

Simulate an ensemble of trajectories starting from the excited state, with half the emitted photons collected:

```wl
qt = QuantumTrajectory[sysQT, drQT, "NTrajectories" -> 100,
  "NSteps" -> 6000, "MeasurementEfficiency" -> 0.5,
  "InitialState" -> "Excited", "Seed" -> 42]
```

Read the key rates and figures of merit:

```wl
{"GammaCI / 2\[Pi] (MHz)" -> qt["GammaCI"]/(2 Pi 10^6),
 "measurement time (\[Mu]s)" -> qt["MeasurementTime"] 10^6,
 "ideal readout fidelity" -> qt["IdealReadoutFidelity"]} // Column
```

The coherent-information rate sets the measurement time, the interval needed to tell the two states apart, and the ideal fidelity is the discrimination achievable before $T_1$ decay is folded in. Here the measurement rate far exceeds the relaxation rate, which is the regime where individual jumps stand out.

Extract the time axis (in μs), the $\langle\sigma_z\rangle$ trajectories, and the ensemble mean:

```wl
tax = qt["TimeAxis"] 10^6;
zs = qt["Trajectories"];
mean = qt["EnsembleMean"];
```

Pick four trajectories whose decay events span the window, by sorting on the time each first reaches the ground eigenstate:

```wl
firstCross = Map[FirstPosition[UnitStep[#], 1, {Length[#] + 1}][[1]] &, zs];
picks = Ordering[firstCross][[{15, 35, 60, 90}]]
```

Plot the four sampled trajectories over the heavy ensemble mean:

```wl
ListLinePlot[
 Append[Transpose[{tax, #}] & /@ zs[[picks]], Transpose[{tax, mean}]],
 PlotStyle -> Append[
   ConstantArray[Directive[Opacity[0.45], AbsoluteThickness[1]], 4],
   Directive[Black, AbsoluteThickness[2.5]]],
 PlotLegends -> Placed[Append[("traj #" <> ToString[#]) & /@ picks,
    "ensemble \[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"], Right],
 Frame -> True,
 FrameLabel -> {"Time (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
 PlotLabel -> "Quantum Jumps: 4 Sampled Trajectories + Ensemble Mean",
 PlotRange -> {{0, 30}, {-1.05, 1.05}}, GridLines -> Automatic]
```

Each faint trajectory starts at $\sigma_z = -1$, the excited state, and holds there until, at a random moment, it switches abruptly to $\sigma_z = +1$, the ground state. Strong measurement pins the qubit to a $\sigma_z$ eigenstate, so $T_1$ relaxation cannot appear as a smooth slide; it appears as a sudden jump, after which the measurement holds the qubit at ground. The small jitter between jumps is the noise the continuous monitoring imprints on the conditioned state. The heavy black ensemble mean, by contrast, is smooth: it is the average of many such randomly-timed jumps.

That smoothness is not a coincidence. Averaging the stochastic trajectories over their measurement records must reproduce the deterministic master-equation decay. Compare the ensemble mean to the closed-form Bloch prediction $\langle\sigma_z\rangle(t) = 1 - 2 e^{-t/T_1}$:

```wl
Show[
 ListLinePlot[Transpose[{tax, mean}], PlotStyle -> Black,
  PlotLegends -> {"ensemble \[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"}],
 Plot[1 - 2 Exp[-t/(sysQT["T1"] 10^6)], {t, 0, 30}, PlotStyle -> Dashed,
  PlotLegends -> {"Bloch theory  1 - 2 \[ExponentialE]^(-t/T1)"}],
 Frame -> True,
 FrameLabel -> {"Time (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
 PlotLabel -> "Stochastic Trajectories Average to the Bloch T1 Decay",
 PlotRange -> {{0, 30}, {-1.05, 1.05}}, GridLines -> Automatic]
```

The ensemble mean follows the master-equation curve, scattering around it at the level a finite sample allows. Each microscopic run is a single discrete jump; their average is the familiar exponential decay. This is the whole content of the stochastic-unraveling picture, and it is how a real experiment turns shot-by-shot jump statistics into a measured $T_1$.

### The Quantum Zeno Effect

Now drive the qubit while measuring it. Strong measurement projects the qubit back onto a $\sigma_z$ eigenstate faster than the Rabi drive can rotate it away, freezing the coherent oscillation. What remains is a slow incoherent hopping at rate $\gamma_\text{jump} \approx \Omega_R^2 / (2\Gamma_m)$, which itself vanishes as $\Gamma_m \to \infty$: the more strongly you watch, the more completely the qubit is held in place. This is the quantum Zeno effect.

Use a far-detuned cavity so the Purcell channel stays weak, and let the drive be the only thing rotating the qubit:

```wl
sysQT = TransmonSystem["QubitFrequency" -> 5.10 10^9,
  "ResonatorFrequency" -> 8.0 10^9, "Anharmonicity" -> -220 10^6,
  "Coupling" -> 80 10^6, "CavityLinewidth" -> 1 10^6,
  "T1" -> 80 10^-6, "T2" -> 50 10^-6, "EpsilonMax" -> 2 Pi 4 10^6,
  "OmegaMax" -> 2 Pi 30 10^6]
```

Set a slow Rabi drive, so a few oscillations fit in the window:

```wl
omRabi = 2 Pi 0.5 10^6;
```

Take a weak readout, where the measurement rate is well below the Rabi rate and the qubit oscillates almost freely:

```wl
drWeak = DispersiveReadout[sysQT,
  Amplitude[0.05] @ Pulse["FlatTop", 10000, "RiseTime" -> 50]]
```

```wl
qtWeak = QuantumTrajectory[sysQT, drWeak, "NTrajectories" -> 80,
  "NSteps" -> 8000, "MeasurementEfficiency" -> 0.5,
  "RabiFrequency" -> omRabi, "InitialState" -> "Ground", "Seed" -> 42]
```

Take a strong readout, where the measurement rate exceeds the Rabi rate and each attempted rotation is projected before it accumulates:

```wl
drStrong = DispersiveReadout[sysQT,
  Amplitude[1.5] @ Pulse["FlatTop", 10000, "RiseTime" -> 50]]
```

```wl
qtStrong = QuantumTrajectory[sysQT, drStrong, "NTrajectories" -> 80,
  "NSteps" -> 8000, "MeasurementEfficiency" -> 0.5,
  "RabiFrequency" -> omRabi, "InitialState" -> "Ground", "Seed" -> 42]
```

Compare the measurement-to-Rabi rate ratio for the two runs:

```wl
{"weak  GammaM / OmegaR" -> qtWeak["GammaMeasurement"]/omRabi,
 "strong GammaM / OmegaR" -> qtStrong["GammaMeasurement"]/omRabi} // Column
```

This ratio is the control parameter for the Zeno crossover: below one, the drive wins and the qubit oscillates; above one, the measurement wins and the qubit is pinned. The two runs sit on opposite sides of it.

Compare the ensemble mean $\langle\sigma_z\rangle(t)$ for the two runs, both starting from the ground state:

```wl
ListLinePlot[{Transpose[{qtWeak["TimeAxis"] 10^6, qtWeak["EnsembleMean"]}],
   Transpose[{qtStrong["TimeAxis"] 10^6, qtStrong["EnsembleMean"]}]},
  PlotLegends -> Placed[{"weak measurement (Rabi)",
     "strong measurement (Zeno)"}, Right], Frame -> True,
  FrameLabel -> {"Time (\[Mu]s)", "\[LeftAngleBracket]\[Sigma]z\[RightAngleBracket]"},
  PlotLabel -> "Quantum Zeno Effect: Measurement Suppresses Rabi",
  PlotRange -> {{0, 10}, {-1.05, 1.05}}, GridLines -> Automatic]
```

Under weak measurement the ensemble traces a slowly-damped Rabi oscillation between the two poles: the drive rotates the qubit freely and the weak measurement barely perturbs it. Under strong measurement the same drive is helpless: the ensemble stays pinned near its initial value, drifting only through the rare incoherent hops that survive at rate $\gamma_\text{jump}$. As the measurement strengthens further, that hopping rate falls toward zero and the qubit freezes completely.

This is the canonical Zeno limit, and it is real physics, not a numerical artifact. The measurement-induced inhibition of a driven transition was observed with trapped ions by [Itano et al., 1990](https://doi.org/10.1103/PhysRevA.41.2295), and the continuous homodyne monitoring of superconducting qubits that the effect relies on was demonstrated in circuit QED by [Vijay et al., 2012](https://doi.org/10.1038/nature11505) and [Murch et al., 2013](https://doi.org/10.1038/nature12539).
