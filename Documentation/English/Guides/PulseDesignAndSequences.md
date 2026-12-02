---
Template: Guide
Name: PulseDesignAndSequences
Title: Pulse Design & Sequences
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/PulseDesignAndSequences
Keywords: [pulse design, pulse sequence, DRAG, Gaussian pulse, FlatTop pulse, amplitude calibration, parameter sweep, timeline]
RelatedGuides: [TransmonLab]
Links: ["[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)", "[Motzoi et al., DRAG (arXiv:0901.0534)](https://arxiv.org/abs/0901.0534)"]
---

## Abstract

Build microwave control pulses and assemble them into ordered experimental sequences for transmon qubits. Define shaped waveforms (Gaussian, DRAG, FlatTop, custom), schedule them on named hardware elements with explicit timing, and parameter-sweep over any pulse property or system parameter to run calibration campaigns.

## Functions

### Pulse Construction

- `Pulse` — shaped microwave pulse (Gaussian, DRAG, FlatTop, Cosine, Square, function, samples, symbolic)

- `ScaledPulse` • `Amplitude` — amplitude-scaled copy of a pulse

### Sequence Building

- `PulseSequence` — ordered list of operations on named hardware elements

---

<!-- #| style: InlineGuideFunctionListing -->
- `Drive` • `Readout` • `Delay` • `Sync` • `FrameRotation` • `SetFrequency`

### Timeline Compilation

- `BuildTimeline` — compile a PulseSequence into a sampled Timeline

- `Timeline` — compiled timeline data object with envelopes, acquisitions, events

- `PulseSequencePlot` — multi-lane waveform visualization

### Parameter Sweeps

- `Sweep` — parameter sweep specification over pulse Amplitude, Duration, Wait, Frequency, or custom keys

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()

<!-- #| style: GuideTutorial -->
[Pulse Design Cookbook]()