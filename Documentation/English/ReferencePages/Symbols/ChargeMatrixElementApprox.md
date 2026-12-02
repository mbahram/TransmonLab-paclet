---
Template: Symbol
Name: ChargeMatrixElementApprox
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/ChargeMatrixElementApprox
Keywords: [charge matrix element, dipole moment, harmonic approximation, perturbation theory, transmon, Cooper-pair box, Koch07, Bishop10, asymptotic expansion, Rabi rate]
SeeAlso: [ChargeMatrixElement, TransmonSpectrum, ChargeDispersion, ChargeDispersionWKB, TransmonSystem]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[ChargeMatrixElementApprox]()[*ejec*]</code> returns the large-E_J asymptotic value |〈0|n̂|1〉| ≈ (1/√2)(ejec/8)^{1/4}.

<code>[ChargeMatrixElementApprox]()[*ejec*,*j*]</code> returns |〈j|n̂|j+1〉| ≈ √((j+1)/2)(ejec/8)^{1/4}, the harmonic-ladder approximation for the jj+1 charge matrix element.

## Details & Options

- ChargeMatrixElementApprox[ejec, j] evaluates the closed-form perturbative expression |\[LeftAngleBracket]j|n\:0302|j+1\[RightAngleBracket]| \[TildeTilde] \[Sqrt]((j+1)/2) (E_J/8E_C)^{1/4} (Bishop10 Eq.2.41; Koch07 Eq.2.11). It is the harmonic-oscillator limit of the exact charge matrix element computed by ChargeMatrixElement.
- The argument ejec is the ratio E_J/E_C (dimensionless), and j is the lower level of the j\[Rule]j+1 transition (0-based, so j=0 returns the 0\[Rule]1 element). Default: j = 0.
- The approximation derives from quantizing the cosine potential to leading order in phase fluctuations: cos(\[Phi]) \[TildeTilde] 1 - \[Phi]2/2, which turns the Cooper-pair box into a harmonic oscillator with effective mass set by E_C and frequency \[Omega]_p = \[Sqrt](8 E_J E_C). The charge operator n\:0302 then plays the role of the conjugate momentum, with matrix elements of an oscillator ladder operator.
- The result has scaling |\[LeftAngleBracket]j|n\:0302|j+1\[RightAngleBracket]| \[Proportional] (E_J/E_C)^{1/4}: in the transmon regime the charge dipole moment grows weakly with E_J/E_C, recovering the harmonic ladder \[Sqrt](j+1) on a fixed prefactor.
- Accuracy. The approximation is exact in the limit E_J/E_C \[Rule] \[Infinity]. For E_J/E_C = 50 it agrees with the exact ChargeMatrixElement to within ~3%. For E_J/E_C = 10 the agreement degrades to ~7%, and for E_J/E_C < 20 the difference can exceed 10%. Below E_J/E_C \[TildeTilde] 5 the harmonic-ladder picture breaks down entirely; use ChargeMatrixElement (exact diagonalization) instead.
- ChargeMatrixElementApprox does NOT depend on n_g. It captures only the leading-order asymptote where charge dispersion vanishes; any n_g modulation of the dipole moment requires the exact result.

## Basic Examples

Evaluate the large-E_J asymptote for the 0\[Rule]1 charge matrix element at E_J/E_C = 50. The default j = 0:

```wl
ChargeMatrixElementApprox[50.0]
```
<!-- => 1.118033988749895 -->

---

The 1\[Rule]2 transition matrix element, scaling as \[Sqrt]2 relative to 0\[Rule]1 (harmonic ladder):

```wl
ChargeMatrixElementApprox[50.0, 1]
```
<!-- => 1.5811388300841898 -->

---

The 2\[Rule]3 transition, scaling as \[Sqrt]3:

```wl
ChargeMatrixElementApprox[50.0, 2]
```
<!-- => 1.9364916731037083 -->

---

Compare against the exact ChargeMatrixElement \, at E_J/E_C = 50 the asymptote captures 97% of the exact value:

```wl
Abs[ChargeMatrixElement[TransmonSpectrum[50.0, 3], 0, 1]]/
 ChargeMatrixElementApprox[50.0, 0]
```
<!-- => 0.9729586183219872 -->

## Scope

### Scaling with E_J/E_C

The leading factor (E_J/8E_C)^{1/4} captures the slow growth of the charge dipole with the Josephson energy:

```wl
Table[{ejec, 
  ChargeMatrixElementApprox[ejec, 0]}, {ejec, {1.0, 5.0, 10.0, 20.0, 
   50.0, 100.0}}]
```
<!-- => {{1., 0.4204482076268573}, {5., 0.6287167148414677}, {10., 0.7476743906106103}, {20., 0.8891397050194615}, {50., 1.118033988749895}, {100., 1.3295739742362471}} -->

### Ladder scaling \[Sqrt](j+1)

The ratios of successive transition elements at fixed E_J/E_C reproduce the harmonic-oscillator ladder up to the (E_J/8E_C)^{1/4} prefactor that drops out:

```wl
Table[{j, 
  ChargeMatrixElementApprox[50.0, j]/
   ChargeMatrixElementApprox[50.0, 0]}, {j, 0, 3}]
```
<!-- => {{0, 1.}, {1, 1.4142135623730951}, {2, 1.7320508075688772}, {3, 2.}} -->

### Agreement with the exact result

The fractional disagreement (exact/asymptote) crosses below 5% only above E_J/E_C \[TildeTilde] 30:

```wl
Table[{ejec, 
  Abs[ChargeMatrixElement[TransmonSpectrum[ejec, 3], 0, 1]]/
   ChargeMatrixElementApprox[ejec, 0]}, {ejec, {5.0, 10.0, 20.0, 30.0, 
   50.0, 100.0}}]
```
<!-- => {{5., 0.8544993713714322}, {10., 0.9271365048407821}, {20., 0.9545559666495753}, {30., 0.9640965656254189}, {50., 0.9729586183219872}, {100., 0.9813576190131177}} -->

## Generalizations and Extensions

### Comparison with exact matrix elements

Build the comparison row-by-row at E_J/E_C = 100, where the agreement is best:

```wl
Table[{j, ChargeMatrixElementApprox[100.0, j], 
  Abs[ChargeMatrixElement[TransmonSpectrum[100.0, 6], j, j + 1]]}, {j, 
  0, 4}]
```
<!-- => {{0, 1.3295739742362471, 1.3047875496582917}, {1, 1.8803015465431967, 1.8074256222767024}, {2, 2.302889675798453, 2.162412048453153}, {3, 2.6591479484724942, 2.4302644178832327}, {4, 2.973017787506803, 2.6306026083245295}} -->

### Rabi-rate scaling

For a charge-coupled drive at amplitude \[CapitalOmega], the resonant Rabi rate \[CapitalOmega]_R = 2 \[CapitalOmega] |\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]| inherits the (E_J/E_C)^{1/4} scaling of this matrix element. Doubling E_J/E_C boosts \[CapitalOmega]_R by 2^{1/4} \[TildeTilde] 1.19:

```wl
ChargeMatrixElementApprox[100.0, 0]/ChargeMatrixElementApprox[50.0, 0]
```
<!-- => 1.189207115002721 -->

## Applications

### Fast estimate for vacuum Rabi coupling g

In the dispersive regime g \[TildeTilde] (C_g/C_\[CapitalSigma]) \[Sqrt](\[Omega]_r \[Omega]_q/2) |\[LeftAngleBracket]0|n\:0302|1\[RightAngleBracket]| (Bishop10 Eq.2.47). ChargeMatrixElementApprox supplies a closed-form estimate without diagonalization \, useful for parameter sweeps over E_J/E_C:

```wl
ChargeMatrixElementApprox[60.0]
```
<!-- => 1.170173659660358 -->

### Coupling chip-design sweeps

During parametric design, sweep across E_J/E_C with the analytic formula to fix the chip parameters; only validate the final point with the exact ChargeMatrixElement. The asymptote is monotonic in E_J/E_C:

```wl
Table[{ejec, ChargeMatrixElementApprox[ejec, 0]}, {ejec, 20, 100, 20}]
```
<!-- => {{20, 0.8891397050194615}, {40, 1.057371263440564}, {60, 1.170173659660358}, {80, 1.2574334296829355}, {100, 1.3295739742362471}} -->

## Properties and Relations

### Ratio of exact to perturbative

The ratio approaches 1 from below in the deep transmon limit and falls steeply below E_J/E_C \[TildeTilde] 10:

```wl
Abs[ChargeMatrixElement[TransmonSpectrum[50.0, 3], 0, 1]]/
 ChargeMatrixElementApprox[50.0, 0]
```
<!-- => 0.9729586183219872 -->

---

The same ratio at E_J/E_C = 5 \, now the asymptote overestimates by 15%:

```wl
Abs[ChargeMatrixElement[TransmonSpectrum[5.0, 3], 0, 1]]/
 ChargeMatrixElementApprox[5.0, 0]
```
<!-- => 0.8544993713714322 -->

### n_g independence

ChargeMatrixElementApprox is independent of n_g \, it has no charge-dispersion modulation by construction. Any n_g-dependence in the matrix element is below the asymptotic order and requires ChargeMatrixElement (exact diagonalization).

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.