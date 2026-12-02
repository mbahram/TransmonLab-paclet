---
Template: Symbol
Name: ReadoutInference
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/ReadoutInference
Keywords: [readout inference, measurement efficiency, dispersive readout, photon number, thermal population, Purcell, gate fidelity, error budget, dephasing, backaction]
SeeAlso: [IQAnalysis, IQTrajectory, DispersiveReadout, TransmonSystem, IQSyntheticData]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[ReadoutInference]()[*iq*, *sys*]</code> infers measurement efficiency η, photon number $\overline{n}$, dephasing rates, thermal population, and readout optimality from an [IQAnalysis]() result and a [TransmonSystem]().

<code>[ReadoutInference]()[*iq*, *sys*, *timeline*]</code> adds gate fidelity and a decomposed error budget (Tier 2) using a [Timeline]().

<code>[ReadoutInference]()[*data*, *sys*]</code> runs [IQAnalysis]() on raw IQ *data* internally.

## Details & Options

- ReadoutInference performs the inverse of DispersiveReadout: starting from observed IQ shot statistics and a TransmonSystem, it back-computes the measurement-chain quantities that characterize the readout itself. The result is a ReadoutInference[<|...|>] object with key-dispatch access to ~30 (Tier 1) or ~45 (Tier 2) inferred quantities.
- Tier 1 (without a Timeline) infers: measurement efficiency η = (SNR_obs / (|Δα_obs| √(κ t_read)))^2, the intracavity photon number from blob separation, the measurement-induced dephasing rate Γ_d = 8 χ^2 n-bar / κ, the coherent-information rate Γ_CI = η κ |β|^2, the backaction rate Γ_BA = (1 - η) κ |β|^2, the $T_{1}$-backaction-corrected Bloch vector and density matrix, the optimality classification ("Optimal", "UnderCoupled", "OverCoupled") at χ/κ = 0.5, the readout fidelity ceiling, the thermal population, and the effective temperature.
- Tier 2 (with a Timeline) adds gate fidelity F = 〈ψ_expected|ρ_meas|ψ_expected〉 and an error budget with $T_{1}$ / $T_{2}$ / SPAM / leakage / over-rotation / detuning contributions.
- Two runtime options control the time window over which inference assumes the measurement integrates and the drive amplitude that produces the cavity photons.

|   |   |   |
|---|---|---|
| "ReadoutDuration" | Automatic | Integration time t_read used in SNR and information-rate formulas. Automatic pulls from the Timeline (if given) or defaults to 1 μs. |
| "ReadoutAmplitude" | Automatic | Drive amplitude ϵ_max (rad/s). Automatic pulls the TransmonSystem's EpsilonMax. |

- Diagnostic messages: ReadoutInference::nochi (negligible dispersive shift), ReadoutInference::shortreadout (t_read < 2/κ cavity ring-up time), ReadoutInference::ncritexceed (photon number above critical), ReadoutInference::etarange (η outside [0, 1.5]), ReadoutInference::purcell (Purcell rate exceeds intrinsic relaxation), ReadoutInference::suboptimal (χ/κ off the 0.5 optimum), ReadoutInference::thermalpop (P_th > 0.05), ReadoutInference::nozbasis (no z-basis data for backaction correction), ReadoutInference::errorbudget (Tier 2 decomposition does not account for total infidelity), ReadoutInference::notimeline (Tier 2 requested without a Timeline).
- The Bayesian relation to ground truth: η is a fraction of the quantum-limited SNR, so η = 1 indicates a quantum-limited measurement chain; η < 1 reports the noise penalty from any amplifier, transmission-line loss, or imperfect signal extraction. Pair with IQAnalysis's posterior credible regions to bound the recovered Bloch vector.

## Basic Examples

Build a TransmonSystem with chi/kappa near the optimum, synthesize 2000 shots per basis with a 99% ground-state population, and run IQAnalysis:

```wl
sys = TransmonSystem["Coupling" -> 40*^6, "T1" -> 30*^-6];
```

```wl
chi = 2 Pi sys["Chi"];
```

```wl
kappa = 2 Pi N[sys["CavityLinewidth"]];
```

```wl
eps = N[sys["EpsilonMax"]];
```

```wl
a0 = -I eps/(2 (kappa/2 + I chi));
```

```wl
a1 = -I eps/(2 (kappa/2 - I chi));
```

```wl
shots[a0_, a1_, p0_, sig_, n_] := 
 Module[{n0 = Round[n p0], n1 = n - Round[n p0]}, 
  Module[{s0 = 
     Table[{Re[a0] + RandomReal[NormalDistribution[0, sig]], 
       Im[a0] + RandomReal[NormalDistribution[0, sig]]}, n0], 
    s1 = Table[{Re[a1] + RandomReal[NormalDistribution[0, sig]], 
       Im[a1] + RandomReal[NormalDistribution[0, sig]]}, n1]}, <|
    "i" -> Join[s0[[All, 1]], s1[[All, 1]]], 
    "q" -> Join[s0[[All, 2]], s1[[All, 2]]]|>]]
```

```wl
SeedRandom[42];
```

```wl
data = <|"x" -> shots[a0, a1, 0.5, 0.5, 2000], 
   "y" -> shots[a0, a1, 0.5, 0.5, 2000], 
   "z" -> shots[a0, a1, 0.99, 0.5, 2000]|>;
```

```wl
iq = IQAnalysis[data];
```

Now run the backward inference. The result is a ReadoutInference object with key-dispatch access to every inferred quantity:

```wl
ReadoutInference[iq, sys]
```

Pull a one-line human-readable summary:

```wl
ReadoutInference[iq, sys]["Summary"]
```
<!-- => "ReadoutInference (Tier 1):\n \[Eta] = 0.611, \ \!\(\*OverscriptBox[\(n\), \(-\)]\) = 17.1, \[Chi]/\[Kappa] = 0.349\n\  \!\(\*SubscriptBox[\(\[CapitalGamma]\), \(d\)]\)/2\[Pi] = 16.63 MHz, \  F_ceiling = 1., Optimal\n P_th = 0.0103 (53.7 mK)" -->

The convenience form runs IQAnalysis internally from the same Association layout:

```wl
ReadoutInference[data, sys]
```

## Scope

### From an IQAnalysis result

The canonical form takes an IQAnalysis result and a TransmonSystem. The inference assumes the IQ data and the system parameters describe the same physical experiment:

```wl
ReadoutInference[iq, sys]
```

### From raw IQ shot data

The two-argument convenience form accepts the same Association layout that IQAnalysis takes, runs IQAnalysis internally, and returns the inference object:

```wl
ReadoutInference[data, sys]
```

### Tier 2: gate analysis with a Timeline

Passing a Timeline as the third argument unlocks Tier 2: in addition to the Tier-1 quantities, the inference reports a single-qubit gate fidelity and a decomposed error budget (T_1, T_phi, leakage, readout). Build a minimal Timeline from a Gaussian pi-pulse and a flat-top readout, then access the Tier-2 properties:

```wl
tl = BuildTimeline[sys, 
   PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
    Sync["Qubit", "Resonator"], Readout["Resonator", 2000]]];
```
<!-- => Null -->

With the Timeline in hand, the Tier-2 properties "GateFidelity" and "ErrorBudget" become callable:

```wl
ReadoutInference[iq, sys, tl]["GateFidelity"]
```
<!-- => (* Tier-2 single-qubit gate fidelity from T_1, T_phi, leakage, \ readout *) -->

The "Diagnostics" Dataset under Tier 2 now populates the Gate section with the decomposed error budget:

```wl
ReadoutInference[iq, sys, tl]["Diagnostics"]
```
<!-- => (* Dataset with Efficiency, Rates, Optimality, Thermal, Gate, \ Quality sections *) -->

## Generalizations and Extensions

### Hierarchical inference across runs

Compare η and the photon number across five independent shot samples drawn with the same physics - useful as a sanity check on the inference's stability:

```wl
Table[Module[{d = (SeedRandom[seed]; <|
      "x" -> shots[a0, a1, 0.5, 0.5, 2000], 
      "y" -> shots[a0, a1, 0.5, 0.5, 2000], 
      "z" -> shots[a0, a1, 0.99, 0.5, 2000]|>), r = Null}, 
  r = ReadoutInference[IQAnalysis[d], sys]; {seed, 
   r["MeasurementEfficiency"], r["ReadoutPhotonNumber"]}], {seed, 50, 
  54}]
```
<!-- => {{50, 0.6555884563110987`, 16.843495001874135`}, {51, 0.6354740999190074`, 16.74975431707196`}, {52, 0.6657011916228374`, 16.779124176535632`}, {53, 0.6933785720304438`, 16.851052728249492`}, {54, 0.6855316584285294`, 16.79404853296327`}} -->

## Options

### ReadoutDuration

"ReadoutDuration" sets the integration time the inference attributes to the readout. The default Automatic uses a Timeline if one is given to the three-argument form, or 1 μs otherwise. Override it to honor an externally-set measurement window:

```wl
ReadoutInference[iq, sys, 
  "ReadoutDuration" -> 2.0*^-6]["ReadoutDuration"]
```
<!-- => 2.`*^-6 -->

### ReadoutAmplitude

"ReadoutAmplitude" overrides the drive amplitude ϵ_max used in the pointer-state prediction. Default Automatic pulls from sys["EpsilonMax"]:

```wl
ReadoutInference[iq, sys, 
  "ReadoutAmplitude" -> 2.0*^7]["ReadoutPhotonNumber"]
```
<!-- => 17.050096747972045` -->

## Applications

### Readout optimality summary

Pull the key readout-design metrics in a single Association:

```wl
AssociationMap[
 ReadoutInference[iq, sys][#] &, {"ChiOverKappa", "ReadoutOptimality", 
   "MeasurementEfficiency", "FidelityCeiling", "ThermalPopulation", 
   "EffectiveTemperature"}]
```
<!-- => <|"ChiOverKappa" -> 0.3492063492063492`, "ReadoutOptimality" -> "Optimal", "MeasurementEfficiency" -> 0.6107299935363444`, "FidelityCeiling" -> 1.`, "ThermalPopulation" -> 0.01033700648097512`, "EffectiveTemperature" -> 53.656516145185925`|> -->

### Diagnostics table

The "Diagnostics" property returns a Dataset of metrics with shot-noise uncertainties grouped by Efficiency / Rates / Optimality / Thermal / Quality sections:

```wl
ReadoutInference[iq, sys]["Diagnostics"]
```

## Properties and Relations

### Key dispatch - Tier 1 properties

ReadoutInference is a regime-(c) head: it carries two runtime options on construction and exposes ~30 inferred quantities through key-dispatch on the result object. The full ladder is enumerated by:

<!-- #| screenshot: true -->
```wl
ReadoutInference[iq, sys]["Properties"]
```

### PropertyGuide

"PropertyGuide" returns a Dataset describing every key, its return type, and its physical meaning:

```wl
ReadoutInference[iq, sys]["PropertyGuide"]
```

### Back-references

The IQ-analysis input is accessible via "IQAnalysis":

```wl
ReadoutInference[iq, sys]["IQAnalysis"]
```

---

The TransmonSystem input is accessible via "TransmonSystem":

```wl
ReadoutInference[iq, sys]["TransmonSystem"]
```

### Round-trip with DispersiveReadout

DispersiveReadout's predicted SNR (the analytical |α_0 - α_1|) equals ReadoutInference's PredictedSeparation when the system parameters match:

```wl
Round[ReadoutInference[iq, sys]["PredictedSeparation"], 0.001] == 
 Round[DispersiveReadout[sys, Pulse["FlatTop", 2000, "RiseTime" -> 10]][
   "SNR"], 0.001]
```
<!-- => True -->

## Possible Issues

A system with zero qubit-cavity coupling has no dispersive shift, so backward inference of photon number and efficiency is unreliable. The result is still returned but with "NegligibleChi" in the Warnings list and "EtaOutOfRange" downstream:

```wl
ReadoutInference[iq, TransmonSystem["Coupling" -> 0]]["Warnings"]
```
<!-- => {"NegligibleChi"} -->

---

When "ReadoutDuration" is shorter than the cavity ring-up time 2/κ, the cavity does not reach steady state and the inference fires ReadoutInference::shortreadout. The result still computes; the warning surfaces in "Warnings":

```wl
ReadoutInference[iq, sys, "ReadoutDuration" -> 50.*^-9]["Warnings"]
```
<!-- => {"ShortReadout", "EtaOutOfRange"} -->

---

When the inferred efficiency η lies outside [0, 1], the measurement-chain calibration is inconsistent with the system parameters; the value is reported anyway with an "EtaOutOfRange" warning. ReadoutInference::etarange fires:

```wl
ReadoutInference[iq, sys, 
  "ReadoutAmplitude" -> 0.01]["MeasurementEfficiency"]
```
<!-- => (* may be outside [0, 1] due to mismatch *) -->

---

A large readout amplitude pushes the inferred photon number above the critical value n_crit; ReadoutInference::ncritexceed fires and "ExceedsNCrit" appears in Warnings:

```wl
ReadoutInference[iq, sys, "ReadoutAmplitude" -> 100.]["Warnings"]
```
<!-- => (* list contains "ExceedsNCrit" *) -->

---

When the Purcell decay rate exceeds the intrinsic relaxation rate (heavy resonator coupling at small detuning), the cavity limits T_1 and ReadoutInference::purcell fires. "PurcellLimited" is reported in Warnings:

```wl
ReadoutInference[iq, 
  TransmonSystem["Coupling" -> 500*^6, 
   "ResonatorFrequency" -> 5.5*^9]]["PurcellLimited"]
```
<!-- => True -->

---

When χ/κ deviates significantly from the optimal 0.5, ReadoutInference::suboptimal fires and the readout fidelity is reduced. "SuboptimalChiKappa" appears in Warnings:

```wl
ReadoutInference[iq, 
  TransmonSystem["CavityLinewidth" -> 50*^6]]["ChiOverKappa"]
```
<!-- => (* value far from 0.5 fires SuboptimalChiKappa *) -->

---

A high inferred thermal population (P_th > 0.05) indicates either elevated cryostat temperature or thermalization issues. ReadoutInference::thermalpop fires when P_th is anomalous:

```wl
ReadoutInference[iq, sys]["ThermalPopulation"]
```
<!-- => (* anomalously high values fire ThermalPop *) -->

---

Tier 2 (gate fidelity, error-budget decomposition) requires a Timeline. Calling Tier 2 properties on a Tier 1 ReadoutInference fires ReadoutInference::notimeline:

```wl
ReadoutInference[iq, sys]["GateFidelity"]
```
<!-- => (* ReadoutInference::notimeline emitted *) -->

---

When the IQAnalysis result has no Z-basis data, thermal population and backaction correction cannot be computed; ReadoutInference::nozbasis fires:

```wl
(* constructing iqXOnly with no z-\
basis data triggers nozbasis on ThermalPopulation access *)
```
<!-- => Null -->

---

Accessing an undefined property fires ReadoutInference::undefprop:

```wl
ReadoutInference[iq, sys]["DoesNotExist"]
```
<!-- => (* ReadoutInference::undefprop fires *) -->

---

A property whose computation itself fails (because of an internal numerical or arithmetic error) emits ReadoutInference::failprop with the underlying exception:

```wl
(* internal failures surface as ReadoutInference::failprop *)
```
<!-- => Null -->

---

The decomposed error budget should account for the total infidelity; ReadoutInference::errorbudget fires when the per-mechanism breakdown leaves a sizable residual:

```wl
(* errorbudget arises in unusual Tier-2 parameter regimes *)
```
<!-- => Null -->

## Neat Examples

Compare the measured Bloch vector (from IQAnalysis) with the $T_{1}$-backaction-corrected Bloch vector - the difference shows how much the readout itself displaced the qubit during the measurement window:

```wl
{"measured" -> iq["BlochVector"], 
 "corrected" -> 
  ReadoutInference[iq, sys]["BackactionCorrectedBlochVector"]}
```
<!-- => {"measured" -> {-1.7728258151494813`*^-6, -7.106497762476849`*^-8, 0.9800037618016281`}, "corrected" -> {-1.7728258151494813`*^-6, -7.106497762476849`*^-8, 0.9793259870380497`}} -->
