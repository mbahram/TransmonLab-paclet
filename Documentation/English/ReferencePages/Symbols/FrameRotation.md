---
Template: Symbol
Name: FrameRotation
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/FrameRotation
Keywords: [frame rotation, phase, virtual Z gate, angle, rotating frame, Ramsey, pulse sequence]
SeeAlso: [Drive, Delay, Sync, Readout, SetFrequency, PulseSequence, BuildTimeline, Timeline, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[FrameRotation]()[*element*,*angle*]</code> rotates the rotating-frame phase of element by angle (in radians) inside a PulseSequence; subsequent drives on element pick up a relative phase shift, implementing a zero-duration virtual Z rotation.

## Details & Options

- FrameRotation is an inert operation head consumed by BuildTimeline. It does not insert any envelope samples; it instead emits a FrameRotation event into the Timeline that BuildTimeline interprets as a phase update on the rotating frame of the element.
- The angle is given in radians; positive angles rotate counter-clockwise on the Bloch sphere when viewed along the rotation axis.
- FrameRotation does not advance the element clock; it is treated as a zero-duration operation by both the placement engine and the clock-advancement pass.
- Frame rotations on different elements are independent; the per-element phase is accumulated as the sequence is walked, so successive FrameRotation operations on the same element add.
- The virtual-Z gate is exact (no decoherence, no envelope distortion) and is the preferred way to compose arbitrary single-qubit Z-axis gates when X and Y drives are available.

## Basic Examples

A virtual π/2 frame rotation on the qubit element, a zero-duration phase update:

```wl
FrameRotation["Qubit", Pi/2]
```

A full π rotation implements a Z gate:

```wl
FrameRotation["Qubit", Pi]
```

Use FrameRotation inside a PulseSequence to insert a Z gate between two X drives:

```wl
seq = PulseSequence[
    Drive[Pulse["Gaussian", 40], "Qubit"],
    FrameRotation["Qubit", Pi/2],
    Drive[Pulse["Gaussian", 40], "Qubit"]
  ]
```

Inspect the stored operations to confirm FrameRotation is held inert:

```wl
seq["Operations"]
```

## Scope

The rotation angle can be symbolic; FrameRotation stores it without evaluation:

```wl
FrameRotation["Qubit", Symbol["\[CurlyPhi]"]]
```

---

A zero angle is allowed; it advances the per-element phase by 0 and inserts a no-op FrameRotation event:

```wl
FrameRotation["Qubit", 0]
```

## Generalizations and Extensions

Composing two frame rotations is equivalent to one rotation by the sum; BuildTimeline records each as a separate FrameRotation event:

```wl
seqComposed = PulseSequence[
     FrameRotation["Qubit", Pi/4],
     FrameRotation["Qubit", Pi/4]
   ];
tl = BuildTimeline[TransmonSystem[], seqComposed];
Cases[tl["Events"], assoc_ /; assoc["Type"] === "FrameRotation"]
```
<!-- => {<|"Type" -> "FrameRotation", "Element" -> "Qubit", "Angle" -> \[Pi]/4, "Timestamp" -> 0|>, <|"Type" -> "FrameRotation",  "Element" -> "Qubit", "Angle" -> \[Pi]/4, "Timestamp" -> 0|>} -->

## Applications

Insert a virtual Z gate between two halves of a Ramsey echo by sandwiching a free-evolution delay with a FrameRotation:

```wl
ramsey = PulseSequence[
    Drive[Pulse["Gaussian", 40], "Qubit"],
    Delay[200, "Qubit"],
    FrameRotation["Qubit", Pi/2],
    Drive[Pulse["Gaussian", 40], "Qubit"],
    Sync["Qubit", "Resonator"],
    Readout["Resonator", 200]
  ]
```

---

The Ramsey sequence builds to a Timeline whose total duration is set by the qubit drives, the delay, and the readout; FrameRotation contributes zero:

```wl
tl = BuildTimeline[TransmonSystem[], ramsey];
tl["Duration"]
```
<!-- => 580 -->

## Properties and Relations

BuildTimeline emits one FrameRotation event per FrameRotation operation, stamped with the element's clock at the time of the rotation:

```wl
tlSimple = BuildTimeline[TransmonSystem[],
     PulseSequence[
        Drive[Pulse["Gaussian", 40], "Qubit"],
        FrameRotation["Qubit", Pi/3]
      ]
   ];
Cases[tlSimple["Events"], assoc_ /; assoc["Type"] === "FrameRotation"]
```
<!-- => {<|"Type" -> "FrameRotation", "Element" -> "Qubit", "Angle" -> \[Pi]/3, "Timestamp" -> 40|>} -->

---

FrameRotation is zero-duration: adding one to a sequence does not change the EstimatedDuration property of the PulseSequence:

```wl
with = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"], 
   FrameRotation["Qubit", Pi/2]];
without = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"]];
{with["EstimatedDuration"], without["EstimatedDuration"]}
```
<!-- => {40.`, 40.`} -->

## Possible Issues

FrameRotation stores the angle verbatim: there is no automatic wrapping into [0, 2π); large angles are kept as given and reduced only by the downstream physics solver:

```wl
FrameRotation["Qubit", 5 Pi]
```

## Neat Examples

A composite Z gate built from two virtual halves around an X drive: each FrameRotation half is exact, while the drive is the only physical pulse:

```wl
PulseSequence[
   FrameRotation["Qubit", Pi/4],
   Drive[Pulse["DRAG", 24], "Qubit"],
   FrameRotation["Qubit", Pi/4],
   Sync["Qubit", "Resonator"],
   Readout["Resonator", 200]
 ]
```
