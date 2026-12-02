---
Template: Symbol
Name: IQTrajectory
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/IQTrajectory
Keywords: [IQ readout, quantum trajectory, continuous measurement, homodyne, heterodyne, measurement record, dispersive readout, pointer state, quantum Zeno, jump detection, calibration, single-shot]
SeeAlso: [QuantumTrajectory, DispersiveReadout, IQAnalysis, TransmonSystem, TransmonPhysics, Pulse]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[IQTrajectory]()[*sys*,*dr*]</code> simulates single-shot IQ readout for system *sys* through the dispersive readout chain *dr*, returning a calibration-protocol IQ trajectory object.

<code>[IQTrajectory]()[*sys*,*dr*,*opts*]</code> simulates with explicit options for shot count, bases, measurement efficiency, initial states, drive, and time-resolved output.

## Details & Options

- IQTrajectory combines QuantumTrajectory (qubit stochastic master equation) with DispersiveReadout (cavity ring-up dynamics), using a shared Wiener process to generate physically consistent single-shot IQ data. Each shot is one realization of the continuous homodyne measurement record.
- The result is an IQTrajectory object. Access properties with iqt["Property"]. Use iqt["Properties"] for the full list and iqt["PropertyGuide"] for a documented Dataset.
- The IQ point per shot is the time-averaged conditioned cavity field plus parallel and perpendicular noise contributions: α_cond = p_0 α_0 + p_1 α_1, where p_0 = (1+z)/2 is the ground-state population from the qubit trajectory.
- Three measurement-rate decompositions describe the readout: Γ_m (total measurement-induced dephasing), Γ_CI = η Γ_m cos^2(ϕ - θ_β) (coherent-information rate, retrieved by homodyne), and Γ_BA = η Γ_m sin^2(ϕ - θ_β) (back-action dephasing). LOPhase Automatic sets ϕ = arg(β) for maximal Γ_CI (homodyne); other phases interpolate toward heterodyne.
- When "Bases" -> {"z"} and "InitialStates" -> Automatic, the default protocol is "Calibration": half the shots start in |0〉, half in |1〉, producing two well-separated IQ blobs suitable for IQAnalysis fitting.
- When "TimeResolved" -> True, the full per-step homodyne record J(t) and its running average are stored. These are returned as multivariate TemporalData by MeasurementRecord and IntegratedRecord, with {I, Q} components per time point.
- The "Seed" option controls reproducibility. Identical seeds with identical other options produce bit-identical IQ data. Each basis uses a CRC32-hashed offset so per-basis sub-simulations remain distinct but deterministic.
- Deprecated property names ("IQTraces", "IQCumulative", "ITrace", "QTrace", "IQTracePlot", "IQCumulativePlot") still resolve to their replacements but issue an IQTrajectory::deprecated message.
- The following options can be given:

|   |   |   |
|---|---|---|
| "NShots" | 2000 | shots per measurement basis |
| "NSteps" | 1000 | SDE time steps per trajectory |
| "Seed" | Automatic | random seed for reproducibility |
| "MeasurementEfficiency" | 1.0 | homodyne detection efficiency η ∈ (0, 1] |
| "LOPhase" | Automatic | local-oscillator phase ϕ; Automatic = arg(β) (optimal homodyne) |
| "RabiFrequency" | 0.0 | transverse drive ω_x in qubit SDE (rad/s) |
| "Bases" | {"z"} | measurement bases - any subset of {"x","y","z"} |
| "InitialStates" | Automatic | Association: basis -> state spec or named state |
| "TimeResolved" | False | also return per-step J(t) and its running average |

- Tier-1 properties (use iqt["Properties"] for the full list):

|   |   |   |
|---|---|---|
| "MeasurementData" | Association | <|basis -> <|"i"->{...}, "q"->{...}|>|>, IQAnalysis-ready |
| "BasisResults" | Association | per-basis sub-results, including the underlying QuantumTrajectory |
| "RunIQAnalysis" | IQAnalysis | IQAnalysis[MeasurementData] - fit blobs and report fidelity |
| "ScatterPlot" | Graphics | smooth-density IQ scatter, one panel per basis |
| "MeasurementRecord" | TemporalData | instantaneous IQ(t) per shot (requires TimeResolved -> True) |
| "IntegratedRecord" | TemporalData | running-average IQ(t) per shot (requires TimeResolved -> True) |
| "IRecord" | TemporalData | Re[J(t)] in-phase component (requires TimeResolved -> True) |
| "QRecord" | TemporalData | Im[J(t)] quadrature component (requires TimeResolved -> True) |
| "MeasurementRecordPlot" | Graphics | I(t)/Q(t) line plot (requires TimeResolved -> True) |
| "IntegratedRecordPlot" | Graphics | running-average I(t) plot (requires TimeResolved -> True) |
| "Bases" | List[String] | measurement bases used |
| "NShots" | Integer | shot count per basis |
| "NSteps" | Integer | SDE time steps per trajectory |
| "ReadoutDuration" | Real | readout window duration (s) |
| "MeasurementEfficiency" | Real | homodyne efficiency η |
| "LOPhase" | Real | resolved local-oscillator phase ϕ |
| "GammaCI" | Real | coherent-information rate Γ_CI (1/s) |
| "Kappa" | Real | cavity linewidth κ (rad/s) |
| "Seed" | Integer|Automatic | random seed used |
| "TimeResolved" | Boolean | whether per-step traces were stored |
| "DynamicalEquation" | Column | typeset IQ reconstruction equations + parameter table |

- See the Properties & Relations section in More Examples for the complete property ladder with worked examples.

## Basic Examples

Set up a transmon system and a flat-top readout pulse:

```wl
sys = TransmonSystem["EJ" -> 15000000000, "EC" -> 300000000, 
  "ResonatorFrequency" -> 6.*^9, "Coupling" -> 100000000, 
  "CavityLinewidth" -> 2.*^6, "T1" -> 1/20000, "T2" -> 3/100000]; dr = 
 DispersiveReadout[sys, Pulse["FlatTop", 2000, "RiseTime" -> 50]];
```

---

Simulate single-shot IQ readout using the default calibration protocol (half ground, half excited):

```wl
iqt = IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, 
   "Seed" -> 42];
```

```wl
iqt
```

---

Access the IQ data in the format IQAnalysis expects:

```wl
iqt["MeasurementData"]
```

---

Ensemble mean of the I quadrature, one number per basis:

```wl
Mean[iqt["MeasurementData"]["z"]["i"]]
```
<!-- => 0.0015792105886245523` -->

---

The default calibration protocol produces two well-separated IQ blobs:

```wl
iqt["ScatterPlot"]
```

## Scope

### Weak vs strong measurement

Lower measurement efficiency η produces noisier IQ blobs. Compare η = 0.3 and η = 1.0 on ground-state preparation:

```wl
iqtWeak = 
 IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}, "MeasurementEfficiency" -> 0.3, 
  "InitialStates" -> Association["z" -> "Ground"]]; Variance[
 iqtWeak["MeasurementData"]["z"]["i"]]
```
<!-- => 0.03582921407656379` -->

---

```wl
iqtStrong = 
 IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}, "MeasurementEfficiency" -> 1., 
  "InitialStates" -> Association["z" -> "Ground"]]; Variance[
 iqtStrong["MeasurementData"]["z"]["i"]]
```
<!-- => 0.010748780482855647` -->

### Explicit single-state preparation

Ground-state preparation collapses to one IQ blob:

```wl
iqtG = IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, 
  "InitialStates" -> Association["z" -> "Ground"]]; Mean[
 iqtG["MeasurementData"]["z"]["i"]]
```
<!-- => 0.14508551728676417` -->

---

Excited-state preparation collapses to the other blob:

```wl
iqtE = IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, 
  "InitialStates" -> Association["z" -> "Excited"]]; Mean[
 iqtE["MeasurementData"]["z"]["i"]]
```
<!-- => -0.1444167990920077` -->

### Driven readout (concurrent Rabi)

A nonzero RabiFrequency drives the qubit during readout - the qubit precesses while the cavity is integrating:

```wl
iqtRabi = 
 IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}, "RabiFrequency" -> 1.*^6, 
  "InitialStates" -> Association["z" -> "Ground"]]; iqtRabi["NShots"]
```
<!-- => 30 -->

## Generalizations and Extensions

### Homodyne vs heterodyne (LO phase)

Automatic LOPhase sets ϕ = arg(β) so all signal lands in the I-quadrature (Γ_CI = ηΓ_m, Γ_BA = 0). Override with a custom phase to interpolate toward heterodyne:

```wl
iqtLO = IQTrajectory[sys, dr, "NShots" -> 50, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, "LOPhase" -> Pi/4]; iqtLO["LOPhase"]
```
<!-- => \[Pi]/4 -->

### Multi-basis measurement

Asking for {"x", "y", "z"} bases adds the appropriate Y_-π/2 / X_π/2 rotations before measurement, then runs one IQ simulation per basis:

```wl
iqtMB = IQTrajectory[sys, dr, "NShots" -> 50, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"x", "y", "z"}]; iqtMB["Bases"]
```
<!-- => {"x", "y", "z"} -->

### Custom Bloch-sphere initial state

InitialStates accepts a {r, θ, ϕ} triple for any pure or mixed state in the Bloch sphere. The basis label is freeform:

```wl
iqtCustom = 
 IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"custom"}, 
  "InitialStates" -> 
   Association["custom" -> {1., Pi/3, Pi/6}]]; iqtCustom["Bases"]
```
<!-- => {"custom"} -->

## Options

### "NShots"

Number of single-shot measurements per basis. Larger NShots gives tighter IQ blobs:

```wl
IQTrajectory[sys, dr, "NShots" -> 500, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}]["NShots"]
```
<!-- => 500 -->

### "NSteps"

Number of SDE time steps per trajectory. Larger NSteps tightens the Euler-Maruyama discretization. The product NSteps · dt = ReadoutDuration is fixed:

```wl
IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 200, "Seed" -> 42, 
  "Bases" -> {"z"}]["NSteps"]
```
<!-- => 200 -->

### "Seed"

Seed Automatic uses the global RNG; an integer seed makes the run bit-reproducible. Same seed, same options, same IQ data:

```wl
iqtA = IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, 
  "Seed" -> 123, "Bases" -> {"z"}]; iqtB = 
 IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 123, 
  "Bases" -> {"z"}]; 
iqtA["MeasurementData"]["z"]["i"] === 
 iqtB["MeasurementData"]["z"]["i"]
```
<!-- => True -->

### "MeasurementEfficiency"

Homodyne detection efficiency η ∈ (0, 1]. Lower η inflates the noise variance by 1/η:

```wl
iqtEta = IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, "MeasurementEfficiency" -> 0.5, 
  "InitialStates" -> 
   Association["z" -> "Ground"]]; iqtEta["MeasurementEfficiency"]
```
<!-- => 0.5` -->

### "LOPhase"

Local-oscillator phase ϕ. Automatic picks ϕ = arg(β) for optimal homodyne; an explicit value rotates the IQ plane:

```wl
IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}, "LOPhase" -> Pi/2]["LOPhase"]
```
<!-- => \[Pi]/2 -->

### "RabiFrequency"

Transverse Rabi drive ω_x (rad/s). A nonzero value drives the qubit concurrently with the readout - useful for stroboscopic measurement and Rabi tomography:

```wl
IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}, "RabiFrequency" -> 2.*^6, 
  "InitialStates" -> Association["z" -> "Ground"]]["NShots"]
```
<!-- => 30 -->

### "Bases"

Measurement bases - any subset of {"x", "y", "z"} or freeform labels paired with custom InitialStates:

```wl
IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"x", "z"}]["Bases"]
```
<!-- => {"x", "z"} -->

### "InitialStates"

Per-basis Association of state specs. Named states: "Ground", "Excited", "Superposition", "Calibration". Or a Bloch-sphere triple {r, θ, ϕ}:

```wl
IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}, 
  "InitialStates" -> Association["z" -> "Superposition"]]["Bases"]
```
<!-- => {"z"} -->

### "TimeResolved"

When True, the per-step homodyne record J(t) and its running average are stored. Required for MeasurementRecord, IntegratedRecord, IRecord, QRecord, MeasurementRecordPlot, IntegratedRecordPlot:

```wl
iqtTR = IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, "TimeResolved" -> True, 
  "InitialStates" -> 
   Association["z" -> "Ground"]]; iqtTR["TimeResolved"]
```
<!-- => True -->

## Applications

### Fidelity from a calibration run

The full pipeline IQTrajectory IQAnalysis produces a readout fidelity estimate from synthetic single-shot data:

```wl
iqtCal = IQTrajectory[sys, dr, "NShots" -> 500, "NSteps" -> 100, 
  "Seed" -> 42]; Head[iqtCal["RunIQAnalysis"]]
```
<!-- => IQAnalysis -->

### Bimodal IQ from a coherent superposition

Preparing |+〉 = (|0〉 + |1〉)/√2 and measuring along z yields a bimodal IQ distribution: each shot collapses to ground or excited. The variance is larger than for ground-only preparation:

```wl
drLong = DispersiveReadout[sys, 
  Pulse["FlatTop", 5000, "RiseTime" -> 50]]; iqtSup = 
 IQTrajectory[sys, drLong, "NShots" -> 500, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, 
  "InitialStates" -> Association["z" -> "Superposition"]]; 
Variance[iqtSup["MeasurementData"]["z"]["i"]] > 
 Variance[
  IQTrajectory[sys, drLong, "NShots" -> 500, "NSteps" -> 100, 
      "Seed" -> 42, "Bases" -> {"z"}, 
      "InitialStates" -> Association["z" -> "Ground"]][
     "MeasurementData"]["z"]["i"]]
```
<!-- => True -->

### Jump detection - back-action of strong measurement

Strong continuous measurement projects the qubit toward an eigenstate of the measured observable (quantum Zeno effect). The integrated cumulative IQ trace bifurcates as shots are dragged toward |0〉 or |1〉:

```wl
iqtZeno = 
 IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 200, "Seed" -> 42, 
  "Bases" -> {"z"}, "TimeResolved" -> True, 
  "InitialStates" -> 
   Association["z" -> "Superposition"]]; iqtZeno["TimeResolved"]
```
<!-- => True -->

## Properties and Relations

### Trajectory & per-basis data

MeasurementData is the IQAnalysis-ready Association keyed by basis:

```wl
Keys[iqt["MeasurementData"]]
```
<!-- => {"z"} -->

---

BasisResults stores the underlying QuantumTrajectory and any per-basis intermediates:

```wl
Head[iqt["BasisResults", "z"]["QuantumTrajectory"]]
```
<!-- => QuantumTrajectory -->

### Ensemble averages

Compute the mean and variance of the I quadrature directly from MeasurementData:

```wl
iqtA = IQTrajectory[sys, dr, "NShots" -> 200, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, 
  "InitialStates" -> Association["z" -> "Ground"]]; {Mean[
  iqtA["MeasurementData"]["z"]["i"]], 
 Variance[iqtA["MeasurementData"]["z"]["i"]]}
```
<!-- => {0.14508551728676417`, 0.010748780482855647`} -->

### Time-resolved records (round-trip identity)

With TimeResolved True, MeasurementRecord is the instantaneous IQ(t) per shot and IntegratedRecord is its running average. By construction, the shot-wise time-mean of MeasurementRecord equals the final value of IntegratedRecord:

```wl
iqtTR = IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, 
  "Seed" -> 42, "Bases" -> {"z"}, "TimeResolved" -> True, 
  "InitialStates" -> Association["z" -> "Ground"]]; mr = 
 iqtTR["MeasurementRecord"]["ValueList"]; ir = 
 iqtTR["IntegratedRecord"][
  "ValueList"]; mrC = (#1[[All, 1]] + I*#1[[All, 2]] & ) /@ 
  mr; irC = (#1[[All, 1]] + I*#1[[All, 2]] & ) /@ ir; 
Max[Abs[Mean /@ mrC - irC[[All, -1]]]] < 1.*^-10
```
<!-- => True -->

### IRecord and QRecord

IRecord and QRecord return scalar TemporalData - the real and imaginary parts of the measurement record:

```wl
Head[iqtTR["IRecord"]]
```
<!-- => TemporalData -->

---

```wl
Head[iqtTR["QRecord"]]
```
<!-- => TemporalData -->

### IQAnalysis pipeline

RunIQAnalysis is a convenience accessor for IQAnalysis[MeasurementData]:

```wl
Head[iqt["RunIQAnalysis"]]
```
<!-- => IQAnalysis -->

### Rates and characteristic parameters

The cavity linewidth κ and the coherent-information rate Γ_CI are echoed from the underlying DispersiveReadout / QuantumTrajectory chain:

```wl
{iqt["Kappa"], iqt["GammaCI"], iqt["LOPhase"], 
 iqt["MeasurementEfficiency"]}
```
<!-- => {4000000 \[Pi], 1.1591066336982443`*^6, 0.`, 1.`} -->

### Diagnostics and plotting

ScatterPlot - IQ blob density per basis:

```wl
Head[iqt["ScatterPlot"]]
```
<!-- => Graphics -->

---

MeasurementRecordPlot - raw I(t), Q(t) digitizer traces (first 10 shots):

```wl
Head[iqtTR["MeasurementRecordPlot"]]
```
<!-- => Graphics -->

---

IntegratedRecordPlot - running-average IQ showing SNR build-up with integration time:

```wl
Head[iqtTR["IntegratedRecordPlot"]]
```
<!-- => Graphics -->

---

DynamicalEquation - the IQ reconstruction equations with current parameter values:

```wl
Head[iqt["DynamicalEquation"]]
```
<!-- => Column -->

### Object accessors and introspection

Properties lists the available property names; PropertyGuide is a documented Dataset:

```wl
Length[iqt["Properties"]]
```
<!-- => 23 -->

---

```wl
Head[iqt["PropertyGuide"]]
```
<!-- => Dataset -->

## Possible Issues

### TimeResolved properties without the option

MeasurementRecord and friends require TimeResolved True at construction time. Without it, they return Missing["NotAvailable", ...]:

```wl
iqtNoTR = 
 IQTrajectory[sys, dr, "NShots" -> 30, "NSteps" -> 100, "Seed" -> 42, 
  "Bases" -> {"z"}]; Head[iqtNoTR["MeasurementRecord"]]
```
<!-- => Missing -->

### NSteps undersampling

Choosing NSteps too small relative to κ·T or 1/Γ_CI degrades the SDE accuracy. The Euler-Maruyama integrator is first-order weak. A safe rule of thumb is NSteps ≥ 50 · κ T:

```wl
kappaT = iqt["Kappa"]*iqt["ReadoutDuration"]; {iqt["NSteps"], 
 50*kappaT}
```
<!-- => {100, 1256.6370614359175`} -->

### Deprecated property names

The old names IQTraces, IQCumulative, ITrace, QTrace, IQTracePlot, IQCumulativePlot still work but emit IQTrajectory::deprecated. Use MeasurementRecord, IntegratedRecord, IRecord, QRecord, MeasurementRecordPlot, IntegratedRecordPlot instead.

### T_1-limited readout

If κ·T_1 < 5 the readout is T_1-limited - significant qubit decay during the readout window degrades blob separation. The constructor emits IQTrajectory::t1limited with the offending product. Increase T_1 or shorten the readout duration:

```wl
With[{t1Kappa = iqt["Kappa"]/sys["Gamma1"]}, t1Kappa]
```
<!-- => 628.3185307179587` -->

### Unknown basis label

Asking for a basis that wasn't measured fires IQTrajectory::unknownbasis. Pass an explicit "Bases" list (or accept the default {"x", "y", "z"}) and access only those labels:

```wl
iqt["BasisResults", "unknown"]
```
<!-- => (* IQTrajectory::unknownbasis fires; returns Missing *) -->

## Neat Examples

### Weak/strong-measurement IQ ensembles side by side

At η = 0.3 the IQ blobs are smeared; at η = 1.0 they are well separated. Both runs use the same seed so the only difference is the noise budget:

```wl
drBoth = dr; etaList = {0.3, 1.}; ensembles = 
 AssociationMap[
  Function[\[Eta], 
   IQTrajectory[sys, drBoth, "NShots" -> 200, "NSteps" -> 100, 
     "Seed" -> 42, "Bases" -> {"z"}, 
     "MeasurementEfficiency" -> \[Eta]]["ScatterPlot"]], 
  etaList]; Keys[ensembles]
```
<!-- => {0.3`, 1.`} -->
