---
Template: Symbol
Name: Readout
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Readout
Keywords: [readout, measurement, acquisition, ADC, dispersive, homodyne, heterodyne, EpsilonMax, resonator drive]
SeeAlso: [Drive, Delay, Sync, FrameRotation, SetFrequency, Pulse, PulseSequence, BuildTimeline, Timeline, TransmonPhysics, DispersiveReadout]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Readout]()[*elem*]</code> schedules a measurement window on the element named elem in a PulseSequence using the default 200 ns duration and a constant 0.4 readout envelope.

<code>[Readout]()[*elem*,*dur*]</code> uses an explicit duration dur (nanoseconds) for the measurement window, still with the constant 0.4 envelope.

<code>[Readout]()[*pulse*,*elem*]</code> uses an explicit Pulse (or ScaledPulse) for the readout envelope; the measurement duration matches the pulse Duration.

<code>[Readout]()[*pulse*,*elem*,*dur*]</code> uses the explicit pulse and overrides the measurement duration to dur.

## Details & Options

- Readout is an inert operation head consumed by BuildTimeline. It holds its arguments without evaluation until placed inside a PulseSequence and compiled into a Timeline.
- A Readout simultaneously emits a readout drive on elem and records an acquisition window in the Timeline. The acquisition spans "Start" to "End" (in nanoseconds) and is reported in tl["AdcAcquisitions"].
- With no explicit pulse, the readout envelope is a hardcoded constant 0.4 (a placeholder for display and timeline accounting; the simulated readout drive's actual amplitude is set on the TransmonSystem via the EpsilonMax option), held flat across the duration.
- With an explicit pulse, the envelope is taken from pulse["Samples"]; the duration defaults to pulse["Duration"] unless overridden by the optional dur argument, in which case the pulse is linearly resampled to dur nanoseconds.
- The default duration when no override is given is 200 ns.
- Readout advances the element clock by the readout duration. The acquisition window starts at the element's current clock and ends one duration later.
- Multiple Readouts on the same element produce a sequence of independent acquisitions, each recorded in tl["AdcAcquisitions"].

## Basic Examples

A bare Readout on an element uses the default 200 ns measurement window and the constant 0.4 readout envelope:

```wl
Readout["Resonator"]
```

Override the duration (in nanoseconds) for a longer or shorter measurement window:

```wl
Readout["Resonator", 500]
```

Use an explicit Pulse for a shaped readout envelope (here a flat-top pulse over 300 ns):

```wl
Readout[Pulse["FlatTop", 300], "Resonator"]
```

## Scope

With no explicit pulse the Readout envelope is the constant 0.4 across the measurement window:

```wl
sys = TransmonSystem[];
seq = PulseSequence[Readout["Resonator", 200]];
Take[BuildTimeline[sys, seq]["Envelopes"]["Resonator"], 5]
```
<!-- => {0.4`, 0.4`, 0.4`, 0.4`, 0.4`} -->

---

With an explicit Pulse the envelope is taken from pulse["Samples"] (here, samples 5-10 of a 200 ns flat-top show the rise edge):

```wl
seqShape = PulseSequence[Readout[Pulse["FlatTop", 200], "Resonator"]];
Take[BuildTimeline[sys, seqShape]["Envelopes"]["Resonator"], {5, 10}]
```
<!-- => {0.19789869908361465`, 0.32465246735834974`, 0.4867522559599717`, \ 0.6669768108584744`, 0.835270211411272`, 0.9559974818331`} -->

---

Either form records an acquisition window in the compiled Timeline, accessible at tl["AdcAcquisitions"]:

```wl
BuildTimeline[sys, seq]["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>} -->

## Generalizations and Extensions

A duration override on a shaped pulse linearly resamples the pulse to the requested length, and the acquisition window matches the override:

```wl
seqResampled = 
  PulseSequence[Readout[Pulse["FlatTop", 200], "Resonator", 500]];
BuildTimeline[sys, seqResampled]["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 500|>} -->

## Applications

A T1 measurement: π-pulse on the qubit, free-evolution delay, then a 200 ns readout:

```wl
seqT1 = PulseSequence[
     Drive[Pulse["Gaussian", 80], "Qubit"],
     Delay[5000],
     Readout["Resonator", 200]
   ];
BuildTimeline[sys, seqT1]["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 5000, "End" -> 5200|>} -->

---

A heralding/active-reset pattern: an initial readout followed by a gate and a final readout (two acquisition windows in one shot):

```wl
seqHerald = PulseSequence[
     Readout["Resonator", 200],
     Delay[100],
     Drive[Pulse["Gaussian", 40], "Qubit"],
     Readout["Resonator", 200]
   ];
BuildTimeline[sys, seqHerald]["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>, <|"Element" -> "Resonator", "Start" -> 300, "End" -> 500|>} -->

## Properties and Relations

Readout is held inert inside a PulseSequence; it appears verbatim in seq["Operations"] until a BuildTimeline pass interprets it:

```wl
PulseSequence[Readout["Resonator", 200]]["Operations"]
```

---

The default duration is 200 ns, so the one-argument form and the two-argument form with dur=200 produce identical acquisition windows:

```wl
{BuildTimeline[sys, PulseSequence[Readout["Resonator"]]][
  "AdcAcquisitions"],
  BuildTimeline[sys, PulseSequence[Readout["Resonator", 200]]][
  "AdcAcquisitions"]}
```
<!-- => {{<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>}, {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>}} -->

## Possible Issues

Element-name typos are not validated at construction: the constructor accepts any string. Auto-detected elements will include the typo as written:

```wl
PulseSequence[Readout["Qubt", 200]]["Elements"]
```
<!-- => {"Qubt"} -->

---

BuildTimeline pads the total timeline duration to at least 500 ns (plus 100 ns trailing padding), so a short Readout still produces a 500 ns Timeline:

```wl
BuildTimeline[sys, PulseSequence[Readout["Resonator", 50]]]["Duration"]
```
<!-- => 500 -->

## Neat Examples

A two-shot characterization sequence with two Readouts, before and after a refocusing pulse, yields two acquisition windows in the same Timeline:

```wl
seqMulti = PulseSequence[
     Drive[Pulse["Gaussian", 40], "Qubit"],
     Readout["Resonator", 200],
     Delay[300],
     Drive[Pulse["Gaussian", 80], "Qubit"],
     Readout["Resonator", 200]
   ];
BuildTimeline[sys, seqMulti]["AdcAcquisitions"]
```
<!-- => {<|"Element" -> "Resonator", "Start" -> 0, "End" -> 200|>, <|"Element" -> "Resonator", "Start" -> 500, "End" -> 700|>} -->
