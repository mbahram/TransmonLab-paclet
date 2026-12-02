---
Template: Symbol
Name: Pulse
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Pulse
Keywords: [pulse, Gaussian, DRAG, FlatTop, Cosine, Square, envelope, waveform, drive pulse, readout pulse, DRAGBeta, Sigma, RiseTime]
SeeAlso: [PulseSequence, Drive, Readout, Amplitude, ScaledPulse, TransmonPhysics]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Pulse]()[*shape*,*duration*]</code> defines a named-shape pulse (*shape* in {"Gaussian", "DRAG", "FlatTop", "Cosine", "Square"}).

<code>[Pulse]()[*shape*,*duration*,*options*]</code> defines a named-shape pulse with shape-specific options (e.g. "Sigma", "RiseTime", "DRAGBeta").

<code>[Pulse]()[*name*,*shape*,*duration*,*options*]</code> defines a named-shape pulse with a custom *name*.

<code>[Pulse]()[*function*,*duration*]</code> defines a pulse from a pure *function* envelope.

<code>[Pulse]()[*name*,*function*,*duration*]</code> defines a named pulse from a pure *function*.

<code>[Pulse]()[*amplitude*,*duration*]</code> defines a constant-amplitude pulse (returns [ScaledPulse]() when *amplitude*≠1).

<code>[Pulse]()[*samples*]</code> defines a pulse from a numeric sample list (1 sample/ns).

<code>[Pulse]()[*name*,*samples*]</code> defines a named pulse from a numeric sample list.

<code>[Pulse]()[*interpolatingFunction*]</code> defines a pulse from an *InterpolatingFunction*.

<code>[Pulse]()[{*expr*,{*t*,*tMin*,*tMax*}}]</code> defines a pulse from a symbolic *expr* in variable *t*.

## Details & Options

- Durations are in nanoseconds. The pulse envelope is normalized to the range [-1, 1]; amplitude scaling lives in ScaledPulse via Amplitude[a].
- Pulse objects are callable: pulse[t] evaluates the envelope at time t in ns, returning 0 outside [0, Duration]. This makes Plot[pulse[t], {t, 0, T}] work natively.
- Properties: "Name", "Shape", "Duration", "Options", "Samples" (1 sample/ns), "Envelope" (InterpolatingFunction in seconds), "Amplitude" (always 1 for bare Pulse), "EnvelopeArea", "SamplesQ" (DRAG Q-channel), "Plot", "Data", "Properties", "PropertyGuide". Access via pulse["key"].
- The named shapes are: "Gaussian" (centered Gaussian, peak at center, default σ=Duration/5); "DRAG" (Gaussian I-channel with derivative Q-channel for two-photon leakage suppression); "FlatTop" (Gaussian rise/fall around a flat middle, default RiseTime=10 ns); "Cosine" (sin^2(π t/Duration), zero at endpoints); "Square" (constant 1).
- The following shape options are recognized:

|   |   |   |
|---|---|---|
| "Sigma" | `duration/5` | Gaussian/DRAG width parameter (ns) |
| "Center" | `duration/2` | Gaussian/DRAG peak location (ns) |
| "RiseTime" | 10 | FlatTop rise/fall duration (ns) |
| "DRAGBeta" | 1.0 | DRAG Q-channel correction strength (dimensionless) |
| "Amplitude" | 1 | wraps the result in ScaledPulse when not equal to 1 |

- The bare Pulse always normalizes its envelope to peak amplitude 1. Use Amplitude[a] @ pulse, the "Amplitude" -> a option, or Pulse[a, duration] to attach an amplitude scaling, all of which produce a ScaledPulse.
- Pulse[amplitude, duration] requires duration > 1 to disambiguate from the symbolic-list pattern; smaller durations leave the expression unevaluated.

## Basic Examples

Create a Gaussian pulse with 100 ns duration:

```wl
Pulse["Gaussian", 100]
```

---

The envelope is callable: evaluate at the peak (t = 50):

```wl
Pulse["Gaussian", 100][50]
```
<!-- => 1.` -->

---

Construct a DRAG pulse with a custom Gaussian width:

```wl
Pulse["DRAG", 40, "Sigma" -> 10]
```

---

Construct a FlatTop pulse with a 20-ns rise/fall:

```wl
Pulse["FlatTop", 500, "RiseTime" -> 20]
```

---

Inspect the property surface:

```wl
Pulse["Gaussian", 100]["Properties"]
```
<!-- => {"Amplitude", "Data", "Duration", "Envelope", "EnvelopeArea", "Name", \ "Options", "Plot", "Properties", "PropertyGuide", "Samples", "Shape"} -->

## Scope

### Named-shape construction

Use the two-argument form for shapes that take no options. The pulse name defaults to the shape:

```wl
Pulse["Square", 50]
```

---

Provide a custom name to label the pulse independent of its shape:

```wl
Pulse["MyDrive", "Gaussian", 100]
```

### Pure-function construction

A pure function of time builds a Pulse from an arbitrary envelope. The function receives t in ns:

```wl
Pulse[Sin[Pi #/100]^2 &, 100]
```

---

Pass a name as the first argument to label the function-based pulse:

```wl
Pulse["HalfSine", Sin[Pi #/50] &, 50]
```

### Constant-amplitude construction

Pulse[a, duration] with a numeric amplitude returns a ScaledPulse wrapping a Square envelope. The amplitude argument lives in the scaling layer, not in the bare Pulse:

```wl
Pulse[0.3, 200]
```

---

Amplitude 1 (or 1.0) is a no-op: it returns the bare Pulse without ScaledPulse wrapping:

```wl
Pulse[1.0, 200]
```

### Numeric sample construction

A list of numeric samples becomes a pulse of length Length[samples] ns, with 1 sample/ns:

```wl
Pulse[Table[Sin[Pi n/100]^2, {n, 0, 99}]]
```

---

Provide a name to label the sample-based pulse:

```wl
Pulse["MyHalfSine", Table[Sin[Pi n/100]^2, {n, 0, 99}]]
```

### InterpolatingFunction construction

An InterpolatingFunction defines the envelope; the pulse Duration is taken from the function's domain:

```wl
Pulse[Interpolation[Table[{t, Exp[-t/30]}, {t, 0, 100, 5}]]]
```

### Symbolic expression construction

Hold a symbolic expression with an iterator; the pulse stores the expression and evaluates lazily:

```wl
Module[{t}, Pulse[{Sin[Pi t/100]^2, {t, 0, 100}}]]
```

## Generalizations and Extensions

Attach an amplitude scale with Amplitude[a]; the result is a ScaledPulse:

```wl
Amplitude[0.7] @ Pulse["Gaussian", 60]
```

---

The "Amplitude" option achieves the same end through the Pulse constructor:

```wl
Pulse["Gaussian", 60, "Amplitude" -> 0.7]
```

---

Place the pulse on an element with Drive to assemble a PulseSequence:

```wl
Drive[Pulse["Gaussian", 60], "Qubit"]
```

---

Compose a multi-operation sequence:

```wl
PulseSequence[Drive[Pulse["Gaussian", 60], "Qubit"], Delay[20], 
 Readout["Resonator"]]
```

## Options

### "Sigma"

"Sigma" sets the Gaussian width in ns. Default is Duration/5; smaller values narrow the envelope:

```wl
Pulse["Gaussian", 40, "Sigma" -> 4]["Options"]
```
<!-- => <|"Sigma" -> 4|> -->

---

Compare narrow vs. default-width Gaussians evaluated 10 ns before the peak:

```wl
{Pulse["Gaussian", 40][10], Pulse["Gaussian", 40, "Sigma" -> 4][10]}
```
<!-- => {0.45783336177161427`, 0.04393693362340742`} -->

### "Center"

"Center" relocates the Gaussian peak. Default is Duration/2; shift to the right by setting it explicitly:

```wl
Pulse["Gaussian", 100, "Center" -> 70][70]
```
<!-- => 1.` -->

### "RiseTime"

"RiseTime" controls the FlatTop rise/fall duration in ns. Default 10:

```wl
{Pulse["FlatTop", 100, "RiseTime" -> 5][50], 
 Pulse["FlatTop", 100, "RiseTime" -> 5][2.5]}
```
<!-- => {1.`, 0.32465246735834974`} -->

### "DRAGBeta"

"DRAGBeta" sets the Q-channel correction strength. The I-channel is the standard Gaussian; the Q-channel is β times the Gaussian derivative:

```wl
Max[Abs[#["SamplesQ"]]] & /@ {Pulse["DRAG", 40, "DRAGBeta" -> 1.0], 
  Pulse["DRAG", 40, "DRAGBeta" -> 2.0]}
```
<!-- => {0.07581633246407918`, 0.15163266492815836`} -->

"DRAGBeta" is dimensionless and a free parameter, not tied to the anharmonicity. In the code's convention (the Q-channel is β times the per-nanosecond derivative of the Gaussian, sampled at 1 ns), the physically motivated value follows the Motzoi prescription, in which the quadrature is the in-phase derivative scaled by -λ/α:

    β* = -λ · 10^9 / α   (α in rad/s)   =   λ / (2π |α|)   (α in GHz),

with λ = 1 minimizing leakage to the second level and λ = 0.5 minimizing the accompanying phase error (Motzoi 2009; Krantz 2019, Sec. 4.5). The transmon anharmonicity is negative, so β* is positive; a positive-anharmonicity qubit flips the sign. A standard transmon at α ≈ -2π·250 MHz wants β ≈ 0.3 (phase-optimal) to 0.6 (leakage-optimal). Judge the effect at a fixed rotation angle (a calibrated π-pulse), not at fixed drive amplitude: raising β also changes the effective rotation, so an equal-amplitude comparison conflates leakage with under-rotation. The three-level leakage measurement is worked through in the TransmonLab Overview tutorial.

### "Amplitude"

"Amplitude" wraps the result in ScaledPulse when not equal to 1. Equivalent to Amplitude[a] @ pulse:

```wl
Pulse["Gaussian", 40, "Amplitude" -> 0.4]
```

## Applications

π-pulse calibration: a Gaussian pulse and its amplitude together determine the rotation angle. The EnvelopeArea property gives the integrated envelope in dimensionless ns units:

```wl
Pulse["Gaussian", 40]["EnvelopeArea"]
```
<!-- => 19.801694590833105` -->

---

For a fixed Gaussian pulse, the amplitude needed to realize a particular Rabi angle scales inversely with the envelope area:

```wl
With[{p = Pulse["Gaussian", 40]}, Pi / p["EnvelopeArea"]]
```
<!-- => 0.15865271728027489` -->

---

DRAG leakage suppression: the Q-channel cancels two-photon transitions to the |2〉 state. Compare the peak Q-amplitude for two beta values:

```wl
{Pulse["DRAG", 40, "DRAGBeta" -> 1.0]["SamplesQ"] // (Max[Abs[#]] &), 
 Pulse["DRAG", 40, "DRAGBeta" -> 2.0]["SamplesQ"] // (Max[Abs[#]] &)}
```
<!-- => {0.07581633246407918`, 0.15163266492815836`} -->

---

A readout protocol typically uses a long FlatTop on the resonator:

```wl
Readout[Pulse["FlatTop", 2000, "RiseTime" -> 50], "Resonator"]
```

## Properties and Relations

The pulse is a callable function of time; it is compatible with Plot directly:

```wl
Pulse["Gaussian", 40][20]
```
<!-- => 1.` -->

---

The Samples property returns a packed array at 1 sample per ns. A 10-ns Square has ten unit samples:

```wl
Pulse["Square", 10]["Samples"]
```
<!-- => {1.`, 1.`, 1.`, 1.`, 1.`, 1.`, 1.`, 1.`, 1.`, 1.`} -->

---

The Envelope property returns an InterpolatingFunction over t in seconds; useful for time-domain integration with the carrier frequency (note that t is in seconds, not ns):

```wl
Head[Pulse["Gaussian", 100]["Envelope"]]
```
<!-- => InterpolatingFunction -->

---

Outside the pulse domain [0, Duration], the callable form returns 0:

```wl
{Pulse["Gaussian", 40][-10], Pulse["Gaussian", 40][100]}
```
<!-- => {0.`, 0.`} -->

---

The Amplitude property of a bare Pulse is 1; the actual amplitude factor lives on the ScaledPulse wrapper:

```wl
{Pulse["Gaussian", 30][
  "Amplitude"], (Amplitude[0.6] @ Pulse["Gaussian", 30])["Amplitude"]}
```
<!-- => {1.`, 0.6`} -->

---

A ScaledPulse's UnscaledPulse round-trips exactly to the bare Pulse:

```wl
(Amplitude[0.6] @ Pulse["Gaussian", 30])["Pulse"] === 
 Pulse["Gaussian", 30]
```
<!-- => True -->

---

The DRAG I-channel agrees with the standard Gaussian envelope by construction:

```wl
Pulse["DRAG", 40][20] === Pulse["Gaussian", 40][20]
```
<!-- => True -->

## Possible Issues

The constant-amplitude form Pulse[amplitude, duration] requires duration > 1 (in ns). For smaller durations, the expression does not match any pattern and is left unevaluated:

```wl
Pulse[0.5, 0.5]
```
<!-- => Pulse[0.5`, 0.5`] -->

---

When both a numeric first argument and a string-typed first argument are valid, position resolves the ambiguity: Pulse[number, number] hits the constant-amplitude pattern, while Pulse[string, number] hits the named-shape pattern:

```wl
{Pulse[0.5, 200], Pulse["Square", 200]}
```

---

A bare Pulse always has Amplitude 1, even when wrapped via the "Amplitude" option with value 1 (the wrapper is elided). Accessing pulse["Amplitude"] does not return the scaling factor of a ScaledPulse parent:

```wl
Pulse["Gaussian", 40, "Amplitude" -> 1]["Amplitude"]
```
<!-- => 1.` -->

## Neat Examples

A chirped Gaussian constructed from a symbolic expression:

```wl
Module[{t}, 
 Pulse[{Exp[-(t - 50)^2/200] Sin[(0.3 + 0.005 t) t], {t, 0, 100}}]]
```

---

A custom envelope defined as a sum of Gaussian wavelets:

```wl
Pulse[Function[t, 
  Total @ Table[Exp[-(t - c)^2/8], {c, {15, 35, 55}}]/3], 70]
```
