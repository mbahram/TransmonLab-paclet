---
Template: Symbol
Name: IQBlochSpherePlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/IQBlochSpherePlot
Keywords: [Bloch sphere, visualization, tomography, posterior, Bayesian, IQ analysis, Mahalanobis, credible region, qubit]
SeeAlso: [IQAnalysis, IQBlochVectorAround, IQTrajectory, IQPlot, IQSyntheticData, BlochSpherePlot, BlochVector]
RelatedGuides: [TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

## Usage

<code>[IQBlochSpherePlot]()[*iq*]</code> renders the Bayesian posterior over the Bloch ball as a Bloch sphere with a Mahalanobis-colored sample cloud, a 95% credible ellipsoid, and the posterior-mean state vector.

<code>[IQBlochSpherePlot]()[*data*]</code> computes an IQAnalysis internally from the IQ shot data (an Association with "x", "y", "z" keys) and renders the same plot.

<code>[IQBlochSpherePlot]()[*arg*, *opts*]</code> passes IQAnalysis-prefixed options ("SignConvention", "CalibrationData", "DecodingMethod", "TargetState") to the analysis stage and Show/Graphics3D options to the rendering stage.

## Details & Options

- IQBlochSpherePlot is a pure function: it does not store data. Its argument may be either an existing IQAnalysis object or raw IQ shot data.
- The plot is built on top of BlochSpherePlot from TransmonLab. The posterior cloud is a Mahalanobis-colored scatter of samples drawn from the constrained joint posterior P(r | data), and the ellipsoid is the 95% credible region from the posterior covariance.
- String-valued options ("SignConvention", "CalibrationData", "DecodingMethod", "TargetState") are forwarded to IQAnalysis. Symbol-valued options (ImageSize, PlotLabel, etc.) are passed to Show wrapping the underlying Graphics3D.
- PlotLegends -> Automatic attaches a Mahalanobis-distance color legend; the default omits the legend for a cleaner display.
- IQBlochSpherePlot requires the three-basis tomography path. Calling it with a single- or two-basis input is unsupported (the underlying posterior is not defined).

## Basic Examples

Render the Bayesian posterior for a |+x〉 state from an existing IQAnalysis object:

```wl
iq = IQAnalysis[
   IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
    "NShots" -> 1500]];
IQBlochSpherePlot[iq]
```
<!-- => Labeled[…] -->

---

Pass raw IQ shot data directly: IQBlochSpherePlot runs IQAnalysis internally:

```wl
IQBlochSpherePlot[
 IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 5, "NShots" -> 1000][
  "MeasurementData"]]
```
<!-- => Labeled[…] -->

---

Attach a Mahalanobis-distance color legend with PlotLegends -> Automatic:

```wl
IQBlochSpherePlot[iq, PlotLegends -> Automatic]
```
<!-- => Legended[…] -->

## Scope

### From an IQAnalysis object

Given a fully constructed IQAnalysis object, IQBlochSpherePlot reads the precomputed posterior and renders it without redoing the EM/MLE work:

```wl
IQBlochSpherePlot[iq]
```
<!-- => Labeled[…] -->

### From raw IQ data

A bare Association of three bases is accepted; IQAnalysis is invoked internally:

```wl
IQBlochSpherePlot[
 IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 11, 
   "NShots" -> 1200]["MeasurementData"]]
```
<!-- => Labeled[…] -->

### With reference axes

The underlying BlochSpherePlot already draws the σx, σy, σz axes; additional Show options refine the rendering:

```wl
IQBlochSpherePlot[iq, ImageSize -> 350]
```
<!-- => Labeled[…] -->

## Generalizations and Extensions

Animate the posterior across a one-parameter family of states (mixing toward the maximally mixed state):

```wl
Table[IQBlochSpherePlot[
  IQAnalysis[
   IQSyntheticData[{p, 0.0, 0.0}, "RandomSeed" -> 12, 
    "NShots" -> 1000]]], {p, {1.0, 0.7, 0.4}}]
```
<!-- => {Labeled[…], Labeled[…], Labeled[…]} -->

---

Overlay two posterior distributions for visual comparison (use Show with extracted Graphics3D from each):

```wl
{IQBlochSpherePlot[
  IQAnalysis[
   IQSyntheticData[{0.7, 0.7, 0.0}/Sqrt[2], "RandomSeed" -> 13, 
    "NShots" -> 800]]],
  IQBlochSpherePlot[
  IQAnalysis[
   IQSyntheticData[{0.0, 0.7, 0.7}/Sqrt[2], "RandomSeed" -> 14, 
    "NShots" -> 800]]]}
```
<!-- => {Labeled[…], Labeled[…]} -->

## Applications

Visualize the output of state tomography on a Ramsey-style precessing state. The posterior cloud's elongation along σz reflects the smaller transverse uncertainty for an x-y dominated state:

```wl
IQBlochSpherePlot[
 IQSyntheticData[{0.95, 0.0, 0.0}, "RandomSeed" -> 15, 
   "NShots" -> 2000]["MeasurementData"], PlotLegends -> Automatic]
```
<!-- => Legended[…] -->

## Properties and Relations

IQBlochSpherePlot calls BlochSpherePlot on the posterior-mean Bloch vector for the base; the same vector is exposed directly via the IQAnalysis property:

```wl
IQAnalysis[
   IQSyntheticData[{1.0, 0.0, 0.0}, "RandomSeed" -> 1, 
    "NShots" -> 1500]]["BlochCredibleRegion"]["Center"]
```
<!-- => {"0.9638","-0.0556","-0.0011"} -->

---

The companion accessor IQBlochVectorAround returns the same posterior summary as a List of Around[] objects rather than a graphic:

```wl
IQBlochVectorAround[iq]
```
<!-- => {TemplateBox[{"0.964", "0.008"}, "Around", SyntaxForm -> PlusMinus],TemplateBox[{"-0.056", "0.026"}, "Around", SyntaxForm -> PlusMinus],TemplateBox[{"-0.001", "0.026"}, "Around", SyntaxForm -> PlusMinus]} -->

## Possible Issues

IQBlochSpherePlot requires the three-basis tomography path. A single-basis input has no defined posterior over the Bloch ball; the call returns $Failed:

```wl
IQBlochSpherePlot[
 IQAnalysis[
  IQSyntheticData[{0.0, 0.0, 1.0}, "RandomSeed" -> 2, 
   "NShots" -> 1000, "Bases" -> {"z"}]]]
```
<!-- => $Failed -->

---

Empty input data (no shots) cannot fit blobs and the underlying IQAnalysis fails; the plot is also $Failed.

## Neat Examples

A Bloch-sphere posterior with sample cloud, credible ellipsoid, and Mahalanobis-distance legend for the |+y〉 state:

```wl
IQBlochSpherePlot[
 IQAnalysis[
  IQSyntheticData[{0.0, 1.0, 0.0}, "RandomSeed" -> 16, 
   "NShots" -> 1500]], PlotLegends -> Automatic]
```
<!-- => Legended[…] -->
