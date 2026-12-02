---
Template: Symbol
Name: IQSyntheticData
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/IQSyntheticData
Keywords: [synthetic data, IQ shots, Bloch vector, qubit tomography, calibration, T1 decay, shot noise, Monte Carlo]
SeeAlso: [IQAnalysis, DispersiveReadout, TransmonSystem, ReadoutInference, IQTrajectory]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[IQSyntheticData]()[{*rx*, *ry*, *rz*}]</code> generates synthetic IQ measurement data for a qubit with Bloch vector {*rx*, *ry*, *rz*}.

<code>[IQSyntheticData]()[{*rx*, *ry*, *rz*}, *sys*]</code> pulls $T_{1}$ from a [TransmonSystem]() and computes the readout $T_{1}$ decay probability automatically.

<code>[IQSyntheticData]()[{*rx*, *ry*, *rz*}, *sys*, *dr*]</code> derives blob geometry, SNR, and readout angle from a [DispersiveReadout]() result.

<code>[IQSyntheticData]()[*ρ*]</code> accepts a 2×2 density matrix $\rho $ in place of a Bloch vector.

## Details & Options

- IQSyntheticData returns an IQSyntheticData[<|...|>] object whose "MeasurementData" and "CalibrationData" entries are directly compatible with IQAnalysis. The data carry every shot through a three-stage error model with known ground-truth labels stored under "GroundTruth".
- Properties exposed by the result: "MeasurementData" (Tabular, IQAnalysis-ready), "CalibrationData" (Tabular, ground/excited shots), "GroundTruth" (Association with BlochVector, EffectiveBlochVector, DensityMatrix, Populations, EffectivePopulations, TrueLabels, DecayedMask, MIEMask, JumpFractions, Centroids, Covariances, ReadoutAngle, SNR, BlobSeparation, T1DecayModel), "Parameters" (resolved options), "Bases", "RunIQAnalysis" (shorthand for IQAnalysis on the synthetic data), and "ForIQAnalysis" (a Sequence of arguments suitable for IQAnalysis).
- The error model is separated into three physical stages.
- Stage 1 (preparation): "ResetError", "GateDepolarization", "IdleDephasing" act on the Bloch vector before any measurement.
- Stage 2 (readout dynamics): "T1DecayProbability", "T1DecayModel" ("WeightedCentroid" or "BinaryFlip"), "MeasurementInducedExcitation" model decay and excitation during the readout window.
- Stage 3 (blob geometry): "BlobSeparation", "SNR", "ReadoutAngle", "ExcitedBroadening", "CovarianceShape" set the I/Q-plane layout of the two pointer clouds.

|   |   |   |
|---|---|---|
| "NShots" | 2000 | Shots per basis |
| "NCalibrationShots" | 1000 | Calibration shots per state (ground, excited) |
| "Bases" | {"x", "y", "z"} | Measurement bases to simulate |
| "IncludeCalibration" | True | Whether to emit CalibrationData |
| "RandomSeed" | None | Seed for reproducible draws (None = global RNG) |
| "BlobSeparation" | 1.0 | Distance between |0〉 and |1〉 centroids in IQ plane |
| "SNR" | 4.0 | Signal-to-noise ratio (blob centroid separation / Gaussian width) |
| "ReadoutAngle" | 0.0 | Rotation of the IQ blob axis (rad) |
| "ExcitedBroadening" | 1.2 | |1〉-blob width / |0〉-blob width ratio |
| "CovarianceShape" | "Circular" | "Circular" or {"Elliptical", aspectRatio} |
| "ResetError" | 0.0 | Fraction of shots that start in |1〉 (partial depolarization) |
| "GateDepolarization" | 0.015 | Depolarizing channel parameter ϵ on the prep gate |
| "IdleDephasing" | 0.0 | Transverse-decay fraction (0 = no dephasing, 1 = full) |
| "T1DecayProbability" | 0.03 | P($T_{1}$ decay during readout window) |
| "T1DecayModel" | "WeightedCentroid" | "WeightedCentroid" or "BinaryFlip" |
| "MeasurementInducedExcitation" | 0.0 | P(|0〉 -> |1〉 during readout) |

- "WeightedCentroid" places $T_{1}$-decayed shots between the |0〉 and |1〉 blobs at a position determined by the truncated-exponential jump time. "BinaryFlip" snaps decayed shots to the |0〉 centroid.
- Validation: |r| > 1 returns $Failed with IQSyntheticData::badbloch. A non-physical density matrix (trace not equal to 1) returns $Failed with IQSyntheticData::badrho. An unknown option returns $Failed with IQSyntheticData::unknownopt.

## Basic Examples

The simplest constructor generates 500 shots of synthetic z-basis data for the |0〉 ground state:

```wl
IQSyntheticData[{0., 0., 1.}, "RandomSeed" -> 1, "NShots" -> 500]
```

Construct |+〉 (Bloch vector {1, 0, 0}):

```wl
IQSyntheticData[{1., 0., 0.}, "RandomSeed" -> 2, "NShots" -> 500]
```

Pass a 2x2 density matrix instead of a Bloch vector. The constructor converts to Bloch coordinates internally:

```wl
IQSyntheticData[{{0.7, 0.1 - 0.2 I}, {0.1 + 0.2 I, 0.3}}, 
 "RandomSeed" -> 3, "NShots" -> 500]
```

Once you have a synthetic-data object, drill into it with property access. Pull out the input Bloch vector:

```wl
IQSyntheticData[{0., 0., 1.}, "RandomSeed" -> 1, 
  "NShots" -> 500]["GroundTruth", "BlochVector"]
```
<!-- => {0.`, 0.`, 1.`} -->

## Scope

### From a Bloch vector

Construct synthetic data from any valid Bloch vector (|r| ≤ 1):

```wl
IQSyntheticData[{0.5, 0.3, 0.7}, "RandomSeed" -> 21, "NShots" -> 500]
```

### From a density matrix

The density-matrix form converts to a Bloch vector internally; ground truth records the original matrix:

```wl
IQSyntheticData[{{0.7, 0.1 - 0.2 I}, {0.1 + 0.2 I, 0.3}}, 
  "RandomSeed" -> 3]["GroundTruth", "BlochVector"]
```
<!-- => {0.2`, 0.4`, 0.39999999999999997`} -->

### With TransmonSystem context

Pass a TransmonSystem to derive the $T_{1}$ decay probability automatically:

```wl
IQSyntheticData[{0., 0., 1.}, TransmonSystem[], "RandomSeed" -> 5, 
 "NShots" -> 500]
```

### With DispersiveReadout context

Pass a DispersiveReadout result to derive blob geometry, SNR, and readout angle from the simulated pointer states:

```wl
sys = TransmonSystem[]; dr = 
 DispersiveReadout[sys, 
  Pulse["FlatTop", 2000, "RiseTime" -> 10]]; IQSyntheticData[{0., 0., 
  1.}, sys, dr, "RandomSeed" -> 6, "NShots" -> 500]
```

## Generalizations and Extensions

### Override the shot count

Control the size of the dataset:

```wl
IQSyntheticData[{0., 0., 1.}, "NShots" -> 200, 
  "RandomSeed" -> 7]["Parameters", "NShots"]
```
<!-- => 200 -->

### Ensemble over seeds

Run the same Bloch vector through ten independent seeds and inspect the spread in recovered z-component:

<!-- #| screenshot: true -->
```wl
Table[IQSyntheticData[{0., 0., 0.}, "NShots" -> 2000, "SNR" -> 6.0, 
    "T1DecayProbability" -> 0.0, "GateDepolarization" -> 0.0, 
    "RandomSeed" -> seed]["RunIQAnalysis"]["BlochVector"], {seed, 10}]
```

## Applications

### Round-trip tomography

Generate synthetic data, run IQAnalysis, and recover the input Bloch vector. With SNR = 10 and 5000 shots, the recovered vector tracks the input within shot noise:

```wl
IQSyntheticData[{0.6, 0., 0.4}, "NShots" -> 5000, "SNR" -> 10.0, 
  "T1DecayProbability" -> 0.0, "GateDepolarization" -> 0.0, 
  "ResetError" -> 0.0, "RandomSeed" -> 99]["RunIQAnalysis"]
```

---

Read off the recovered Bloch vector and compare to the input {0.6, 0., 0.4}:

```wl
IQSyntheticData[{0.6, 0., 0.4}, "NShots" -> 5000, "SNR" -> 10.0, 
  "T1DecayProbability" -> 0.0, "GateDepolarization" -> 0.0, 
  "ResetError" -> 0.0, "RandomSeed" -> 99]["RunIQAnalysis"]
```
<!-- => {0.6064`, -0.0043999999999999595`, 0.3952`} -->

## Properties and Relations

The key ladder for IQSyntheticData[data][key]:

### MeasurementData and CalibrationData are IQAnalysis-ready

"MeasurementData" returns a Tabular whose columns use ExtendedKey[basis, "i"|"q"]; this is exactly what IQAnalysis expects:

```wl
IQSyntheticData[{0., 0., 1.}, "RandomSeed" -> 1, 
  "NShots" -> 500]["MeasurementData"]
```

### GroundTruth keys

"GroundTruth" stores the input Bloch vector, effective Bloch vector (after preparation errors), density matrix, populations, per-shot true labels, decay masks, MIE masks, jump fractions, blob centroids and covariances, and the readout angle. Drill in with nested keys:

```wl
IQSyntheticData[{0., 0., 1.}, "RandomSeed" -> 1, 
  "NShots" -> 500]["GroundTruth", "Centroids"]
```
<!-- => {{-0.5`, 0.`}, {0.5`, 0.`}} -->

### RunIQAnalysis shorthand

syn["RunIQAnalysis"] is equivalent to IQAnalysis[syn["MeasurementData"], "CalibrationData" -> syn["CalibrationData"], "SignConvention" -> "Calibration"]:

```wl
IQSyntheticData[{0., 0., 1.}, "RandomSeed" -> 1, 
  "NShots" -> 500]["RunIQAnalysis"]
```

## Possible Issues

Bloch vector with |r| > 1 returns $Failed and issues IQSyntheticData::badbloch:

```wl
IQSyntheticData[{1., 1., 1.}]
```
<!-- => $Failed -->

---

A non-physical density matrix returns $Failed and issues IQSyntheticData::badrho:

```wl
IQSyntheticData[{{2., 0.}, {0., -1.}}]
```
<!-- => $Failed -->

---

An unknown option name returns $Failed and issues IQSyntheticData::unknownopt:

```wl
IQSyntheticData[{0., 0., 1.}, "Bogus" -> 42]
```
<!-- => $Failed -->

---

A bogus value for a known option triggers IQSyntheticData::badopts and returns $Failed:

```wl
IQSyntheticData[{0.0, 0.0, 1.0}, "SNR" -> -1.0]
```
<!-- => $Failed -->

---

An unknown property request on an IQSyntheticData object triggers IQSyntheticData::undefprop and returns Missing["UnknownProperty"]:

```wl
IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 23, 
  "NShots" -> 100]["NotARealProperty"]
```
<!-- => \!\(\* TagBox["Missing", "SummaryHead"]\)[\[Ellipsis]] -->

---

IQSyntheticData::failprop is reserved for downstream extensions that register custom property handlers; a built-in property whose computation raises is converted to Missing["Failed"] with this message:

```wl
IQSyntheticData::failprop
```
<!-- => "property `` failed with ``" -->

## Neat Examples

Visualize the synthetic IQ blob structure for the maximally mixed state (equal weight on both centroids, broadened by shot noise):

```wl
With[{syn = 
   IQSyntheticData[{0., 0., 0.}, "NShots" -> 1500, "SNR" -> 4.0, 
    "RandomSeed" -> 77]}, 
 ListPlot[
  Transpose[{syn["MeasurementData", "z", "i"], 
    syn["MeasurementData", "z", "q"]}], 
  PlotStyle -> Directive[Opacity[0.3], PointSize[Small]], 
  AspectRatio -> 1, ImageSize -> 220, AxesLabel -> {"I", "Q"}, 
  PlotLabel -> "Maximally mixed state"]]
```
