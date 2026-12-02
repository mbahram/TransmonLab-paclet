---
Template: Symbol
Name: Amplitude
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Amplitude
Keywords: [amplitude, amplitude scaling, Rabi, ScaledPulse, drive amplitude, operator form, power, Sweep]
SeeAlso: [Pulse, ScaledPulse, Drive, PulseSequence, Sweep, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Amplitude]()[*a*]</code> represents a pulse-amplitude scaler with factor *a*; an unapplied operator.

<code>[Amplitude]()[*a*] @ *pulse*</code> applies the scaler to a [Pulse]() and returns the [ScaledPulse]() <code>[ScaledPulse]()[*pulse*,*a*]</code>.

<code>[Amplitude]()[*b*] @ *scaledPulse*</code> composes multiplicatively with the existing scale (no nesting); same as <code>[Amplitude]()[*b* * *a*]</code> applied to the underlying [Pulse]().

## Details & Options

- Amplitude[a] is an unapplied operator that takes a numeric scaling factor a. By itself it has no shape, no duration, and no envelope: it is the curried first argument of a Pulse scaling.
- The operator form Amplitude[a] @ pulse is the idiomatic spelling for scaling a Pulse to a target amplitude. The same operator threads cleanly through Map: Amplitude[#] @ basePulse & /@ ampList.
- Amplitude[a] @ Pulse[...] returns a ScaledPulse[Pulse[...], a]. Amplitude[a] @ ScaledPulse[p, b] returns ScaledPulse[p, a*b]; the wrapper never nests.
- The option "Amplitude" -> a on the Pulse constructor is equivalent to Amplitude[a] @ pulse. Setting it to 1 leaves the bare Pulse unchanged.
- Sweep["Amplitude", values] uses Amplitude internally to scan a family of ScaledPulses across a parameter axis.

## Basic Examples

Construct an amplitude scaler:

```wl
Amplitude[0.5]
```

---

Apply it to a Pulse via the operator form @, returns a ScaledPulse:

```wl
Amplitude[0.5] @ Pulse["Gaussian", 40]
```

---

Apply it via explicit function call, same outcome:

```wl
Amplitude[0.5][Pulse["Gaussian", 40]]
```

---

The scaled pulse is callable; the peak equals the amplitude factor:

```wl
(Amplitude[0.5] @ Pulse["Gaussian", 40])[20]
```
<!-- => 0.5` -->

---

Plug a ScaledPulse into Drive to assemble a sequence with calibrated amplitude:

```wl
Drive[Amplitude[0.8] @ Pulse["Gaussian", 40], "Qubit"]
```

## Scope

### Operator-form application

Idiomatic: Amplitude[a] @ pulse:

```wl
Amplitude[0.4] @ Pulse["Gaussian", 30]
```

### Explicit function call

Equivalent to the operator form, useful when the pulse is the first argument by syntax:

```wl
Amplitude[0.4][Pulse["Gaussian", 30]]
```

### Composition with an existing scaler

Applied to a ScaledPulse, Amplitude folds into the existing factor, no nesting:

```wl
Amplitude[0.5] @ (Amplitude[0.4] @ Pulse["Gaussian", 30])
```

### Unapplied operator

Amplitude[a] on its own renders as a summary box with the scale factor, useful when storing scalers for later application:

```wl
Amplitude[0.75]
```

## Generalizations and Extensions

Threads cleanly through Map for a calibration sweep family:

```wl
Amplitude[#] @ Pulse["Gaussian", 40] & /@ {0.25, 0.5, 0.75, 1.0}
```

---

Compose with Drive to build amplitude-swept calibration sequences:

```wl
Drive[Amplitude[#] @ Pulse["Gaussian", 40], "Qubit"] & /@ {0.2, 0.6}
```

## Applications

Rabi calibration: sweep the drive amplitude and observe the qubit excitation. Sweep["Amplitude", values] uses Amplitude internally:

```wl
Sweep["Amplitude", {0.0, 0.25, 0.5, 0.75, 1.0}]
```

---

A π-pulse target: the amplitude needed to rotate by π equals π/EnvelopeArea for a Gaussian envelope. Convert to the corresponding scaler:

```wl
With[{p = Pulse["Gaussian", 40]}, 
 Amplitude[Pi / p["EnvelopeArea"]] @ p]
```

## Properties and Relations

Round-trip with ScaledPulse: the underlying Pulse is recovered exactly:

```wl
With[{p = Pulse["Gaussian", 30]}, (Amplitude[0.7] @ p)["Pulse"] === p]
```
<!-- => True -->

---

Two Amplitude applications compose: 0.5 * 0.4 = 0.2 is the resulting amplitude factor:

```wl
(Amplitude[0.5] @ Amplitude[0.4] @ Pulse["Gaussian", 40])["Amplitude"]
```
<!-- => 0.2` -->

---

Equivalence: the operator form, the option form, and the constant-amplitude form all produce the same ScaledPulse:

```wl
{Head[Amplitude[0.4] @ Pulse["Square", 200]], 
 Head[Pulse["Square", 200, "Amplitude" -> 0.4]], Head[Pulse[0.4, 200]]}
```
<!-- => {ScaledPulse, ScaledPulse, ScaledPulse} -->

## Possible Issues

Amplitude[1.0] @ pulse returns a ScaledPulse with amplitude 1, not the bare Pulse. The bare-Pulse elision happens only inside the Pulse constructor's helper:

```wl
Head /@ {Amplitude[1.0] @ Pulse["Gaussian", 40], 
  Pulse["Gaussian", 40, "Amplitude" -> 1.0]}
```
<!-- => {ScaledPulse, Pulse} -->

---

Numeric arguments only: Amplitude[a_?NumericQ][...] does not match a symbolic a. Wrap symbolic amplitudes in a let binding or evaluate first:

```wl
Amplitude[a]
```
<!-- => $Failed -->

Pulse or ScaledPulse target only: applying Amplitude[a] to anything else triggers Amplitude::badtarget and returns $Failed.

```wl
Amplitude[0.5] @ 42
```
<!-- => $Failed -->
