---
Template: Symbol
Name: CPBHamiltonian
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/CPBHamiltonian
Keywords: [Cooper pair box, Hamiltonian, charge basis, transmon, SparseArray, tridiagonal, Josephson, tunneling, EJ/EC, circuit QED, Koch, Bishop, matrix]
SeeAlso: [TransmonSystem, TransmonSpectrum, CPBHamiltonian, CPBSpectrumPlot, TransmonRegimePlot, ChargeMatrixElement, TransmonFrequency, TransmonAnharmonicity, ChargeDispersion, TransmonCoupling, DispersiveShiftExact, TransmonFrequencyApprox, TransmonAnharmonicityApprox, ChargeMatrixElementApprox, ChargeDispersionWKB]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[CPBHamiltonian]()[*ejec*]</code> builds the Cooper-pair-box Hamiltonian matrix at EJ/EC = ejec, with default ng = 0 and default charge-basis truncation nmax = 20.

<code>[CPBHamiltonian]()[*ejec*,*ng*]</code> uses gate offset ng for the diagonal m \[Minus] ng squared term.

<code>[CPBHamiltonian]()[*ejec*,*ng*,*nmax*]</code> truncates the charge basis to {\[Minus]nmax, ..., +nmax}, producing a (2 nmax+1) x (2 nmax+1) tridiagonal sparse matrix.

## Details & Options

- All matrix elements are in units of the charging energy EC. The diagonal entries are 4(m \[Minus] ng)^2 for m = \[Minus]nmax \[Ellipsis] +nmax. The two off-diagonal bands are constant and equal to \[Minus](EJ/EC)/2 \, this is the Josephson coupling \[Minus](EJ/2)(|m\[RightAngleBracket]\[LeftAngleBracket]m+1| + |m+1\[RightAngleBracket]\[LeftAngleBracket]m|).
- The result is a SparseArray with banded structure (3 bands), so memory and diagonalization cost both scale linearly with the matrix dimension.
- The matrix is real symmetric (Hermitian) for any real ng and EJ/EC, so its eigenvalues are real and eigenvectors can be chosen real. At ng = 0 the Hamiltonian additionally commutes with the parity operator P: |m\[RightAngleBracket] \[Rule] |\[Minus]m\[RightAngleBracket]; eigenvectors alternate even/odd in m.
- CPBHamiltonian is the matrix that TransmonSpectrum diagonalizes \, use TransmonSpectrum unless you need the raw matrix for a custom analysis.
- CPBHamiltonian has no named options. The truncation (nmax) and bias (ng) are positional arguments.

## Basic Examples

Build the CPB Hamiltonian at EJ/EC = 1.0 with defaults \- a 41 x 41 SparseArray:

```wl
CPBHamiltonian[1.0]
```
<!-- => "SparseArray[<41 x 41>, Real]" -->

---

The matrix is sparse with three bands. Convert to a dense matrix to inspect the banded structure (smaller truncation for readability):

```wl
Normal[CPBHamiltonian[10.0, 0, 3]]
```
<!-- => "{{36., -5., 0, 0, 0, 0, 0}, {-5., 16., -5., 0, 0, 0, 0}, {0, -5., 4., \ -5., 0, 0, 0}, {0, 0, -5., 0, -5., 0, 0}, {0, 0, 0, -5., 4., -5., 0}, \ {0, 0, 0, 0, -5., 16., -5.}, {0, 0, 0, 0, 0, -5., 36.}}" -->

---

At nonzero ng = 0.5 the diagonal is shifted \, the m = 0 entry becomes 4(0 \[Minus] 0.5)^2 = 1:

```wl
Diagonal[Normal[CPBHamiltonian[50.0, 0.5, 10]]] [[ 11 ]]
```
<!-- => "1." -->

---

Diagonalize the matrix directly to recover the same eigenvalues TransmonSpectrum reports (shifted so the ground-state energy is zero):

```wl
Sort[Eigenvalues[Normal[CPBHamiltonian[50.0, 0, 20]]]] [[ ;; 4 ]] - 
 First[Sort[Eigenvalues[Normal[CPBHamiltonian[50.0, 0, 20]]]]]
```
<!-- => "{0., 18.94, 36.73, 53.24}" -->

## Scope

### With charge-basis truncation

nmax controls the matrix size. For high EJ/EC the default 20 is plenty; in the charge-qubit regime more bases may matter, but the eigenvalues converge fast:

```wl
Dimensions[CPBHamiltonian[50.0, 0, 10]]
```
<!-- => "{21, 21}" -->

Increase the truncation:

```wl
Dimensions[CPBHamiltonian[50.0, 0, 40]]
```
<!-- => "{81, 81}" -->

---

### With charge offset ng

ng shifts the diagonal m \[Minus] ng squared term:

```wl
Diagonal[Normal[CPBHamiltonian[10.0, 0.25, 3]]]
```
<!-- => "{42.25, 21.25, 6.25, 0.25, 0.25 + 4., 0.25 + 16., 0.25 + 36.}" -->

---

### Off-diagonal scales with EJ/EC

The constant off-diagonal entry is \[Minus](EJ/EC)/2:

```wl
Normal[CPBHamiltonian[50.0, 0, 3]] [[ 1, 2 ]]
```
<!-- => "-25." -->

## Generalizations and Extensions

Flux tuning of a symmetric SQUID transmon changes the effective EJ \, sweep the diagonal off-diagonal value to model an external flux \[Phi]:

```wl
fluxBias = 0.25; ejEffective = 50.0*Abs[Cos[Pi*fluxBias]]; 
Normal[CPBHamiltonian[ejEffective, 0, 3]] [[ 1, 2 ]]
```
<!-- => "-17.677669529663685" -->

## Applications

Compute the eigensystem with Eigensystem directly. Use Normal because Eigensystem on SparseArray returns a different shape than on a dense matrix for very small systems:

```wl
{ev, evec} = Eigensystem[Normal[CPBHamiltonian[20.0, 0, 15]]]; 
Sort[ev] [[ ;; 4 ]]
```
<!-- => "{-22.27, -12.81, -4.74, 1.81}" -->

---

Demonstrate the CPB regime physics directly from the matrix \- at EJ/EC = 1 the off-diagonal is comparable to the diagonal, giving strong charge-state mixing:

```wl
Normal[CPBHamiltonian[1.0, 0, 2]]
```
<!-- => "{{16., -0.5, 0, 0, 0}, {-0.5, 4., -0.5, 0, 0}, {0, -0.5, 0, -0.5, 0}, \ {0, 0, -0.5, 4., -0.5}, {0, 0, 0, -0.5, 16.}}" -->

## Properties and Relations

The eigenvalues of CPBHamiltonian (shifted so E_0 = 0) reproduce TransmonSpectrum["Eigenvalues"] exactly:

```wl
rawEvals = Sort[Eigenvalues[Normal[CPBHamiltonian[50.0, 0, 20]]]]; 
shifted = rawEvals [[ ;; 4 ]] - rawEvals [[ 1 ]]; shifted == 
 TransmonSpectrum[50.0, 4]["Eigenvalues"]
```
<!-- => "True" -->

---

CPBHamiltonian returns a SparseArray; convert to dense with Normal:

```wl
Head[CPBHamiltonian[1.0]]
```
<!-- => "SparseArray" -->

## Possible Issues

This symbol does not define any error messages; see the "Details" section for usage caveats.
