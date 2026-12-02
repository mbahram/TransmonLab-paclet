---
Template: Symbol
Name: TransmonPhysicsFit
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonPhysicsFit
Keywords: [transmon, calibration, fitting, NMinimize, Rabi, T1, T2, Power Rabi, least squares, parameter estimation, I/Q data, qubit characterization]
SeeAlso: [TransmonPhysics, TransmonSystem, Sweep, Pulse, NonlinearModelFit, NMinimize]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonPhysicsFit]()[*hw*,*sys*,*seq*]</code> fits TransmonPhysics parameters to hardware-measured I/Q data using the given TransmonSystem and PulseSequence.

<code>[TransmonPhysicsFit]()[*hw*,*sys*,*seq*,*sweep*]</code> fits over a parameter sweep - hw must have "I", "Q", and "SweepValues" keys.

<code>[TransmonPhysicsFit]()[*hw*,*timeline*]</code> fits using a pre-built Timeline object instead of (sys, seq[, sweep]).

## Details & Options

- The result is wrapped in TransmonPhysicsFit[\[Ellipsis]]. Access individual properties with fit["Key"]. Use fit["Properties"] to list every available key and fit["PropertyGuide"] for a documented Dataset.
- Hardware data hw is an Association with keys "I" (real-valued list), "Q" (real-valued list), and "SweepValues" (the sweep axis). I and Q must have the same length as the predicted I/Q for the simulation; a dimension mismatch is penalized by a large value in the optimizer.
- The fitter calls NMinimize over a normalized parameter space - each parameter is internally rescaled to O(1) using built-in physics-scale defaults (Omega ~ 2\[Pi]\[CenterDot]30 MHz, T1 ~ 50 \[Mu]s, g ~ 2\[Pi]\[CenterDot]100 MHz, etc.). The objective is the sum of squared I/Q residuals.
- Four physics models are available via the "Model" option: "QubitOnly" (2\[Times]2 Bloch, fastest), "Dispersive", "JaynesCummings", and "Duffing". Each model uses the corresponding TransmonPhysics predictor.
- TransmonPhysicsFit composes with TransmonPhysics: the best-fit + fixed parameters are passed back through TransmonPhysics, and the resulting object is exposed as fit["FittedResult"].
- fit["BestFit"] reports only the parameters that were optimized; fixed parameters are stored on fit["FixedParameters"] and merged into the underlying TransmonPhysics call.
- The following options can be given:

|   |   |   |
|---|---|---|
| "FitParameters" | {"OmegaMax"} | Parameters to optimize (any subset of OmegaMax, T1, T2, DetuningQubit, g, Chi, Kappa, EpsilonMax, Anharmonicity) |
| "Model" | "QubitOnly" | Physics model: "QubitOnly", "Dispersive", "JaynesCummings", or "Duffing" |
| "InitialGuess" | <||> | Association of starting values for each fit parameter |
| "FixedParameters" | <||> | Parameters held constant during fitting (passed through to TransmonPhysics) |
| "Method" | "NelderMead" | NMinimize Method |
| "Tolerance" | 10^-6 | AccuracyGoal proxy (smaller \[Rule] tighter convergence) |
| "MaxIterations" | 200 | Optimizer iteration cap |
| "ICalibration" | <|"Ground"->1.,"Excited"->-1.|> | I-quadrature calibration for the QubitOnly forward model |
| "QCalibration" | <|"Ground"->0.,"Excited"->0.|> | Q-quadrature calibration for the QubitOnly forward model |

- See the Options ExampleSection below for an option-by-option ladder with worked examples.
- Empty hardware data returns a TransmonPhysicsFit with RMSError -> Infinity and Converged -> False; no message is emitted.
- An ill-posed initial guess can leave the optimizer stuck in a local basin and fit["RMSError"] stays large; restart with a guess closer to physics or switch to "DifferentialEvolution". No message is emitted.
- If the underlying "Model" differs from the physics that generated the data, the RMSError remains large even at convergence; the model is mis-specified, not the optimizer.

## Basic Examples

Build a synthetic Power Rabi dataset from a known TransmonSystem, PulseSequence, and amplitude Sweep:

```wl
sys = TransmonSystem["T1" -> 50.*^-6, "T2" -> 30.*^-6, 
  "OmegaMax" -> 2 \[Pi] 25.*^6]
seq = PulseSequence[{Drive[Pulse["Gaussian", 40], "Qubit"], 
   Sync["Qubit", "Resonator"], Readout["Resonator", 200]}]
sweep = Sweep["Amplitude", Range[0., 1., 0.5]]
truePhys = TransmonPhysics[sys, seq, sweep]
hw = <|"I" -> truePhys["PredictedIQ"]["I"], 
  "Q" -> truePhys["PredictedIQ"]["Q"], 
  "SweepValues" -> Range[0., 1., 0.5]|>
```
<!-- => Sweep[ Key : Amplitude Points : 3] -->

---

Fit OmegaMax to the synthetic data - the result is a TransmonPhysicsFit summary box that the user inspects:

```wl
fit = TransmonPhysicsFit[hw, sys, seq, sweep, 
  "FitParameters" -> {"OmegaMax"}, 
  "InitialGuess" -> <|"OmegaMax" -> 2 \[Pi] 20.*^6|>]
```
<!-- => TransmonPhysicsFit[  Model : QubitOnly Status : Converged RMS error : 2.236 e - 7 OmegaMax : 25.00 MHz] -->

---

Recover the best-fit value (here OmegaMax is recovered to within rounding of the true 2\[Pi]\[CenterDot]25 MHz):

```wl
fit["BestFit"]
```
<!-- => <|"OmegaMax" -> 1.5707953693717936`*^8|> -->

---

Inspect the residual error (low because the data was generated from the same physics model):

```wl
fit["RMSError"]
```
<!-- => 2.2358106066118188`*^-7 -->

---

List every available property:

```wl
fit["Properties"]
```
<!-- => {"BestFit", "Converged", "ExecutionTime", "FinalObjective", \ "FitParameters", "FittedResult", "FixedParameters", "HardwareData", \ "Iterations", "Model", "Plot", "Properties", "PropertyGuide", \ "RMSError", "Residuals", "Timeline"} -->

---

Auto-generate the hardware-vs-fit overlay plot:

```wl
fit["Plot"]
```
<!-- => -Graphics - -->

## Scope

### T1 calibration

Fit T1 from an idle-wait Sweep - the readout-after-idle data is fit to a single-parameter relaxation curve:

```wl
sysT1 = TransmonSystem["T1" -> 50.*^-6, "T2" -> 30.*^-6, 
  "OmegaMax" -> 2 \[Pi] 25.*^6]
```

---

Build an excitation\-idle\-readout sequence and a Wait sweep:

```wl
seqT1 = PulseSequence[{Drive[Pulse["Gaussian", 20], "Qubit"], 
   Delay[100], Readout["Resonator", 200]}]
```

### \[Pi]-pulse amplitude calibration

Recover OmegaMax from a Power Rabi sweep - this is the simplest single-parameter calibration (basic flow already shown in Basic Examples):

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, "FitParameters" -> {"OmegaMax"}]
```
<!-- => TransmonPhysicsFit[  Model : QubitOnly Status : Converged OmegaMax : 25.00 MHz] -->

### Rabi frequency calibration

Equivalent to the \[Pi]-pulse case - fitting OmegaMax recovers the drive amplitude that produces a 2\[Pi] flip in the chosen Gaussian pulse:

```wl
fitRabi = 
 TransmonPhysicsFit[hw, sys, seq, sweep, 
  "FitParameters" -> {"OmegaMax"}, 
  "InitialGuess" -> <|"OmegaMax" -> 2 \[Pi] 20.*^6|>]
```
<!-- => TransmonPhysicsFit[  Model : QubitOnly Status : Converged RMS error : 2.236 e - 7] -->

## Generalizations and Extensions

### Multi-parameter joint fit

Optimize two parameters simultaneously by listing them in "FitParameters". Both are normalized to their internal physics scales:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, 
 "FitParameters" -> {"OmegaMax", "T1"}]
```
<!-- => TransmonPhysicsFit[  Model : QubitOnly Fit params : OmegaMax, T1 Status : Converged] -->

### Pre-built Timeline entry

Fit against a Timeline directly - useful when the timeline has been constructed by hand or via BuildTimeline with custom options:

```wl
tl = BuildTimeline[sys, seq, sweep]
```
<!-- => Timeline[ Frames : 3] -->

---

And feed it to TransmonPhysicsFit:

```wl
TransmonPhysicsFit[hw, tl, "FitParameters" -> {"OmegaMax"}]
```
<!-- => TransmonPhysicsFit[ Model : QubitOnly Status : Converged] -->

## Options

### "FitParameters"

Select which TransmonPhysics parameters to optimize:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, 
 "FitParameters" -> {"OmegaMax", "T1"}]
```
<!-- => TransmonPhysicsFit[ Model : QubitOnly Fit params : OmegaMax, T1] -->

### "Model"

Switch between the four physics tiers - each uses the corresponding TransmonPhysics model for the forward predictor. Every optimizer step of a cavity model solves the full qubit-cavity master equation, so this example caps the search at 10 steps:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, "Model" -> "Dispersive", 
 "MaxIterations" -> 10]
```
<!-- => TransmonPhysicsFit[ Model : Dispersive] -->

### "InitialGuess"

Provide starting values for each fit parameter. Missing keys default to the parameter's normalized 1 (the physics scale):

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, 
 "InitialGuess" -> <|"OmegaMax" -> 2 \[Pi] 20.*^6|>]
```
<!-- => TransmonPhysicsFit[ Model : QubitOnly Status : Converged] -->

### "FixedParameters"

Hold parameters constant during fitting - they are merged into the TransmonPhysics call but excluded from BestFit:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, "FitParameters" -> {"OmegaMax"},
  "FixedParameters" -> <|"T2" -> 42.*^-6|>]
```
<!-- => TransmonPhysicsFit[  Model : QubitOnly FixedParameters : <|T2 -> 4.2 e - 5|>] -->

### "Method"

NMinimize Method. "NelderMead" is the default; "DifferentialEvolution" and "SimulatedAnnealing" are typically slower but escape local minima more reliably:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, 
 "Method" -> "DifferentialEvolution"]
```
<!-- => TransmonPhysicsFit[ Method : DifferentialEvolution] -->

### "Tolerance"

Tighter tolerance \[Rule] more optimizer iterations to convergence (also tighter AccuracyGoal):

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, "Tolerance" -> 10^-8]
```
<!-- => TransmonPhysicsFit[ Status : Converged] -->

### "MaxIterations"

Cap on optimizer iterations. NMinimize does not report the actual count; fit["Iterations"] echoes back this option:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, "MaxIterations" -> 500]
```
<!-- => TransmonPhysicsFit[ Iterations cap : 500] -->

### "ICalibration"

Override the I-quadrature calibration (Ground \[Rule] +1, Excited \[Rule] -1 by default). Used by the QubitOnly forward predictor:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, 
 "ICalibration" -> <|"Ground" -> 2.0, "Excited" -> -2.0|>]
```
<!-- => TransmonPhysicsFit[ Model : QubitOnly] -->

### "QCalibration"

Override the Q-quadrature calibration. Both calibrations together are how the QubitOnly model maps populations P0/P1 to I/Q samples:

```wl
TransmonPhysicsFit[hw, sys, seq, sweep, 
 "QCalibration" -> <|"Ground" -> 0.5, "Excited" -> -0.5|>]
```
<!-- => TransmonPhysicsFit[ Model : QubitOnly] -->

## Applications

### Full calibration pipeline

A typical workflow: define the system, build the measurement sequence, run the experiment to capture I/Q, fit OmegaMax, then update the TransmonSystem with the fitted value before running downstream simulations:

```wl
updatedSys = 
 TransmonSystem @@ 
  Append[Normal[sys["Parameters"]], 
   "OmegaMax" -> fit["BestFit"]["OmegaMax"]]
```
<!-- => TransmonSystem[ OmegaMax : 25.00 MHz] -->

### Compare two models on the same data

Fit the same hardware data under two different physics models and compare RMS errors \- the smaller error wins:

```wl
fitQ = TransmonPhysicsFit[hw, sys, seq, sweep, "Model" -> "QubitOnly"]
```
<!-- => TransmonPhysicsFit[ Model : QubitOnly] -->

---

Compare against the dispersive model, with the search capped at 10 steps because each step solves the qubit-cavity master equation:

```wl
fitD = TransmonPhysicsFit[hw, sys, seq, sweep, "Model" -> "Dispersive", 
  "MaxIterations" -> 10]
```

```wl
{fitQ["RMSError"], fitD["RMSError"]}
```

## Properties and Relations

fit["FittedResult"] is a TransmonPhysics object - calling it gives access to all the predictor properties (Populations, PredictedIQ, Solution, etc.):

```wl
Head[fit["FittedResult"]]
```
<!-- => TransmonPhysics -->

---

fit["Properties"] enumerates every accessor key - schema keys plus the computed properties Plot, PropertyGuide, and Properties itself:

```wl
Length[fit["Properties"]]
```
<!-- => 16 -->

---

fit["PropertyGuide"] returns a Dataset describing every property's type and meaning:

```wl
Head[fit["PropertyGuide"]]
```
<!-- => Dataset -->

---

TransmonPhysicsFit wraps NMinimize \- the same calling pattern passes through to system NMinimize options like Method:

```wl
Names["*NMinimize*"]
```
<!-- => {NMinimize} -->

## Neat Examples

Animate the fit-convergence trajectory across decreasing tolerances \- each frame is a fresh fit at the indicated AccuracyGoal:

```wl
Animate[TransmonPhysicsFit[hw, sys, seq, sweep, "Tolerance" -> 10^-k][
  "RMSError"], {k, 2, 8}]
```
