---
Template: Symbol
Name: BlochVector
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/BlochVector
Keywords: [Bloch sphere, Bloch vector, density matrix, state vector, Pauli decomposition, qubit, mixed state, pure state]
SeeAlso: [BlochSpherePlot, IQBlochSpherePlot, IQBlochVectorAround, QuantumTrajectory, IQAnalysis]
RelatedGuides: [TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

## Usage

<code>[BlochVector]()[{*α*,*β*}]</code> returns the Bloch vector {x, y, z} for the qubit state vector <code>{*α*,*β*}</code>.

<code>[BlochVector]()[*ρ*]</code> returns the Bloch vector for the 2×2 density matrix $\rho $.

## Details & Options

- The Bloch vector $\vec{r}$ is computed as $r_{j}=Tr[\rho \, \sigma_{j}]$ for j = 1, 2, 3, where $\sigma_{j}$ are the Pauli matrices and $\rho $ is the qubit density matrix.
- When called on a state vector <code>{*α*,*β*}</code>, [BlochVector]() evaluates the closed-form expression $\{2\, Re[\beta \, \overline{\alpha }],2\, Im[\beta \, \overline{\alpha }],|\alpha |^{2}-|\beta |^{2}\}$ without building the outer-product density matrix.
- The state vector input is not checked for normalization; the caller is responsible for ensuring |α|^2 + |β|^2 = 1. A non-normalized input returns a vector with |r| ≠ 1.
- For a pure state, |r| = 1 (the Bloch vector lies on the surface). For a mixed state, |r| < 1 (the vector lies strictly inside the Bloch ball). |r| > 1 indicates the input is not a valid density matrix.
- The two call signatures are consistent: BlochVector[ψ] equals BlochVector[ψψ†] for any pure state ψ.
- Symbolic inputs are accepted; the result simplifies with [FullSimplify]() under reality assumptions. The standard parameterization $\psi =\{cos(\frac{\theta }{2}),e^{i\, \varphi }\, sin(\frac{\theta }{2})\}$ maps to <code>{cos(*φ*) sin(*θ*),sin(*φ*) sin(*θ*),cos(*θ*)}</code>.

## Basic Examples

The Bloch vector of |0〉 points to the north pole:

```wl
BlochVector
[
{1, 0}
]
```
<!-- => {0, 0, 1} -->

---

The state |1〉 points to the south pole:

```wl
BlochVector
[
{0, 1}
]
```
<!-- => {0, 0, -1} -->

---

The equator state |+〉 = (|0〉 + |1〉)/√2 points along +x:

```wl
BlochVector
[
{1, 1}/Sqrt[2]
]
```
<!-- => {1, 0, 0} -->

---

The maximally mixed state lies at the center of the Bloch ball:

```wl
BlochVector
[
{{1/2, 0}, {0, 1/2}}
]
```
<!-- => {0, 0, 0} -->

## Scope

### State vector input

The six cardinal qubit states sit on the Cartesian axes:

```wl
{
 BlochVector[{1, 0}], BlochVector[{0, 1}], BlochVector[{1, 1}/Sqrt[2]], 
 BlochVector[{1, -1}/Sqrt[2]], BlochVector[{1, I}/Sqrt[2]], 
 BlochVector[{1, -I}/Sqrt[2]]
 }
```
<!-- => {{0, 0, 1}, {0, 0, -1}, {1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}} -->

---

Generic single-qubit parameterization ψ = {cos(θ/2), e^(Iφ) sin(θ/2)} reproduces the textbook unit-sphere map after FullSimplify:

```wl
FullSimplify
[
BlochVector[{Cos[\[Theta]/2], 
  Exp[I \[CurlyPhi]] Sin[\[Theta]/
     2]}], {\[Theta], \[CurlyPhi]} \[Element] Reals
]
```
<!-- => {Cos[\[CurlyPhi]] Sin[\[Theta]], Sin[\[Theta]] Sin[\[CurlyPhi]], Cos[\[Theta]]} -->

### Density matrix input

A pure projector |0〉〈0|:

```wl
BlochVector
[
{{1, 0}, {0, 0}}
]
```
<!-- => {0, 0, 1} -->

---

A 75/25 mixture of |0〉 and |1〉 sits at z = 1/2 with no transverse coherence:

```wl
BlochVector
[
{{3/4, 0}, {0, 1/4}}
]
```
<!-- => {0, 0, 1/2} -->

---

A general single-qubit ρ with off-diagonal coherence:

```wl
BlochVector
[
{{0.7, 0.1 - 0.2 I}, {0.1 + 0.2 I, 0.3}}
]
```
<!-- => {0.2`, 0.4`, 0.4`} -->

## Generalizations and Extensions

Apply BlochVector to a list of state vectors via Map to plot a trajectory:

```wl
BlochVector
 
/@
  
 Table[{Cos[t/2], Sin[t/2]}, {t, 0, Pi, Pi/4}]
```
<!-- => {{0, 0, 1}, {1/Sqrt[2], 0, 1/Sqrt[2]}, {1, 0, 0}, {1/Sqrt[2], 0, -(1/Sqrt[2])}, {0, 0, -1}} -->

---

The same trajectory of an Ry rotation expressed via density matrices and visualized on the Bloch sphere:

```wl
BlochSpherePlot
[
BlochVector /@ Table[{Cos[t/2], Sin[t/2]}, {t, 0, Pi, Pi/8}]
]
```
<!-- => \!\(\* TagBox["Graphics3D", "SummaryHead"]\) [ \[Ellipsis] ] -->

## Applications

Verify that an amplitude-damping channel applied to |1〉〈1| moves the Bloch vector from the south pole toward the north pole and shrinks |r|:

```wl
With
[
{\[Gamma] = 0.3, \[Rho]1 = {{0., 0.}, {0., 1.}}, 
 e0 = {{1, 0}, {0, Sqrt[0.7]}}, 
 e1 = {{0, Sqrt[0.3]}, {0, 0}}}, BlochVector[
 e0 . \[Rho]1 . ConjugateTranspose[e0] + 
  e1 . \[Rho]1 . ConjugateTranspose[e1]]
]
```
<!-- => {0, 0, -0.4`} -->

---

A pure-dephasing channel preserves z and shrinks the transverse plane:

```wl
With
[
{p = 0.4, \[Rho]Plus = {{0.5, 0.5}, {0.5, 0.5}}, 
 e0 = Sqrt[0.6] IdentityMatrix[2], 
 e1 = Sqrt[0.4] PauliMatrix[3]}, BlochVector[
 e0 . \[Rho]Plus . ConjugateTranspose[e0] + 
  e1 . \[Rho]Plus . ConjugateTranspose[e1]]
]
```
<!-- => {0.19999999999999996`, 0, 0} -->

## Properties and Relations

The Bloch vector returns the Pauli decomposition: ρ is reconstructed from r as (I + r.σ)/2.

```wl
With
[
{\[Rho] = {{0.7, 0.1 - 0.2 I}, {0.1 + 0.2 I, 0.3}}}, Max[
 Abs[Flatten[(IdentityMatrix[2] + 
       Sum[BlochVector[\[Rho]][[k]] PauliMatrix[k], {k, 3}])/
     2 - \[Rho]]]]
]
```
<!-- => 5.551115123125783`*^-17 -->

---

State-vector and density-matrix paths agree (BlochVector[ψ] = BlochVector[|ψ〉〈ψ|]):

```wl
With
[
{\[Psi] = {Cos[Pi/6], Sin[Pi/6] Exp[I Pi/4]}}, 
BlochVector[\[Psi]] == 
 BlochVector[Outer[Times, \[Psi], Conjugate[\[Psi]]]]
]
```
<!-- => True -->

---

Norm: |r| = 1 for any normalized pure state.

```wl
With
[
{\[Psi] = {Cos[Pi/7], Sin[Pi/7] Exp[I 1.3]}}, Chop[
 Norm[BlochVector[\[Psi]]] - 1]
]
```
<!-- => 0 -->

## Possible Issues

Inputs that are neither a 2-element state vector nor a 2×2 density matrix trigger BlochVector::badinput and return $Failed:

```wl
BlochVector[42]
```
<!-- => $Failed -->

---

A 3-element vector falls into the same trap; the kernel expects exactly two amplitudes for the state-vector form:

```wl
BlochVector[{1, 2, 3}]
```
<!-- => $Failed -->

---

Unnormalized state vectors produce vectors with |r| ≠ 1. The function does not normalize for you:

```wl
BlochVector
[
{1, 1}
]
```
<!-- => {2, 0, 0} -->

---

The two-element state-vector and 2×2 density-matrix forms are dispatched purely by shape. A 2×2 matrix is interpreted as a density matrix; pass the state-vector form explicitly to disambiguate.

```wl
BlochVector
[
{{1, 0}, {0, 0}}
]
```
<!-- => {0, 0, 1} -->

---

Non-physical 2×2 inputs (negative eigenvalues) still evaluate, but the returned vector lies outside the Bloch ball (|r| > 1):

```wl
Chop
[
Norm[BlochVector[{{1.5, 0}, {0, -0.5}}]]
]
```
<!-- => 2.` -->

## Neat Examples

A great-circle trajectory swept by an Rx pulse from |0〉 to |1〉 and back, plotted on the Bloch sphere:

```wl
BlochSpherePlot
[
Table[BlochVector[{Cos[t/2], -I Sin[t/2]}], {t, 0, 2 Pi, Pi/12}]
]
```
<!-- => \!\(\* TagBox["Graphics3D", "SummaryHead"]\) [ \[Ellipsis] ] -->
