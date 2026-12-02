---
Template: Symbol
Name: Sync
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Sync
Keywords: [sync, synchronize, align, clock, timing, barrier, pulse sequence]
SeeAlso: [Drive, Delay, Readout, FrameRotation, SetFrequency, PulseSequence, BuildTimeline, Timeline]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Sync]()[$elem_{1}$,$elem_{2}$,…]</code> aligns the timeline clocks of the listed elements to the maximum of the group in a PulseSequence.

## Details & Options

- Sync is an inert operation head consumed by BuildTimeline; it stores its argument elements without evaluation and emits an Align event into the Timeline at the synchronization timestamp.
- All listed elements have their clocks set to the maximum of the group's current clocks; subsequent operations on those elements begin at the aligned time.
- Sync is a zero-duration operation, it does not insert any envelope samples and does not advance the global time beyond the maximum of the listed clocks.
- Elements not listed in Sync retain their independent clocks; Sync acts only on its arguments.

## Basic Examples

Align the qubit and resonator clocks at the current global time:

```wl
Sync["Qubit", "Resonator"]
```

Use Sync inside a PulseSequence after a drive and an asynchronous readout, so subsequent operations start at the maximum of both clocks:

```wl
seq = PulseSequence[
    Drive[Pulse["Gaussian", 100], "Qubit"],
    Readout["Resonator", 200],
    Sync["Qubit", "Resonator"]
  ]
```

Inspect the stored operations list to confirm Sync is held inert:

```wl
seq["Operations"]
```

## Scope

Sync accepts three or more element names; all listed clocks are pulled to the maximum of the group:

```wl
Sync["Qubit", "Resonator", "Coupler"]
```

---

Sync takes its element names as separate String arguments. Passing them as a single list does not auto-unwrap; the canonical Sync summary box only fires on the variadic form:

```wl
Sync[{"Qubit", "Resonator"}]
```
<!-- => Sync[{"Qubit", "Resonator"}] -->

## Generalizations and Extensions

N-way Sync inside a sequence aligns all the listed elements to a single barrier before any subsequent operation runs:

```wl
PulseSequence[
   Drive[Pulse["Gaussian", 100], "Qubit"],
   Drive[Pulse["Gaussian", 60], "Coupler"],
   Readout["Resonator", 200],
   Sync["Qubit", "Coupler", "Resonator"]
 ]
```

## Applications

Align drive and readout in a calibration sequence so the readout pulse starts the moment the qubit drive completes:

```wl
calSeq = PulseSequence[
    Drive[Pulse["Gaussian", 40], "Qubit"],
    Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]
  ]
```

---

Build a Timeline from the same sequence and inspect the Align event the Sync inserted:

```wl
tl = BuildTimeline[TransmonSystem[], calSeq];
Cases[tl["Events"], assoc_ /; assoc["Type"] === "Align"]
```
<!-- => {<|"Type" -> "Align", "Timestamp" -> 40, "Elements" -> {"Qubit", "Resonator"}|>} -->

## Properties and Relations

A Delay following a Sync begins at the aligned clock, so the gap is shared across the synchronized elements:

```wl
PulseSequence[
   Drive[Pulse["Gaussian", 100], "Qubit"],
   Readout["Resonator", 200],
   Sync["Qubit", "Resonator"],
   Delay[50]
 ]
```

---

Sync between two elements with mismatched clocks is equivalent to issuing an element-specific Delay that closes the gap explicitly; the resulting Timeline durations agree:

```wl
seqExplicit = PulseSequence[
     Drive[Pulse["Gaussian", 100], "Qubit"],
     Readout["Resonator", 200],
     Delay[100, "Qubit"]
   ];
seqSync = PulseSequence[
     Drive[Pulse["Gaussian", 100], "Qubit"],
     Readout["Resonator", 200],
     Sync["Qubit", "Resonator"]
   ];
{BuildTimeline[TransmonSystem[], seqExplicit]["Duration"],
  BuildTimeline[TransmonSystem[], seqSync]["Duration"]}
```
<!-- => {500, 500} -->

## Possible Issues

Sync itself is an element-detection source: any name listed in Sync becomes a tracked element of the sequence, even if no Drive, Readout, Delay, SetFrequency, or FrameRotation references it. To use Sync purely as a barrier without registering a new element, only mention names already present in other operations:

```wl
PulseSequence[
    Drive[Pulse["Gaussian", 100], "Qubit"],
    Sync["Qubit", "Cryostat"]
  ]["Elements"]
```
<!-- => {"Qubit", "Cryostat"} -->

## Neat Examples

A composite gate with two synchronization barriers: a coupler-and-qubit alignment before a refocusing pulse, then a global alignment before readout:

```wl
PulseSequence[
   Drive[Pulse["Gaussian", 40], "Qubit"],
   Drive[Pulse["Gaussian", 30], "Coupler"],
   Sync["Qubit", "Coupler"],
   Drive[Pulse["DRAG", 24], "Qubit"],
   Sync["Qubit", "Resonator"],
   Readout["Resonator", 200]
 ]
```
