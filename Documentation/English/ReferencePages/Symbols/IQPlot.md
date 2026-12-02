---
Template: Symbol
Name: IQPlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/IQPlot
Keywords: [IQ trajectory, dispersive readout, pointer state, phase space, ListLinePlot, visualization]
SeeAlso: [DispersiveReadout, IQTrajectory, IQAnalysis, BlochSpherePlot, ListLinePlot]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[IQPlot]()[*dr*]</code> plots the I/Q trajectories of the |0〉 and |1〉 pointer states from a [DispersiveReadout]() result.

<code>[IQPlot]()[*dr*, *opts*]</code> forwards *opts* to the underlying [ListLinePlot]() call.

## Details & Options

- IQPlot is a thin wrapper that forwards to the property dispatch dr["IQPlot", opts]. Use IQPlot[dr] for the function form and dr["IQPlot"] for the property form; both produce the same graphics object.
- The plot shows two ListLinePlot curves, one per qubit logical state, traced from the conditional pointer states alpha_0(t) and alpha_1(t) interpolated over [0, ReadoutDuration].
- IQPlot accepts any option that ListLinePlot accepts: PlotRange, ImageSize, PlotStyle, PlotLabel, Frame, AxesLabel, etc. Defaults supplied by the property handler (PlotLabel "IQ Trajectories", AxesLabel {I, Q}, PlotLegends {|0〉, |1〉}) can be overridden by passing the same option name.
- Returns a Graphics object. For the bare result without a wrapping plot, access the underlying interpolated trajectories via dr["IQ"]["I0"], dr["IQ"]["Q0"], dr["IQ"]["I1"], dr["IQ"]["Q1"].

## Basic Examples

Build a DispersiveReadout result, then plot its IQ trajectories:

```wl
sys = TransmonSystem[];
```

```wl
pulse = Pulse["FlatTop", 2000, "RiseTime" -> 10];
```

```wl
dr = DispersiveReadout[sys, pulse];
```

```wl
IQPlot[dr]
```

Forward an option (here ImageSize) to the underlying ListLinePlot:

```wl
IQPlot[dr, ImageSize -> 300]
```

The property form dr["IQPlot"] is equivalent:

```wl
dr["IQPlot"]
```

## Scope

### Function form versus property form

IQPlot[dr] dispatches to the property handler dr["IQPlot"]:

```wl
IQPlot[dr]
```

---

The corresponding property access returns the same graphics object:

```wl
dr["IQPlot"]
```

### Joint plot from dr["Plot"]

dr["Plot"] returns an Association of all three diagnostic plots; the "IQTrajectories" entry is what IQPlot produces:

```wl
dr["Plot"]
```

---

Extract the IQ-trajectory entry from the combined plot:

```wl
dr["Plot"]["IQTrajectories"]
```

## Generalizations and Extensions

Trajectories from a shorter readout pulse settle to a smaller separation:

```wl
IQPlot[DispersiveReadout[sys, Pulse["FlatTop", 500, "RiseTime" -> 5]]]
```

## Options

IQPlot itself defines no options. All option Rules are forwarded to the underlying ListLinePlot, where they override the property handler's defaults (PlotLabel "IQ Trajectories", AxesLabel {I, Q}, PlotLegends {|0〉, |1〉}).

### PlotLabel

Override the default plot label:

```wl
IQPlot[dr, PlotLabel -> "Custom IQ"]
```

### PlotStyle

Override the colours of the two state curves:

```wl
IQPlot[dr, PlotStyle -> {Blue, Red}]
```

## Applications

Visualise the pointer-state separation that determines readout fidelity. Larger separation between the |0〉 and |1〉 trajectories means more distinguishable IQ blobs at the end of the readout:

```wl
IQPlot[dr]
```

## Properties and Relations

IQPlot[dr] is structurally identical to dr["IQPlot"]:

```wl
IQPlot[dr] === dr["IQPlot"]
```
<!-- => True -->

---

Forwarded options are equivalent through both dispatch surfaces:

```wl
IQPlot[dr, ImageSize -> 200] === dr["IQPlot", ImageSize -> 200]
```
<!-- => True -->

## Possible Issues

IQPlot requires a DispersiveReadout object. Calling IQPlot on raw data returns unevaluated:

```wl
IQPlot[{0.1}]
```
<!-- => IQPlot[{0.1`}] -->

## Neat Examples

Side-by-side comparison of IQ trajectories for two different readout-pulse durations:

```wl
GraphicsGrid[{{IQPlot[
    DispersiveReadout[sys, Pulse["FlatTop", 500, "RiseTime" -> 5]], 
    ImageSize -> 200], IQPlot[dr, ImageSize -> 200]}}]
```
