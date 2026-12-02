---
Template: Symbol
Name: DispersiveReadout
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/DispersiveReadout
Keywords: [dispersive readout, cQED readout, cavity ring-up, coherent state, pointer state, IQ trajectory, SNR, dispersive shift, critical photon number, Purcell limit, homodyne, semiclassical readout]
SeeAlso: [TransmonSystem, TransmonPhysics, Pulse, ScaledPulse, PulseSequence, QuantumTrajectory, ReadoutInference, IQAnalysis]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[DispersiveReadout]()[*sys*,*pulse*]</code> solves the semiclassical dispersive readout ODEs for a TransmonSystem driven by a readout pulse, returning a DispersiveReadout object that carries the pointer-state trajectories, IQ quadratures, intracavity photon number, separation, and SNR.

<code>[DispersiveReadout]()[*sys*,*scaledPulse*]</code> solves the same ODEs with the readout drive amplitude rescaled by the ScaledPulse factor.

<code>[DispersiveReadout]()[*sys*,*pulse*,*opts*]</code> reserved for future construction-time options. Currently the option set is empty; runtime options are passed via property dispatch as in dr["IQPlot", PlotRange All].

## Details & Options

- Physics. With the qubit projected onto its energy basis, the readout cavity sees a state-dependent frequency ωr ± χ. DispersiveReadout solves the coupled coherent-state amplitude ODEs α0′(t) = −(κ/2 + i χ) α0(t) − (i/2) ϵmax ε(t) and the analogous equation with χ −χ for α1(t), with α0(0) = α1(0) = 0. Both ODEs share the same drive envelope ε(t) so they are solved as a single coupled system by NDSolve.
- Scope. The model is semiclassical: the qubit is fixed, the cavity is treated as a classical coherent state, and there is no measurement back-action. For a full quantum trajectory including measurement records, use QuantumTrajectory; for a steady-state inference pipeline, see ReadoutInference.
- All physical parameters (dispersive shift χ, cavity linewidth κ, drive amplitude ϵmax, critical photon number ncrit, Purcell rate ΓP) are extracted from the TransmonSystem. The pulse provides the drive envelope ε(t) and the readout duration Tread.
- Construction issues physics warnings for: non-dispersive regime (g ≥ |Δ|), negligible χ (below 1 Hz), readout shorter than the cavity ring-up time 2/κ, peak photon number above ncrit, and Purcell-limited T1. Each warning is recorded in the "Warnings" property; no silent failures.
- Properties: "Alpha0", "Alpha1", "IQ", "Separation", "PhotonNumber", "SteadyState", "SNR", "Chi", "ChiHz", "Kappa", "KappaHz", "EpsilonMax", "ReadoutDuration", "CriticalPhotonNumber", "MaxPhotonNumber", "Parameters", "Warnings", "Summary", "IQPlot", "PhotonPlot", "SeparationPlot", "Plot", "Properties", "PropertyGuide". Access via dr["key"]; see Properties ▪ Relations for the full ladder with worked examples.
- The Tier-1 properties most users reach for first are:

|   |   |   |
|---|---|---|
| "SNR" | `Real` | steady-state pointer separation |α0 − α1|_ss |
| "IQ" | `Assoc` | <|"I0", "Q0", "I1", "Q1"|> InterpolatingFunctions of t (s) |
| "Separation" | `IFunc` | |α0(t) − α1(t)| in the IQ plane |
| "PhotonNumber" | `Assoc` | <|"0", "1"|> intracavity |α(t)|^2 for each qubit state |
| "MaxPhotonNumber" | `Real` | peak intracavity photon number reached during the pulse |
| "CriticalPhotonNumber" | `Real` | ncrit = Δ^2/(4g^2); breaks dispersive regime above this |
| "ReadoutDuration" | `Real` | total readout pulse duration (s) |
| "ChiHz" | `Real` | dispersive shift χ/2π (Hz) |
| "KappaHz" | `Real` | cavity linewidth κ/2π (Hz) |
| "Warnings" | `List` | physics warnings fired at construction time |

- See the Properties ▪ Relations subsection below for the complete native-property ladder with worked examples grouped by category (pointer states, IQ trajectories, photon number, separation and SNR, raw parameters, plotting helpers, diagnostics).

## Basic Examples

Build a TransmonSystem and a 2 μs FlatTop readout pulse. T_1 and T_2 are dialed down to 5 μs here as a Purcell-quiet construction (the default coupling at the default detuning Purcell-limits a real 50 μs T_1 transmon, so this short-T_1 setup silences the warning to isolate the semiclassical readout). A typical lab T_1 is 30-100 μs; do not internalize 5 μs as normal.

```wl
sys = TransmonSystem["T1" -> 5.*^-6, "T2" -> 5.*^-6]
```
<!-- => TransmonSystem[<|\[Ellipsis]|>] -->

---

Define the readout drive pulse:

```wl
p = Pulse["FlatTop", 2000, "RiseTime" -> 50]
```
<!-- => Pulse[<|\[Ellipsis]|>] -->

---

Solve the dispersive readout - the returned object carries every solution and parameter:

```wl
dr = DispersiveReadout[sys, p]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

---

Read the steady-state SNR:

```wl
dr["SNR"]
```
<!-- => 2.1766716084126947 -->

---

Plot the IQ-plane pointer trajectories for the two qubit states:

```wl
dr["IQPlot", AspectRatio -> 1]
```

---

Inspect intracavity photon-number buildup:

```wl
dr["PhotonPlot"]
```

---

List every available property:

```wl
dr["Properties"]
```
<!-- => {"Alpha0", "Alpha1", "Chi", "ChiHz", "CriticalPhotonNumber", \ "EpsilonMax", "IQ", "IQPlot", "Kappa", "KappaHz", "MaxPhotonNumber", \ "Parameters", "PhotonNumber", "PhotonPlot", "Plot", "Properties", \ "PropertyGuide", "ReadoutDuration", "Separation", "SeparationPlot", \ "SNR", "SteadyState", "Summary", "Warnings"} -->

## Scope

### Drive amplitude: bare vs scaled

Bare Pulse: the readout amplitude is the system’s ϵmax as-is.

```wl
DispersiveReadout[sys, Pulse["FlatTop", 2000, "RiseTime" -> 50]]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

---

Wrap with ScaledPulse to attenuate the drive - the amplitude factor enters ϵmax linearly:

```wl
DispersiveReadout[sys, 
 ScaledPulse[Pulse["FlatTop", 2000, "RiseTime" -> 50], 0.5]]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

---

Confirm the scaling on the "EpsilonMax" property (the rescaled object has half the drive amplitude of the bare one):

```wl
DispersiveReadout[sys, 
   ScaledPulse[Pulse["FlatTop", 2000, "RiseTime" -> 50], 0.5]][
  "EpsilonMax"]/
 DispersiveReadout[sys, Pulse["FlatTop", 2000, "RiseTime" -> 50]][
  "EpsilonMax"]
```
<!-- => 0.5 -->

### Choice of pulse shape

Any Pulse shape works as a readout drive. A square pulse has the sharpest rise but radiates extra spectral weight:

```wl
DispersiveReadout[sys, Pulse["Square", 2000]]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

---

A Gaussian pulse smooths both ends; the cavity ring-up is gentler:

```wl
DispersiveReadout[sys, Pulse["Gaussian", 2000]]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

### System parameter variation

Pass any TransmonSystem variant. Reducing the coupling g cuts the Purcell rate but also shrinks χ:

```wl
sysWeak = 
 TransmonSystem["Coupling" -> 50.*^6, "T1" -> 5.*^-6, "T2" -> 5.*^-6]
```
<!-- => TransmonSystem[<|\[Ellipsis]|>] -->

---

Solve the readout for the weakly-coupled system:

```wl
DispersiveReadout[sysWeak, p]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

## Generalizations and Extensions

Sweep the readout drive amplitude with ScaledPulse over a range to trace SNR as a function of drive strength. The Sweep here is expressed by mapping DispersiveReadout over a list of ScaledPulse objects:

```wl
snrCurve = 
 Table[DispersiveReadout[sys, ScaledPulse[p, a]]["SNR"], {a, 0.1, 1.5, 
   0.1}]
```
<!-- => { \[Ellipsis] 15 reals \[Ellipsis] } -->

---

Sweep the readout duration to find the time at which SNR saturates (beyond τring ∼ 2/κ the steady state is essentially reached):

```wl
durationCurve = 
 Table[DispersiveReadout[sys, Pulse["FlatTop", dur, "RiseTime" -> 50]][
   "SNR"], {dur, 500, 4000, 500}]
```
<!-- => { \[Ellipsis] 8 reals \[Ellipsis] } -->

## Applications

IQ-plane snapshot: scatter the pointer-state positions at the end of the readout pulse. The Euclidean distance between them is the instantaneous IQ separation:

```wl
alpha0End = dr["Alpha0"][2.0*^-6]
```
<!-- => 0.993808 + 0.168430 I -->

---

The pointer separation at end of pulse - this is what the matched-filter discriminator integrates:

```wl
dr["Separation"][2.0*^-6]
```
<!-- => 1.987616 -->

---

SNR vs duration is the natural readout-fidelity tradeoff. The steady-state SNR is the limiting value:

```wl
dr["SNR"]
```
<!-- => 2.176672 -->

---

Combine with QuantumTrajectory to fold the semiclassical pointer states into a full stochastic-master-equation simulation; the DispersiveReadout output gives the deterministic mean trajectories around which the SME records fluctuate.

## Properties and Relations

### Pointer states

"Alpha0" is the complex coherent-state amplitude α0(t) of the cavity when the qubit is in |0〉; it is an InterpolatingFunction with t in seconds:

```wl
dr["Alpha0"]
```
<!-- => InterpolatingFunction[<|\[Ellipsis]|>] -->

---

Sample it at the end of the readout:

```wl
dr["Alpha0"][2.0*^-6]
```
<!-- => 0.993808 + 0.168430 I -->

---

"Alpha1" is the analogous amplitude for |1〉; it differs only in the sign of χ in the ODE:

```wl
dr["Alpha1"][2.0*^-6]
```
<!-- => -0.993808 + 0.168430 I -->

---

"SteadyState" is the analytical fixed point of the ODEs for a constant drive: αss = −(i ϵmax / 2) / (κ/2 ± i χ). With a smooth FlatTop the numerical trajectory approaches it as t / (2/κ) → ∞.

```wl
dr["SteadyState"]
```
<!-- => <|"Alpha0" -> 1.0883358042063473 - 0.2493278387818177 I, "Alpha1" -> -1.0883358042063473 - 0.2493278387818177 I|> -->

### IQ quadratures

"IQ" splits the complex pointer trajectories into the individual I- and Q-quadrature InterpolatingFunctions:

```wl
dr["IQ"]
```
<!-- => <|\[Ellipsis]|> -->

---

Each quadrature is real-valued and callable at any time t (s):

```wl
dr["IQ"]["I0"]
```
<!-- => InterpolatingFunction[<|\[Ellipsis]|>] -->

---

Use the nested-access form for one-shot extraction:

```wl
dr["IQ", "I0"]
```
<!-- => InterpolatingFunction[<|\[Ellipsis]|>] -->

---

"IQPlot" plots both pointer-state trajectories in the IQ plane:

```wl
dr["IQPlot"]
```

### Intracavity photon number

"PhotonNumber" is <|"0", "1"|> with intracavity |α(t)|^2 for each qubit state:

```wl
dr["PhotonNumber"]
```
<!-- => <|\[Ellipsis]|> -->

---

Sample at end of readout:

```wl
dr["PhotonNumber", "0"][2.0*^-6]
```
<!-- => 1.016023 -->

---

"MaxPhotonNumber" is the peak intracavity photon number reached during the pulse (relevant for ncrit / dispersive validity):

```wl
dr["MaxPhotonNumber"]
```
<!-- => 2.807527 -->

---

"CriticalPhotonNumber" is ncrit = Δ^2/(4g^2) extracted from the system; the dispersive approximation breaks down above ncrit:

```wl
dr["CriticalPhotonNumber"]
```
<!-- => 20.25 -->

---

"PhotonPlot" plots both intracavity photon-number traces:

```wl
dr["PhotonPlot"]
```

### Separation and SNR

"Separation" is the time-dependent IQ-plane distance |α0(t) − α1(t)|. It starts at zero (both pointer states begin at the cavity vacuum) and saturates at the steady-state SNR:

```wl
dr["Separation"][2.0*^-6]
```
<!-- => 1.987616 -->

---

"SNR" is the steady-state value of "Separation", |α0 − α1|ss. It is the natural figure of merit for dispersive readout fidelity (proportional to the matched-filter discriminator gap):

```wl
dr["SNR"]
```
<!-- => 2.176672 -->

---

"SeparationPlot" plots the separation trace over the readout pulse:

```wl
dr["SeparationPlot"]
```

### Physical parameters

"Chi" is the dispersive shift in rad/s; "ChiHz" is χ/2π in Hz:

```wl
{dr["Chi"], dr["ChiHz"]}
```
<!-- => {-1.37133*^7, -2.18254*^6} -->

---

Same convention for "Kappa" (rad/s) and "KappaHz" (Hz):

```wl
{dr["Kappa"], dr["KappaHz"]}
```
<!-- => {2*^6 \[Pi], 1*^6} -->

---

"EpsilonMax" is the effective peak drive amplitude in rad/s (already includes any ScaledPulse factor):

```wl
dr["EpsilonMax"]
```
<!-- => 3.14159*^7 -->

---

"ReadoutDuration" is the total pulse duration (seconds):

```wl
dr["ReadoutDuration"]
```
<!-- => 2.*^-6 -->

---

"Parameters" bundles the core physical parameters into one Association for convenient table display or further processing:

```wl
dr["Parameters"]
```
<!-- => <|\[Ellipsis]|> -->

### Plotting helpers

"Plot" bundles IQ, photon-number, and separation plots into one Association - each entry is the corresponding individual plot:

```wl
dr["Plot"]
```
<!-- => <|\[Ellipsis]|> -->

---

Pass plotting options through the property accessor; they forward to the underlying ListLinePlot:

```wl
dr["IQPlot", PlotStyle -> Thick, ImageSize -> 400]
```

### Summary, introspection, diagnostics

"Summary" is the one-line stringification used in the summary box:

```wl
dr["Summary"]
```
<!-- => "DispersiveReadout: \[Chi]/2\[Pi] = -2.18 MHz, \[Kappa]/2\[Pi] = 1 \ MHz, T_read = 2.0 \[Mu]s, SNR = 2.177" -->

---

"Properties" enumerates every accessible property name; "PropertyGuide" returns a Dataset documenting each:

```wl
dr["PropertyGuide"]
```
<!-- => Dataset[\[Ellipsis]] -->

---

"Warnings" lists the physics warnings issued at construction time. An empty list means the parameters are inside the dispersive regime and well within ncrit:

```wl
dr["Warnings"]
```
<!-- => {} -->

## Possible Issues

Driving too hard pushes the cavity above the critical photon number and breaks the dispersive approximation. DispersiveReadout fires a warning and records "ExceedsNCrit":

```wl
strong = DispersiveReadout[sys, ScaledPulse[p, 4.0]]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

---

Inspect the warnings list:

```wl
strong["Warnings"]
```
<!-- => {"ExceedsNCrit"} -->

---

Readout durations shorter than the cavity ring-up time (2/κ) cause incomplete pointer separation. The "ShortReadout" warning fires and SNR remains below the steady-state value:

```wl
shortRO = 
 DispersiveReadout[sys, Pulse["FlatTop", 100, "RiseTime" -> 20]]
```
<!-- => DispersiveReadout[<|\[Ellipsis]|>] -->

---

And the recorded warnings:

```wl
shortRO["Warnings"]
```
<!-- => {"ShortReadout"} -->

---

If the dispersive shift is exactly zero (e.g. when the transmon anharmonicity vanishes), the two pointer states overlap and readout cannot discriminate the qubit at all; "NegligibleChi" fires.

---

Default TransmonSystem parameters trigger the Purcell warning. Use the construction in Basic Examples (with shortened T1, T2) or reduce the coupling to silence it while you study the semiclassical readout in isolation.

---

When the coupling is so large that the qubit-cavity detuning is small compared to g, the system leaves the dispersive regime and DispersiveReadout::nondispersive fires. The summary cells still compute, but the perturbative expressions for chi, alpha_0, alpha_1 are no longer valid:

```wl
DispersiveReadout[
 TransmonSystem["Coupling" -> 600*^6, 
  "ResonatorFrequency" -> 5.5*^9], p]
```
<!-- => (* DispersiveReadout::nondispersive emitted *) -->

## Neat Examples

Phase-space portrait of the two pointer states over the entire readout pulse: ParametricPlot[{ α0(t), α1(t) }, t ∈ [0, Tread]] traces the trajectories from the vacuum to their steady-state positions. Layering this with the cavity’s coherent-state disks gives a textbook cQED readout schematic.

---

Side-by-side SNR scans over both g and κ reveal the competing optimization: larger χ ∼ g^2/Δ increases the pointer separation, but a wider κ reaches steady state faster. The product g^2 κ is what the dispersive readout maximizes.
