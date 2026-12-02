---
Template: Symbol
Name: ChargeDispersion
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/ChargeDispersion
Keywords: [charge dispersion, Bloch band, transmon, charge noise, sweet spot, Cooper-pair box, Koch07, Girvin14, n_g periodicity, exponential suppression]
SeeAlso: [ChargeDispersionWKB, TransmonSpectrum, ChargeMatrixElement, TransmonSystem]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[ChargeDispersion]()[*spec*]</code> returns the ground-state charge dispersion ε_0 = E_0(n_g = 1/2) - E_0(n_g = 0) in units of E_C for the TransmonSpectrum object spec.

<code>[ChargeDispersion]()[*spec*,*m*]</code> returns the m-th band charge dispersion ε_m = E_m(n_g = 1/2) - E_m(n_g = 0) (units of E_C).

<code>[ChargeDispersion]()[*ejec*,*m*]</code> convenience shortcut: builds an intermediate TransmonSpectrum at the given E_J/E_C ratio and returns ε_m / E_C.

## Details & Options

- ChargeDispersion quantifies the sensitivity of an eigenenergy E_m to the offset charge n_g: \[CurlyEpsilon]_m = E_m(n_g = 1/2) - E_m(n_g = 0). It is the half-amplitude of the Bloch band E_m(n_g) at fixed E_J/E_C (Koch07 Eq.2.5; Girvin14 Eq.4.30).
- Method. ChargeDispersion performs two fresh charge-basis diagonalizations of the Cooper-pair box Hamiltonian H = 4 E_C (n\:0302 - n_g)2 - E_J cos(\[Phi]), one at n_g = 0 and one at n_g = 1/2, and subtracts the corresponding eigenvalues. No analytic approximation is used.
- Return value is dimensionless (in units of E_C). To convert to Hz multiply by the lab E_C in Hz. To convert to angular frequency multiply by 2\[Pi] further.
- Band index m is 0-based: m = 0 is the ground state, m = 1 the first excited state, etc. Valid range is 0 \[LessEqual] m < spec["NLevels"] (when called with a TransmonSpectrum object). For the (ejec, m) shortcut the spectrum is built fresh with the required number of levels.
- Sign convention. \[CurlyEpsilon]_m alternates sign with m: \[CurlyEpsilon]_m \[Proportional] (-1)^m in the transmon regime (Koch07 Eq.2.11). The ground band sits lowest at n_g = 1/2 (positive \[CurlyEpsilon]_0), the first excited band sits lowest at n_g = 0 (negative \[CurlyEpsilon]_1), and so on.
- Transmon regime. The charge dispersion is exponentially suppressed in \[Sqrt](E_J/E_C): a transmon with E_J/E_C = 50 has |\[CurlyEpsilon]_0| \[TildeTilde] 10^-6 E_C \, far below the thermal scale k_B T / E_C at typical dilution-fridge temperatures. The Cooper-pair box regime E_J/E_C \[LessEqual] 1 gives |\[CurlyEpsilon]_0| ~ E_C.
- Higher bands have larger |\[CurlyEpsilon]_m|. The ratio |\[CurlyEpsilon]_{m+1}/\[CurlyEpsilon]_m| grows roughly as (E_J/E_C)^{1/2}, so the dispersion of |2\[RightAngleBracket] is 1-2 orders of magnitude larger than that of |1\[RightAngleBracket]. This bounds the qubit population leakage into thermally-excited charge bands at moderate temperatures.
- Closed-form. The WKB / asymptotic estimate \[CurlyEpsilon]_m \[TildeTilde] (-1)^m (2^{4m+5}/m!) \[Sqrt](2/\[Pi]) (E_J/2E_C)^{(2m+3)/4} exp(-\[Sqrt](8 E_J/E_C)) (Koch07 Eq.2.5) is implemented by ChargeDispersionWKB. The exact ChargeDispersion and the WKB approximation agree to within a few percent on the ground band; higher bands lie outside the WKB regime.

## Basic Examples

Build a transmon spectrum at E_J/E_C = 50:

```wl
spec = TransmonSpectrum[50.0, 3]
```
<!-- => TransmonSpectrum[<|\[Ellipsis]|>] -->

---

The ground-state charge dispersion. \[CurlyEpsilon]_0 \[TildeTilde] 6 \[Times] 10^-7 E_C is the defining transmon signature \, essentially zero compared to k_B T / E_C at lab temperatures:

```wl
ChargeDispersion[spec]
```
<!-- => 5.618824516773202*^-7 -->

---

The first excited band has dispersion ~70\[Times] larger than the ground state, with opposite sign (the (-1)^m alternation):

```wl
ChargeDispersion[spec, 1]
```
<!-- => -0.00003906841611822642 -->

---

The (ejec, m) shortcut skips the spectrum-object hand-off:

```wl
ChargeDispersion[50.0, 0]
```
<!-- => 5.618824516773202*^-7 -->

## Scope

### Ground band \[CurlyEpsilon]_0

Read off |0\[RightAngleBracket]-band dispersion at the design point:

```wl
ChargeDispersion[50.0, 0]
```
<!-- => 5.618824516773202*^-7 -->

### First-excited band \[CurlyEpsilon]_1

|1\[RightAngleBracket]-band dispersion at the same point (opposite sign, larger magnitude):

```wl
ChargeDispersion[50.0, 1]
```
<!-- => -0.00003906841611822642 -->

### Second-excited band \[CurlyEpsilon]_2

|2\[RightAngleBracket]-band dispersion grows by another two orders of magnitude:

```wl
ChargeDispersion[50.0, 2]
```
<!-- => 0.0012232005369736676 -->

### Ratio between adjacent bands

|\[CurlyEpsilon]_{m+1}/\[CurlyEpsilon]_m| grows roughly as (E_J/E_C)^{1/2} \, ~80 between m=0 and m=1 at E_J/E_C = 50:

```wl
Abs[ChargeDispersion[50.0, 1]]/Abs[ChargeDispersion[50.0, 0]]
```
<!-- => 69.5312978748494 -->

## Generalizations and Extensions

### Exponential suppression with E_J/E_C

Sweep across the CPB \[Rule] transmon crossover and watch the ground dispersion fall by ten orders of magnitude:

```wl
Table[{ejec, 
  ChargeDispersion[ejec, 0]}, {ejec, {1.0, 5.0, 10.0, 20.0, 50.0, 
   100.0}}]
```
<!-- => {{1., 0.5924198998740913}, {5., 0.07674683621314893}, {10., 0.0099654222135106}, {20., 0.0004274774087811295}, {50., 5.618824516773202*^-7}, {100., 2.417692712697317*^-10}} -->

### Sign alternation \[CurlyEpsilon]_m \[Proportional] (-1)^m

At E_J/E_C = 20, signs of (\[CurlyEpsilon]_0, \[CurlyEpsilon]_1, \[CurlyEpsilon]_2):

```wl
Sign[{ChargeDispersion[20.0, 0], ChargeDispersion[20.0, 1], 
  ChargeDispersion[20.0, 2]}]
```
<!-- => {1, -1, 1} -->

## Applications

### Transmon-regime identification

A useful operational definition: "transmon" means \[CurlyEpsilon]_0 \[Times] E_C \[LessLess] k_B T / h. At 20 mK and E_C = 300 MHz, the thermal scale is \[TildeTilde] 1.4 MHz / E_C \[TildeTilde] 0.005 (dimensionless). Above E_J/E_C \[TildeTilde] 30 the charge noise is well below thermal:

```wl
Abs[ChargeDispersion[30.0, 0]]
```
<!-- => 0.000034263440639392684 -->

### Idle dephasing from charge noise

The pure-dephasing rate from 1/f charge noise scales as |d\[Omega]_q/dn_g|. The charge dispersion bounds this slope. Compare the design point E_J/E_C = 50 to a Cooper-pair box E_J/E_C = 1 \, five orders of magnitude difference in \[CurlyEpsilon]_0:

```wl
Abs[ChargeDispersion[50.0, 0]]/Abs[ChargeDispersion[1.0, 0]]
```
<!-- => 9.484530344047166*^-7 -->

## Properties and Relations

### WKB approximation comparison

The closed-form ChargeDispersionWKB shares the same exp(-\[Sqrt](8 E_J/E_C)) decay and reproduces the exact result to within a few percent on the ground band; the ratio is stable across the deep transmon regime:

```wl
ChargeDispersionWKB[50.0, 0]/ChargeDispersion[50.0, 0]
```
<!-- => 1.0471525135296784 -->

---

Compare at smaller E_J/E_C:

```wl
ChargeDispersionWKB[20.0, 0]/ChargeDispersion[20.0, 0]
```
<!-- => 1.0782958143293389 -->

### Property-dispatch consistency

spec["ChargeDispersion"] is exactly ChargeDispersion[spec, 0]:

```wl
spec["ChargeDispersion"]
```
<!-- => 5.618824516773202*^-7 -->

---

And via the shortcut ChargeDispersion[ejec, m]:

```wl
Equal[spec["ChargeDispersion"], ChargeDispersion[50.0, 0]]
```
<!-- => True -->

## Possible Issues

Out-of-range band index returns $Failed and fires ChargeDispersion::bounds:

```wl
ChargeDispersion[TransmonSpectrum[50.0, 2], 5]
```
<!-- => $Failed -->