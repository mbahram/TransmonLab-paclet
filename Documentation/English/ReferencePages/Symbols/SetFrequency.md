---
Template: Symbol
Name: SetFrequency
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/SetFrequency
Keywords: [frequency, IF, set frequency, detuning, chirp, off-resonant, drive, pulse sequence, spectroscopy]
SeeAlso: [Drive, Delay, Sync, Readout, FrameRotation, PulseSequence, BuildTimeline, Timeline, TransmonSystem, Sweep]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[SetFrequency]()[*element*,*freq*]</code> updates the drive frequency of element to freq (in Hz) inside a PulseSequence; subsequent drives on element use the new IF until another SetFrequency overrides it.

## Details & Options

- SetFrequency is an inert operation head consumed by BuildTimeline. It does not insert any envelope samples; it instead emits a FrequencyUpdate event into the Timeline at the timestamp where it appears.
- The frequency argument is taken in Hz (the same unit used by TransmonSystem's "QubitFrequency" and "ResonatorFrequency" parameters); the downstream physics solver converts to angular frequency as needed.
- SetFrequency is a zero-duration operation; the element clock is not advanced and no envelope samples are placed.
- Frequency updates persist on the named element until the next SetFrequency on that element. Different elements track their IFs independently.
- The frequency argument may be symbolic; SetFrequency stores it without evaluation.

## Basic Examples

Set the qubit drive frequency to 5.1 GHz:

```wl
SetFrequency["Qubit", 5.1*^9]
```

Set the readout drive frequency on the resonator element:

```wl
SetFrequency["Resonator", 7.0*^9]
```

Use SetFrequency inside a PulseSequence to change the qubit IF between two drives:

```wl
seq = PulseSequence[
    Drive[Pulse["Gaussian", 40], "Qubit"],
    SetFrequency["Qubit", 5.2*^9],
    Drive[Pulse["Gaussian", 40], "Qubit"]
  ]
```

Inspect the stored operations to confirm SetFrequency is held inert:

```wl
seq["Operations"]
```

## Scope

The frequency argument may be symbolic; SetFrequency stores it without evaluation:

```wl
SetFrequency["Qubit", Symbol["\[Omega]"]]
```

---

A small detuning relative to the system's base qubit frequency is expressed as an offset:

```wl
sys = TransmonSystem["QubitFrequency" -> 5.0*^9];
SetFrequency["Qubit", sys["QubitFrequency"] + 2.0*^6]
```

## Generalizations and Extensions

Multiple SetFrequency steps interleaved with drives produce a piecewise-constant frequency chirp:

```wl
chirp = PulseSequence[
    SetFrequency["Qubit", 5.00*^9],
    Drive[Pulse["Gaussian", 40], "Qubit"],
    SetFrequency["Qubit", 5.05*^9],
    Drive[Pulse["Gaussian", 40], "Qubit"],
    SetFrequency["Qubit", 5.10*^9],
    Drive[Pulse["Gaussian", 40], "Qubit"]
  ]
```

---

BuildTimeline records each step as its own FrequencyUpdate event:

```wl
tlChirp = BuildTimeline[TransmonSystem[], chirp];
Cases[tlChirp["Events"], assoc_ /; assoc["Type"] === "FrequencyUpdate"]
```
<!-- => {<|"Type" -> "FrequencyUpdate", "Element" -> "Qubit", "Frequency" -> 5.`*^9, "Timestamp" -> 0|>, <|"Type" -> "FrequencyUpdate", "Element" -> "Qubit", "Frequency" -> 5.05`*^9, "Timestamp" -> 40|>, <|"Type" -> "FrequencyUpdate", "Element" -> "Qubit", "Frequency" -> 5.1`*^9, "Timestamp" -> 80|>} -->

## Applications

Off-resonant drives are expressed as SetFrequency followed by a long flat-top pulse; here a 50 MHz Stark detuning:

```wl
starkSeq = PulseSequence[
    SetFrequency["Qubit", 5.0*^9 + 50.0*^6],
    Drive[Pulse["Square", 500], "Qubit"],
    Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]
  ]
```

---

Pair SetFrequency with a Sweep to scan the drive frequency around the qubit resonance (spectroscopy-style):

```wl
scanSeq = PulseSequence[
     SetFrequency["Qubit", 5.0*^9],
     Drive[Pulse["Gaussian", 100], "Qubit"],
     Sync["Qubit", "Resonator"],
     Readout["Resonator", 200]
   ];
freqSweep = Sweep["Frequency", Range[4.95*^9, 5.05*^9, 25.0*^6]]
```

## Properties and Relations

BuildTimeline emits one FrequencyUpdate event per SetFrequency operation, stamped with the element's clock at the time of the update:

```wl
tlSimple = BuildTimeline[TransmonSystem[],
     PulseSequence[
        Drive[Pulse["Gaussian", 40], "Qubit"],
        SetFrequency["Qubit", 5.2*^9]
      ]
   ];
Cases[tlSimple["Events"], 
 assoc_ /; assoc["Type"] === "FrequencyUpdate"]
```
<!-- => {<|"Type" -> "FrequencyUpdate", "Element" -> "Qubit", "Frequency" -> 5.2`*^9, "Timestamp" -> 40|>} -->

---

SetFrequency is zero-duration: adding one to a sequence does not change the EstimatedDuration property of the PulseSequence:

```wl
with = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
   SetFrequency["Qubit", 5.2*^9]];
without = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"]];
{with["EstimatedDuration"], without["EstimatedDuration"]}
```
<!-- => {40.`, 40.`} -->

## Possible Issues

Element auto-detection picks up every name appearing in an operation, including SetFrequency arguments, so referencing a fresh element introduces it as a tracked element with default clock 0:

```wl
PulseSequence[
    Drive[Pulse["Gaussian", 40], "Qubit"],
    SetFrequency["AuxLine", 6.0*^9]
  ]["Elements"]
```
<!-- => {"Qubit", "AuxLine"} -->

## Neat Examples

A two-tone composite gate that combines an IF change, a frame rotation, and a DRAG follow-up, all within a single readout-terminated sequence:

```wl
PulseSequence[
   SetFrequency["Qubit", 5.0*^9],
   Drive[Pulse["Gaussian", 40], "Qubit"],
   FrameRotation["Qubit", Pi/2],
   SetFrequency["Qubit", 5.2*^9],
   Drive[Pulse["DRAG", 24], "Qubit"],
   Sync["Qubit", "Resonator"],
   Readout["Resonator", 200]
 ]
```
