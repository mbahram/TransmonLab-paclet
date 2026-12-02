---
Template: Symbol
Name: Delay
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Delay
Keywords: [delay, wait, timing, idle, sequence, Ramsey, T1, free evolution]
SeeAlso: [PulseSequence, Drive, Sync, Readout, FrameRotation, SetFrequency, Pulse]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Delay]()[*dt*]</code> inserts a global time delay (ns) advancing every element's clock.

<code>[Delay]()[*dt*,*element*]</code> inserts an element-specific delay (ns) advancing only the named element.

## Details & Options

- Delay is an inert operation head consumed by BuildTimeline. It stores its arguments without evaluation.
- The global form Delay[dt] advances every element clock by dt nanoseconds. Use it for idle gaps that should appear across all channels uniformly.
- The element-specific form Delay[dt, element] advances only the named element's clock. Use it when one element must idle while others continue.
- Delay durations are in nanoseconds and must be numeric for BuildTimeline. Symbolic durations propagate but are not sampled.
- Delay produces no envelope output; the corresponding interval evaluates to zero in the element's InterpolatingFunction.
- A Delay between two Drive operations on the same element produces a true idle gap. A Delay between Drives on different elements has no effect on the others unless the global form is used or a Sync follows.

## Basic Examples

A 50-ns global delay applied to every element:

```wl
Delay[50]
```

A 100-ns delay applied only to the qubit channel:

```wl
Delay[100, "Qubit"]
```

Use Delay inside a PulseSequence between a drive and a readout:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[50], 
 Readout["Resonator", 200]]
```

The estimated duration reflects the contribution of the delay:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[50], 
  Readout["Resonator", 200]]["EstimatedDuration"]
```
<!-- => 290.` -->

## Scope

### Global delay

Delay[dt] is the global form. All element clocks advance by dt nanoseconds:

```wl
Delay[200]
```

---

Inside a sequence, a global Delay separates drive and readout windows uniformly:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[200], 
  Readout["Resonator", 200]]["EstimatedDuration"]
```
<!-- => 440.` -->

### Element-specific delay

Delay[dt, element] advances only the named element:

```wl
Delay[200, "Resonator"]
```

---

A qubit-only delay leaves the resonator clock untouched:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Delay[200, "Qubit"], 
  Drive[Pulse["Gaussian", 40], "Resonator"]]["Operations"]
```

### Symbolic durations

Delay accepts symbolic durations; the symbolic form propagates through PulseSequence accessors:

```wl
Delay[t]
```

---

BuildTimeline requires numeric durations; symbolic Delays must be substituted before timeline construction:

```wl
PulseSequence[Delay[t]] /. t -> 100
```

## Generalizations and Extensions

A Delay followed by Sync aligns all elements after an idle period on one channel:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Delay[100, "Qubit"], Sync["Qubit", "Resonator"], 
  Readout["Resonator", 200]]["EstimatedDuration"]
```
<!-- => 340.` -->

---

A list of Delays of varying length, for sweeping idle time in a T1 or Ramsey measurement:

```wl
Table[Delay[dt], {dt, {100, 500, 1000, 5000}}]
```

---

Build a Ramsey-time sweep by mapping over delays:

```wl
Table[PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[dt], 
   Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 200]][
  "EstimatedDuration"], {dt, {0, 200, 500, 1000}}]
```
<!-- => {280.`, 480.`, 780.`, 1280.`} -->

## Applications

A Ramsey $T_{2}$* free-evolution period between two π/2 pulses:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[500], 
 Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 200]]
```

---

A $T_{1}$ decay window: π-pulse, long Delay, readout:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[10000], 
 Readout["Resonator", 200]]
```

---

A Hahn-echo pair of Delays bracketing a refocusing π-pulse:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[200], 
 Drive[Pulse["Gaussian", 80], "Qubit"], Delay[200], 
 Drive[Pulse["Gaussian", 40], "Qubit"], Readout["Resonator", 200]]
```

---

Element-specific Delays let the resonator idle while qubit pulses continue, useful for protecting readout dead-time:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Delay[1000, "Resonator"], Readout["Resonator", 200]]["Operations"]
```

## Properties and Relations

Delay is inert: it stores arguments without evaluation:

```wl
Head[Delay[100]]
```
<!-- => Delay -->

---

The global form has length 1; the element-specific form has length 2:

```wl
{Length[Delay[100]], Length[Delay[100, "Qubit"]]}
```
<!-- => {1, 2} -->

---

The duration is the first part; the element (if present) is the second:

```wl
With[{d = Delay[100, "Qubit"]}, {d[[1]], d[[2]]}]
```
<!-- => {100, "Qubit"} -->

---

Delay does not contribute to DriveCount or ReadoutCount; it advances clocks but produces no envelope sample:

```wl
With[{seq = 
   PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[100], 
    Readout["Resonator", 200]]}, {seq["DriveCount"], 
  seq["ReadoutCount"], seq["OperationCount"]}]
```
<!-- => {1, 1, 3} -->

---

Delays do contribute to EstimatedDuration: their durations sum into the total:

```wl
PulseSequence[Delay[100], Delay[200], Delay[300]]["EstimatedDuration"]
```
<!-- => 600 -->

---

The element name in an element-specific Delay is also auto-detected into seq["Elements"]:

```wl
PulseSequence[Delay[100, "Qubit"], Delay[200, "Resonator"]]["Elements"]
```
<!-- => {"Qubit", "Resonator"} -->

## Possible Issues

Delay[0] is a zero-duration idle; it has no effect on the timeline. Prefer omitting it:

```wl
PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[0], 
  Readout["Resonator", 200]]["EstimatedDuration"]
```
<!-- => 240.` -->

---

Negative durations propagate but have undefined semantics; BuildTimeline produces invalid envelopes:

```wl
Delay[-50]
```

---

A symbolic Delay must be substituted before passing to BuildTimeline; otherwise interpolation receives non-numeric inputs:

```wl
PulseSequence[Delay[tau]]["EstimatedDuration"]
```
<!-- => tau -->

---

The element argument to the two-argument form must be a String. A Symbol disables element-specific dispatch and the delay is treated as inert with no advance:

```wl
PulseSequence[Delay[100, Qubit], 
  Drive[Pulse["Gaussian", 40], "Qubit"]]["Elements"]
```
<!-- => {"Qubit"} -->

---

Delay[dt, element] where element is not yet referenced in the sequence is benign but produces no timing change: the clock for that element starts at 0 and the Delay still advances it:

```wl
PulseSequence[Delay[100, "NewElement"]]["Elements"]
```
<!-- => {"NewElement"} -->

## Neat Examples

A Ramsey scan as a Manipulate over Delay duration, visualized through the envelope plot:

```wl
With[{makeSeq = 
   PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], Delay[#], 
     Drive[Pulse["Gaussian", 40], "Qubit"], 
     Readout["Resonator", 200]] &}, 
 Grid[Partition[{makeSeq[50]["Plot", ImageSize -> 220], 
    makeSeq[200]["Plot", ImageSize -> 220], 
    makeSeq[500]["Plot", ImageSize -> 220], 
    makeSeq[1000]["Plot", ImageSize -> 220]}, 2], Spacings -> {1, 1}]]
```
