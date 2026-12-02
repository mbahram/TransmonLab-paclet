---
Template: Symbol
Name: Timeline
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Timeline
Keywords: [timeline, envelope, waveform, compiled, I/Q, sweep frame, acquisition, ADC, sample-level]
SeeAlso: [BuildTimeline, TransmonPhysics, PulseSequence, TransmonSystem, Sweep, Drive, Readout]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Timeline]()[*data*]</code> represents the compiled, sample-level Timeline produced by BuildTimeline; data is an Association of envelopes, acquisitions, events, and sweep metadata.

<code>[Timeline]()[*data*][*"prop"*]</code> returns the value of property "prop" via property dispatch (e.g. tl["Duration"], tl["Envelopes"], tl["AdcAcquisitions"]).

## Details & Options

- Timeline is normally constructed by BuildTimeline, not by hand. It is the canonical hand-off object between the symbolic PulseSequence layer and the numerical TransmonPhysics simulator.
- Timeline objects display as a summary box showing the padded duration, the auto-detected elements, and the sweep status (single-shot vs. 1-D or 2-D parameter sweep).
- All envelopes are sampled at 1 sample/ns, packed as real arrays clipped to the range [-1, 1]. The I-channel envelopes live under "Envelopes" and the Q-channel envelopes under "EnvelopesQ".
- Property access uses Wolfram-Language string keys: tl["PropertyName"]. Use tl["Properties"] to list every available key and tl["PropertyGuide"] for a Dataset documenting each.
- For a 1-D sweep, tl["SweepFrames"] is an Association keyed by 1, 2, …, len(values). Each frame stores the per-element envelopes, the EnvelopesQ, the acquisition windows, and the events for that point. The top-level envelopes and acquisitions hold the first sweep frame for back-compat with single-shot consumers.
- For a 2-D sweep, the same frame indexing flattens the outer×inner product; each frame also carries the (SweepValue1, SweepValue2) pair.
- Unknown property keys return Missing["KeyAbsent", key] rather than firing a message. The private accessor tl["Data"] returns the raw inner Association for debugging.
- Properties at a glance (Tier-1):

|   |   |   |
|---|---|---|
| "Duration" | Integer (ns) | padded timeline duration |
| "Envelopes" | Association[StringPackedArray] | per-element I-channel envelope arrays (1 sample/ns) |
| "EnvelopesQ" | Association[StringPackedArray] | per-element Q-channel envelope arrays |
| "AdcAcquisitions" | List[Association] | readout windows: keys "Element", "Start", "End" |
| "Events" | List[Association] | Sync / FrameRotation / SetFrequency events |
| "Elements" | List[String] | auto-detected element names |
| "SweepFrames" | Association[IntegerAssociation] | per-sweep-point frame data (1-D and 2-D) |
| "SweepKey" | String | None | swept parameter name (None for single-shot) |
| "SweepValues" | List[Real] | sweep parameter values (outer sweep for 2-D) |
| "SweepValues2" | List[Real] | inner sweep values (2-D only) |
| "SweepPoints" | Integer | total number of frames (product for 2-D) |
| "Summary" | String | human-readable one-line summary |
| "HasSweep" | Boolean | True iff SweepKey ≠ None |
| "Is2DSweep" | Boolean | True iff SweepValues2 is present |
| "Name" | String | experiment / sweep label |
| "Source" | String | originating package ("TransmonLab") |
| "Properties" | List[String] | every property name supported by dispatch |
| "PropertyGuide" | Dataset | introspectable per-property documentation |

## Basic Examples

The result of BuildTimeline is a Timeline object displayed as a summary box: padded duration, the auto-detected elements, and the sweep status:

```wl
sys = TransmonSystem[];
seq = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
   Readout["Resonator", 200]];
BuildTimeline[sys, seq]
```

A 1-D sweep produces a Timeline whose summary box shows the swept-parameter name and the number of frames:

```wl
ampSweep = Sweep["Amplitude", Range[0, 1, 0.1]];
BuildTimeline[sys, 
 PulseSequence[
  Drive[ScaledPulse[Pulse["Gaussian", 40], ampSweep], "Qubit"], 
  Readout["Resonator", 200]], ampSweep]
```

A 2-D sweep summary box shows the product of the two sweep lengths:

```wl
BuildTimeline[sys, 
 PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
  Readout["Resonator", 200]], {Sweep["Amplitude", {0.0, 0.5, 1.0}], 
  Sweep["Wait", {0, 100, 200}]}]
```

Property dispatch returns a human-readable one-line summary string:

```wl
tl = BuildTimeline[sys, seq];
tl["Summary"]
```
<!-- => "500 ns, 2 element(s), single shot" -->

The list of every available property:

```wl
tl["Properties"]
```
<!-- => {"AdcAcquisitions", "Duration", "Elements", "Envelopes", \ "EnvelopesQ", "Events", "HasSweep", "Is2DSweep", "Name", \ "Properties", "PropertyGuide", "Source", "Summary", "SweepFrames", \ "SweepKey", "SweepPoints", "SweepValues"} -->

## Scope

Every Timeline object originates from BuildTimeline; the head is Timeline:

```wl
Head[BuildTimeline[sys, seq]]
```
<!-- => Timeline -->

---

tl["Data"] exposes the raw inner Association, useful for debugging and round-trips:

```wl
tlBare = BuildTimeline[sys, seq];
Head[tlBare] === Timeline && AssociationQ[tlBare["Data"]]
```
<!-- => True -->

## Generalizations and Extensions

The HasSweep predicate distinguishes single-shot from swept Timelines:

```wl
{tl["HasSweep"], 
 BuildTimeline[sys, 
   PulseSequence[
    Drive[ScaledPulse[Pulse["Gaussian", 40], ampSweep], "Qubit"], 
    Readout["Resonator", 200]], ampSweep]["HasSweep"]}
```
<!-- => {False, True} -->

---

Is2DSweep identifies a 2-D sweep timeline:

```wl
{tl["Is2DSweep"], 
 BuildTimeline[sys, 
   seq, {Sweep["Amplitude", {0.0, 0.5, 1.0}], 
    Sweep["Wait", {0, 100, 200}]}]["Is2DSweep"]}
```
<!-- => {False, True} -->

## Applications

List the elements whose envelopes are stored:

```wl
Keys[tl["Envelopes"]]
```
<!-- => {"Qubit", "Resonator"} -->

---

Sample the first few values of the qubit envelope (rising edge of a Gaussian pulse):

```wl
Take[tl["Envelopes"]["Qubit"], 5]
```
<!-- => {0.04393693362340742`, 0.059587318761986086`, 0.07955950871822769`, \ 0.10457900128900145`, 0.1353352832366127`} -->

---

Inspect the acquisition windows the Readouts left in the Timeline:

```wl
tl["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>} -->

## Properties and Relations

### Timeline scalars

tl["Duration"] returns the padded total duration in nanoseconds (Integer):

```wl
tl["Duration"]
```
<!-- => 500 -->

---

tl["Name"] is the experiment label, defaulting to "Experiment" for single shots and to the sweep key for swept Timelines:

```wl
tl["Name"]
```
<!-- => "Experiment" -->

---

tl["Source"] identifies the originating package:

```wl
tl["Source"]
```
<!-- => "TransmonLab" -->

---

tl["Summary"] is a one-line human-readable description:

```wl
tl["Summary"]
```
<!-- => "500 ns, 2 element(s), single shot" -->

### Sweep metadata

tl["HasSweep"] is True iff the Timeline carries sweep data:

```wl
tl["HasSweep"]
```
<!-- => False -->

---

tl["Is2DSweep"] is True iff there is a second sweep dimension (SweepValues2 present):

```wl
tl["Is2DSweep"]
```
<!-- => False -->

---

tl["SweepPoints"] is the total frame count (product of the two sweeps in 2-D):

```wl
tlSwept = 
  BuildTimeline[sys, 
   PulseSequence[
    Drive[ScaledPulse[Pulse["Gaussian", 40], ampSweep], "Qubit"], 
    Readout["Resonator", 200]], ampSweep];
tlSwept["SweepPoints"]
```
<!-- => 11 -->

---

tl["SweepKey"] is the swept parameter name (None for single shots):

```wl
tlSwept["SweepKey"]
```
<!-- => "Amplitude" -->

---

tl["SweepValues"] is the outer-sweep value list:

```wl
tlSwept["SweepValues"]
```
<!-- => {0.`, 0.1`, 0.2`, 0.30000000000000004`, 0.4`, 0.5`, \ 0.6000000000000001`, 0.7000000000000001`, 0.8`, 0.9`, 1.`} -->

---

tl["SweepValues2"] is the inner-sweep value list for 2-D sweeps:

```wl
tl2D = BuildTimeline[sys, 
   seq, {Sweep["Amplitude", {0.0, 0.5, 1.0}], 
    Sweep["Wait", {0, 100, 200}]}];
tl2D["SweepValues2"]
```
<!-- => {0.`, 100.`, 200.`} -->

### Element data

tl["Elements"] reproduces seq["Elements"] from the input PulseSequence:

```wl
tl["Elements"]
```
<!-- => {"Qubit", "Resonator"} -->

---

tl["Envelopes"] is an Association keyed by element, of packed real I-channel arrays:

```wl
Keys[tl["Envelopes"]]
```
<!-- => {"Qubit", "Resonator"} -->

---

tl["EnvelopesQ"] holds the Q-channel; a DRAG drive populates both channels:

```wl
tlDRAG = BuildTimeline[sys, 
   PulseSequence[Drive[Pulse["DRAG", 24], "Qubit"]]];
Take[tlDRAG["EnvelopesQ"]["Qubit"], 5]
```
<!-- => {0.0228838195955247`, 0.03455494481066073`, 0.04954937500420441`, \ 0.06735219683349719`, 0.08658062804767229`} -->

### Acquisitions & events

tl["AdcAcquisitions"] lists every readout window in time order:

```wl
tl["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>} -->

---

tl["Events"] records Sync alignments, SetFrequency updates, and FrameRotation events:

```wl
tlSync = BuildTimeline[sys, 
   PulseSequence[Drive[Pulse["Gaussian", 100], "Qubit"], 
    Drive[Pulse["Gaussian", 50], "Resonator"], 
    Sync["Qubit", "Resonator"], Readout["Resonator", 200]]];
tlSync["Events"]
```
<!-- => {<|"Type" -> "Align", "Timestamp" -> 100, "Elements" -> {"Qubit", "Resonator"}|>} -->

### Sweep frames

tl["SweepFrames"] is an Association keyed by integer sweep index:

```wl
Keys[tlSwept["SweepFrames"]]
```
<!-- => {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11} -->

### Introspection

tl["Properties"] enumerates every supported property name (showing the first six):

```wl
Take[tl["Properties"], 6]
```
<!-- => {"AdcAcquisitions", "Duration", "Elements", "Envelopes", \ "EnvelopesQ", "Events"} -->

---

tl["PropertyGuide"] returns a Dataset documenting every property's shape and meaning:

```wl
Head[tl["PropertyGuide"]]
```
<!-- => Dataset -->

### Relation to BuildTimeline

The raw inner Association tl["Data"] carries the same values as the property dispatch; round-trip on Duration:

```wl
BuildTimeline[sys, seq]["Data"]["Duration"] === 
 BuildTimeline[sys, seq]["Duration"]
```
<!-- => True -->

---

The Properties list includes both the data keys and the computed properties:

```wl
MemberQ[tl["Properties"], "Summary"] && 
 MemberQ[tl["Properties"], "HasSweep"]
```
<!-- => True -->

## Possible Issues

Unknown property keys return Missing["KeyAbsent", key] rather than firing a message:

```wl
tl["NotAProperty"]
```
<!-- => Missing["KeyAbsent", "NotAProperty"] -->

---

tl["SweepValues2"] on a 1-D-swept Timeline returns Missing["KeyAbsent", "SweepValues2"]:

```wl
tlSwept["SweepValues2"]
```
<!-- => Missing["KeyAbsent", "SweepValues2"] -->

## Neat Examples

The Timeline is the hand-off object between BuildTimeline and TransmonPhysics; feeding it back through the simulator returns a TransmonPhysics result:

```wl
Head[TransmonPhysics[
  BuildTimeline[sys, 
   PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
    Readout["Resonator", 200]]], sys]]
```
<!-- => TransmonPhysics -->
