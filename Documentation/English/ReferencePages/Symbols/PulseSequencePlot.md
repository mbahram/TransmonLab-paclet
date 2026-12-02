---
Template: Symbol
Name: PulseSequencePlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/PulseSequencePlot
Keywords: [pulse sequence, waveform, plot, visualization, timeline, Ramsey, Hahn echo, CPMG, lane diagram]
SeeAlso: [PulseSequence, Pulse, ScaledPulse, Drive, Readout, Delay, Sync, FrameRotation, SetFrequency, BuildTimeline]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[PulseSequencePlot]()"["*seq*"]"</code> renders a multi-lane waveform diagram of the PulseSequence seq, with one horizontal lane per element.

<code>[PulseSequencePlot]()"["*pulse*"]"</code> auto-wraps a bare Pulse in a single-element PulseSequence and renders it on a qubit lane.

## Details & Options

- PulseSequencePlot produces a Graphics object, not a Dynamic. It is the canonical visualization for a PulseSequence: each element of the sequence becomes a horizontal lane, with pulse envelopes drawn as filled curves and instantaneous operations as vertical markers.
- Six operation types are rendered, each with a distinct visual style:
- - Drive: filled envelope in the element's palette colour, labelled with the pulse name (and amplitude, for ScaledPulse).
- - Readout: filled envelope in amber, labelled "Readout".
- - Delay: a light dashed rectangle spanning the delay duration.
- - Sync: a red dashed vertical line spanning the synchronized lanes.
- - FrameRotation: a vertical tick on the lane, labelled with the rotation angle (as a multiple of pi when possible).
- - SetFrequency: a vertical tick on the lane, labelled with the new IF.
- Time axes are in nanoseconds. Element names appear as left-axis tick labels.
- PulseSequencePlot accepts the same options as Graphics. Pass them as trailing options; they override the defaults (ImageSize -> 700, AspectRatio dependent on lane count, FontFamily -> Helvetica).
- When passed a bare Pulse or ScaledPulse, PulseSequencePlot auto-wraps it as PulseSequence[{Drive[pulse, "qubit"]}], a fast preview for a single envelope without typing the full sequence syntax.
- PulseSequencePlot is also reachable via PulseSequence's property dispatch: seq["Plot"] returns the same Graphics. Use the bare PulseSequencePlot when forwarding Graphics options is convenient.

## Basic Examples

The simplest case, a single Gaussian drive on the qubit lane:

```wl
PulseSequencePlot[PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"]]]
```

---

A two-lane drive-then-readout sequence, the canonical Rabi shape:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  Readout["resonator", 200]]]
```

---

Pass a bare Pulse to preview its envelope without constructing a full sequence:

```wl
PulseSequencePlot[Pulse["Gaussian", 40]]
```

---

A Ramsey sequence with a free-evolution delay between two pi/2 pulses:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[200], 
  Drive[Pulse["Gaussian", 40], "qubit"], Readout["resonator", 200]]]
```

## Scope

### Drives

A single Drive is rendered as a filled coloured envelope on the element's lane:

```wl
PulseSequencePlot[PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"]]]
```

---

### Readout: bare and shaped

A bare Readout uses a constant placeholder envelope:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  Readout["resonator", 300]]]
```

---

Readout with an explicit Pulse uses the shaped envelope:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  Readout[Pulse["FlatTop", 500], "resonator"]]]
```

---

### Delays

A global Delay draws a dashed rectangle across every lane:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[100], 
  Drive[Pulse["Gaussian", 40], "qubit"]]]
```

---

### Sync

Sync renders as a red dashed vertical line connecting the synchronized lanes:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  Drive[Pulse["Gaussian", 100], "resonator"], 
  Sync["qubit", "resonator"], Readout["resonator", 200]]]
```

---

### FrameRotation

A FrameRotation is a virtual Z-gate: instantaneous, marked with a vertical tick labelled by the rotation angle (formatted as a multiple of pi when possible):

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  FrameRotation["qubit", \[Pi]/2], 
  Drive[Pulse["Gaussian", 40], "qubit"]]]
```

---

### SetFrequency

A SetFrequency event is rendered as a vertical tick on the affected lane, labelled with the new IF in Hz:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  SetFrequency["qubit", 5.0 * 10^9], 
  Drive[Pulse["Gaussian", 40], "qubit"]]]
```

## Generalizations and Extensions

Programmatically build and plot a CPMG-N dynamical-decoupling sequence:

```wl
With[{n = 4}, 
 PulseSequencePlot[
  PulseSequence[
   Flatten[{Drive[Pulse["Gaussian", 40], "qubit"], 
     Table[{Delay[100], Drive[Pulse["Gaussian", 80], "qubit"], 
       Delay[100]}, {n}], Drive[Pulse["Gaussian", 40], "qubit"], 
     Readout["resonator", 200]}]]]]
```

## Options

PulseSequencePlot accepts every Graphics option as a trailing argument; they override the internal defaults.

### ImageSize

Set the rendered width directly:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  Readout["resonator", 200]], ImageSize -> 400]
```

---

### Background

Light backgrounds work well for printed pages:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
  Readout["resonator", 200]], Background -> GrayLevel[0.97]]
```

## Applications

A Ramsey T2* sequence: two pi/2 pulses separated by a free-evolution delay:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[200], 
  Drive[Pulse["Gaussian", 40], "qubit"], Readout["resonator", 300]]]
```

---

A T1 measurement: a pi pulse followed by an idle delay before readout:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 80], "qubit"], Delay[1000], 
  Readout["resonator", 300]]]
```

---

A Hahn-echo sequence: a pi-pulse between two pi/2 pulses refocuses inhomogeneous dephasing:

```wl
PulseSequencePlot[
 PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[200], 
  Drive[Pulse["Gaussian", 80], "qubit"], Delay[200], 
  Drive[Pulse["Gaussian", 40], "qubit"], Readout["resonator", 300]]]
```

## Properties and Relations

PulseSequencePlot is reachable via PulseSequence's property dispatch: seq["Plot"] is shorthand for PulseSequencePlot[seq]:

```wl
With[{seq = 
   PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
    Readout["resonator", 200]]}, 
 seq["Plot"] === PulseSequencePlot[seq]]
```
<!-- => True -->

---

The auto-wrap form PulseSequencePlot[pulse_Pulse] is shorthand for PulseSequencePlot[PulseSequence[Drive[pulse, "qubit"]]]:

```wl
PulseSequencePlot[Pulse["Gaussian", 40]]
```

## Possible Issues

Element names are taken literally from the operations; typos propagate silently into the lane labels. Compare a typo'd "Qbit" lane against the standard "qubit" lane:

```wl
PulseSequencePlot[PulseSequence[Drive[Pulse["Gaussian", 40], "Qbit"]]]
```

---

Operations on different elements with no Sync are rendered in parallel from t = 0. Sequential semantics across elements require an explicit Sync.

---

PulseSequencePlot only knows the six operation types listed in Notes. Operations with unknown heads are silently skipped from the visualization (no message).

## Neat Examples

Four standard characterization sequences laid out as a 2x2 grid:

```wl
Grid[Partition[{Labeled[
    PulseSequencePlot[
     PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], 
      Readout["resonator", 200]]], "Rabi", Top], 
   Labeled[PulseSequencePlot[
     PulseSequence[Drive[Pulse["Gaussian", 80], "qubit"], Delay[1000], 
      Readout["resonator", 200]]], "T1", Top], 
   Labeled[PulseSequencePlot[
     PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[200], 
      Drive[Pulse["Gaussian", 40], "qubit"], Readout["resonator", 200]]], 
    "Ramsey", Top], 
   Labeled[PulseSequencePlot[
     PulseSequence[Drive[Pulse["Gaussian", 40], "qubit"], Delay[200], 
      Drive[Pulse["Gaussian", 80], "qubit"], Delay[200], 
      Drive[Pulse["Gaussian", 40], "qubit"], Readout["resonator", 200]]], 
    "Hahn echo", Top]}, 2]]
```
