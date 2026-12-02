---
Template: Symbol
Name: BlochSpherePlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/BlochSpherePlot
Keywords: [Bloch sphere, qubit visualization, Bloch vector, density matrix, state vector, 3D plot, qubit trajectory, Pauli, quantum state]
SeeAlso: [BlochVector, IQBlochSpherePlot, IQBlochVectorAround, QuantumTrajectory, IQAnalysis]
RelatedGuides: [TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

## Usage

<code>[BlochSpherePlot]()[]</code> renders an empty reference Bloch sphere (sphere, axes, basis-state labels).

<code>[BlochSpherePlot]()[*r*]</code> renders a single Bloch vector $r=\{x,y,z\}$ on the reference sphere as a colored arrow.

<code>[BlochSpherePlot]()[{$r_{1}$,$r_{2}$,…}]</code> renders a list of Bloch vectors as multi-colored arrows.

<code>[BlochSpherePlot]()[{*α*,*β*}]</code> renders the Bloch vector of the state vector <code>{*α*,*β*}</code>.

<code>[BlochSpherePlot]()[*ρ*]</code> renders the Bloch vector of the 2×2 density matrix $\rho $.

<code>[BlochSpherePlot]()[*arg*, *opts*]</code> applies wireframe, label, and [Graphics3D]() options to refine the rendering.

## Details & Options

- [BlochSpherePlot]() accepts five input shapes: nothing (empty sphere); a 3-list interpreted as a Bloch vector; a list of 3-lists for multiple arrows; a 2-list <code>{*α*,*β*}</code> interpreted as a qubit state vector; a 2×2 density matrix. Lists of state vectors and lists of density matrices are also supported.
- The reference sphere consists of an opaque shaded surface, three Cartesian axes ($\sigma_{x}$, $\sigma_{y}$, $\sigma_{z}$), six basis labels at the axis endpoints, a number of meridian great circles, and a number of latitude small circles. Each piece can be toggled or restyled.
- A 2×2 positive-semidefinite numeric matrix is ambiguous: it could be either a density matrix or a state vector with two complex amplitudes packed as rows. BlochSpherePlot defaults to the density-matrix interpretation and emits a BlochSpherePlot::ambiguous message. Set "ForceStateVector" -> True to switch interpretations.
- Vectors with |r| > 1 (non-physical states) trigger BlochSpherePlot::possemidef but the plot is still produced; the arrow simply sticks out beyond the sphere.
- Each input vector is drawn with a distinct color from the default ColorData[97] palette; the colors match a companion PlotLegends -> {labels...} list when supplied.
- The native options listed in the table below control the wireframe, labels, and axes. All [Graphics3D]() options are forwarded to the final [Show]() wrapper ([ImageSize](), [ViewPoint](), [Boxed](), [Lighting](), [PlotLabel](), …).
- The following native options can be given:

|   |   |   |
|---|---|---|
| "ForceStateVector" | False | interpret a 2×2 PSD matrix as a packed state vector rather than a density matrix |
| "NumberOfGreatCircles" | 2 | number of meridian great circles drawn on the sphere |
| "NumberOfSmallCircles" | 1 | number of latitude small circles drawn on the sphere |
| "ShowGreatCircles" | True | whether the great circles are rendered |
| "ShowSmallCircles" | True | whether the small circles are rendered |
| "ShowAxes" | True | whether the three Cartesian σ-axes are drawn |
| "ShowLabels" | True | whether the six basis-state labels are drawn at axis endpoints |
| "Labels" | Automatic | basis-state label set; "Optics" uses |±〉, |R/L〉, |0/1〉; or a custom 3×2 list of ket expressions |
| "LabelPositions" | Automatic | basis-state label positions as a 3×2 list of axis-aligned offsets |
| PlotLegends | None | legend specification for multi-vector plots |
| PlotStyle | {Gray, Thickness[0.0015]} | wireframe style applied to great and small circles |

- BlochSpherePlot returns a Graphics3D expression for single-vector and empty-sphere cases, and a Legended[Graphics3D, ...] when PlotLegends is set. The 3D Show frame is shrink-wrapped: the sphere fills the image area without empty bounding-box padding.

## Basic Examples

A bare reference sphere with default axes and basis labels:

```wl
BlochSpherePlot[]
```

---

Plot a single Bloch vector one colored arrow:

```wl
BlochSpherePlot[{0, 0, 1}]
```

---

Plot multiple Bloch vectors at once each arrow gets its own color:

```wl
BlochSpherePlot[{{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}]
```

---

Pass a state vector BlochSpherePlot converts to Bloch internally:

```wl
BlochSpherePlot[{1, I}/Sqrt[2]]
```

---

Pass a 2×2 density matrix same conversion via BlochVector[ρ]:

```wl
BlochSpherePlot[{{1/2, 1/2}, {1/2, 1/2}}]
```

## Scope

### Single Bloch vector

A single 3-element list is interpreted as a Bloch vector ∈ R^3:

```wl
BlochSpherePlot[{0.5, 0.5, 0.5}]
```

### List of Bloch vectors

A list of 3-vectors is dispatched to multi-color rendering:

```wl
BlochSpherePlot[{{1, 0, 0}, {0, 1, 0}, {0, 0, 1}, {-1, 0, 0}, {0, -1, 
   0}, {0, 0, -1}}]
```

### Qubit state vector input

A 2-element complex list {α, β} is converted via BlochVector:

```wl
BlochSpherePlot[{1, 1}/Sqrt[2]]
```

### Density matrix input

A 2×2 numeric matrix is converted via BlochVector:

```wl
BlochSpherePlot[{{0.75, 0}, {0, 0.25}}]
```

## Generalizations and Extensions

Combine with BlochVector to plot any precomputed Bloch trajectory:

```wl
BlochSpherePlot[
 Table[BlochVector[{Cos[t/2], -I Sin[t/2]}], {t, 0, 2 Pi, Pi/10}]]
```

---

Animate a precessing state with Manipulate (here as a Table for static rendering):

```wl
BlochSpherePlot[{Cos[#/2], I Sin[#/2]}] & /@ {0, Pi/3, 2 Pi/3, Pi}
```

## Options

### "ForceStateVector"

A 2×2 PSD numeric matrix is by default interpreted as a density matrix. ForceStateVector -> True switches to state-vector interpretation. The matrix $\begin{pmatrix}1/2 & 1/2 \\ 1/2 & 1/2\end{pmatrix}$ is a valid density matrix (the |+〉〈+| projector); under the state-vector interpretation it is parsed as two unnormalized vectors {1/2, 1/2} and the renderings differ:

```wl
BlochSpherePlot[{{1/2, 1/2}, {1/2, 1/2}}, "ForceStateVector" -> True]
```

### "NumberOfGreatCircles"

Increase the meridian count for a denser equatorial wireframe:

```wl
BlochSpherePlot["NumberOfGreatCircles" -> 6]
```

### "NumberOfSmallCircles"

Stack additional latitudes for a polar-grid look:

```wl
BlochSpherePlot["NumberOfSmallCircles" -> 5]
```

### "ShowGreatCircles"

Hide meridian great circles:

```wl
BlochSpherePlot["ShowGreatCircles" -> False]
```

### "ShowSmallCircles"

Hide latitude small circles:

```wl
BlochSpherePlot["ShowSmallCircles" -> False]
```

### "ShowAxes"

Hide the three Cartesian σ-axis lines:

```wl
BlochSpherePlot["ShowAxes" -> False]
```

### "ShowLabels"

Hide the six basis-state labels at the axis endpoints:

```wl
BlochSpherePlot["ShowLabels" -> False]
```

### "Labels"

The "Optics" preset uses Stokes-vector labels (|±〉, |R/L〉, |0/1〉) instead of the default {x±, y±, 0/1}:

```wl
BlochSpherePlot["Labels" -> "Optics"]
```

---

A custom 3×2 list of ket expressions overrides both presets:

```wl
BlochSpherePlot[
 "Labels" -> {{Ket[{"+"}], Ket[{"-"}]}, {Ket[{"R"}], 
    Ket[{"L"}]}, {Ket[{"g"}], Ket[{"e"}]}}]
```

### "LabelPositions"

A 3×2 list of axis-aligned offsets pushes each basis label outward or inward:

```wl
BlochSpherePlot[
 "LabelPositions" -> {{1.3, -1.3}, {1.3, -1.3}, {1.3, -1.3}}, 
 PlotRange -> All]
```

### PlotLegends

PlotLegends -> {labels...} attaches a colored line legend whose colors match the arrows:

```wl
BlochSpherePlot[{{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}, 
 PlotLegends -> {"\[Sigma]x", "\[Sigma]y", "\[Sigma]z"}
 ]
```

### PlotStyle

Restyle the wireframe with a thicker, colored line:

```wl
BlochSpherePlot[
 PlotStyle -> {Directive[Blue, Thickness[0.003]]}
 ]
```

## Applications

Visualize an Rx-rotation trajectory swept from |0〉 to |1〉 and back:

```wl
BlochSpherePlot[
 Table[BlochVector[{Cos[t/2], -I Sin[t/2]}], {t, 0, 2 Pi, Pi/10}], 
 PlotLegends -> Automatic
 ]
```

---

Display an amplitude-damping channel applied to a list of pure states (each starting state ends up off-pole and shorter in radius):

```wl
With[{\[Gamma] = 0.4, e0 = {{1, 0}, {0, Sqrt[0.6]}}, 
  e1 = {{0, Sqrt[0.4]}, {0, 0}}}, 
 BlochSpherePlot[
  BlochVector /@ 
   Table[e0 . Outer[Times, \[Psi], Conjugate[\[Psi]]] . 
       ConjugateTranspose[e0] + 
      e1 . Outer[Times, \[Psi], Conjugate[\[Psi]]] . 
       ConjugateTranspose[e1] /. \[Psi] -> {Cos[t/2], Sin[t/2]}, {t, 
     0, Pi, Pi/4}]]
 ]
```

## Properties and Relations

BlochSpherePlot returns a Graphics3D head (or Legended[Graphics3D, ...] when PlotLegends is set):

```wl
Head[BlochSpherePlot[{1, 0, 0}]]
```
<!-- => Graphics3D -->

---

With a legend it becomes Legended:

```wl
Head[BlochSpherePlot[{1, 0, 0}, PlotLegends -> {"x"}]]
```
<!-- => Legended -->

---

BlochSpherePlot[ψ] is BlochSpherePlot[BlochVector[ψ]]; the conversion is internal:

```wl
Show[BlochSpherePlot[{1, 1}/Sqrt[2]]]
```

```wl
Show[BlochSpherePlot[BlochVector[{1, 1}/Sqrt[2]]]]
```

## Possible Issues

An input shape that matches none of the supported patterns triggers a pointserr message and returns $Failed:

```wl
BlochSpherePlot[{1, 2, 3, 4, 5}]
```
<!-- => $Failed -->

---

A 2×2 PSD matrix is interpreted as a density matrix and the user is warned; switch to state-vector interpretation with ForceStateVector -> True:

```wl
BlochSpherePlot[{{1, 0}, {0, 1}}]
```

---

A non-physical vector with |r| > 1 still plots, but warnings indicate the input is not a valid quantum state. The arrow extends beyond the sphere:

```wl
BlochSpherePlot[{2, 0, 0}, PlotRange -> All]
```

---

A 2×2 matrix whose trace differs from 1 triggers BlochSpherePlot::nottrace1 and returns $Failed:

```wl
BlochSpherePlot[{{0.7, 0.1}, {0.1, 0.5}}]
```
<!-- => $Failed -->

## Neat Examples

A dense Bloch sphere with all six cardinal states, Optics-style labels, and a colored legend:

```wl
BlochSpherePlot[
 {{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}, 
 "Labels" -> "Optics", "NumberOfGreatCircles" -> 4, 
 "NumberOfSmallCircles" -> 3, 
 PlotStyle -> {Directive[Gray, Thickness[0.002]]}, 
 PlotLegends -> {"+", "-", "R", "L", "0", "1"}
 ]
```
