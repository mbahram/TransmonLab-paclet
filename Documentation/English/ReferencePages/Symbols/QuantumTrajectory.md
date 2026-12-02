---
Template: Symbol
Name: QuantumTrajectory
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/QuantumTrajectory
Keywords: [transmon, quantum trajectory, stochastic master equation, SME, dispersive readout, Bloch sphere, homodyne, measurement backaction, weak measurement, Gambetta, Lindblad, quantum Zeno, continuous measurement, qubit collapse]
SeeAlso: [TransmonPhysics, DispersiveReadout, IQTrajectory, TransmonSystem, ItoProcess, RandomFunction]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[QuantumTrajectory]()[*sys*,*dr*]</code> simulates qubit-state quantum trajectories under continuous dispersive readout of the cavity in dr against the TransmonSystem sys.

<code>[QuantumTrajectory]()[*sys*,*dr*,*opts*]</code> uses the given options to control measurement efficiency, LO phase, trajectory count, initial state, and Rabi drive.

## Details & Options

- The result is wrapped in QuantumTrajectory[\[Ellipsis]]. Access properties with qt["Key"]. Use qt["Properties"] to list every key and qt["PropertyGuide"] for a documented Dataset.
- Trajectories are obtained by integrating the Gambetta07 stochastic master equation in Cartesian Bloch coordinates (x, y, z). The Bloch sphere r \[LessEqual] 1 is an invariant surface of the SDE \- positive semi-definite density matrices are guaranteed without projection.
- Measurement rates decompose as \[CapitalGamma]CI + \[CapitalGamma]BA = \[Eta] \[CenterDot] \[CapitalGamma]m, where \[CapitalGamma]CI = \[Eta] \[CapitalGamma]m cos2(\[Phi]\-\[Theta]\[Beta]) is the coherent-information rate and \[CapitalGamma]BA = \[Eta] \[CapitalGamma]m sin2(\[Phi]\-\[Theta]\[Beta]) is the backaction-dephasing rate. Optimal LO phase (\[Phi] = \[Theta]\[Beta]) zeroes \[CapitalGamma]BA.
- The ensemble mean Mean[qt["Trajectories"]] converges to the Lindblad solution; individual trajectories collapse stochastically toward eigenstates of \[Sigma]z when the measurement is strong.
- Set "RecordHomodyne" \[Rule] True to additionally integrate the homodyne signal s(t) = \[Integral]J\:0304(t\[Prime]) dt\[Prime] alongside each trajectory \- this drives IQTrajectory and enables the same-Wiener-process consistency between qubit dynamics and IQ records.
- Reference: Gambetta et al., Quantum Trajectory Approach to Dispersive Readout (arXiv:0709.4264), Eqs. IV.8-IV.13.
- The following options can be given:

|   |   |   |
|---|---|---|
| "MeasurementEfficiency" | 1.0 | Measurement efficiency \[Eta] \[Element] (0, 1]; scales \[CapitalGamma]CI and \[CapitalGamma]BA linearly |
| "LOPhase" | Automatic | Local oscillator phase \[Phi]; Automatic = optimal phase (\[Phi] = \[Theta]\[Beta]) |
| "NTrajectories" | 100 | Number of stochastic realizations to simulate |
| "NSteps" | 1000 | Time-axis discretization (the returned trajectory has NSteps + 1 points) |
| "InitialState" | "Ground" | "Ground", "Excited", "Superposition", or {r, \[Theta], \[Phi]} in spherical Bloch coordinates |
| "Seed" | Automatic | RNG seed (Automatic = nondeterministic); same Seed \[Rule] identical trajectories |
| "RabiFrequency" | 0.0 | Continuous Rabi drive \[CapitalOmega]x in rad/s applied during readout |
| "RecordHomodyne" | False | If True, store the integrated homodyne signal s(t) in "IntegratedSignal" |
| Method | "StochasticRungeKuttaScalarNoise" | SDE integrator (the bare Method symbol \- passed to RandomFunction) |

- See the Options ExampleSection below for an option-by-option ladder with worked examples.
- Very strong measurement (large \[Eta]*\[CapitalGamma]m*dt > 1) can drive the SDE outside the Bloch sphere at isolated time steps. The corrected Cartesian SDE keeps r <= 1 within machine \[Epsilon] for any reasonable stepping; if you see r > 1.01 in qt["RTrajectories"], increase NSteps.
- Setting "Seed" -> Automatic gives different trajectories on each call (useful for averaging across runs, problematic for reproducibility). Pin a numeric seed for repeatable runs.
- Spherical-coordinate "InitialState" values may interact poorly with the pole regions (\[Theta] near 0 or \[Pi]) due to the spherical-coordinate Jacobian. Use the documented "Ground" / "Excited" / "Superposition" presets for stability, or {r, \[Theta], \[Phi]} with \[Theta] away from the poles.

## Basic Examples

Build a transmon system and a dispersive readout pulse:

```wl
sys = TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6, 
  "EJMax" -> 15*^9, "ResonatorFrequency" -> 6.0*^9, 
  "Coupling" -> 100*^6, "CavityLinewidth" -> 2*^6, 
  "T1" -> 50*^-6, "T2" -> 30*^-6]
dr = DispersiveReadout[sys, Pulse["FlatTop", 2000, "RiseTime" -> 50]]
```
<!-- => DispersiveReadout[  Readout pulse : FlatTop, 2000 ns Resonator : 6.0 GHz] -->

---

Simulate 5 quantum trajectories of 100 steps each \- the result is a QuantumTrajectory summary box:

```wl
qt = QuantumTrajectory[sys, dr, "NTrajectories" -> 5, "NSteps" -> 100,
   "Seed" -> 42]
```
<!-- => QuantumTrajectory[  N_traj : 5 GammaCI/2 pi : 184.5 kHz Ideal F : 87.21 % T_meas : 734 ns] -->

---

Access the per-trajectory z(t) record \- one list per realization:

```wl
Dimensions[qt["Trajectories"]]
```
<!-- => {5, 101} -->

---

Inspect the ideal readout fidelity (analytic upper bound \- ignores $T_{1}$ during readout):

```wl
qt["IdealReadoutFidelity"]
```
<!-- => 0.8721331753432464` -->

---

Plot the trajectories overlay (z(t) per realization plus ensemble mean):

```wl
qt["Plot"]
```
<!-- => -Graphics - -->

---

Enumerate every available property:

<!-- #| screenshot: true -->
```wl
qt["Properties"]
```

## Scope

### Weak measurement

Low MeasurementEfficiency \[Rule] less information extracted per unit time \[Rule] trajectories collapse more slowly:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 5, "NSteps" -> 100, 
 "Seed" -> 42, "MeasurementEfficiency" -> 0.1]
```
<!-- => QuantumTrajectory[ eta : 0.1 GammaCI/2 pi : 18.45 kHz] -->

### Strong measurement

Full efficiency and optimal LO \[Rule] maximum information rate \[Rule] rapid collapse to \[Sigma]z eigenstates:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 5, "NSteps" -> 100, 
 "Seed" -> 42, "MeasurementEfficiency" -> 1.0, 
 "InitialState" -> "Superposition"]
```
<!-- => QuantumTrajectory[  eta : 1.0 GammaCI/2 pi : 184.5 kHz Initial : Superposition] -->

### Varying NTrajectories

More trajectories \[Rule] smoother ensemble mean (the variance scales as 1/N_traj). Use NTrajectories = 50\-200 for ensemble averages, 5\-10 for individual-realization studies:

```wl
Dimensions[
 QuantumTrajectory[sys, dr, "NTrajectories" -> 10, "NSteps" -> 50, 
   "Seed" -> 42]["Trajectories"]]
```
<!-- => {10, 51} -->

### Varying NSteps

Finer time discretization reduces SDE discretization error \- use NSteps \[GreaterEqual] 500 for convergent stochastic dynamics in a few-microsecond readout window:

```wl
Length[QuantumTrajectory[sys, dr, "NTrajectories" -> 1, 
   "NSteps" -> 500, "Seed" -> 42]["TimeAxis"]]
```
<!-- => 501 -->

## Generalizations and Extensions

### Custom Rabi drive during readout

Add a continuous Rabi drive at frequency \[CapitalOmega]x while measuring \- the SDE then includes a unitary rotation in the (y, z) plane on top of the measurement back-action:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 100, 
 "Seed" -> 42, "RabiFrequency" -> 2 \[Pi] 1.*^6]
```
<!-- => QuantumTrajectory[ Omega_x/2 pi : 1.0 MHz] -->

### Custom LO phase

Override the optimal LO phase \- non-optimal LO produces GammaBA > 0 (backaction dephasing in the orthogonal quadrature):

```wl
qtSub = QuantumTrajectory[sys, dr, "NTrajectories" -> 3, 
  "NSteps" -> 50, "Seed" -> 42, "LOPhase" -> \[Pi]/4]
```

---

Inspect the backaction rate:

```wl
qtSub["GammaBA"]
```
<!-- => 579553.3168491220 -->

### Heterodyne vs homodyne via RecordHomodyne

Set "RecordHomodyne" \[Rule] True to additionally record the integrated homodyne signal s(t) per trajectory \- used by IQTrajectory to produce time-resolved IQ records consistent with the qubit-state evolution:

```wl
qtH = QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50,
   "Seed" -> 42, "RecordHomodyne" -> True]
```

---

Now IntegratedSignal is populated:

```wl
Dimensions[qtH["IntegratedSignal"]]
```
<!-- => {3, 51} -->

## Options

### "MeasurementEfficiency"

Scale \[CapitalGamma]CI linearly. \[Eta] = 1 is the noiseless amplifier limit; physical experiments typically have \[Eta] = 0.3\-0.6:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
 "Seed" -> 42, "MeasurementEfficiency" -> 0.5]
```
<!-- => QuantumTrajectory[ eta : 0.5] -->

### "LOPhase"

Local oscillator phase. Automatic = optimal (\[Phi] = \[Theta]\[Beta]) so all measurement information appears in the I quadrature. Off-optimal LO transfers information to backaction:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
 "Seed" -> 42, "LOPhase" -> \[Pi]/2]
```
<!-- => QuantumTrajectory[ LO_phase : pi/2] -->

### "NTrajectories"

Number of stochastic realizations. Trade-off: more trajectories give smoother ensemble statistics but linear runtime:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 50, "NSteps" -> 100, 
 "Seed" -> 42]
```
<!-- => QuantumTrajectory[ N_traj : 50] -->

### "NSteps"

Time-axis discretization. The result has NSteps + 1 sample points. Use NSteps \[GreaterEqual] 200 for a few-microsecond readout:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 5, "NSteps" -> 500, 
 "Seed" -> 42]
```
<!-- => QuantumTrajectory[ N_steps : 500] -->

### "InitialState"

"Ground", "Excited", "Superposition", or {r, \[Theta], \[Phi]} in spherical Bloch coordinates (r \[Element] [0, 1], \[Theta] \[Element] [0, \[Pi]], \[Phi] \[Element] [0, 2\[Pi]]):

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
 "Seed" -> 42, "InitialState" -> "Superposition"]
```
<!-- => QuantumTrajectory[ Initial : Superposition] -->

### "Seed"

RNG seed for reproducibility. Automatic = nondeterministic. Same seed + same options \[Rule] identical trajectories:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
 "Seed" -> 123]
```
<!-- => QuantumTrajectory[ Seed : 123] -->

### "RabiFrequency"

Continuous Rabi drive \[CapitalOmega]x in rad/s. Used to simulate measurement during driven dynamics (e.g. quantum Zeno effect):

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 100, 
 "Seed" -> 42, "RabiFrequency" -> 2 \[Pi] 1.*^6]
```
<!-- => QuantumTrajectory[ Omega_x/2 pi : 1 MHz] -->

### "RecordHomodyne"

Record the integrated homodyne signal s(t) = \[Integral]J\:0304(t\[Prime]) dt\[Prime] alongside qubit dynamics. The same dW drives both the qubit and the measurement record (Gambetta07 Eq. 4.8):

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
 "Seed" -> 42, "RecordHomodyne" -> True]
```
<!-- => QuantumTrajectory[ RecordHomodyne : True] -->

### Method

The bare Method symbol (not the string \"Method\") sets the SDE integrator passed to RandomFunction. Valid values include "StochasticRungeKuttaScalarNoise" (default), "StochasticRungeKutta", "EulerMaruyama", and "PredictorCorrector". The default suffices for typical Lindblad SDEs; for stiff problems or stronger weak-convergence guarantees, switching the method changes the trajectory shape and the convergence rate:

```wl
qtDefault = 
 QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
  "Seed" -> 42]
```
<!-- => QuantumTrajectory[ Method : StochasticRungeKuttaScalarNoise] -->

---

Switching to EulerMaruyama yields a different numerical realization (different trajectory ensemble) on the same seed; compare the max deviation across the simulated time grid:

```wl
qtAlt = QuantumTrajectory[sys, dr, "NTrajectories" -> 3, 
  "NSteps" -> 50, "Seed" -> 42, Method -> "EulerMaruyama"]; Max[
 Abs[qtAlt["EnsembleMean"] - qtDefault["EnsembleMean"]]]
```
<!-- => (* nonzero discrepancy demonstrates Method discrimination *) -->

## Applications

### Quantum Zeno effect

Strong measurement on a continuously driven qubit suppresses Rabi oscillations \- the qubit gets pinned to a \[Sigma]z eigenstate. Compare with-drive vs without-measurement scenarios via two QuantumTrajectory calls:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 5, "NSteps" -> 300, 
 "Seed" -> 42, "RabiFrequency" -> 2 \[Pi] 2.*^6, 
 "InitialState" -> "Ground", "MeasurementEfficiency" -> 1.0]
```

### Quantum jump detection

Zero-crossings of z(t) mark stochastic \"jumps\" between ground and excited eigenstates under continuous measurement. NOTE: these are diffusive-SME crossings, not jump-unraveling quantum jumps \- for experimental IQ-record transitions use IQTrajectory:

```wl
Length[qt["ZeroCrossings"] [[ 1 ]]]
```

### Ensemble average reproduces Lindblad

Mean[qt["Trajectories"]] converges to the Lindblad solution as NTrajectories \[Rule] \[Infinity]. Compare against TransmonPhysics with the same readout parameters:

```wl
Mean[qt["Trajectories"]]
```

## Properties and Relations

qt["EnsembleMean"] is the trajectory-averaged z(t) \- it approximates the Lindblad-equation solution (the master-equation limit of the SME) as NTrajectories grows:

```wl
Length[qt["EnsembleMean"]]
```
<!-- => 101 -->

---

Rate decomposition: \[CapitalGamma]CI + \[CapitalGamma]BA = \[Eta] \[CenterDot] \[CapitalGamma]m holds exactly for all \[Eta] and \[Phi]:

```wl
qt["GammaCI"] + qt["GammaBA"]
```
<!-- => 1.1591066336982443`*^6 -->

---

Round-trip with the same Seed reproduces every trajectory bit-for-bit:

```wl
QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
   "Seed" -> 1]["Trajectories"] == 
 QuantumTrajectory[sys, dr, "NTrajectories" -> 3, "NSteps" -> 50, 
   "Seed" -> 1]["Trajectories"]
```
<!-- => True -->

---

qt["PropertyGuide"] is a Dataset listing every property with its type and physics interpretation:

```wl
Head[qt["PropertyGuide"]]
```
<!-- => Dataset -->

## Possible Issues

Accessing an undefined property fires QuantumTrajectory::undefprop and returns Missing:

```wl
qt["DoesNotExist"]
```
<!-- => (* QuantumTrajectory::undefprop fires *) -->

---

A property whose computation itself fails (internal numerical or arithmetic error) emits QuantumTrajectory::failprop with the underlying exception:

```wl
(* internal failures route through QuantumTrajectory::failprop *)
```
<!-- => Null -->

## Neat Examples

Photo-realistic ensemble plot: 20 trajectories on the Bloch sphere, colored from ground (blue) to excited (red):

```wl
qtSup = QuantumTrajectory[sys, dr, "NTrajectories" -> 20, 
  "NSteps" -> 300, "Seed" -> 999, "InitialState" -> "Superposition"]
```

---

Render the Bloch sphere visualization:

```wl
qtSup["BlochPlot"]
```
