---
Template: TechNote
Name: DispersiveReadoutInPractice
Title: Dispersive Readout in Practice
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/DispersiveReadoutInPractice
Keywords: [dispersive readout, pointer state, IQ plane, coherent state, cavity ring-up, SNR, critical photon number, FlatTop pulse, Gaussian pulse, readout fidelity, T1 limit, homodyne, circuit QED, transmon]
RelatedGuides: [TransmonLab, ReadoutAndStateAnalysis]
RelatedTutorials: [TransmonLabOverview, QuantumTrajectoriesGuide, HowIQAnalysisWorks]
---

A practical guide to simulating dispersive readout of a transmon qubit. We start from the qubit-state-dependent cavity shift $\chi$, solve the coherent-state ring-up equations for the pointer trajectories $\alpha_0(t)$ and $\alpha_1(t)$, extract photon number and signal-to-noise ratio, weigh pulse-shape and duration tradeoffs, and finally feed the result into the stochastic IQTrajectory simulator and the IQAnalysis blob-fitting pipeline. Every claim is followed by the code that produces it.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## 1. What is Dispersive Readout?

A transmon is coupled to a microwave resonator with strength $g$. When the qubit-cavity detuning $\Delta = \omega_q - \omega_r$ is much larger than $g$, the system is dispersive: no real photons are exchanged, but the cavity acquires a qubit-state-dependent frequency shift $\pm\chi$. Probing the cavity near $\omega_r$ therefore reads the qubit state without exciting it. To lowest order $\chi = g^2/\Delta$; TransmonLab uses the full transmon expression $\chi = g^2\alpha/[\Delta(\Delta+\alpha)]$.

Build a default TransmonSystem with deliberately short coherence, so $T_1$ decay competes with the readout:

```wl
sys = TransmonSystem["T1" -> 5.*^-6, "T2" -> 5.*^-6]
```

Inspect the dispersive shift and cavity linewidth the chip parameters produce:

```wl
sys["Chi"]
```

```wl
sys["CavityLinewidth"]
```

These set the two rates that compete during readout: the cavity linewidth $\kappa$, which fills the resonator in a ring-up time $2/\kappa$, and the state-dependent pull $\chi$, which separates $|0\rangle$ and $|1\rangle$ in the IQ plane. Readout is fastest per photon near $\chi \simeq \kappa/2$; this system sits well past that point, in the large-$\chi$ regime where the states pull apart quickly.

## 2. The Pointer States

With the qubit projected onto an energy eigenstate, each computational state drives a damped cavity oscillator whose detuning is shifted by $\pm\chi$. The amplitudes obey

$$\alpha_k'(t) = -(\kappa/2 \pm i\chi)\, \alpha_k(t) - \tfrac{i}{2}\, \varepsilon_\text{max}\, \varepsilon(t),$$

where $k \in \{0, 1\}$ and the sign of the imaginary part follows the qubit state. The envelope $\varepsilon(t)$ comes from the readout pulse and $\varepsilon_\text{max}$ from the system. Both amplitudes share the same drive envelope, differing only in the sign of their $\chi$ detuning, so [DispersiveReadout]() integrates the two together in one pass.

Define a 2 μs FlatTop readout and solve:

```wl
p = Pulse["FlatTop", 2000, "RiseTime" -> 50]
```

```wl
dr = DispersiveReadout[sys, p]
```

Visualize the pointers in the IQ plane:

```wl
IQPlot[dr, PlotRange -> All]
```

Both states start at the origin, spiral outward as the cavity fills, and settle at two distinct steady-state points. The gap between those points is the readout signal; the angle between them, $\arg(\alpha_1 - \alpha_0)$, sets the optimal local-oscillator phase for homodyne detection.

## 3. Photon Build-Up and the Critical Photon Number

While the cavity fills, the intracavity photon number $|\alpha(t)|^2$ climbs toward its steady state. The semiclassical model holds only while the occupation stays below the critical photon number

$$n_\text{crit} = \frac{\Delta^2}{4 g^2},$$

above which the coupling is no longer dispersive and the model breaks down (Boissonneault 2010: nonlinear corrections and qubit ionization). DispersiveReadout warns when this bound is crossed; both limits are also readable directly.

```wl
dr["CriticalPhotonNumber"]
```

```wl
dr["MaxPhotonNumber"]
```

The ratio of the two measures how hard the drive pushes. Keeping the peak occupation below roughly $n_\text{crit}/5$ keeps leakage to higher transmon levels small; this readout sits comfortably inside that margin.

Plot photon number versus time:

```wl
dr["PhotonPlot", PlotRange -> All]
```

The two curves separate because $|0\rangle$ and $|1\rangle$ pull the cavity by $\pm\chi$, so each state settles at a different photon occupation. The qubit in turn sees a state-dependent Stark shift, a genuine back-action, though the semiclassical solver does not track it: for that, Section 7.

## 4. IQ Decomposition and SNR

A homodyne or heterodyne detector mixes the cavity field with a local oscillator and produces two real signals, the in-phase (I) and quadrature (Q) components: for each state they are the real and imaginary parts of $\alpha_k(t)$. TransmonLab exposes them as interpolating functions of $t$ in seconds. List the four quadrature trajectories:

```wl
Keys[dr["IQ"]]
```

Pull the in-phase trajectory for the ground state and evaluate it at the end of the pulse:

```wl
i0Func = dr["IQ", "I0"]
```

```wl
i0Func[dr["ReadoutDuration"]]
```

The single-shot signal-to-noise ratio is the pointer separation divided by the noise width. For shot-noise-limited homodyne detection at efficiency $\eta$, the integrated SNR is

$$\text{SNR} = |\alpha_0 - \alpha_1| \cdot \sqrt{\kappa\, \eta\, T_\text{read}/2}.$$

The `"SNR"` property returns the steady-state pointer separation $|\alpha_0 - \alpha_1|_\text{ss}$, leaving $\kappa$, $\eta$, and $T_\text{read}$ for you to supply:

```wl
separationSteady = dr["SNR"]
```

Fold in the collection factor for the perfect-efficiency case:

```wl
snrIntegrated = separationSteady * Sqrt[dr["Kappa"] * dr["ReadoutDuration"] / 2]
```

For realistic parameters this lands in the range that discriminates the two states with high single-shot fidelity.

## 5. Readout Pulse Shaping

The envelope $\varepsilon(t)$ matters. A FlatTop pulse reaches steady state and stays there, maximizing integrated SNR for a fixed duration; a Gaussian is gentler and more bandwidth-limited, but its peak occupation never reaches steady state, so it collects less signal per shot. Compare the two at equal duration:

```wl
pFlat = Pulse["FlatTop", 2000, "RiseTime" -> 50]
```

```wl
pGauss = Pulse["Gaussian", 2000]
```

```wl
drFlat = DispersiveReadout[sys, pFlat]
```

```wl
drGauss = DispersiveReadout[sys, pGauss]
```

The steady-state SNR is identical for the two, since it depends only on $\chi/\kappa$ and $\varepsilon_\text{max}$, but the Gaussian never reaches it. Compare the peak photon number each actually attains:

```wl
{"FlatTop" -> drFlat["MaxPhotonNumber"], "Gaussian" -> drGauss["MaxPhotonNumber"]}
```

The FlatTop roughly doubles the peak occupation for the same duration. The gap is even wider in the end-of-pulse pointer separation:

```wl
{"FlatTop end-sep" -> drFlat["Separation"][drFlat["ReadoutDuration"]],
 "Gaussian end-sep" -> drGauss["Separation"][drGauss["ReadoutDuration"]]}
```

The FlatTop separation is far larger because the cavity spends most of the pulse at steady state, while the Gaussian is still ringing down at the end of the window.

The rise time is the knob for spectral cleanliness: a slower rise reduces ringing and drive leakage to the qubit transition. Sweep it and watch the peak occupation settle:

```wl
riseSweep = Table[
   DispersiveReadout[sys, Pulse["FlatTop", 2000, "RiseTime" -> tau]]["MaxPhotonNumber"],
   {tau, {10, 30, 100, 200}}]
```

The peak occupation falls as the rise slows, so in practice you pick the longest rise that still leaves enough flat top to reach steady state.

## 6. Fidelity vs Readout Duration

A longer readout collects more photons and separates the blobs further in the integrated record, but $T_1$ decay competes: a fraction $1 - e^{-T_\text{read}/T_1}$ of the $|1\rangle$ population relaxes mid-shot and is misclassified. Past a duration of order $T_1/5$, the extra photons no longer pay for the decay.

Sweep the readout duration and read the steady-state separation:

```wl
durations = {500, 1000, 2000, 3000, 5000}
```

```wl
snrTable = Table[DispersiveReadout[sys, Pulse["FlatTop", T]]["SNR"], {T, durations}]
```

Compute the $T_1$ decay probability at each duration:

```wl
decayTable = Table[1 - Exp[-T * 10^-9 / sys["T1"]], {T, durations}]
```

The separation table is flat, because `"SNR"` reports the duration-independent steady-state value, while the collection prefactor $\sqrt{\kappa\, T_\text{read}/2}$ grows as $\sqrt{T}$: more photons, less noise per unit signal. The decay table grows and then saturates. The optimum is where the rising integrated SNR meets the rising decay loss, typically a few hundred nanoseconds to a few microseconds for a standard transmon.

## 7. From DispersiveReadout to IQTrajectory

DispersiveReadout returns the deterministic pointer states. To simulate single-shot IQ records with quantum noise and measurement back-action, feed the result to [IQTrajectory](), which solves the qubit-cavity stochastic master equation with a shared Wiener process for record and back-action.

Run an ensemble of z-basis shots:

```wl
iqShots = IQTrajectory[sys, dr, "NShots" -> 500, "Seed" -> 42, "Bases" -> {"z"}]
```

List what the object carries:

```wl
iqShots["Properties"]
```

Visualize the IQ shot cloud:

```wl
iqShots["ScatterPlot"]
```

Each shot is a Gaussian sample around its pointer, with a width set by the shot noise. As the shot count grows, the two clouds resolve into the clean bimodal histogram a readout-calibration experiment produces.

## 8. State Inference from IQAnalysis

The inverse problem is inference: given a cloud of IQ shots, fit the blobs, assign each shot, and extract the Pauli expectations and Bloch vector. TransmonLab's [IQAnalysis]() runs fitting, assignment, and tomography in one call, and [IQSyntheticData]() generates clean test data from a known state.

Generate 2000 shots of a known Bloch vector:

```wl
syn = IQSyntheticData[{0.4, 0.0, 0.7}, "NShots" -> 2000, "RandomSeed" -> 7]
```

```wl
iqa = IQAnalysis[syn]
```

Recover the Bloch vector and compare to the input $\{0.4, 0, 0.7\}$:

```wl
iqa["BlochVector"]
```

The reconstruction returns the input vector to within the sampling error of a few-thousand-shot experiment. Visualize the recovered state on the Bloch sphere:

```wl
IQBlochSpherePlot[iqa]
```

This closes the forward half of the loop: from chip parameters to pointer simulation to single-shot IQ to a reconstructed state. The backward half, turning a blob fit plus the chip parameters into inferred measurement efficiency, photon number, and dephasing rate, is what [ReadoutInference]() does; the Readout & State Analysis guide runs it on matched calibration data and builds the full gate-fidelity error budget.
