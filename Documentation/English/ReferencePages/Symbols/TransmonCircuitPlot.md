---
Template: Symbol
Name: TransmonCircuitPlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonCircuitPlot
Keywords: [circuit diagram, transmon, Hamiltonian, cQED, Jaynes-Cummings, dispersive, pedagogical, schematic, readout chain]
SeeAlso: [TransmonSystem, TransmonPhysics, DispersiveReadout, TransmonSpectrum, CPBSpectrumPlot, TransmonRegimePlot]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonCircuitPlot]()"[""]"</code> displays an interactive transmon cQED circuit diagram with hover-sensitive Hamiltonian annotations and three approximation levels.

<code>[TransmonCircuitPlot]()"["*mode*"]"</code>", or the full interactive panel when mode is "*" returns just the bare circuit diagram when mode is "*" (the default)."*Circuit*Full

## Details & Options

- TransmonCircuitPlot is a pedagogical visualization. It draws the full transmon-resonator schematic (qubit drive, Josephson junction, anharmonicity, coupling capacitor, LC resonator, and a readout line in which a circulator sends the probe tone into the resonator and routes the reflected signal to the digitizer) and pairs it with the corresponding Hamiltonian.
- Two modes are supported. mode = "Full" (the default) returns a DynamicModule with level selectors and a hover-sensitive overlay; mode = "Circuit" returns the bare schematic as a Graphics object suitable for embedding in a paper or talk.
- The Hamiltonian panel cycles through three approximation levels. Level 1: rotating-frame RWA. Level 2: dispersive - coupling g is absorbed into the dispersive shift chi. Level 3: effective qubit + Lindblad - resonator traced out, T1 and Tphi decoherence channels appear.
- Hovering over any circuit section (qubit drive, transmon, coupling, resonator, readout) highlights the corresponding Hamiltonian term and dims the others, while the parameter table below updates to show only the active definitions.
- The colour palette is theme-aware. Setting Background -> White (or any light colour) flips the diagram to a light-mode rendering; the default Background is a near-black panel.
- TransmonCircuitPlot does not consume parameters from a TransmonSystem. It is a static illustration of the transmon cQED structure. For numerical computation, use TransmonSystem with TransmonPhysics or DispersiveReadout.
- Passing a mode other than "Full" or "Circuit" leaves the call unevaluated; no message is emitted.
- PlotRange, AspectRatio, and ImagePadding are overridden internally to preserve the schematic layout. Passing alternate values for those three options is silently ignored.
- Options[TransmonCircuitPlot] = Options[Graphics] - every Graphics option is accepted and forwarded into the rendered Graphics; the most useful are Background, ImageSize, and PlotLabel.
- The following options are most commonly customized:

|   |   |   |
|---|---|---|
| "Background" | [Automatic]() | panel background colour; light values trigger the light-mode palette |
| "ImageSize" | `{860, Automatic}` | rendered diagram width (default 860 pixels) |
| "AspectRatio" | `290/980` | diagram aspect ratio (fixed by the schematic geometry) |
| "PlotRange" | `{{0, 980}, {0, 290}}` | x and y plot ranges (fixed by the schematic coordinate system) |
| "ImagePadding" | [None]() | padding around the schematic (default None for tight framing) |

## Basic Examples

Display the full interactive circuit diagram. Click the level tabs to switch Hamiltonian descriptions; hover over a circuit section to highlight its Hamiltonian term:

```wl
TransmonCircuitPlot[]
```

---

Get just the bare schematic as a Graphics object - useful for embedding in a paper or talk:

```wl
TransmonCircuitPlot["Circuit"]
```

---

Switch to a light-mode rendering by setting Background -> White:

```wl
TransmonCircuitPlot["Circuit", Background -> White]
```

## Scope

### Modes

The default no-argument form is equivalent to mode "Full" and returns a DynamicModule:

```wl
TransmonCircuitPlot[]
```

---

Explicitly passing "Full" produces the same interactive panel:

```wl
TransmonCircuitPlot["Full"]
```

---

Mode "Circuit" skips the dynamic UI and returns the bare Graphics object:

```wl
TransmonCircuitPlot["Circuit"]
```

---

### Hamiltonian levels

Level 1 (RWA) shows the full rotating-frame Hamiltonian with resonator and qubit detunings, anharmonicity, vacuum Rabi coupling g, and qubit/resonator drive envelopes.

Level 2 (dispersive) shows the same physics after a Schrieffer-Wolff transformation: the coupling g is absorbed into a dispersive shift chi. The dressed resonator frequency depends on the qubit state.

Level 3 (effective qubit + Lindblad) shows the qubit dynamics after the resonator is traced out; Lindblad operators describe T1 relaxation and pure dephasing.

## Generalizations and Extensions

Resize the bare circuit by passing ImageSize through:

```wl
TransmonCircuitPlot["Circuit", ImageSize -> 500]
```

---

Background takes any colour; GrayLevel produces a soft greyscale schematic suitable for printed pages:

```wl
TransmonCircuitPlot["Circuit", Background -> GrayLevel[0.95]]
```

## Options

### Background

The default Background is dark, which puts the schematic on a near-black panel:

```wl
TransmonCircuitPlot["Circuit", Background -> Black]
```

---

Setting Background to a light colour flips the palette: wires and labels become dark, the panel becomes white:

```wl
TransmonCircuitPlot["Circuit", Background -> White]
```

---

### ImageSize

ImageSize sets the rendered width in pixels. The aspect ratio is fixed:

```wl
TransmonCircuitPlot["Circuit", ImageSize -> 600]
```

---

### Other Graphics options

Because Options[TransmonCircuitPlot] = Options[Graphics], every standard Graphics option is accepted (although PlotRange, AspectRatio, ImagePadding are overridden internally to preserve the schematic layout).

## Applications

Wrap the bare-circuit form in Manipulate to flip between palettes interactively:

```wl
Manipulate[
 TransmonCircuitPlot["Circuit", 
  Background -> bg], {{bg, Black}, {Black, White, GrayLevel[0.95]}}]
```

## Properties and Relations

TransmonCircuitPlot is purely pedagogical. For numerical computation:

- TransmonSystem defines the system parameters.
- TransmonPhysics computes eigenstates, dynamics, and frequencies.
- DispersiveReadout simulates the readout chain.
- TransmonRegimePlot maps the EJ/EC plane (transmon vs. CPB regimes).

The Hamiltonian terms shown in TransmonCircuitPlot mirror the symbolic Hamiltonian returned by TransmonPhysics in its three approximation levels.

## Neat Examples

The Hamiltonian level selector cycles through pedagogical steps RWA \[Rule] dispersive \[Rule] effective qubit + Lindblad - the same chain that derives single-qubit dynamics from the bare transmon-resonator coupling.
