---
Template: Symbol
Name: PulseSequence
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/PulseSequence
Keywords: [pulse sequence, experiment, quantum control, drive, readout, Ramsey, Hahn echo, CPMG, timeline]
SeeAlso: [Drive, Delay, Sync, Readout, FrameRotation, SetFrequency, Pulse, PulseSequencePlot, BuildTimeline, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[PulseSequence]()[$op_{1}$,$op_{2}$,…]</code> defines an ordered sequence of pulse operations.

<code>[PulseSequence]()[{$op_{1}$,$op_{2}$,…}]</code> constructs the same sequence from a list of operations.

## Details & Options

- Operations are executed in order. Each operation advances the clock on its target element. Durations are in nanoseconds.
- Element names are auto-detected from the operations. Common elements are "Qubit" and "Resonator".
- Valid operation heads are Drive, Delay, Sync, Readout, SetFrequency, and FrameRotation. See their individual reference pages.
- A PulseSequence is an inert data structure. It becomes executable when passed to TransmonPhysics or BuildTimeline.
- Use Sync to align element clocks when operations on different elements have different durations.
- The variadic form PulseSequence[op1, op2, …] and the list form PulseSequence[{op1, op2, …}] produce identical objects.
- Property access via seq["PropertyName"] returns operation count, elements, summary, estimated duration, envelopes, or a plot of the sequence.

## Basic Examples

A drive-then-readout sequence:

```wl
PulseSequence[Drive[Pulse["Gaussian", 100], "Qubit"], 
 Readout["Resonator", 200]]
```

Assign a sequence and view its auto-detected elements:

```wl
seq = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[100], 
  Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 300]]
```

```wl
seq["Elements"]
```
<!-- => {"Qubit", "Resonator"} -->

A one-line human-readable summary of the operation counts:

```wl
seq["Summary"]
```
<!-- => "Drive\[Times]2 \[RightArrow] Delay\[Times]1 \[RightArrow] \ Readout\[Times]1" -->

A rough total duration in nanoseconds, summed from the operations:

```wl
seq["EstimatedDuration"]
```
<!-- => 480.` -->

List all available properties:

```wl
seq["Properties"]
```
<!-- => {"DriveCount", "Elements", "Envelope", "EstimatedDuration", \ "OperationCount", "Operations", "Plot", "Properties", \ "PropertyGuide", "ReadoutCount", "Summary"} -->

## Scope

### Construction

The variadic form takes operations as separate arguments:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Readout["Resonator", 200]]
```

---

The list form takes a single list of operations:

```wl
PulseSequence[{Drive[Pulse["Gaussian", 40], "Qubit"], 
  Readout["Resonator", 200]}]
```

---

Both forms produce identical objects:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Readout["Resonator", 200]] === 
 PulseSequence[{Drive[Pulse["Gaussian", 40], "Qubit"], 
   Readout["Resonator", 200]}]
```
<!-- => True -->

### Drive operations

A Drive plays a Pulse on a named element:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"]]
```

---

Multiple drives stack in order, each advancing the element clock:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Drive[Pulse["Gaussian", 60], "Qubit"]]
```

### Delay operations

A global Delay advances every element clock by the same amount:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[100], 
 Readout["Resonator", 200]]
```

---

An element-specific Delay only advances the named element's clock:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Delay[100, "Qubit"], Readout["Resonator", 200]]
```

### Sync operations

Sync aligns all named element clocks to the maximum:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Sync["Qubit", "Resonator"], Readout["Resonator", 200]]
```

### FrameRotation and SetFrequency

FrameRotation rotates the rotating-frame phase on an element, a zero-duration virtual-Z gate:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 FrameRotation["Qubit", Pi/2], Drive[Pulse["Gaussian", 40], "Qubit"], 
 Readout["Resonator", 200]]
```

---

SetFrequency updates an element's intermediate-frequency mid-sequence:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 SetFrequency["Qubit", 5.0*10^9], Drive[Pulse["Gaussian", 40], "Qubit"]]
```

### Readout operations

A bare Readout uses a default measurement window with a constant envelope:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Readout["Resonator", 500]]
```

---

Readout with an explicit pulse uses a shaped envelope (typical flat-top):

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Readout[Pulse["FlatTop", 500], "Resonator"]]
```

## Generalizations and Extensions

Insert Sync after parallel drives so subsequent operations begin together:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Drive[Pulse["Gaussian", 100], "Resonator"], Sync["Qubit", "Resonator"], 
 Readout["Resonator", 200]]
```

---

Combine FrameRotation with Drive to implement a composite single-qubit gate:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 FrameRotation["Qubit", Pi/2], Drive[Pulse["Gaussian", 40], "Qubit"], 
 FrameRotation["Qubit", -Pi/2]]
```

---

Generate a CPMG-N sequence programmatically using Flatten and Table:

```wl
With[{n = 2}, 
 PulseSequence[
  Sequence @@ 
   Flatten @ 
    Join[{Drive[Pulse["Gaussian", 40], "Qubit"]}, 
     Table[{Delay[100], Drive[Pulse["Gaussian", 80], "Qubit"], 
       Delay[100]}, {n}], {Drive[Pulse["Gaussian", 40], "Qubit"], 
      Readout["Resonator", 200]}]]]
```

## Applications

A Ramsey $T_{2}$* sequence: two π/2 pulses separated by a free-evolution delay:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[200], 
 Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 300]]
```

---

A Hahn-echo $T_{2}$ sequence adds a π-pulse between two π/2 pulses to refocus inhomogeneous dephasing:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[200], 
 Drive[Pulse["Gaussian", 80], "Qubit"], Delay[200], 
 Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 300]]
```

---

A $T_{1}$ measurement: a π-pulse followed by an idle delay before readout:

```wl
PulseSequence[Drive[Pulse["Gaussian", 80], "Qubit"], Delay[1000], 
 Readout["Resonator", 300]]
```

---

Rabi oscillation: a single drive of variable duration. Rebuild for each amplitude by replacing the pulse:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
 Readout["Resonator", 300]]
```

## Properties and Relations

Build a sequence to introspect:

```wl
seq = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[50], 
  Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 200]]
```

---

The list of stored operations is preserved in order:

```wl
seq["Operations"]
```

---

Auto-detected element names appear in the order they are first referenced:

```wl
seq["Elements"]
```
<!-- => {"Qubit", "Resonator"} -->

---

Counts of operations by head:

```wl
{seq["OperationCount"], seq["DriveCount"], seq["ReadoutCount"]}
```
<!-- => {4, 2, 1} -->

---

The envelope on a single element is returned as an InterpolatingFunction for direct evaluation, plotting, or numerical integration:

```wl
seq["Envelope", "Qubit"]
```

---

Without an element argument, seq["Envelope"] returns an Association of InterpolatingFunctions keyed by element name:

```wl
Keys[seq["Envelope"]]
```
<!-- => {"Qubit", "Resonator"} -->

---

The default visualization is a multi-lane PulseSequencePlot:

```wl
seq["Plot", ImageSize -> 400]
```

---

The variadic and list constructors yield identical objects:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"]] === 
 PulseSequence[{Drive[Pulse["Gaussian", 40], "Qubit"]}]
```
<!-- => True -->

---

The PropertyGuide returns a Dataset documenting every accessor:

<!-- #| screenshot: true -->
```wl
seq["PropertyGuide"]
```

## Possible Issues

A PulseSequence whose operations all act on a single element will not auto-detect other elements. Asking for a different element's envelope returns the unevaluated expression:

```wl
seqOne = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"]]
```

```wl
seqOne["Elements"]
```
<!-- => {"Qubit"} -->

---

Operations on different elements with no Sync run in parallel from the start. Sequential semantics across elements require an explicit Sync:

```wl
PulseSequence[Drive[Pulse["Gaussian", 100], "Qubit"], 
  Drive[Pulse["Gaussian", 200], "Resonator"]]["EstimatedDuration"]
```
<!-- => 300.` -->

---

The constructor does not validate that referenced element names exist on a hardware target. Element-name typos propagate silently:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qbit"]]["Elements"]
```
<!-- => {"Qbit"} -->

---

Passing arguments that are not recognized operation heads leaves the call unevaluated:

```wl
PulseSequence[42]
```
<!-- => PulseSequence[42] -->

## Neat Examples

A complete characterization battery as four sequences, Rabi, T1, Ramsey, Hahn echo, visualized side by side:

```wl
Grid[Partition[{
       Labeled[
    PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
      Readout["Resonator", 200]]["Plot", ImageSize -> 250], "Rabi", 
    Top],
       Labeled[
    PulseSequence[Drive[Pulse["Gaussian", 80], "Qubit"], Delay[1000], 
      Readout["Resonator", 200]]["Plot", ImageSize -> 250], "T1", Top],
       Labeled[
    PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[200], 
      Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 200]][
     "Plot", ImageSize -> 250], "Ramsey", Top],
       Labeled[
    PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[200], 
      Drive[Pulse["Gaussian", 80], "Qubit"], Delay[200], 
      Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 200]][
     "Plot", ImageSize -> 250], "Hahn echo", Top]
     }, 2], Spacings -> {1, 1}]
```
