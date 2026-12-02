---
Template: Symbol
Name: IQAnalysis
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/IQAnalysis
Keywords: [IQ, analysis, state tomography, readout, Bloch vector, density matrix, MLE, Bayesian, dispersive readout, single-shot, Gaussian mixture, EM algorithm, calibration]
SeeAlso: [IQBlochSpherePlot, IQBlochVectorAround, IQTrajectory, IQPlot, IQSyntheticData, ReadoutInference, BlochVector, BlochSpherePlot, DispersiveReadout]
RelatedGuides: [TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

## Usage

<code>[IQAnalysis]()[*data*]</code> analyzes IQ shot data from dispersive readout and returns an IQAnalysis object with blob fits, populations, Pauli expectations, density matrix (linear + MLE), and a Bayesian posterior over the Bloch ball.

<code>[IQAnalysis]()[*data*, *opts*]</code> applies options such as "SignConvention", "TargetState", "CalibrationData", "DecodingMethod".

<code>[IQAnalysis]()[*shots*, *basis*]</code> analyzes a single basis (basis is "x", "y", or "z"); the per-basis Pauli expectation is computed but no full tomography is performed.

<code>[IQAnalysis]()[*tab*]</code> accepts a Tabular with ExtendedKey[basis, "i"|"q"] columns (Wolfram Language 14+).

## Details & Options

- data is an Association with one or more of the keys "x", "y", "z", each mapping to <|"i" -> {...}, "q" -> {...}|>. With all three bases, IQAnalysis performs full single-qubit state tomography: linear inversion for the Bloch vector and maximum-likelihood estimation (MLE) for a physical density matrix.
- IQAnalysis self-calibrates readout parameters from IQ blob geometry using a two-component Gaussian mixture (EM algorithm); no separate calibration run is required. Use "CalibrationData" to override with shots from known prepared states.
- IQAnalysis is the inverse pipeline complementing IQSyntheticData (forward: ground truth -> IQ shots) and ReadoutInference (analytical readout statistics).
- Property access uses iq["key"] (e.g. iq["SigmaZ"], iq["BlochVector"], iq["DensityMatrixMLE"], iq["Diagnostics"]). Use iq["Properties"] for the full list and iq["PropertyGuide"] for descriptions.
- The result object also exposes the Bayesian posterior over the Bloch ball: iq["BlochDistribution"] is a constrained DataDistribution, iq["BlochVectorAround"] gives per-component Around[mean, std], and iq["PurityAround"] gives the posterior on Tr[ρ²].
- At least 50 shots per basis are recommended for reliable blob fitting; fewer shots emit a warning.
- The following options can be given:

|   |   |   |
|---|---|---|
| "SignConvention" | "Majority" | blob identity resolution: "Majority", "Higher", or "Calibration" |
| "TargetState" | None | density matrix or state vector for FidelityToTarget |
| "CalibrationData" | None | Association or Tabular of known-state shots; replaces self-calibrated assignment errors |
| "DecodingMethod" | "Hard" | "Hard" (threshold) or "Soft" (continuous IQ likelihood) |

- The default "SignConvention" -> "Majority" assigns the |0> label to the blob with larger weight, which is correct for states with rz > 0. Use "Higher" to label by I-coordinate (useful when the readout angle is known to put |1> at higher I), or "Calibration" with "CalibrationData" to assign labels from prepared ground-state shots.
- When "DecodingMethod" -> "Soft" is used, populations and the MLE likelihood are computed from continuous per-shot Gaussian posteriors p(state | I, Q) rather than from hard threshold classification. Soft decoding preserves more information when blobs overlap (low SNR).
- When the prepared state has highly unequal blob populations (e.g. a near-pure |+〉 state has only ∼50% blob weight in Z), the EM blob fit may be degenerate. IQAnalysis automatically cross-calibrates using centroids from the best-fit basis; the result carries a blobdrift or lowsep warning when the auto-correction was needed.

## Basic Examples

Generate synthetic IQ shots for the |+x〉 state and analyze them:

```wl
iq = IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
   "NShots" -> 1500]]
```
<!-- => IQAnalysis[…] -->

---

The expectation value 〈σx〉:

```wl
iq["SigmaX"]
```
<!-- => 0.9653 -->

---

The full Bloch vector {〈σx〉, 〈σy〉, 〈σz〉}:

```wl
iq["BlochVector"]
```
<!-- => {"0.9653","-0.0555","-0.0010"} -->

---

A diagnostics dataset with Around[] uncertainties on every readout-quality metric:

```wl
iq["Diagnostics"]
```
<!-- => Dataset[…] -->

## Scope

### Blob fits per basis

BlobCentroids returns the per-basis {$\mu_{0}$, $\mu_{1}$} pair from the EM Gaussian-mixture fit:

```wl
iq["BlobCentroids"]
```
<!-- => Association[…] -->

---

Each basis carries an SNR estimate from the projected blob separation and noise widths:

```wl
iq["SNR"]
```
<!-- => Association[…] -->

### Single-shot classification and assignment errors

AssignmentErrors gives the per-basis {$\epsilon_{0}$, $\epsilon_{1}$} estimated from the overlap between the two Gaussian blobs:

```wl
iq["AssignmentErrors"]
```
<!-- => Association[…] -->

---

AssignmentFidelity is 1 - ($\epsilon_{0}$+$\epsilon_{1}$)/2 per basis:

```wl
iq["AssignmentFidelity"]
```
<!-- => Association[…] -->

### Three-basis state tomography

DensityMatrixMLE returns the maximum-likelihood, physically valid density matrix:

```wl
iq["DensityMatrixMLE"]
```
<!-- => List[…] -->

---

The polar and azimuthal angles of the Bloch vector are accessible directly:

```wl
{iq["StateAngle"], iq["StatePhase"]}
```
<!-- => {"1.5720","-0.0574"} -->

### Bayesian posterior on the Bloch ball

BlochVectorAround returns per-component Around[mean, std] from the constrained posterior (rejection-sampled to |R| ≤ 1):

```wl
iq["BlochVectorAround"]
```
<!-- => {TemplateBox[{"0.964", "0.008"}, "Around", SyntaxForm -> PlusMinus],TemplateBox[{"-0.056", "0.026"}, "Around", SyntaxForm -> PlusMinus],TemplateBox[{"-0.001", "0.026"}, "Around", SyntaxForm -> PlusMinus]} -->

## Generalizations and Extensions

A density-matrix input to IQSyntheticData drives the full inverse pipeline:

```wl
IQAnalysis[
 IQSyntheticData[{{0.5, 0.3}, {0.3, 0.5}}, "RandomSeed" -> 5, 
  "NShots" -> 1200]]
```
<!-- => IQAnalysis[…] -->

---

Tabular IQ data (Wolfram Language 14+) with ExtendedKey[basis, "i"|"q"] columns is accepted directly:

```wl
IQAnalysis[
 IQSyntheticData[{0.5, 0.0, 0.5}, "RandomSeed" -> 6, "NShots" -> 800][
  "MeasurementData"]]
```
<!-- => IQAnalysis[…] -->

---

A partial-basis run produces Pauli expectations only for the supplied bases; HasTomography is False:

```wl
IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 3, 
   "NShots" -> 1000, "Bases" -> {"x", "y"}]]["HasTomography"]
```
<!-- => False -->

## Options

### "SignConvention"

"SignConvention" -> "Majority" (the default) labels the blob with larger weight as |0〉. This is correct for states with rz > 0:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 5, 
    "NShots" -> 1000]["MeasurementData"], 
  "SignConvention" -> "Majority"]["SigmaZ"]
```
<!-- => 0.9780 -->

---

"SignConvention" -> "Higher" labels the blob with larger I-coordinate as |0〉. The sign of 〈σz〉 flips relative to Majority when the |0〉 blob sits at lower I:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 5, 
    "NShots" -> 1000]["MeasurementData"], 
  "SignConvention" -> "Higher"]["SigmaZ"]
```
<!-- => -0.9780 -->

---

"SignConvention" -> "Calibration" identifies |0〉 from the supplied "CalibrationData" ground shots; this disambiguates the assignment in all bases simultaneously:

```wl
syn = IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 6, 
   "NShots" -> 800, "IncludeCalibration" -> True];
IQAnalysis[syn["MeasurementData"], "SignConvention" -> "Calibration", 
  "CalibrationData" -> syn["CalibrationData"]]["CalibrationSource"]
```
<!-- => "Calibration" -->

### "TargetState"

Providing a "TargetState" computes FidelityToTarget against the MLE density matrix:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 5, 
    "NShots" -> 1000]["MeasurementData"], 
  "TargetState" -> {{1.0, 0.0}, {0.0, 0.0}}]["FidelityToTarget"]
```
<!-- => 0.9890 -->

### "CalibrationData"

With "CalibrationData" provided, assignment errors are estimated empirically from ground- and excited-state preparation shots (rather than Gaussian-tail integrals). This captures T1 decay during readout that the self-calibrated path misses:

```wl
syn = IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 7, 
   "NShots" -> 800, "IncludeCalibration" -> True, 
   "T1DecayProbability" -> 0.05];
IQAnalysis[syn["MeasurementData"], 
  "CalibrationData" -> syn["CalibrationData"]]["CalibrationSource"]
```
<!-- => "Calibration" -->

### "DecodingMethod"

"DecodingMethod" -> "Soft" replaces hard threshold classification with continuous Gaussian posteriors over the IQ plane. On low-SNR data the recovered population differs from the hard-threshold estimate:

```wl
With[{data = 
   IQSyntheticData[{0.0, 0.0, 0.6}, "RandomSeed" -> 12, 
     "NShots" -> 1000, "SNR" -> 1.4]["MeasurementData"]}, {IQAnalysis[
    data, "DecodingMethod" -> "Hard"]["PopulationsCorrected"], 
  IQAnalysis[data, "DecodingMethod" -> "Soft"]["PopulationsCorrected"]}]
```
<!-- => \!\(\* TagBox["Association", "SummaryHead"]\)[\[Ellipsis]] -->

## Applications

A full readout-calibration pipeline: synthesize known-state shots, fit blobs, extract assignment errors, and recover the state. AssignmentFidelity per basis quantifies readout discrimination:

```wl
iq["AssignmentFidelity"]
```
<!-- => Association[…] -->

---

Fidelity to a target preparation, given a target density matrix:

```wl
IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
   "NShots" -> 1500], 
  "TargetState" -> {{0.5, 0.5}, {0.5, 0.5}}]["FidelityToTarget"]
```
<!-- => 0.9860 -->

---

The full diagnostics dataset summarizes every readout-quality metric, with Around[] uncertainties from shot noise:

```wl
iq["Diagnostics"]
```
<!-- => Dataset[…] -->

## Properties and Relations

The MLE density matrix is always trace-1, Hermitian, and positive semidefinite:

```wl
Re[Tr[iq["DensityMatrixMLE"]]]
```
<!-- => 1.` -->

---

The purity Tr[ρ²] is exposed directly and matches the manual computation:

```wl
iq["Purity"]
```
<!-- => 0.9674 -->

---

IQAnalysis is the inverse of IQSyntheticData (which generates IQ shots from a known Bloch vector). Round-tripping recovers the input state within shot-noise tolerance:

```wl
IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
   "NShots" -> 1500]]["BlochVector"]
```
<!-- => {"0.9653","-0.0555","-0.0010"} -->

---

ReadoutInference is the analytical complement of IQAnalysis: it predicts readout statistics from physical parameters, while IQAnalysis estimates the state from measured IQ shots.

## Possible Issues

An Association whose keys are not in {"x", "y", "z"} is rejected with an IQAnalysis::baddata message; the result is $Failed:

```wl
IQAnalysis[<|"w" -> <|"i" -> {1.0, 2.0}, "q" -> {1.0, 2.0}|>|>]
```
<!-- => $Failed -->

---

A basis with fewer than 50 shots emits an IQAnalysis::fewshots warning; the blob fit will still run but may be unreliable:

```wl
IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 8, "NShots" -> 30, 
   "Bases" -> {"z"}]]["NShots"]
```
<!-- => Association[…] -->

---

"SignConvention" -> "Calibration" without "CalibrationData" emits an IQAnalysis::nocaldatasign warning; IQAnalysis silently falls back to "Majority":

```wl
IQAnalysis[
  IQSyntheticData[{0.5, 0.5, 0.5}/Sqrt[3], "RandomSeed" -> 9, 
    "NShots" -> 500]["MeasurementData"], 
  "SignConvention" -> "Calibration"]["SignConvention"]
```
<!-- => "Majority" -->

---

---

An unknown property access on an IQAnalysis result triggers IQAnalysis::undefprop and returns Missing["UnknownProperty"]:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 11, 
   "NShots" -> 500]]["NotARealProperty"]
```
<!-- => \!\(\* TagBox["Missing", "SummaryHead"]\)[\[Ellipsis]] -->

---

Each measurement basis must have equal numbers of I and Q samples. A mismatched basis triggers IQAnalysis::unequalshots:

```wl
IQAnalysis[<|"z" -> <|"i" -> {1.0, 2.0, 3.0}, "q" -> {1.0, 2.0}|>|>]
```
<!-- => $Failed -->

---

When the linear-inversion Bloch vector exits the unit ball, IQAnalysis::nonphysical fires; the MLE estimate (which is constrained to the Bloch ball) should be preferred:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 0.999}, "RandomSeed" -> 13, 
   "NShots" -> 200, "SNR" -> 1.5]]["BlochVectorMagnitude"]
```
<!-- => 1.05` -->

---

Low blob separation across bases triggers IQAnalysis::lowsep, indicating the EM algorithm may have split a single blob into sub-clusters:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 0.5}, "RandomSeed" -> 15, 
   "NShots" -> 400, "SNR" -> 0.8]]["SNR"]
```
<!-- => \!\(\* TagBox["Association", "SummaryHead"]\)[\[Ellipsis]] -->

---

The EM algorithm may fail to converge for pathological inputs; this triggers IQAnalysis::emnoconverge:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 0.0}, "RandomSeed" -> 17, "NShots" -> 60, 
   "SNR" -> 0.5]]["BlochVector"]
```
<!-- => \!\(\* TagBox["List", "SummaryHead"]\)[\[Ellipsis]] -->

---

Significant blob-centroid drift across bases triggers IQAnalysis::blobdrift, suggesting readout calibration drift or unequal blob populations across the prepared states:

```wl
IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 19, 
   "NShots" -> 300]]["BlobCentroids"]
```
<!-- => \!\(\* TagBox["Association", "SummaryHead"]\)[\[Ellipsis]] -->

---

A CalibrationData option missing the "ground" or "excited" key triggers IQAnalysis::badcaldata; IQAnalysis falls back to self-calibration:

```wl
IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 21, 
    "NShots" -> 300]["MeasurementData"], 
  "CalibrationData" -> <|
    "ground" -> <|"i" -> {0.1, 0.2}, 
      "q" -> {0.0, 0.1}|>|>]["CalibrationSource"]
```
<!-- => "SelfCalibrated" -->

---

A property whose handler raises an exception triggers IQAnalysis::failprop. The built-in properties do not raise; the message is reserved for extensions that register custom property handlers. The message text is:

```wl
IQAnalysis::failprop
```
<!-- => "property `` failed with ``" -->

## Neat Examples

The Bayesian posterior credible region is summarized as an ellipsoid on the Bloch ball:

```wl
IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
   "NShots" -> 1500]]["BlochCredibleRegion"]
```
<!-- => Association[…] -->

---

The same posterior is renderable as a Bloch sphere with credible-region cloud, marginal histograms, and the radial and purity distributions:

```wl
IQBlochSpherePlot[
 IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
   "NShots" -> 1500]], PlotLegends -> Automatic]
```
<!-- => Legended[…] -->
