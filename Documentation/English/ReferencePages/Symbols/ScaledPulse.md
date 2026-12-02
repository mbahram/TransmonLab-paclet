---
Template: Symbol
Name: ScaledPulse
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/ScaledPulse
Keywords: [scaled pulse, amplitude scaling, ScaledPulse, Pulse, Amplitude, Rabi calibration, drive amplitude]
SeeAlso: [Pulse, Amplitude, Drive, PulseSequence, Sweep, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[ScaledPulse]()[*pulse*,*amplitude*]</code> represents the Pulse *pulse* scaled by the numeric *amplitude* factor.

<code>[Amplitude]()[*a*] @ *pulse*</code> operator form: applies an amplitude scaling and returns the [ScaledPulse]() <code>[ScaledPulse]()[*pulse*,*a*]</code>.

<code>[Pulse]()[*shape*,*duration*,"Amplitude"*a*]</code> option form: same outcome through the [Pulse]() constructor.

## Details & Options

- A ScaledPulse[pulse, a] wraps a Pulse with an external amplitude multiplier. The wrapped Pulse remains normalized; only the ScaledPulse layer carries the scale factor.
- The three construction paths, Amplitude[a] @ pulse, Pulse[..., "Amplitude" -> a], and Pulse[a, duration] (constant-amplitude Square), all produce ScaledPulse objects when a is not equal to 1.
- ScaledPulse objects are callable like Pulse: sp[t] returns a * pulse[t]. They expose the accessor surface "Pulse", "Amplitude", "Name", "Duration", "Samples", "SamplesQ", "EnvelopeArea" via sp["key"].
- Composition is multiplicative and never nested: Amplitude[b] @ ScaledPulse[p, a] returns ScaledPulse[p, a*b], not ScaledPulse[ScaledPulse[p, a], b].
- The underlying Pulse round-trips exactly: (Amplitude[a] @ p)["Pulse"] === p.

## Basic Examples

Apply an amplitude scaler to a Pulse via the operator form:

```wl
Amplitude[0.5] @ Pulse["Gaussian", 40]
```

---

Explicit construction with the head:

```wl
ScaledPulse[Pulse["Gaussian", 40], 0.5]
```

---

The "Amplitude" option on Pulse returns the same ScaledPulse:

```wl
Pulse["Gaussian", 40, "Amplitude" -> 0.5]
```

---

Evaluate the scaled envelope at the peak, equal to the amplitude factor:

```wl
(Amplitude[0.5] @ Pulse["Gaussian", 40])[20]
```
<!-- => 0.5` -->

---

Recover the unscaled Pulse:

```wl
(Amplitude[0.5] @ Pulse["Gaussian", 40])["Pulse"]
```

## Scope

### Operator-form construction

Amplitude[a] @ pulse is the idiomatic spelling for scaling a Pulse:

```wl
Amplitude[0.7] @ Pulse["Gaussian", 40]
```

### Option-form construction

The "Amplitude" option threads the scaling through Pulse construction:

```wl
Pulse["Gaussian", 40, "Amplitude" -> 0.7]
```

### Constant-amplitude construction

Pulse[a, duration] produces a ScaledPulse around a Square base when a != 1:

```wl
Pulse[0.4, 200]
```

---

With a == 1 it elides the wrapper and returns the bare Square Pulse:

```wl
Pulse[1.0, 200]
```

### Direct construction

The head can be invoked directly with an explicit Pulse and a numeric amplitude:

```wl
ScaledPulse[Pulse["DRAG", 40, "Sigma" -> 8], 0.5]
```

## Generalizations and Extensions

Use a ScaledPulse inside a Drive operation; the scale factor reaches the Hamiltonian during physics simulation:

```wl
Drive[Amplitude[0.6] @ Pulse["Gaussian", 40], "Qubit"]
```

---

A scaled readout pulse on the resonator:

```wl
Readout[Amplitude[0.3] @ Pulse["FlatTop", 1500], "Resonator"]
```

---

Compose multiple Amplitude scalers; the wrapper layers multiplicatively and never nests:

```wl
Amplitude[0.5] @ Amplitude[0.4] @ Pulse["Gaussian", 40]
```

## Applications

A drive amplitude calibration sweep typically increments amplitude while the pulse shape and duration stay fixed. ScaledPulse wraps each variant:

```wl
Drive[Amplitude[#] @ Pulse["Gaussian", 40], "Qubit"] & /@ {0.25, 0.5, 
  0.75}
```

## Properties and Relations

The Pulse accessor returns the underlying normalized Pulse:

```wl
(Amplitude[0.5] @ Pulse["Gaussian", 40])["Pulse"]
```

---

Round-trip equality with the constructor:

```wl
With[{p = Pulse["Gaussian", 30]}, (Amplitude[0.6] @ p)["Pulse"] === p]
```
<!-- => True -->

---

The Amplitude accessor returns the scaling factor:

```wl
(Amplitude[0.5] @ Pulse["Gaussian", 40])["Amplitude"]
```
<!-- => 0.5` -->

---

Duration and Name are forwarded from the underlying pulse:

```wl
With[{sp = Amplitude[0.5] @ Pulse["MyDrive", "Gaussian", 40]}, {sp[
   "Duration"], sp["Name"]}]
```
<!-- => {40.`, "MyDrive"} -->

---

Samples are pointwise scaled; the peak matches the amplitude:

```wl
With[{sp = Amplitude[0.7] @ Pulse["Gaussian", 40]}, {Max[sp["Samples"]], 
  Length[sp["Samples"]]}]
```
<!-- => {0.7`, 40} -->

---

EnvelopeArea scales linearly with the amplitude factor:

```wl
With[{p = Pulse["Gaussian", 40], 
  a = 0.7}, (Amplitude[a] @ p)["EnvelopeArea"] == a * p["EnvelopeArea"]]
```
<!-- => True -->

---

SamplesQ scales identically (relevant for DRAG):

```wl
With[{p = Pulse["DRAG", 40, "Sigma" -> 8]}, 
 Length[(Amplitude[0.5] @ p)["SamplesQ"]]]
```
<!-- => 40 -->

---

Composing two Amplitude scalers folds into a single ScaledPulse with the product as scale:

```wl
(Amplitude[0.5] @ Amplitude[0.4] @ Pulse["Gaussian", 40])["Amplitude"]
```
<!-- => 0.2` -->

---

Callable form: sp[t] returns a * pulse[t]:

```wl
With[{p = Pulse["Gaussian", 40], 
  a = 0.7}, {p[20], (Amplitude[a] @ p)[20]}]
```
<!-- => {1.`, 0.7`} -->

## Possible Issues

The wrapper never auto-nests: applying Amplitude[b] to an existing ScaledPulse folds into the existing wrapper. A ScaledPulse with a single layer of amplitude is the only normal form:

```wl
Head /@ {Amplitude[0.5] @ Pulse["Gaussian", 40], 
  Amplitude[0.5] @ Amplitude[0.4] @ Pulse["Gaussian", 40]}
```
<!-- => {ScaledPulse, ScaledPulse} -->

---

Setting "Amplitude" -> 1 leaves the pulse bare. Code that assumes a ScaledPulse return for all amplitudes must instead check Head[result]:

```wl
{Head[Pulse["Gaussian", 40, "Amplitude" -> 0.5]], 
 Head[Pulse["Gaussian", 40, "Amplitude" -> 1]]}
```
<!-- => {ScaledPulse, Pulse} -->

## Neat Examples

Sweep an amplitude family for a Rabi calibration scan:

```wl
Table[Amplitude[a] @ Pulse["Gaussian", 40], {a, 0.0, 1.0, 0.25}]
```
