---
Template: TechNote
Name: PulseDesignCookbook
Title: Pulse Design Cookbook
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/PulseDesignCookbook
Keywords: [pulse design, DRAG, Gaussian pulse, FlatTop pulse, amplitude calibration, Rabi, Ramsey, spectroscopy, parameter sweep, pulse sequence]
RelatedGuides: [TransmonLab, PulseDesignAndSequences]
RelatedTutorials: [TransmonLabOverview, DispersiveReadoutInPractice]
---

Practical recipes for designing microwave control pulses and assembling them into experiments on transmon qubits.

## Introduction

Gate-level control means shaping a microwave drive to rotate the Bloch vector by a chosen angle on a chosen axis, then measuring with a separate readout pulse on a separate hardware element. This note walks the full workflow in TransmonLab: shaping envelopes, suppressing leakage with DRAG, calibrating amplitudes, packaging pulses into ordered sequences, compiling them into a sampled timeline, and sweeping any parameter to run a calibration scan.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## Envelope Shapes

A microwave pulse is a baseband envelope times a carrier at the qubit frequency. A [Pulse]() stores only the envelope; the carrier is reconstructed when the sequence is compiled. Each shape is requested by name, with duration in nanoseconds and shape-specific parameters as options.

### Gaussian

The Gaussian is the default for fast single-qubit rotations: its smooth derivative limits spectral leakage to the $|1\rangle \to |2\rangle$ transition, which matters for short pulses. Build a 20 ns Gaussian with 5 ns standard deviation:

```wl
Pulse["Gaussian", 20, "Sigma" -> 5]
```

The returned Pulse is an inert data carrier. Inspect its envelope with the `"Plot"` property:

```wl
Pulse["Gaussian", 20, "Sigma" -> 5]["Plot"]
```

The plot is the normalized envelope: a bell centered in the window, tapering to near zero at both ends.

### FlatTop

A FlatTop rises smoothly to a plateau and falls symmetrically back, its rise and fall rounded rather than sharp steps. It is the standard shape for long, spectrally narrow pulses: readout tones, parametric drives, frequency-modulated control. The rise time sets the width of each edge:

```wl
Pulse["FlatTop", 300, "RiseTime" -> 30]["Plot"]
```

A longer rise narrows the spectrum at the cost of a shorter plateau.

### Square

A Square envelope is constant for the full duration, with no smoothing. Its sharp edges make it spectrally broad, so it suits constant-amplitude or DC-like operations but not fast gates on a transmon, where the spectral skirts excite $|2\rangle$ leakage.

```wl
Pulse["Square", 50]["Plot"]
```

### Cosine

A Cosine envelope has zero derivative at both endpoints, a smoother alternative to a Gaussian for very short pulses where Gaussian truncation matters.

```wl
Pulse["Cosine", 30]["Plot"]
```

## DRAG and Leakage Suppression

A transmon is an anharmonic oscillator, not a true two-level system. The $|1\rangle \to |2\rangle$ transition sits about 250 MHz (the anharmonicity) below the $|0\rangle \to |1\rangle$ transition, so a short, spectrally broad pulse drives some population into $|2\rangle$. DRAG (Derivative Removal by Adiabatic Gate) suppresses this by adding a quadrature envelope equal to the time-derivative of the in-phase envelope, scaled by a coefficient. In the Motzoi prescription that coefficient is tied to the anharmonicity; in TransmonLab it is a free coefficient, `"DRAGBeta"`, that you set and calibrate. Its leakage-optimal value scales inversely with the anharmonicity, $\beta^\star = \lambda/(2\pi\,|\alpha_\text{GHz}|)$, where the dimensionless factor $\lambda \approx 1$ minimizes leakage and $\lambda \approx 0.5$ minimizes the phase error (positive here, since the transmon anharmonicity is negative). For a 250 MHz anharmonicity these are $\beta^\star \approx 0.64$ and $\beta^\star \approx 0.32$, so the $\beta = 0.5$ used below sits between the two.

Build a DRAG pulse alongside its plain-Gaussian counterpart, both at half amplitude:

```wl
gauss20 = Pulse["Gaussian", 20, "Sigma" -> 5, "Amplitude" -> 0.5]
```

```wl
drag20 = Pulse["DRAG", 20, "Sigma" -> 5, "DRAGBeta" -> 0.5, "Amplitude" -> 0.5]
```

Both are `ScaledPulse[Pulse[…], 0.5]`: the amplitude option is pulled into the scaling layer. The DRAG pulse carries a second, out-of-phase quadrature. Drop it into a one-drive sequence and let [PulseSequencePlot]() draw both quadratures:

```wl
PulseSequencePlot[PulseSequence[Drive[drag20, "Qubit"], Readout["Resonator", 50]]]
```

The in-phase channel is the Gaussian; the quadrature channel is its derivative, the antisymmetric bump that cancels the drive's spectral weight at the leakage frequency. How much leakage this actually removes is a three-level question, worked through quantitatively in the TransmonLab Overview: for the slow pulses and large anharmonicity of a standard transmon the residual leakage is already small, and DRAG's advantage grows as the pulses get faster.

## Amplitude Calibration

Even a perfectly shaped envelope rotates the Bloch vector by an angle set by the integrated pulse area, so the amplitude for an exact $\pi$-rotation is a calibration, not a calculation. The recipe is to sweep the amplitude and find the value that maximizes $P(|1\rangle)$.

Build a fixed-shape pulse and its measure sequence:

```wl
piShape = Pulse["Gaussian", 20, "Sigma" -> 5]
```

```wl
seqRabi = PulseSequence[Drive[piShape, "Qubit"], Readout["Resonator", 200]]
```

Declare the amplitude sweep. [Sweep]() is a specification, not a computation: nothing happens until it is compiled.

```wl
ampSweep = Sweep["Amplitude", Range[0., 1., 0.05]]
```

Define the system (frequencies in Hz) and compile the sweep with [BuildTimeline]():

```wl
sys = TransmonSystem["QubitFrequency" -> 5.*^9, "Anharmonicity" -> -250.*^6,
   "ResonatorFrequency" -> 7.*^9, "Coupling" -> 100.*^6]
```

```wl
tlRabi = BuildTimeline[sys, seqRabi, ampSweep]
```

The Timeline now holds one envelope frame per amplitude value. Feeding it to [TransmonPhysics]() and taking the smallest amplitude that maximizes the excited-state population gives the $\pi$-pulse; the half-amplitude point (or a finer sweep near it) gives the $\pi/2$-pulse.

## Custom Pulses

Beyond the named shapes, a Pulse accepts an arbitrary envelope three other ways: a pure function, a numeric sample list, and an InterpolatingFunction.

### Pure function envelope

Pass a single-argument `Function` of time in nanoseconds, sampled at 1 ns steps across the duration. Build a $\sin^2(\pi t/T)$ envelope, the squared sine that is the Hann (raised-cosine) window:

```wl
customP = Pulse[Function[t, Sin[Pi*(t/20.)]^2], 20]
```

The Pulse stores the function; sampling is deferred to timeline construction.

### Numeric samples

A numeric list is read as one sample per nanosecond, the format AWG waveform tables use and the right input for replaying a captured envelope:

```wl
sampPulse = Pulse[Table[Exp[-((t - 20.)/6.)^2], {t, 0., 40., 1.}]]
```

The duration is set automatically from the sample count.

### InterpolatingFunction

For non-uniformly sampled data, interpolate first, then hand the result to Pulse with an explicit duration:

```wl
ifn = Interpolation[Table[{t, Exp[-((t - 10.)/3.)^2]}, {t, 0., 20., 0.5}]]
```

```wl
ifPulse = Pulse[ifn, 20]
```

## Sequence Assembly

A [PulseSequence]() is an ordered list of operations on named hardware elements. [Drive]() plays a pulse on an element, [Readout]() plays a readout pulse and opens an acquisition window, [Delay]() inserts an idle gap, [Sync]() pads named elements to a common clock, [FrameRotation]() shifts the phase of subsequent pulses, and [SetFrequency]() updates the carrier mid-sequence.

A minimal drive-and-measure experiment:

```wl
piPulse = Pulse["Gaussian", 20, "Sigma" -> 5, "Amplitude" -> 0.5]
```

```wl
roPulse = Pulse["FlatTop", 300, "RiseTime" -> 30, "Amplitude" -> 0.1]
```

```wl
seq = PulseSequence[Drive[piPulse, "Qubit"], Sync["Qubit", "Resonator"],
   Readout[roPulse, "Resonator", 300]]
```

The element list is auto-detected from the operations. Inspect the result:

```wl
{seq["OperationCount"], seq["Elements"], seq["Summary"]}
```

The operation count, the element list, and a one-line summary come back together.

### Delay versus Sync

Delay inserts a fixed idle gap on one element (or all, if none is named); Sync pads every named element with idle time until they share a clock. Use Sync when an operation on one element must wait for another's pipeline; use Delay for an explicit, fixed gap. A Ramsey sequence is the canonical Delay:

```wl
piHalf = Pulse["Gaussian", 20, "Sigma" -> 5, "Amplitude" -> 0.25]
```

```wl
ramseySeq = PulseSequence[Drive[piHalf, "Qubit"], Delay[100, "Qubit"],
   Drive[piHalf, "Qubit"], Sync["Qubit", "Resonator"], Readout[roPulse, "Resonator", 300]]
```

Two $\pi/2$-pulses separated by 100 ns of idle qubit evolution, then a Sync padding the qubit lane up to the readout.

### Frame rotations

A frame rotation is a software phase shift on subsequent pulses on an element: no waveform, just bookkeeping. A $\pi/2$ frame rotation turns subsequent X-axis pulses into Y-axis pulses:

```wl
xyPair = PulseSequence[Drive[piPulse, "Qubit"], FrameRotation["Qubit", Pi/2],
   Drive[piPulse, "Qubit"]]
```

The two drives replay the same pulse object but rotate about different axes because of the frame shift between them.

### Mid-sequence frequency updates

SetFrequency replaces the carrier for subsequent operations on an element, in Hz. This is how detuned drives, parametric gates, and frequency-modulated readout are built:

```wl
detunedSeq = PulseSequence[SetFrequency["Qubit", 5.02*^9], Drive[piPulse, "Qubit"]]
```

## Timeline Compilation

A PulseSequence is declarative: it says what happens, not when each sample lands. BuildTimeline is the compiler: it walks the operations, tracks per-element clocks, samples every pulse at 1 ns, applies frame rotations and frequency updates, and returns a Timeline of dense envelope arrays and event tables.

```wl
tl = BuildTimeline[sys, ramseySeq]
```

The Timeline dispatches on properties. The total compiled length:

```wl
tl["Duration"]
```

The hardware lanes it spans:

```wl
tl["Elements"]
```

A one-line summary:

```wl
tl["Summary"]
```

The per-element envelopes are a packed array of 1 ns samples, exactly what AWG firmware consumes:

```wl
envelopes = tl["Envelopes"]
```

Acquisition windows are reported separately, with start and end timestamps per capture:

```wl
tl["AdcAcquisitions"]
```

For visual inspection, PulseSequencePlot draws every element lane on one time axis, with shaded acquisition windows and annotations for frame and frequency events:

```wl
PulseSequencePlot[ramseySeq]
```

The two qubit drives sit at the ends, separated by the idle gap, with the readout lane and its acquisition window aligned after the Sync.

## Parameter Sweeps

Every calibration scan shares a structure: hold the sequence fixed, vary one parameter, record the result. Sweep makes the variation declarative, and BuildTimeline produces one frame per value. `"Amplitude"` scales every matching Drive, `"Duration"` resamples the pulse, `"Wait"` sets every Delay, and `"Frequency"` inserts a SetFrequency before the first matching Drive. A fifth key, `"Custom"`, takes an Apply function for everything else.

### Amplitude sweep (Rabi)

A Rabi scan is an amplitude sweep on a fixed-shape pulse:

```wl
rabiTl = BuildTimeline[sys, seqRabi, Sweep["Amplitude", Range[0., 1., 0.05]]]
```

```wl
{rabiTl["HasSweep"], rabiTl["SweepPoints"]}
```

### Wait sweep (T2 Ramsey)

A Ramsey scan is a wait sweep on the delay between the two $\pi/2$-pulses:

```wl
ramseyTl = BuildTimeline[sys, ramseySeq, Sweep["Wait", Range[0, 2000, 50]]]
```

The Wait key resets every Delay in the sequence to the current value. A Custom sweep can target a single gap by position.

### Frequency sweep (spectroscopy)

A spectroscopy scan is a frequency sweep around the transition (values in Hz):

```wl
specTl = BuildTimeline[sys, seqRabi, Sweep["Frequency", Range[4.95, 5.05, 0.002] * 10^9]]
```

BuildTimeline inserts a `SetFrequency["Qubit", v]` at the head of the operations for each value.

### 2D sweeps

Pass a list of two Sweep objects for a 2D scan, for example amplitude versus drive frequency. The outer sweep is the slow axis, the inner the fast:

```wl
ampFreqTl = BuildTimeline[sys, seqRabi,
   {Sweep["Amplitude", Range[0., 1., 0.1]], Sweep["Frequency", Range[4.98, 5.02, 0.005] * 10^9]}]
```

```wl
ampFreqTl["Is2DSweep"]
```

### Custom sweeps

When no built-in key fits, supply a Custom sweep with an Apply function that receives the operation list and the current value and returns a modified list. This one sweeps the DRAG coefficient on every Drive:

```wl
dragSweep = Sweep["Custom", Range[-1., 1., 0.1],
   "Apply" -> Function[{ops, val},
     ops /. Drive[p_, e_, r___] :> Drive[
        Pulse["DRAG", 20, "Sigma" -> 5, "DRAGBeta" -> val, "Amplitude" -> 0.5], e, r]]]
```

## Where This Leaves Us

These recipes compose into every standard single-qubit scan: Rabi is an amplitude sweep, T1 a wait sweep between a $\pi$-pulse and readout, Ramsey a wait sweep between two $\pi/2$-pulses, spectroscopy a frequency sweep, in practice on a long low-amplitude drive, and DRAG calibration a custom sweep over the coefficient. Feeding a compiled Timeline into the Lindblad solver and reading out expectation values is the subject of the TransmonLab Overview.
