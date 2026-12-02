---
Template: Symbol
Name: TransmonPhysics
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonPhysics
Keywords: [transmon, qubit dynamics, Lindblad, Bloch equation, dispersive readout, Jaynes-Cummings, Duffing model, FastDuffing, circuit QED, NDSolve, sweep, Chebyshev acceleration]
SeeAlso: [TransmonSystem, PulseSequence, Pulse, Sweep, BuildTimeline, Timeline, DispersiveReadout, TransmonPhysicsFit, NDSolve]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonPhysics]()[*sys*,*seq*]</code> runs the quantum dynamics on a pulse sequence (single shot) and returns a [TransmonPhysics]() result.

<code>[TransmonPhysics]()[*sys*,*seq*,*sweep*]</code> runs with a parameter *sweep*; the result's "Populations" / "PredictedIQ" carry one value per sweep point.

<code>[TransmonPhysics]()[*sys*,*seq*,{$sweep_{1}$,$sweep_{2}$}]</code> runs over the Cartesian product of two sweeps; results are flattened in row-major order.

<code>[TransmonPhysics]()[*spec*]</code> runs from an [Association]() spec with keys "System", "Sequence", and (optional) "Sweep".

<code>[TransmonPhysics]()[*timeline*]</code> runs from a pre-built [Timeline]() object.

<code>[TransmonPhysics]()[*timeline*,*sys*]</code> runs from a [Timeline]() and uses the physics parameters carried on *sys*.

<code>[TransmonPhysics]()[*seq*,*sys*]</code> reversed-argument alias; identical semantics to [TransmonPhysics]()[*sys*,*seq*].

## Details & Options

- All angular frequencies (`"OmegaMax"`, `"g"`, `"Chi"`, `"Kappa"`, `"EpsilonMax"`, `"Delta"`, `"Anharmonicity"`, `"DetuningQubit"`, `"DetuningResonator"`) are in rad/s. Coherence times (`"T1"`, `"T2"`) are in seconds. Pulse durations passed in [PulseSequence]() are in nanoseconds.
- The result is wrapped in [TransmonPhysics]()[…]. Access an individual property with <code>[result]()["Key"]</code>. Use <code>[result]()["Properties"]</code> to list every available key, and <code>[result]()["PropertyGuide"]</code> for a documented [Dataset]().
- Five physics models are available, selected via the `"Model"` option:

|   |   |
|---|---|
| "QubitOnly" | 2x2 Bloch equations; fastest tier. |
| "Dispersive" | $\chi \sigma_{z}\hat{n}$ Lindblad on a qubit $\otimes $ cavity Hilbert space (perturbative). |
| "JaynesCummings" | Full $g(a^{\dagger }\sigma^{-}+a\sigma^{+})$ Lindblad (exact qubit-cavity coupling). |
| "Duffing" | Multilevel transmon with anharmonicity $\alpha $ on a joint qubit $\otimes $ cavity space (full NDSolve). |
| "FastDuffing" | Reduced-Hilbert multilevel transmon; the cavity Lamb shift $g^{2}/\Delta $ is folded into an effective `"DetuningQubit"` and the Lindblad is propagated via [MatrixExp]() (typically 1000-3000x faster than `"Duffing"` with ~5% agreement on populations). |

- When called with a [TransmonSystem](), physics parameters (`"OmegaMax"`, `"T1"`, `"T2"`, `"g"`, `"Chi"`, `"Kappa"`, `"EpsilonMax"`, `"NMax"`, `"Delta"`, `"Anharmonicity"`, `"CriticalPhotonNumber"`, `"DetuningResonator"`) are extracted automatically. User-supplied options override system defaults via last-wins merge.
- Solver defaults: the `"QubitOnly"` model uses Method `"StiffnessSwitching"` with AccuracyGoal 8; cavity models (`"Dispersive"`, `"JaynesCummings"`, `"Duffing"`) use Method `"Adams"` with AccuracyGoal 7, optimised for the oscillatory rotating-frame Liouvillian. Any option understood by [NDSolveValue]() (Method, AccuracyGoal, PrecisionGoal, MaxSteps, etc.) is forwarded via [FilterRules]().
- Parameter sweeps over `"OmegaMax"` or `"Amplitude"` transparently use a Chebyshev-Lobatto / barycentric interpolation: NDSolve runs at a small node set, then the full grid is evaluated in O(n) per target. Control via `"ChebyshevNodes"` ` ` [Automatic]() | [None]() | `n_Integer`. Time-dependent trajectories are NOT retained under acceleration; add `"RetainTrajectories"True` to disable it.
- The `"Dispersive"` model emits parameter-sanity messages: `TransmonPhysics::dispchi` when `"Chi"` is zero, `TransmonPhysics::dispratio` when $g/|\Delta |$ exceeds 0.1, and `TransmonPhysics::dispphoton` when the estimated steady-state photon number approaches `n_crit`. Warnings do not abort the simulation; the solver returns results alongside them.
- Two-argument property access supports time-resolved trajectories and state fidelities: <code>[result]()["Solution", i]</code> returns the *i*-th sweep point's NDSolve substitution-rule list (QubitOnly) or rho(t) InterpolatingFunction (cavity models); <code>[result]()["Fidelity", target]</code> returns the state fidelity per sweep point against *target* (state vector or density matrix).
- The following options are available (defaults match a typical transmon with f01=5 GHz, T1=50 us, T2=30 us):

|   |   |   |
|---|---|---|
| "Model" | `"QubitOnly"` | physics model; one of "QubitOnly", "Dispersive", "JaynesCummings", "Duffing", "FastDuffing" |
| "OmegaMax" | $2\pi \cdot 30\cdot 10^{6}$ | peak Rabi frequency in rad/s |
| "T1" | $5\cdot 10^{-5}$ | energy-relaxation time in seconds |
| "T2" | $3\cdot 10^{-5}$ | total dephasing time in seconds |
| "DetuningQubit" | `0` | qubit-drive detuning in rad/s |
| "DetuningResonator" | `0` | resonator-readout detuning in rad/s |
| "g" | $2\pi \cdot 10^{8}$ | qubit-resonator coupling in rad/s (JaynesCummings and Duffing) |
| "Chi" | `0` | dispersive shift $\chi $ in rad/s (Dispersive only) |
| "Delta" | `0` | qubit-resonator detuning in rad/s (Dispersive parameter validation) |
| "CriticalPhotonNumber" | $\infty $ | n_crit threshold for the Dispersive dispphoton warning |
| "Kappa" | $2\pi \cdot 10^{6}$ | cavity decay rate $\kappa $ in rad/s |
| "EpsilonMax" | $2\pi \cdot 5\cdot 10^{6}$ | peak readout drive amplitude in rad/s |
| "NMax" | `5` | cavity Fock-space truncation dimension (cavity models) |
| "InitialState" | `"Ground"` | "Ground", "Excited", "Superposition", a thermal-mixture probability p in [0,1], or a Bloch vector {Rx,Ry,Rz} |
| "ICalibration" | <code>"Ground"1.,"Excited"-1.</code> | I-quadrature calibration for the QubitOnly model (linear interpolation against P1) |
| "QCalibration" | <code>"Ground"0.,"Excited"0.</code> | Q-quadrature calibration for the QubitOnly model |
| "NLevels" | `2` | transmon levels for Duffing / FastDuffing (>=3 to resolve leakage) |
| "Anharmonicity" | $-2\pi \cdot 220\cdot 10^{6}$ | transmon anharmonicity $\alpha $ in rad/s (Duffing / FastDuffing) |
| "WithCavity" | [True]() | include the g(b†a + b a†) JC coupling in Duffing / FastDuffing; False drops the cavity-induced Lamb shift |
| "ChebyshevNodes" | [Automatic]() | sweep acceleration: Automatic | None | n_Integer |
| "AdditionalEquations" | <code>{}</code> | extra WhenEvent or ODE terms injected into NDSolve |
| "ReturnEquations" | [False]() | if True, return the raw {eqs, vars, range, opts} instead of solving |
| "ReturnSolution" | [False]() | if True, return the raw NDSolve substitution-rule list with rho(t) InterpolatingFunctions |
| "ShowProgress" | [True]() | surface live percentage + ETA bars during long evaluations |
| "PopulationSampleTime" | [Automatic]() | override the auto-detected sample time for populations / Bloch vector / Leakage (seconds) |

## Basic Examples

Build the default transmon and a Gaussian drive followed by a readout:

```wl
sys = TransmonSystem[]
```

```wl
seq = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
result = TransmonPhysics[sys, seq]
```

---

Final populations of |0〉 and |1〉:

```wl
result["Populations"]
```
<!-- => <|"0" -> {0.08770918505131586`}, "1" -> {0.9122908149486841`}|> -->

---

The Bloch trajectory is recorded as an Association of InterpolatingFunctions over X, Y, Z (QubitOnly model):

```wl
Keys[result["BlochTrajectories"][[1]]]
```
<!-- => {"X", "Y", "Z"} -->

---

Plot the time-resolved Bloch components:

```wl
bloch = result["BlochTrajectories"][[1]]; tMax = 
 result["MaxTime"]; Plot[
 Evaluate[Through[Values[bloch][t]]], {t, 0, tMax}, 
 PlotLegends -> Keys[bloch], AxesLabel -> {"t (s)", "Bloch component"}, 
 PlotRange -> {-1, 1}]
```

---

List every available result property:

<!-- #| screenshot: true -->
```wl
result["Properties"]
```

## Scope

### Calling forms

Run from a TransmonSystem and a PulseSequence (canonical form):

```wl
sys = TransmonSystem[]
```

```wl
seq = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sys, seq]
```

---

Reversed-argument alias TransmonPhysics[seq, sys] is accepted for ergonomic chaining; the semantics are identical:

```wl
sysR = TransmonSystem[]
```

```wl
seqR = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[seqR, sysR]["Populations"]
```
<!-- => <|"0" -> {0.08770918505131586`}, "1" -> {0.9122908149486841`}|> -->

---

Run from a pre-built Timeline object (skip the BuildTimeline step):

```wl
sysT = TransmonSystem[]
```

```wl
seqT = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
tl = BuildTimeline[sysT, seqT]
```

```wl
TransmonPhysics[tl]["Populations"]
```
<!-- => <|"0" -> {0.09244080350317896`}, "1" -> {0.907559196496821`}|> -->

---

Run from an Association spec with keys System, Sequence, and (optional) Sweep:

```wl
sysA = TransmonSystem[]
```

```wl
seqA = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
spec = Association["System" -> sysA, "Sequence" -> seqA, 
  "Sweep" -> Sweep["OmegaMax", 2*Pi*Range[5, 30, 5]*10^6]]
```

```wl
Length[TransmonPhysics[spec, "ShowProgress" -> False]["Populations"][
  "1"]]
```
<!-- => 6 -->

### "QubitOnly" model

The default QubitOnly model integrates 2x2 Bloch equations and exposes the full Bloch trajectory:

```wl
sysQ = TransmonSystem[]
```

```wl
seqQ = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rQ = TransmonPhysics[sysQ, seqQ, "Model" -> "QubitOnly"]
```

```wl
{rQ["Populations"], Keys[rQ["BlochTrajectories"][[1]]]}
```
<!-- => {<|"0" -> {0.08770918505131586`}, "1" -> {0.9122908149486841`}|>, {"X",  "Y", "Z"}} -->

### "Dispersive" model

The Dispersive model adds a χ·σz·n term on a qubit⊗cavity space; "PhotonNumber" is available:

```wl
sysD = TransmonSystem[]
```

```wl
seqD = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rD = TransmonPhysics[sysD, seqD, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1.5*10^6, "Delta" -> 2*Pi*1*10^9, "g" -> 0, 
  "CriticalPhotonNumber" -> Infinity]
```

```wl
{rD["Populations"], rD["PhotonNumber"]}
```
<!-- => {<|"0" -> {0.08418593240486927`}, "1" -> {0.9158140675951307`}|>, {2.7552567857452805`}} -->

### "JaynesCummings" model

The JaynesCummings model uses the full g(a†σ- + aσ+) coupling and does not require Chi:

```wl
sysJ = TransmonSystem[]
```

```wl
seqJ = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rJ = TransmonPhysics[sysJ, seqJ, "Model" -> "JaynesCummings"]
```

```wl
{rJ["Populations"], rJ["PhotonNumber"]}
```
<!-- => {<|"0" -> {0.09026847628670165`}, "1" -> {0.9097315237132984`}|>, {0.07814229176831393`}} -->

### "Duffing" model

The Duffing model tracks NLevels transmon states with anharmonicity α; "Leakage" reports population beyond |1〉:

```wl
sysDu = TransmonSystem[]
```

```wl
seqDu = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rDu = TransmonPhysics[sysDu, seqDu, "Model" -> "Duffing", 
  "NLevels" -> 3, "ShowProgress" -> False]
```

```wl
{rDu["Populations"], rDu["Leakage"]}
```
<!-- => {<|"0" -> {0.29652777703001343`}, "1" -> {0.7034573130916159`}, "2" -> {0.00001490987836890862`}|>, {0.00001490987836890862`}} -->

### "FastDuffing" model

The FastDuffing model evolves only the NLevels x NLevels reduced density matrix; the cavity Lamb shift g^2/Δ is folded into an effective DetuningQubit, recorded as SolverDiagnostics["LambShift"]. Both drive quadratures are propagated, so a DRAG pulse suppresses leakage into the second level here just as in the full Duffing solver, to within the model's ~5% population accuracy:

```wl
sysFD = TransmonSystem[]
```

```wl
seqFD = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rFD = TransmonPhysics[sysFD, seqFD, "Model" -> "FastDuffing", 
  "NLevels" -> 3, "ShowProgress" -> False]
```

```wl
{rFD["Populations"], rFD["Leakage"], 
 rFD["SolverDiagnostics"]["LambShift"]}
```
<!-- => {<|"0" -> {0.3000769046908921`}, "1" -> {0.6999075761846272`}, "2" -> {0.000015519124479116974`}|>, {0.000015519124479116974`}, \ -6.981317007977316`*^7} -->

### Parameter sweeps

A single Sweep over an envelope-shape parameter; the result's Populations carry one entry per sweep point:

```wl
sysS = TransmonSystem[]
```

```wl
seqS = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rS = TransmonPhysics[sysS, seqS, Sweep["Amplitude", Range[0, 1, 0.1]], 
  "ShowProgress" -> False]
```

```wl
{rS["SweepKey"], rS["SweepPoints"], Length[rS["Populations"]["1"]]}
```
<!-- => {"Amplitude", 11, 11} -->

---

A two-Sweep call runs the Cartesian product and flattens the result in row-major order:

```wl
sysS2 = TransmonSystem[]
```

```wl
seqS2 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Delay[100], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rS2 = TransmonPhysics[sysS2, 
  seqS2, {Sweep["Amplitude", Range[0, 1, 0.5]], 
   Sweep["Wait", Range[100, 300, 100]]}, "ShowProgress" -> False]
```

```wl
{rS2["SweepPoints"], Length[rS2["Populations"]["1"]]}
```
<!-- => {9, 9} -->

### Property access

List every available property:

```wl
sysP = TransmonSystem[]
```

```wl
seqP = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rP = TransmonPhysics[sysP, seqP]
```

<!-- #| screenshot: true -->
```wl
rP["Properties"]
```

---

The PropertyGuide returns a Dataset documenting every property's type and meaning:

```wl
Head[rP["PropertyGuide"]]
```
<!-- => Dataset -->

---

Two-argument access: result["Solution", i] returns the NDSolve substitution-rule list for sweep point i (for QubitOnly: three rules over the Bloch components; for cavity models: the rho(t) InterpolatingFunction):

```wl
Length[rP["Solution", 1]]
```
<!-- => 3 -->

---

result["Fidelity", target] returns the state fidelity per sweep point against a target state vector or density matrix:

```wl
rP["Fidelity", {0, 1}]
```
<!-- => {0.9122908149486844`} -->

---

Computed properties (Magnitude, Phase, Purity, VonNeumannEntropy, MaxTime) are evaluated on demand:

```wl
{rP["Magnitude"], rP["Phase"], rP["Purity"], rP["VonNeumannEntropy"], 
 rP["MaxTime"]}
```
<!-- => {{0.8245816298973683`}, {3.141592653589793`}, {0.9909124728533003`}, \ {0.029154728267572795`}, 5.000000000000001`*^-7} -->

## Generalizations and Extensions

### Timeline bridge

TransmonPhysics[timeline] is equivalent to TransmonPhysics[BuildTimeline[sys, seq]]; both round-trip through the Timeline data structure:

```wl
sysG = TransmonSystem[]
```

```wl
seqG = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysG, seqG]["Populations"] === 
 TransmonPhysics[BuildTimeline[sysG, seqG]]["Populations"]
```
<!-- => True -->

### AdditionalEquations injection

Inject a custom WhenEvent into the QubitOnly Bloch ODE: flip Rx at t=40 ns (an effective spin-echo refocus):

```wl
sysE = TransmonSystem[]
```

```wl
seqE = PulseSequence[{Drive[Pulse["Gaussian", 80, "Sigma" -> 20], 
    "Qubit"]}]
```

```wl
rE = TransmonPhysics[sysE, seqE, 
  "AdditionalEquations" -> {WhenEvent[$t == 
      40/10^9, $Rx[$t] -> -$Rx[$t]]}]
```

```wl
rE["Populations"]
```
<!-- => <|"0" -> {0.054045015279190034`}, "1" -> {0.94595498472081`}|> -->

### ReturnEquations and ReturnSolution

ReturnEquations -> True short-circuits the solver and returns the raw {eqs, dependent vars, time range, NDSolve options}:

```wl
sysR = TransmonSystem[]
```

```wl
seqR = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
Head[TransmonPhysics[sysR, seqR, "ReturnEquations" -> True]]
```
<!-- => List -->

---

ReturnSolution -> True returns the wrapped result whose Solutions field carries the NDSolve InterpolatingFunctions directly:

```wl
sysR2 = TransmonSystem[]
```

```wl
seqR2 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
rRS = TransmonPhysics[sysR2, seqR2, "ReturnSolution" -> True]
```

```wl
{Head[rRS], Head[rRS["Solutions"][[1]]]}
```
<!-- => {TransmonPhysics, Symbol} -->

## Options

### "Model"

Switch between physics tiers; each model uses a different Hilbert space and equations of motion:

```wl
sysM = TransmonSystem[]
```

```wl
seqM = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysM, seqM, "Model" -> "JaynesCummings"]["Populations"]
```
<!-- => <|"0" -> {0.09026847628670165`}, "1" -> {0.9097315237132984`}|> -->

### "OmegaMax"

Peak Rabi drive amplitude in rad/s. Halving it gives a shorter rotation for the same pulse shape:

```wl
sysO = TransmonSystem[]
```

```wl
seqO = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysO, seqO, "OmegaMax" -> 2*Pi*15*10^6]["Populations"]
```
<!-- => <|"0" -> {0.36161085301998963`}, "1" -> {0.6383891469800104`}|> -->

### "T1"

A very short T1 erodes the excited-state population by the end of the pulse. Pair short T1 with a T2 of at most 2T1 to stay within the quantum coherence bound:

```wl
sysT1 = TransmonSystem[]
```

```wl
seqT1 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysT1, seqT1, "T1" -> 1/10^6, 
  "T2" -> 1/10^6]["Populations"]
```
<!-- => <|"0" -> {0.4312004447310732`}, "1" -> {0.5687995552689268`}|> -->

### "T2"

The pure-dephasing rate is GammaPhi = 1/T2 - 1/(2 T1); short T2 broadens the in-plane components:

```wl
sysT2 = TransmonSystem[]
```

```wl
seqT2 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysT2, seqT2, "T2" -> 1/10^6]["Populations"]
```
<!-- => <|"0" -> {0.09556308812326275`}, "1" -> {0.9044369118767372`}|> -->

### "DetuningQubit"

Nonzero detuning rotates the Bloch vector about z; the on-axis P1 drops as the drive is no longer on resonance:

```wl
sysDQ = TransmonSystem[]
```

```wl
seqDQ = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysDQ, seqDQ, 
  "DetuningQubit" -> 2*Pi*5*10^6]["Populations"]
```
<!-- => <|"0" -> {0.15364414068642973`}, "1" -> {0.8463558593135703`}|> -->

### "DetuningResonator"

The cavity-drive detuning in the rotating frame; relevant only for cavity models. Demonstrated on the Dispersive model (the JC Lamb-shift correction is sensitive to combinations of g and DeltaR; see "g" and "Delta" below):

```wl
sysDR = TransmonSystem[]
```

```wl
seqDR = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysDR, seqDR, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1.5*10^6, "g" -> 0, 
  "CriticalPhotonNumber" -> Infinity, 
  "DetuningResonator" -> 2*Pi*0.5*10^6]["Populations"]
```
<!-- => <|"0" -> {0.08418812846946944`}, "1" -> {0.9158118715305306`}|> -->

### "g"

Qubit-resonator coupling for the JaynesCummings and Duffing models. Larger g enhances cavity-induced effects:

```wl
sysG = TransmonSystem[]
```

```wl
seqG = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysG, seqG, "Model" -> "JaynesCummings", 
  "g" -> 2*Pi*50*10^6]["Populations"]
```
<!-- => <|"0" -> {0.0856868821344321`}, "1" -> {0.9143131178655679`}|> -->

### "Chi"

Dispersive shift χ·σz·n in rad/s for the Dispersive model. Higher Chi means a larger qubit-state-dependent cavity shift:

```wl
sysChi = TransmonSystem[]
```

```wl
seqChi = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysChi, seqChi, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*2*10^6, "Delta" -> 2*Pi*1*10^9, "g" -> 0, 
  "CriticalPhotonNumber" -> Infinity]["PhotonNumber"]
```
<!-- => {2.753235253259536`} -->

### "Delta"

Bare qubit-resonator detuning used by the Dispersive model only for the g/|Δ| sanity check:

```wl
sysDe = TransmonSystem[]
```

```wl
seqDe = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysDe, seqDe, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1*10^6, "Delta" -> 2*Pi*1*10^9, "g" -> 0, 
  "CriticalPhotonNumber" -> Infinity]["Populations"]
```
<!-- => <|"0" -> {0.08418592931119329`}, "1" -> {0.9158140706888067`}|> -->

### "CriticalPhotonNumber"

Threshold above which the Dispersive approximation breaks down; used to fire TransmonPhysics::dispphoton:

```wl
sysCN = TransmonSystem[]
```

```wl
seqCN = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysCN, seqCN, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1*10^6, "Delta" -> 2*Pi*1*10^9, "g" -> 0, 
  "CriticalPhotonNumber" -> 30.]["Populations"]
```
<!-- => <|"0" -> {0.08418592931119329`}, "1" -> {0.9158140706888067`}|> -->

### "Kappa"

Cavity decay rate κ; larger Kappa shortens the photon lifetime and reduces the steady-state photon number:

```wl
sysK = TransmonSystem[]
```

```wl
seqK = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysK, seqK, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1.5*10^6, "Delta" -> 2*Pi*1*10^9, "g" -> 0, 
  "Kappa" -> 2*Pi*2*10^6, 
  "CriticalPhotonNumber" -> Infinity]["PhotonNumber"]
```
<!-- => {2.7089690716173678`} -->

### "EpsilonMax"

Peak readout drive amplitude; cavity models only (the QubitOnly P1 is unaffected):

```wl
sysEM = TransmonSystem[]
```

```wl
seqEM = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysEM, seqEM, "Model" -> "JaynesCummings", 
  "EpsilonMax" -> 2*Pi*2*10^6]["PhotonNumber"]
```
<!-- => {0.018347820148375597`} -->

### "NMax"

Truncation of the cavity Fock space; raise it when Chi or EpsilonMax become large:

```wl
sysNM = TransmonSystem[]
```

```wl
seqNM = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysNM, seqNM, "Model" -> "JaynesCummings", 
  "NMax" -> 8]["Populations"]
```
<!-- => <|"0" -> {0.0902820679586559`}, "1" -> {0.9097179320413441`}|> -->

### "InitialState"

Initial state: "Ground" (default), "Excited", "Superposition", or a thermal-mixture probability p in [0,1]:

```wl
sysIS = TransmonSystem[]
```

```wl
seqIS = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysIS, seqIS, 
  "InitialState" -> "Excited"]["Populations"]
```
<!-- => <|"0" -> {0.9166677332928566`}, "1" -> {0.08333226670714339`}|> -->

---

A thermal-mixture initial state simulates residual excited population:

```wl
sysTh = TransmonSystem[]
```

```wl
seqTh = PulseSequence[{Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], 
    "Resonator"]}]
```

```wl
TransmonPhysics[sysTh, seqTh, "InitialState" -> 0.05]["Populations"]
```
<!-- => <|"0" -> {0.9501996005328004`}, "1" -> {0.04980039946719955`}|> -->

### "ICalibration" and "QCalibration"

I/Q quadrature calibration for the QubitOnly model; PredictedIQ linearly interpolates these reference points against P1:

```wl
sysCal = TransmonSystem[]
```

```wl
seqCal = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysCal, seqCal, 
  "ICalibration" -> Association["Ground" -> 2., "Excited" -> -2.], 
  "QCalibration" -> 
   Association["Ground" -> 0.5, "Excited" -> -0.5]]["PredictedIQ"]
```
<!-- => <|"I" -> {-1.6302367859872842`}, "Q" -> {-0.40755919649682104`}|> -->

### "NLevels"

Number of transmon levels for the Duffing / FastDuffing model. NLevels>=3 lets you resolve leakage into |2〉:

```wl
sysNL = TransmonSystem[]
```

```wl
seqNL = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysNL, seqNL, "Model" -> "Duffing", "NLevels" -> 4, 
  "ShowProgress" -> False]["Populations"]
```
<!-- => <|"0" -> {0.2963280987465647`}, "1" -> {0.7036570021158806`}, "2" -> {0.000014898750764757585`}, "3" -> {3.867880462935187`*^-10}|> -->

### "Anharmonicity"

Smaller |α| increases leakage to higher transmon levels (Duffing / FastDuffing):

```wl
sysAn = TransmonSystem[]
```

```wl
seqAn = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysAn, seqAn, "Model" -> "Duffing", "NLevels" -> 3, 
  "Anharmonicity" -> -2*Pi*100*10^6, 
  "ShowProgress" -> False]["Leakage"]
```
<!-- => {0.00006506434992794479`} -->

### "WithCavity"

Setting WithCavity->False drops the g(b†a + b a†) Jaynes-Cummings coupling from the Duffing / FastDuffing Hamiltonian. The recorded LambShift goes to zero:

```wl
sysWC = TransmonSystem[]
```

```wl
seqWC = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
{TransmonPhysics[sysWC, seqWC, "Model" -> "FastDuffing", 
    "NLevels" -> 3, "WithCavity" -> True, "ShowProgress" -> False][
   "SolverDiagnostics"]["LambShift"], 
 TransmonPhysics[sysWC, seqWC, "Model" -> "FastDuffing", 
    "NLevels" -> 3, "WithCavity" -> False, "ShowProgress" -> False][
   "SolverDiagnostics"]["LambShift"]}
```
<!-- => {-6.981317007977316`*^7, 0.`} -->

### "ChebyshevNodes"

Sweep acceleration: by default a small set of Chebyshev-Lobatto nodes is solved and the full grid is barycentric-interpolated. Setting None disables it (one NDSolve per sweep point):

```wl
sysCh = TransmonSystem[]
```

```wl
seqCh = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
rCh = TransmonPhysics[sysCh, seqCh, 
  Sweep["Amplitude", Range[0, 1, 0.05]], "ChebyshevNodes" -> None, 
  "ShowProgress" -> False]
```

```wl
Length[rCh["Populations"]["1"]]
```
<!-- => 21 -->

### "AdditionalEquations"

Inject extra equations into NDSolve. QubitOnly placeholders $Rx, $Ry, $Rz, $t map to the Bloch components; cavity models use $rho and $t:

```wl
sysAE = TransmonSystem[]
```

```wl
seqAE = PulseSequence[{Drive[Pulse["Gaussian", 80, "Sigma" -> 20], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysAE, seqAE, 
  "AdditionalEquations" -> {WhenEvent[$t == 
      40/10^9, $Rx[$t] -> -$Rx[$t]]}]["Populations"]
```
<!-- => <|"0" -> {0.054045015279190034`}, "1" -> {0.94595498472081`}|> -->

### "ReturnEquations"

Return the raw {eqs, dependent vars, time range, NDSolve options} that would be passed to NDSolve:

```wl
sysRE = TransmonSystem[]
```

```wl
seqRE = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
Head[TransmonPhysics[sysRE, seqRE, "ReturnEquations" -> True]]
```
<!-- => List -->

### "ReturnSolution"

Return the wrapped result whose Solutions slot carries the NDSolve InterpolatingFunctions directly:

```wl
sysRS = TransmonSystem[]
```

```wl
seqRS = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
rRS = TransmonPhysics[sysRS, seqRS, "ReturnSolution" -> True]
```

```wl
Head[rRS["Solutions"][[1]]]
```
<!-- => Symbol -->

### "ShowProgress"

Surface live percentage + ETA bars during long evaluations. Pass False in tests or batched scripts:

```wl
sysSP = TransmonSystem[]
```

```wl
seqSP = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysSP, seqSP, "Model" -> "Duffing", "NLevels" -> 3, 
   "ShowProgress" -> False]["Populations"]["1"]
```
<!-- => {0.7034573130916159`} -->

### "PopulationSampleTime"

Override the auto-detected time at which populations / Bloch vector / Leakage are sampled (in seconds). Useful for inspecting populations mid-drive:

```wl
sysPS = TransmonSystem[]
```

```wl
seqPS = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysPS, seqPS, 
  "PopulationSampleTime" -> 20/10^9]["Populations"]
```
<!-- => <|"0" -> {0.08770918505131586`}, "1" -> {0.9122908149486841`}|> -->

### NDSolve pass-through options

Any option understood by NDSolveValue (Method, AccuracyGoal, PrecisionGoal, MaxSteps, MaxStepFraction, MaxStepSize, StartingStepSize, EvaluationMonitor, StepMonitor, WorkingPrecision, NormFunction, InterpolationOrder, Compiled, DependentVariables, DiscreteVariables, InitialSeeding) is forwarded via FilterRules:

```wl
sysND = TransmonSystem[]
```

```wl
seqND = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysND, seqND, AccuracyGoal -> 10, 
  Method -> "Adams"]["Populations"]
```
<!-- => <|"0" -> {0.09244080350317896`}, "1" -> {0.907559196496821`}|> -->

## Applications

### Power Rabi

Vary the drive amplitude and watch P1 oscillate; the response is a sinusoidal function of the integrated rotation angle:

```wl
sysPR = TransmonSystem["T1" -> 50/10^6, "T2" -> 30/10^6, 
  "OmegaMax" -> 2*Pi*42*10^6]
```

```wl
seqPR = PulseSequence[{Drive[Pulse["Gaussian", 20, "Sigma" -> 5], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rPR = TransmonPhysics[sysPR, seqPR, 
  Sweep["Amplitude", Range[0, 1, 0.05]], "ShowProgress" -> False]
```

```wl
rPR["Plot"]
```

### T1 relaxation

Prepare |1〉, sweep an idle Wait, and watch the exponential decay back to |0〉:

```wl
sysT1A = TransmonSystem["T1" -> 20/10^6, "T2" -> 10/10^6, 
  "OmegaMax" -> 2*Pi*42*10^6]
```

```wl
seqT1A = PulseSequence[{Drive[Pulse["Gaussian", 20, "Sigma" -> 5], 
    "Qubit"], Delay[100], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rT1A = TransmonPhysics[sysT1A, seqT1A, 
  Sweep["Wait", Range[100, 60000, 2000]], "ShowProgress" -> False]
```

```wl
rT1A["Plot"]
```

### Ramsey fringes

A π/2 - delay - π/2 sequence with a slightly detuned drive: fringes oscillate at the qubit-drive detuning and decay with T2*:

```wl
sysRm = TransmonSystem["T1" -> 50/10^6, "T2" -> 30/10^6, 
  "OmegaMax" -> 2*Pi*42*10^6]
```

```wl
halfPulse = Amplitude[0.5][Pulse["Gaussian", 20, "Sigma" -> 5]]
```

```wl
seqRm = PulseSequence[{Drive[halfPulse, "Qubit"], Delay[100], 
   Drive[halfPulse, "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rRm = TransmonPhysics[sysRm, seqRm, 
  Sweep["Wait", Range[100, 4000, 100]], 
  "DetuningQubit" -> 2*Pi*1*10^6, "ShowProgress" -> False]
```

```wl
rRm["Plot"]
```

### Purity and entropy decay

A superposition state decoheres during an idle window; Purity drops from 1 and VonNeumannEntropy rises from 0:

```wl
sysPu = TransmonSystem[]
```

```wl
halfPulsePu = Amplitude[0.5][Pulse["Gaussian", 20, "Sigma" -> 5]]
```

```wl
seqPu = PulseSequence[{Drive[halfPulsePu, "Qubit"], Delay[200], 
   Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rPu = TransmonPhysics[sysPu, seqPu, 
  Sweep["Wait", Range[200, 30000, 2000]], "ShowProgress" -> False]
```

```wl
{Take[rPu["Purity"], 5], Take[rPu["VonNeumannEntropy"], 5]}
```
<!-- => {{0.9911281806873364`, 0.9517937539493746`, 0.9186714695569491`, 0.8909568311279099`, 0.8679449467328317`}, {0.02856735075290975`, 0.11585701836394949`, 0.17570909722436112`, 0.2210677227310579`, 0.2564233346775113`}} -->

### Dispersive readout discrimination

Run the JaynesCummings model from ground vs prepared-excited; the cavity photon numbers differ substantially, which is what enables single-shot discrimination:

```wl
sysRD = TransmonSystem[]
```

```wl
seqGnd = PulseSequence[{Readout[
    Pulse["FlatTop", 500, "RiseTime" -> 10], "Resonator"]}]
```

```wl
seqExc = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 500, "RiseTime" -> 10], "Resonator"]}]
```

```wl
rGnd = TransmonPhysics[sysRD, seqGnd, "Model" -> "JaynesCummings"]
```

```wl
rExc = TransmonPhysics[sysRD, seqExc, "Model" -> "JaynesCummings"]
```

```wl
{rGnd["PhotonNumber"], rExc["PhotonNumber"]}
```
<!-- => {{0.3098952883566914`}, {0.3432961682482393`}} -->

### FastDuffing speedup vs Duffing

FastDuffing trades a ~5% population accuracy hit for a 1000-3000x speedup, by dropping the cavity from the Hilbert space and propagating via MatrixExp:

```wl
sysFD2 = TransmonSystem[]
```

```wl
seqFD2 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
{tFull, rFull} = 
 AbsoluteTiming[
  TransmonPhysics[sysFD2, seqFD2, "Model" -> "Duffing", 
   "NLevels" -> 3, "ShowProgress" -> False]]
```

```wl
{tFast, rFast} = 
 AbsoluteTiming[
  TransmonPhysics[sysFD2, seqFD2, "Model" -> "FastDuffing", 
   "NLevels" -> 3, "ShowProgress" -> False]]
```

```wl
{tFull, tFast, Round[tFull/tFast], rFull["Populations"]["1"], 
 rFast["Populations"]["1"]}
```
<!-- => {20.477666`, 0.005684`, 3603, {0.7034573130916159`}, \ {0.6999075761846272`}} -->

## Properties and Relations

### Timeline round-trip

TransmonPhysics[sys, seq] is equivalent to TransmonPhysics[BuildTimeline[sys, seq]]; both round-trip through the Timeline data structure:

```wl
sysPR1 = TransmonSystem[]
```

```wl
seqPR1 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysPR1, seqPR1]["Populations"] === 
 TransmonPhysics[BuildTimeline[sysPR1, seqPR1]]["Populations"]
```
<!-- => True -->

### Timeline + TransmonSystem reuses system defaults

The Timeline + TransmonSystem signature merges the timeline's pulse-shape data with the TransmonSystem's physics defaults:

```wl
sysPR2 = TransmonSystem[]
```

```wl
seqPR2 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[BuildTimeline[sysPR2, seqPR2], sysPR2]["Populations"]
```
<!-- => <|"0" -> {0.09244080350317896`}, "1" -> {0.907559196496821`}|> -->

### Density matrix access

The final density matrix (2x2 for QubitOnly) is exposed via FinalDensityMatrices:

```wl
sysPR3 = TransmonSystem[]
```

```wl
seqPR3 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
MatrixForm[TransmonPhysics[sysPR3, seqPR3]["FinalDensityMatrices"][[1]]]
```
<!-- => ({  {0.09244080350317896`, 0.` - 0.272351994713185` I},  {0.` + 0.272351994713185` I, 0.907559196496821`}  }) -->

## Possible Issues

### undefprop

Asking for a property name the result does not expose fires TransmonPhysics::undefprop and returns Missing["NotAvailable"]:

```wl
sysPI = TransmonSystem[]
```

```wl
seqPI = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
rPI = TransmonPhysics[sysPI, seqPI]
```

```wl
rPI["BogusKey"]
```
<!-- => Missing["KeyAbsent", "BogusKey"] -->

### failprop

TransmonPhysics::failprop reports a property that exists in the result's PropertyGuide but whose downstream computation failed (for example, a downstream symbol returning $Failed for the given configuration). Inspect result["SolverDiagnostics"]["Warnings"] for the upstream message.

### t2limit

T2 > 2 T1 violates the quantum coherence bound; pure dephasing is clipped to zero with a TransmonPhysics::t2limit warning:

```wl
sysT2L = TransmonSystem[]
```

```wl
seqT2L = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
TransmonPhysics[sysT2L, seqT2L, "T1" -> 10/10^6, 
  "T2" -> 30/10^6]["Populations"]
```
<!-- => <|"0" -> {0.12615803343464171`}, "1" -> {0.8738419665653583`}|> -->

### dispchi

The Dispersive model requires a nonzero Chi; supplying Chi -> 0 fires TransmonPhysics::dispchi (the qubit-cavity interaction is then trivial):

```wl
sysDC = TransmonSystem[]
```

```wl
seqDC = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysDC, seqDC, "Model" -> "Dispersive", "Chi" -> 0, 
  "g" -> 0]["Populations"]
```
<!-- => <|"0" -> {0.08418592330747865`}, "1" -> {0.9158140766925214`}|> -->

### dispratio

When the dispersive ratio g/|Δ| exceeds 0.1 the dispersive approximation may be inaccurate; TransmonPhysics::dispratio warns and proceeds. Switch to JaynesCummings for full coupling:

```wl
sysDR2 = TransmonSystem[]
```

```wl
seqDR2 = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysDR2, seqDR2, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1*10^6, "g" -> 2*Pi*100*10^6, 
  "Delta" -> 2*Pi*100*10^6]["Populations"]
```
<!-- => <|"0" -> {0.08418592931119329`}, "1" -> {0.9158140706888067`}|> -->

### dispphoton

When the estimated steady-state photon number approaches the critical photon number, the dispersive approximation breaks down and TransmonPhysics::dispphoton warns:

```wl
sysDP = TransmonSystem["CriticalPhotonNumber" -> 5.]
```

```wl
seqDP = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysDP, seqDP, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1*10^6, "g" -> 0, 
  "EpsilonMax" -> 2*Pi*50*10^6]["Populations"]
```
<!-- => <|"0" -> {0.08418422285229521`}, "1" -> {0.9158157771477048`}|> -->

### dispinfo

Supplying a nonzero g together with the dispersive Chi fires TransmonPhysics::dispinfo as a reminder that g is not used in the dispersive Hamiltonian (only χ·σz·n enters):

```wl
sysDI = TransmonSystem[]
```

```wl
seqDI = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"], Sync["Qubit", "Resonator"], 
   Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}]
```

```wl
TransmonPhysics[sysDI, seqDI, "Model" -> "Dispersive", 
  "Chi" -> 2*Pi*1*10^6, "g" -> 2*Pi*100*10^6]["Populations"]
```
<!-- => <|"0" -> {0.08418592931119329`}, "1" -> {0.9158140706888067`}|> -->

### solvefail

When NDSolve cannot converge (typically when an option value is symbolic and fails the NumericQ guard inside the solver) TransmonPhysics::solvefail fires and the result falls back to a ground-state placeholder. Inspect result["SolverDiagnostics"]["Warnings"] for the NDSolve message.

### notrajectory

Asking for trajectories on a sweep run that uses Chebyshev acceleration fires TransmonPhysics::notrajectory; the time-dependent trajectory data is not retained. Force Chebyshev with an explicit node count to demonstrate:

```wl
sysNT = TransmonSystem[]
```

```wl
seqNT = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], 
    "Qubit"]}]
```

```wl
rNT = TransmonPhysics[sysNT, seqNT, 
  Sweep["Amplitude", Range[0, 1, 0.1]], "ChebyshevNodes" -> 5, 
  "ShowProgress" -> False]
```

```wl
rNT["BlochTrajectories"]
```
<!-- => {} -->
