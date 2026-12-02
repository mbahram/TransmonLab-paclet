---
Template: Symbol
Name: Drive
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Drive
Keywords: [drive, pulse, qubit, gate, control, Rabi, DRAG]
SeeAlso: [PulseSequence, Pulse, Amplitude, ScaledPulse, Delay, Sync, Readout, FrameRotation, BuildTimeline]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Drive]()[*pulse*,*element*]</code> plays a pulse on a named element inside a PulseSequence.

<code>[Drive]()[*pulse*,*element*,*duration*]</code> plays the pulse with a duration override in nanoseconds.

## Details & Options

- Drive is an inert operation head. It stores its arguments without evaluation and is consumed by BuildTimeline to produce envelope arrays.
- The pulse argument must be a Pulse or ScaledPulse object. The element argument is a String identifying a channel, typically "Qubit" or "Resonator".
- When a duration override is supplied, the pulse envelope is linearly resampled from its native duration to the new value (ns). The pulse shape itself is preserved; only its time axis is rescaled.
- An amplitude-scaled pulse is constructed by wrapping the pulse with Amplitude (e.g. Drive[Amplitude[0.5][Pulse["Gaussian", 40]], "Qubit"]). The result is a ScaledPulse, which Drive accepts identically.
- Drive operations advance the element clock by the pulse duration (or by the duration override if given). Sequential Drive operations on the same element stack back-to-back.
- Drive operations on different elements are independent. Use Sync to align element clocks when needed.

## Basic Examples

A Drive operation playing a Gaussian pulse on the qubit:

```wl
Drive[Pulse["Gaussian", 100], "Qubit"]
```

A Drive with a duration override of 50 ns:

```wl
Drive[Pulse["Gaussian", 100], "Qubit", 50]
```

A Drive with an amplitude-scaled pulse, produced via Amplitude:

```wl
Drive[Amplitude[0.5][Pulse["Gaussian", 100]], "Qubit"]
```

Drive operations are most often used inside a PulseSequence:

```wl
PulseSequence[Drive[Pulse["Gaussian", 100], "Qubit"], 
 Readout["Resonator", 200]]
```

## Scope

### Two-argument form

Drive[pulse, element] is the basic two-argument form. The pulse must be a Pulse or ScaledPulse object:

```wl
Drive[Pulse["Gaussian", 40], "Qubit"]
```

---

Different pulse shapes, DRAG, FlatTop, Square, Cosine, all bind identically:

```wl
Drive[Pulse["DRAG", 40], "Qubit"]
```

### Three-argument form (duration override)

The optional third argument overrides the pulse duration in nanoseconds. The shape is resampled, the time axis rescaled:

```wl
Drive[Pulse["Gaussian", 100], "Qubit", 50]
```

---

A duration override lets one named pulse be reused at multiple lengths, e.g. for Rabi oscillations:

```wl
Table[Drive[Pulse["Gaussian", 100], "Qubit", d], {d, {20, 40, 80}}]
```

### Amplitude-scaled pulse

Amplitude[a] is a unary scaler that wraps a pulse into a ScaledPulse:

```wl
Amplitude[0.5][Pulse["Gaussian", 40]]
```

---

Drive accepts the ScaledPulse identically:

```wl
Drive[Amplitude[0.5][Pulse["Gaussian", 40]], "Qubit"]
```

### Different elements

The element name is an arbitrary String; the constructor does not restrict it. Typical names are "Qubit" and "Resonator":

```wl
Drive[Pulse["Gaussian", 40], "Resonator"]
```

## Generalizations and Extensions

Multiple Drives on the same element stack back-to-back, each advancing the clock:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Drive[Pulse["Gaussian", 40], "Qubit"]]["EstimatedDuration"]
```
<!-- => 80.` -->

---

Drives on different elements run independently from the start, unless joined by Sync:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Drive[Pulse["Gaussian", 60], "Resonator"]]["Elements"]
```
<!-- => {"Qubit", "Resonator"} -->

---

A composite pulse: bracket a Drive between two FrameRotation operations for a virtual-Z conjugation:

```wl
PulseSequence[FrameRotation["Qubit", -Pi/4], 
 Drive[Pulse["Gaussian", 40], "Qubit"], FrameRotation["Qubit", Pi/4]]
```

## Applications

A single π-pulse used to invert the qubit, typically calibrated by sweeping amplitude:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Readout["Resonator", 200]]
```

---

A Drive at reduced amplitude (here 0.5, suitable for the first half-rotation of a Ramsey sequence after amplitude calibration):

```wl
PulseSequence[Drive[Amplitude[0.5][Pulse["Gaussian", 40]], "Qubit"], 
 Readout["Resonator", 200]]
```

---

A DRAG pulse for leakage-suppressed single-qubit gates:

```wl
PulseSequence[Drive[Pulse["DRAG", 40], "Qubit"], 
 Readout["Resonator", 200]]
```

---

A Rabi calibration sweep: generate a list of drives with increasing duration:

```wl
Table[PulseSequence[Drive[Pulse["Gaussian", 100], "Qubit", d], 
  Readout["Resonator", 200]], {d, {10, 20, 40, 80}}]
```

## Properties and Relations

Drive is inert: its arguments are stored but not evaluated until the sequence is consumed by BuildTimeline or TransmonPhysics:

```wl
Head[Drive[Pulse["Gaussian", 40], "Qubit"]]
```
<!-- => Drive -->

---

Drive[pulse, element] has Length 2; the three-argument override has Length 3:

```wl
{Length[Drive[Pulse["Gaussian", 40], "Qubit"]], 
 Length[Drive[Pulse["Gaussian", 40], "Qubit", 50]]}
```
<!-- => {2, 3} -->

---

The pulse argument is the first part. The element string is the second:

```wl
With[{d = Drive[Pulse["Gaussian", 40], "Qubit"]}, {d[[1]], d[[2]]}]
```

---

Inside a PulseSequence, Drive contributes to DriveCount and is preserved in Operations:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Drive[Pulse["Gaussian", 60], "Qubit"]]["DriveCount"]
```
<!-- => 2 -->

---

The element name appears in seq["Elements"] after the sequence is constructed:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Drive[Pulse["Gaussian", 60], "Resonator"]]["Elements"]
```
<!-- => {"Qubit", "Resonator"} -->

---

The Drive duration is the pulse's native Duration, unless overridden by the third argument:

```wl
{Drive[Pulse["Gaussian", 100], "Qubit"][[1]]["Duration"], 
 Drive[Pulse["Gaussian", 100], "Qubit", 50][[3]]}
```
<!-- => {100.`, 50} -->

## Possible Issues

Drive expects a Pulse or ScaledPulse as the first argument. Passing a bare number leaves the Drive unevaluated as an inert form:

```wl
Drive[42, "Qubit"]
```

---

The element argument must be a String. Symbols or other heads are stored as-is; the auto-element detection inside PulseSequence will then miss them:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], Qubit]]["Elements"]
```
<!-- => {} -->

---

The duration override must be numeric. Symbolic durations propagate but are not resampled; BuildTimeline expects numeric values:

```wl
Drive[Pulse["Gaussian", 40], "Qubit", t]
```

---

A duration override of zero produces a degenerate Drive that consumes a sample point but does no useful work; prefer omitting the Drive entirely:

```wl
Drive[Pulse["Gaussian", 40], "Qubit", 0]
```

## Neat Examples

Compose a five-Drive sequence and plot the resulting envelope:

```wl
PulseSequence[
  Sequence @@ 
   Table[Drive[Pulse["Gaussian", 40], "Qubit"], {5}]]["Plot", 
 ImageSize -> 400]
```

---

A Rabi-style amplitude sweep: scaled drives at five amplitudes, each in its own sequence:

```wl
Grid[{Labeled[
     PulseSequence[Drive[Amplitude[#][Pulse["Gaussian", 80]], "Qubit"], 
       Readout["Resonator", 200]]["Plot", ImageSize -> 220], 
     "amp=" <> ToString[#], Top]} & /@ {0.2, 0.5, 1.0}, 
 Spacings -> {1, 1}]
```
