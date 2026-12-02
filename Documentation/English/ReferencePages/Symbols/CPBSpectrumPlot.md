---
Template: Symbol
Name: CPBSpectrumPlot
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/CPBSpectrumPlot
Keywords: [Cooper pair box, transmon, spectrum plot, charge dispersion, avoided crossing, EJ/EC, Koch, charge basis, visualization, circuit QED, energy levels]
SeeAlso: [TransmonSystem, TransmonSpectrum, CPBHamiltonian, CPBSpectrumPlot, TransmonRegimePlot, ChargeMatrixElement, TransmonFrequency, TransmonAnharmonicity, ChargeDispersion, TransmonCoupling, DispersiveShiftExact, TransmonFrequencyApprox, TransmonAnharmonicityApprox, ChargeMatrixElementApprox, ChargeDispersionWKB, ListLinePlot, Plot]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[CPBSpectrumPlot]()[*ejec*]</code> plots the lowest energy levels of the Cooper-pair-box Hamiltonian as a function of the gate offset charge ng over [0, 1] at EJ/EC = ejec.

<code>[CPBSpectrumPlot]()[*ejec*,*opts*]</code> plots with the indicated named options or any standard plot option.

## Details & Options

- The vertical axis shows the raw eigenvalues in units of EC (not the E_0-shifted spectrum returned by TransmonSpectrum). This is the standard "avoided crossing" plot familiar from charge-qubit reviews.
- Three custom options control how the spectrum is sampled and how many levels are shown. All other options are forwarded to the underlying ListLinePlot; the typical use is to add ImageSize, PlotLabel, FrameLabel, or PlotStyle.
- At low EJ/EC the levels show pronounced avoided crossings at half-integer ng \- the charge-qubit regime. At high EJ/EC the bands flatten, and the |0\[RightAngleBracket] band becomes essentially independent of ng \- the transmon's defining "charge-noise insensitivity".
- The following options can be given:

|   |   |   |
|---|---|---|
| "NLevels" | 6 | number of lowest eigenvalues to plot |
| "NGPoints" | 201 | number of gate-offset sample points on [0, 1] |
| "ChargeMax" | 20 | charge-basis truncation passed to CPBHamiltonian |
| Standard plot options | Inherited | ImageSize, PlotStyle, FrameLabel, etc. forwarded to ListLinePlot |

- See the Options ExampleSection below for an option-by-option ladder. The standard plot options (PlotStyle, PlotLegends, ImageSize, etc.) inherit their semantics from ListLinePlot; only the three direct options are documented in the ladder.

## Basic Examples

Plot the CPB spectrum at the boundary between charge qubit and transmon (EJ/EC = 5) \, avoided crossings are clearly visible at ng = 1/2:

```wl
CPBSpectrumPlot[5.0]
```

---

In the deep transmon regime (EJ/EC = 50) the lower bands flatten almost completely \- the |0\[RightAngleBracket] band is essentially flat across ng:

```wl
CPBSpectrumPlot[50.0]
```

---

At low EJ/EC the bands are nearly parabolic in ng with large avoided crossings \- this is the Cooper-pair-box regime:

```wl
CPBSpectrumPlot[1.0]
```

## Scope

### Default call

Calling with only the EJ/EC ratio uses six levels, 201 ng samples, and ChargeMax = 20 \- the same defaults reflected in the option table above:

```wl
CPBSpectrumPlot[10.0]
```

---

### Custom EJ/EC

Vary EJ/EC over the full crossover region:

```wl
CPBSpectrumPlot[3.0]
```

```wl
CPBSpectrumPlot[25.0]
```

---

### Varying level count

Show fewer levels for cleaner plots when only the lowest transitions matter:

```wl
CPBSpectrumPlot[20.0, "NLevels" -> 3]
```

Or many levels for spectroscopy comparisons:

```wl
CPBSpectrumPlot[20.0, "NLevels" -> 10]
```

## Generalizations and Extensions

Side-by-side comparison \- CPB regime versus transmon regime in one row:

```wl
GraphicsRow[{CPBSpectrumPlot[1.0, "NLevels" -> 4], 
  CPBSpectrumPlot[50.0, "NLevels" -> 4]}]
```

## Options

### "NLevels"

Number of lowest eigenvalues to plot (default 6). Smaller for clarity:

```wl
CPBSpectrumPlot[5.0, "NLevels" -> 3]
```

---

### "NGPoints"

Number of gate-offset sample points (default 201). Coarse:

```wl
CPBSpectrumPlot[5.0, "NGPoints" -> 51]
```

And fine \, useful for resolving narrow avoided crossings:

```wl
CPBSpectrumPlot[5.0, "NGPoints" -> 401]
```

---

### "ChargeMax"

Charge-basis truncation passed to the underlying CPBHamiltonian (default 20). Smaller for speed when EJ/EC is large:

```wl
CPBSpectrumPlot[50.0, "ChargeMax" -> 10]
```

---

### Standard plot options

Any option not in the three above is forwarded to ListLinePlot \- for example, custom PlotStyle:

```wl
CPBSpectrumPlot[10.0, PlotStyle -> Thick, ImageSize -> 360]
```

## Applications

Visualize the Cooper-pair-box charge-dispersion physics: at EJ/EC = 1 the |0\[RightAngleBracket] band has OEC dispersion \, the very feature the transmon design suppresses:

```wl
CPBSpectrumPlot[1.0]
```

---

Visualize regime crossover \- one notebook cell sweeps EJ/EC and shows the dispersion shrinking by orders of magnitude:

```wl
Grid[Partition[
  Table[CPBSpectrumPlot[ej, "NLevels" -> 4, 
    ImageSize -> 220], {ej, {1.0, 5.0, 25.0, 100.0}}], 2]]
```

## Properties and Relations

The eigenvalues at any single ng match what CPBHamiltonian + Eigenvalues compute directly:

```wl
Sort[Eigenvalues[Normal[CPBHamiltonian[10.0, 0.5, 20]]]] [[ ;; 4 ]]
```
<!-- => "{-5.21, -3.51, -1.93, 1.45}" -->

---

Compared to TransmonSpectrum, CPBSpectrumPlot shows the raw eigenvalues (not E_0-shifted) and sweeps ng, whereas TransmonSpectrum returns the spectrum at a single ng:

```wl
TransmonSpectrum[10.0, 4]["Eigenvalues"]
```
<!-- => "{0., 7.34, 13.55, 18.55}" -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.
