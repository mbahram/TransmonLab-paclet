---
Template: Symbol
Name: Sweep
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/Sweep
Keywords: [sweep, parameter scan, amplitude sweep, duration sweep, Rabi, spectroscopy, T1, Ramsey, frequency sweep, wait sweep, custom sweep]
SeeAlso: [TransmonPhysics, BuildTimeline, PulseSequence, Pulse, Drive, Amplitude, ScaledPulse]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[Sweep]()[*key*,*values*]</code> defines a parameter sweep where key names what to vary ("Amplitude", "Duration", "Wait", "Frequency", or "Custom") and values is the list of sweep points.

<code>[Sweep]()[*key*,*values*,*opts*]</code> attaches sweep options such as "Pulse", "Element", or "Apply" that target a specific pulse or supply a custom apply function.

## Details & Options

- The values argument is a list of sweep points, typically produced with Range, Subdivide, or any list of numeric values. Sweep is a thin specification object: it carries the key, the values, and the targeting options, but does not itself modify operations.
- Units depend on key. "Amplitude" is dimensionless (envelope scale ∈ [0, 1]); "Duration" and "Wait" are in nanoseconds; "Frequency" is in hertz (a detuning relative to the element’s nominal drive frequency).
- A Sweep object is consumed by TransmonPhysics and BuildTimeline: for each sweep point, the constructor mutates the operation list (e.g. rewraps Drive[pulse, …] with ScaledPulse for an Amplitude sweep, rounds Delay[…] for a Wait sweep, or inserts SetFrequency before the first Drive on the target element for a Frequency sweep), then runs the simulation.
- The following options can be given:

|   |   |   |
|---|---|---|
| "Pulse" | `Automatic` | name of the target pulse for Amplitude/Duration sweeps; Automatic matches every pulse |
| "Element" | `Automatic` | name of the target element for Frequency sweeps; Automatic picks the first Drive element |
| "Apply" | `None` | pure function f[ops, value] applied per sweep point for "Custom" sweeps |

- Properties: "Key", "Values", "Points", "Options", "Pulse", "Element", "Apply", "Min", "Max", "Step", "Summary", "Properties", "PropertyGuide". Access via sweep["key"]; see the Properties & Relations subsection for the full ladder with worked examples.
- For "Custom" sweeps, omitting the "Apply" option leaves operations unchanged - the sweep object is well-formed but has no effect at simulation time.
- Single-point sweeps have step zero; downstream consumers should not divide by "Step".
- An unknown key whose name happens to be a valid symbol falls through to a symbolic replacement; this is the documented escape hatch for custom parameters, but it silently no-ops if no symbol matches.
- Multi-dimensional scans are expressed as a list of Sweep objects: TransmonPhysics takes the outer product, sweeping the first key over its values, then the second key over its values, and so on.

## Basic Examples

Build an amplitude sweep over the unit interval:

```wl
sweep = Sweep["Amplitude", Range[0, 1, 0.05]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

---

View the summary string:

```wl
sweep["Summary"]
```
<!-- => "Amplitude: 0. \[Rule] 1. (21 pts)" -->

---

Inspect the range and step:

```wl
{sweep["Min"], sweep["Max"], sweep["Step"], sweep["Points"]}
```
<!-- => {0., 1., 0.05, 21} -->

---

List every available property:

```wl
sweep["Properties"]
```
<!-- => {"Apply", "Element", "Key", "Max", "Min", "Options", "Points", \ "Properties", "PropertyGuide", "Pulse", "Step", "Summary", "Values"} -->

## Scope

### Amplitude sweeps

Sweep the pulse amplitude from 0 to 1 in 11 points:

```wl
Sweep["Amplitude", Range[0, 1, 0.1]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

---

Target a specific named pulse with the "Pulse" option:

```wl
Sweep["Amplitude", Range[0, 1, 0.1], "Pulse" -> "X90"]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

### Duration sweeps

Sweep the pulse duration from 20 ns to 200 ns:

```wl
Sweep["Duration", Range[20, 200, 20]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

### Wait sweeps

Sweep the wait/delay duration:

```wl
Sweep["Wait", Range[0, 500, 50]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

### Frequency sweeps

Sweep a drive detuning, targeting the Qubit element:

```wl
Sweep["Frequency", Range[-5*^6, 5*^6, 1*^6], "Element" -> "Qubit"]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

### Custom sweeps

Define an arbitrary parameter sweep by supplying a custom "Apply" function:

```wl
Sweep["Custom", {0.5, 1.0, 1.5}, 
 "Apply" -> ((#1 /. p_Pulse :> ScaledPulse[p, #2]) &)]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

## Generalizations and Extensions

Multi-dimensional sweeps are expressed as a list of Sweep objects - TransmonPhysics takes the outer product:

```wl
{Sweep["Amplitude", Range[0, 1, 0.2]], 
 Sweep["Wait", Range[0, 500, 100]]}
```
<!-- => {Sweep[<|\[Ellipsis]|>], Sweep[<|\[Ellipsis]|>]} -->

---

Any list of numerics works as values, not just regular Range output:

```wl
Sweep["Amplitude", {0.1, 0.3, 0.5, 0.7, 0.9}]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

## Options

### "Pulse"

Default is Automatic, which matches every Drive pulse:

```wl
Sweep["Amplitude", Range[0, 1, 0.5]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

---

Target a single pulse by name:

```wl
Sweep["Amplitude", Range[0, 1, 0.5], "Pulse" -> "X180"]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

### "Element"

Default is Automatic; the first Drive element in the sequence is used as the target:

```wl
Sweep["Frequency", Range[-1*^6, 1*^6, 5*^5]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

---

Set explicitly to choose which element the SetFrequency lands on:

```wl
Sweep["Frequency", Range[-1*^6, 1*^6, 5*^5], "Element" -> "Resonator"]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

### "Apply"

Default is None. For "Custom" sweeps, supply a pure function f[ops, value] that returns the modified operation list:

```wl
Sweep["Custom", {0.5, 1.0}, 
  "Apply" -> ((#1 /. (p_Pulse :> ScaledPulse[p, #2])) &)]["Apply"]
```
<!-- => Function[\[Ellipsis]] -->

## Applications

Pass a Sweep to TransmonPhysics together with a sequence to run a parameter scan; the result's Populations carry one entry per sweep point:

```wl
sys = TransmonSystem[];
seq = PulseSequence[{Drive[Pulse["Gaussian", 40, "Sigma" -> 8], "Qubit"],
    Sync["Qubit", "Resonator"],
    Readout[Pulse["FlatTop", 200, "RiseTime" -> 10], "Resonator"]}];
result = 
 TransmonPhysics[sys, seq, Sweep["Amplitude", Range[0, 1, 0.05]], 
  "ShowProgress" -> False]
```
<!-- => TransmonPhysics[\[Ellipsis]] -->

---

Rabi spectroscopy is an Amplitude sweep over a fixed-duration drive pulse; the resulting population trace tracks Rabi oscillations as the amplitude crosses π-pulses:

```wl
Sweep["Amplitude", Range[0, 1, 0.02]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

---

T1 measurement is a Wait sweep that varies the delay between an X-pulse and readout; the population decay over the wait values reveals the relaxation time:

```wl
Sweep["Wait", Range[0, 500, 25]]
```
<!-- => Sweep[<|\[Ellipsis]|>] -->

## Properties and Relations

### Identity and values

Read back the key:

```wl
sweep["Key"]
```
<!-- => "Amplitude" -->

---

"Values" returns the full list of sweep points:

```wl
Take[sweep["Values"], 5]
```
<!-- => {0., 0.1, 0.2, 0.30000000000000004, 0.4} -->

---

"Points" is the length of "Values":

```wl
sweep["Points"] == Length[sweep["Values"]]
```
<!-- => True -->

### Range information

"Min" and "Max" are the endpoints of "Values":

```wl
{sweep["Min"], sweep["Max"]}
```
<!-- => {0., 1.} -->

---

"Step" is the difference between the first two values (zero for a single-point sweep):

```wl
sweep["Step"]
```
<!-- => 0.1 -->

### Targeting options

"Pulse" is Automatic by default, meaning every drive pulse is scaled:

```wl
sweep["Pulse"]
```
<!-- => Automatic -->

---

Set a specific target pulse to scale only that one:

```wl
Sweep["Amplitude", Range[0, 1, 0.5], "Pulse" -> "Drag90"]["Pulse"]
```
<!-- => "Drag90" -->

---

"Element" plays the same role for Frequency sweeps:

```wl
Sweep["Frequency", Range[-1*^6, 1*^6, 2.5*^5], 
  "Element" -> "Qubit"]["Element"]
```
<!-- => "Qubit" -->

---

"Apply" stores the custom apply function for "Custom" sweeps; it is None otherwise:

```wl
sweep["Apply"]
```
<!-- => None -->

### Summary and introspection

"Summary" is the one-line human-readable representation:

```wl
sweep["Summary"]
```
<!-- => "Amplitude: 0. \[Rule] 1. (11 pts)" -->

---

"Properties" enumerates every property name; "PropertyGuide" returns a Dataset documenting each:

```wl
sweep["PropertyGuide"]
```
<!-- => Dataset[\[Ellipsis]] -->

---

"Options" returns the Association of every options passed at construction time:

```wl
Sweep["Amplitude", Range[0, 1, 0.5], "Pulse" -> "X90"]["Options"]
```
<!-- => <|"Pulse" -> "X90"|> -->

## Possible Issues

A key whose name is not a valid Wolfram symbol (contains punctuation, special characters, etc.) cannot fall through to the symbolic-replacement escape hatch. Sweep::badkey fires and the sweep step is skipped at apply time:

```wl
Sweep["MyOwn-Bad!@#Key", {0, 1}]
```
<!-- => (* Sweep::badkey emitted when the sweep is applied *) -->
