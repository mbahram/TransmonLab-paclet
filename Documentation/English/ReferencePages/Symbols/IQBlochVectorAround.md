---
Template: Symbol
Name: IQBlochVectorAround
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/IQBlochVectorAround
Keywords: [Bloch vector, Around, posterior, Bayesian, uncertainty, IQ analysis, tomography, credible region, qubit]
SeeAlso: [IQAnalysis, IQBlochSpherePlot, IQTrajectory, IQPlot, IQSyntheticData, BlochVector, BlochSpherePlot]
RelatedGuides: [TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

## Usage

<code>[IQBlochVectorAround]()[*iq*]</code> returns the per-component Bayesian posterior summary {Around[〈σx〉, δx], Around[〈σy〉, δy], Around[〈σz〉, δz]} for an IQAnalysis object.

<code>[IQBlochVectorAround]()[*data*]</code> runs IQAnalysis on raw IQ shot data (an Association with "x", "y", "z" keys) and returns the same posterior summary.

<code>[IQBlochVectorAround]()[*arg*, *opts*]</code> forwards options to IQAnalysis (e.g. "SignConvention", "CalibrationData", "DecodingMethod").

## Details & Options

- IQBlochVectorAround is a pure function: it does not store data.
- The means are the posterior expectations of each Bloch component under the constrained joint posterior P(r | data, |r| ≤ 1). The standard deviations are the square roots of the posterior covariance diagonal.
- The same summary is exposed on an IQAnalysis object as the property iq["BlochVectorAround"]; the function form is a convenience accessor that also accepts raw data.
- For the full posterior (samples, covariance, ellipsoid axes), use iq["BlochCredibleRegion"] or iq["BlochDistribution"].
- IQBlochVectorAround requires the three-basis tomography path. A single- or two-basis input has no posterior over the Bloch ball; iq["BlochVectorAround"] returns Missing["InsufficientBases"] in that case.

## Basic Examples

Posterior Bloch summary for a |+x〉 state, computed from an IQAnalysis object:

```wl
iq = IQAnalysis[
   IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
    "NShots" -> 1500]];
IQBlochVectorAround[iq]
```
<!-- => {TemplateBox[{"0.964", "0.008"}, "Around", SyntaxForm -> PlusMinus],TemplateBox[{"-0.056", "0.026"}, "Around", SyntaxForm -> PlusMinus],TemplateBox[{"-0.001", "0.026"}, "Around", SyntaxForm -> PlusMinus]} -->

---

Pass raw IQ shot data directly: IQBlochVectorAround runs IQAnalysis internally:

```wl
IQBlochVectorAround[
 IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 5, "NShots" -> 1000][
  "MeasurementData"]]
```
<!-- => List[…] -->

---

Access individual posterior components:

```wl
IQBlochVectorAround[iq][[3]]
```
<!-- => TemplateBox[{"-0.001", "0.026"}, "Around", SyntaxForm -> PlusMinus] -->

## Scope

### Around |0〉

The ground state has posterior mean (0, 0, 1) within shot-noise tolerance:

```wl
IQBlochVectorAround[
 IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 21, 
   "NShots" -> 1500]]]
```
<!-- => List[…] -->

### Around |1〉

The excited state has posterior mean (0, 0, -1):

```wl
IQBlochVectorAround[
 IQAnalysis[
  IQSyntheticData[{0.0, 0.0, -1.0}, "RandomSeed" -> 22, 
   "NShots" -> 1500]]]
```
<!-- => List[…] -->

### Around a custom target

For a generic state (e.g. the equatorial state at azimuth π/4), the posterior mean recovers the prepared Bloch vector:

```wl
IQBlochVectorAround[
 IQAnalysis[
  IQSyntheticData[{Cos[Pi/4], Sin[Pi/4], 0.0}, "RandomSeed" -> 23, 
   "NShots" -> 1500]]]
```
<!-- => List[…] -->

## Generalizations and Extensions

IQBlochVectorAround works from a partial measurement basis only if all three bases are present. IQAnalysis must run the full tomography path. With only x and y bases, the posterior is undefined:

```wl
IQBlochVectorAround[
 IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 24, 
   "NShots" -> 1000, "Bases" -> {"x", "y"}]]]
```
<!-- => Missing[…] -->

## Applications

Posterior Bloch summaries are the natural starting point for process tomography: collect IQBlochVectorAround for many input states and fit the channel that maps input to output Bloch vectors:

```wl
Table[IQBlochVectorAround[
  IQAnalysis[
   IQSyntheticData[{Sin[\[Theta]], 0.0, Cos[\[Theta]]}, 
    "RandomSeed" -> 25 + i, "NShots" -> 1000]]], {\[Theta], {0, Pi/2, 
   Pi}}, {i, 1}]
```
<!-- => List[…] -->

## Properties and Relations

IQBlochVectorAround[iq] is exactly the property accessor iq["BlochVectorAround"]:

```wl
IQBlochVectorAround[iq] === iq["BlochVectorAround"]
```
<!-- => True -->

---

The Around[] component standard deviations equal Sqrt[Diagonal[iq["BlochCredibleRegion"]["Covariance"]]]:

```wl
{IQBlochVectorAround[iq][[All, 2]], 
 Sqrt[Diagonal[iq["BlochCredibleRegion"]["Covariance"]]]}
```
<!-- => List[…] -->

## Possible Issues

IQBlochVectorAround on a single-basis IQAnalysis returns Missing["InsufficientBases"]; full state tomography requires three bases:

```wl
IQBlochVectorAround[
 IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 26, 
   "NShots" -> 1000, "Bases" -> {"z"}]]]
```
<!-- => Missing[…] -->

---

With very few shots, the posterior is broad; the Around[] standard deviations become large, signaling unreliable inference. Use more shots for tighter credible regions:

```wl
IQBlochVectorAround[
 IQAnalysis[
  IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 27, "NShots" -> 60]]]
```
<!-- => List[…] -->

## Neat Examples

A scan of posterior Bloch summaries along the equator illustrates how shot noise shrinks the Around[] uncertainties as the prepared state moves away from |0〉/|1〉:

```wl
Map[IQBlochVectorAround[
   IQAnalysis[
    IQSyntheticData[#, "RandomSeed" -> 28, 
     "NShots" -> 800]]] &, {{1.0, 0.0, 0.0}, {0.0, 1.0, 
   0.0}, {1.0, 1.0, 0.0}/Sqrt[2]}]
```
<!-- => List[…] -->
