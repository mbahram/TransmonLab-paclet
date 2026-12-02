---
Template: TechNote
Name: CPBToTransmon
Title: From Cooper-Pair Box to Transmon
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/CPBToTransmon
Keywords: [Cooper-pair box, charge basis, transmon, charge dispersion, anharmonicity, dispersive shift, WKB, Mathieu, EJ/EC, charge matrix element]
RelatedGuides: [ChargeBasisAndSpectrum, TransmonLab]
RelatedTutorials: [TransmonLabOverview]
---

A tour of the charge-basis spectrum: how one Cooper-pair-box Hamiltonian becomes a charge-noise-sensitive qubit at small $E_J/E_C$ and a charge-insensitive transmon at large $E_J/E_C$. Every claim is computed exactly with TransmonLab and checked against the standard asymptotic formulas, so the crossover, and the point where the perturbative formulas stop being trustworthy, can be seen directly.

## Introduction

A single Josephson junction shunted by a capacitor has the Hamiltonian

$$\hat{H} = 4 E_C (\hat{n} - n_g)^2 - E_J \cos\hat{\varphi},$$

where $\hat{n}$ counts Cooper pairs on the island, $\hat{\varphi}$ is the superconducting phase, $n_g$ is the gate-induced offset charge, $E_C = e^2/(2 C_\Sigma)$ is the charging energy, and $E_J$ is the Josephson energy. The dimensionless ratio $E_J/E_C$ is the single design knob that sets the regime; the offset charge $n_g$ is the parameter the transmon is engineered to ignore.

Two limits are easy to state. At $E_J/E_C \sim 0.1$ the Cooper-pair number is nearly a good quantum number, the eigenstates are sharp charge states, and the energies depend strongly on $n_g$: the charge-qubit regime, tunable but exquisitely sensitive to $1/f$ charge noise. At $E_J/E_C \gg 1$ the Josephson term dominates, phase fluctuations are small, and the eigenstates resemble a slightly anharmonic oscillator: the transmon regime, with level spacing set by $\sqrt{8 E_J E_C}$, anharmonicity near $-E_C$, and $n_g$-dependence exponentially suppressed. TransmonLab provides both the exact charge-basis diagonalization and the asymptotic expressions, so the crossover can be visualized and quantified.

A note on units: eigenenergies from [TransmonSpectrum]() are in units of $E_C$, with the ground state shifted to zero, and level indices are 0-based. Where SI values are needed (coupling and dispersive shift in Hz), $E_C$ is passed as an explicit option in Hz.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## The CPB Hamiltonian in the Charge Basis

In the charge basis $\{|n\rangle\}$ the operator $\hat{n}$ is diagonal and $\cos\hat{\varphi} = \tfrac{1}{2}\sum_n (|n\rangle\langle n{+}1| + |n{+}1\rangle\langle n|)$ is tridiagonal. Truncating to $|n| \le n_\text{max}$ gives a real symmetric $(2 n_\text{max}+1) \times (2 n_\text{max}+1)$ matrix that TransmonLab assembles as a SparseArray. Build it at $E_J/E_C = 1$ with $n_\text{max} = 10$ and confirm its size:

```wl
Dimensions[CPBHamiltonian[1.0, 0, 10]]
```

The diagonal entries are $4(m - n_g)^2$ and the off-diagonals are $-E_J/(2 E_C)$. At $n_g = 1/2$ the states $|0\rangle$ and $|1\rangle$ would be degenerate without the Josephson term; the off-diagonal lifts that degeneracy. Inspect the central block:

```wl
ham12 = CPBHamiltonian[1.0, 1/2, 10];
Normal[ham12[[10 ;; 12, 10 ;; 12]]]
```

The two equal diagonal entries and the off-diagonal coupling between them are the avoided crossing that defines the charge qubit. As $E_J/E_C$ grows the off-diagonal grows while the diagonal stays fixed, so hybridization spreads across many charge states and the eigenstates become broad superpositions.

A full diagonalization, with energies shifted so $E_0 = 0$ and charge matrix elements precomputed, lives inside the [TransmonSpectrum]() object:

```wl
spec = TransmonSpectrum[1.0, 4]
```

At $E_J/E_C = 1$ this spectrum looks nothing like a harmonic oscillator: the level spacings differ at order one, far from the evenly spaced ladder the perturbative formulas assume. The next sections track how that changes as $E_J/E_C$ climbs.

## The Charge Dispersion Problem

The charge dispersion of level $m$ is the peak-to-peak swing of its energy as the gate charge sweeps one period,

$$\varepsilon_m \equiv E_m(n_g = 1/2) - E_m(n_g = 0).$$

A non-zero $\varepsilon_m$ means low-frequency charge noise modulates the transition frequency and dephases the qubit. Suppressing $\varepsilon_m$ is the entire point of the transmon design. Compute the ground-state dispersion at three values of $E_J/E_C$:

```wl
{ChargeDispersion[1.0], ChargeDispersion[10.0], ChargeDispersion[50.0]}
```

The three numbers span the whole story. Near $E_J/E_C = 1$ the dispersion is of order $E_C$ itself, enormous. By $E_J/E_C = 10$ it is a percent of $E_C$; by $E_J/E_C = 50$ it has fallen through several more orders of magnitude. A fifty-fold change in one dimensionless ratio buys roughly six orders of magnitude in charge-noise sensitivity: this is what "exponentially suppressed" means in practice.

See the full $n_g$-dependence in the deep charge regime:

```wl
CPBSpectrumPlot[1.0, "NLevels" -> 4, ImageSize -> 300]
```

The four lowest levels bow strongly across one period of $n_g$; that curvature, the avoided crossings between charge states, is the charge dispersion. Now the transmon regime:

```wl
CPBSpectrumPlot[50.0, "NLevels" -> 4, ImageSize -> 300]
```

On the same axes the levels are flat to the eye. The $n_g$-dependence is still there, but exponentially small.

## The Transmon Limit

A WKB treatment of the Mathieu equation gives the asymptotic charge dispersion

$$\frac{\varepsilon_m}{E_C} \simeq (-1)^m\, \frac{2^{4m+5}}{m!}\, \sqrt{\frac{2}{\pi}}\, \left(\frac{E_J}{2 E_C}\right)^{(2m+3)/4} e^{-\sqrt{8 E_J/E_C}}.$$

The exponential factor $e^{-\sqrt{8 E_J/E_C}}$ is the heart of charge-noise immunity: it is what pushes charge-induced dephasing below every other channel in a real device. Compare the WKB prediction to the exact diagonalization across four points:

```wl
Module[{ejs = {10., 20., 50., 100.}, exact, wkb},
   exact = ChargeDispersion /@ ejs;
   wkb = ChargeDispersionWKB[#, 0] & /@ ejs;
   TableForm[Transpose[{ejs, exact, wkb, exact/wkb}],
     TableHeadings -> {None, {"EJ/EC", "exact eps0/EC", "WKB", "ratio"}}]]
```

The exact-to-WKB ratio stays close to unity across the whole range and drifts toward one as $E_J/E_C$ grows: the leading WKB form captures the exponential and the polynomial prefactor up to a small correction. For chip design that is more than enough, given how many orders of magnitude $\varepsilon_0$ itself moves across operating points. Past roughly $E_J/E_C = 200$ the exact dispersion sinks below machine precision and the numerical ratio loses meaning, while the WKB formula stays reliable: when $\varepsilon_0$ is needed at extreme $E_J/E_C$, trust the analytic form, not a number near the noise floor.

## Frequency, Anharmonicity, Matrix Elements

Charge dispersion is only one of the transmon's asymptotic formulas; the qubit frequency, anharmonicity, and charge matrix elements each have their own. To leading order in $E_C/E_J$ the transmon is a weakly anharmonic oscillator,

$$\omega_{01} \simeq \sqrt{8 E_J E_C} - E_C, \qquad \alpha = \omega_{12} - \omega_{01} \simeq -E_C,$$

with charge matrix elements $|\langle j{+}1|\hat{n}|j\rangle| \simeq \sqrt{(j+1)/2}\,(E_J/8 E_C)^{1/4}$. These are the formulas on every transmon poster, and also the ones that quietly fail outside the deep transmon regime. At $E_J/E_C = 50$, a typical operating point, the frequency agrees well:

```wl
spec50 = TransmonSpectrum[50.0, 4];
{TransmonFrequency[spec50], TransmonFrequencyApprox[50.0]}
```

The exact and perturbative $\omega_{01}/E_C$ agree at the percent level, because the leading $\sqrt{8 E_J E_C}$ term is large and dominates. The anharmonicity tells a different story:

```wl
{TransmonAnharmonicity[spec50], TransmonAnharmonicityApprox[]}
```

The exact anharmonicity is noticeably more negative than $-E_C$, by more than ten percent even at this comfortable operating point. That gap is the leading higher-order correction, and it bites in practice: a designer who sizes $E_C$ from a target anharmonicity using $\alpha = -E_C$ ends up with a stronger anharmonicity than intended. Now the matrix element:

```wl
{ChargeMatrixElement[spec50, 0, 1], ChargeMatrixElementApprox[50.0, 0]}
```

The exact $|\langle 0|\hat{n}|1\rangle|$ sits a few percent below the perturbative value. Since the qubit-resonator coupling $g$ is proportional to this matrix element, that few-percent gap is a few-percent error in $g$.

The approximations fail at different rates. The anharmonicity formula, pinned at $-E_C$, diverges from the exact value the fastest: below $E_J/E_C \sim 20$ the exact magnitude runs well past $-E_C$, and by $E_J/E_C \sim 10$ it is more than double. The frequency formula holds to a few percent down to $E_J/E_C \sim 10$; the matrix element is reliable above $E_J/E_C \sim 30$. Different observables carry different validity ranges, and the only safe move when a design margin is tight is to compute the exact value.

## The Dispersive Shift

The vacuum-Rabi coupling to a readout resonator is set by the same dipole matrix element,

$$g = \frac{C_g}{C_\Sigma} \sqrt{\frac{\omega_r\, \omega_{01}}{2}}\, |\langle 0|\hat{n}|1\rangle|,$$

which [TransmonCoupling]() computes in Hz from a spectrum plus the chip options $C_g/C_\Sigma$, $\omega_r$, and $E_C$. With $g$ in hand, the dispersive shift is given to leading order by the Koch form

$$\chi_\text{Koch} = \frac{g^2 \alpha}{\Delta(\Delta + \alpha)}, \qquad \Delta \equiv \omega_{01} - \omega_r,$$

which keeps only the $|0\rangle \leftrightarrow |1\rangle$ and $|1\rangle \leftrightarrow |2\rangle$ transitions. The exact shift sums over all transitions and is what [DispersiveShiftExact]() computes from the full spectrum and matrix elements:

$$\chi = \frac{g^2}{\omega_{01} - \omega_r} + \frac{1}{2}\sum_{j \ge 2}\left[\frac{g_{0j}^2}{\omega_{0j} - \omega_r} - \frac{g_{1j}^2}{\omega_{1j} - \omega_r}\right],$$

with $g_{ij} = g\, |\langle i|\hat{n}|j\rangle| / |\langle 0|\hat{n}|1\rangle|$ and $\omega_{ij} = E_j - E_i$. Compare the two at a representative operating point, keeping six levels so the higher transitions are captured:

```wl
spec6 = TransmonSpectrum[50.0, 6]
```

```wl
g = 100.*^6;
wr = 7.*^9;
ec = 0.25*^9;
chiExact = DispersiveShiftExact[spec6, g, wr, ec]
```

```wl
omega01 = TransmonFrequency[spec6] * ec
```

```wl
alphaHz = TransmonAnharmonicity[spec6] * ec
```

```wl
delta = omega01 - wr
```

```wl
chiKoch = g^2 * alphaHz / (delta * (delta + alphaHz))
```

```wl
{"Exact (Hz)" -> chiExact, "Koch (Hz)" -> chiKoch, "ratio" -> chiExact/chiKoch} // Column
```

The two agree in sign and order of magnitude, but the exact shift is substantially larger, about half again as big, because the higher transitions that Koch's two-level reduction discards all push the same way. Whether that matters depends on the task: for sizing a readout pulse it is the difference between a fast and a marginal measurement; for interpreting a fitted $\chi$ against a measured spectrum, only the exact form closes the loop. As a sanity check, take the harmonic limit $\alpha \to 0$: a harmonic oscillator produces no state-dependent shift, so the dispersive shift must vanish. Both the exact sum and the Koch form do vanish there; the naive single-transition estimate $g^2/\Delta$ does not, which is why it cannot be trusted once the anharmonicity is small.

## The Crossover Visualized

Plotting exact and perturbative quantities against $E_J/E_C$ makes the crossover concrete. [TransmonRegimePlot]() supports three quantities. The transition frequency:

```wl
TransmonRegimePlot["Quantity" -> "Frequency", "EJECRange" -> {5, 100}, ImageSize -> 320]
```

The two curves are essentially indistinguishable above $E_J/E_C \sim 20$, both rising as $\sqrt{E_J/E_C}$. The anharmonicity:

```wl
TransmonRegimePlot["Quantity" -> "Anharmonicity", "EJECRange" -> {5, 100}, ImageSize -> 320]
```

Here the perturbative line sits flat at $-E_C$ while the exact curve approaches it only slowly from below, and at low $E_J/E_C$ its magnitude climbs steeply. Anharmonicity is the one observable for which the constant-$E_C$ approximation is wrong almost everywhere in the plotted range. The $0 \to 1$ charge matrix element:

```wl
TransmonRegimePlot["Quantity" -> "MatrixElement", "EJECRange" -> {5, 100}, ImageSize -> 320]
```

The perturbative curve sits slightly above the exact value throughout, the gap narrowing as $E_J/E_C$ grows, so the perturbative form systematically overestimates the coupling by a few percent in the usual operating range.

Where is the transmon transition? The standard criterion is $E_J/E_C \ge 50$: above it the charge dispersion is below the dephasing scale of state-of-the-art chips and the perturbative frequency and matrix-element formulas are accurate at the percent level. Below $E_J/E_C \sim 20$ neither the formulas nor the "charge-insensitive" label hold, and the device is a hybrid charge/transmon qubit. The band $20 \le E_J/E_C \le 50$ is a transition zone where only the exact diagonalization closes the gap.

## From Charge Basis to TransmonSystem

TransmonSpectrum does the charge-basis diagonalization directly, but most work starts one level up, at [TransmonSystem](). Given $E_J$ and $E_C$ in Hz it runs that same diagonalization internally and carries the derived qubit frequency, anharmonicity, dispersive shift, critical photon number, and Purcell rate:

```wl
sys = TransmonSystem["EJ" -> 12.*^9, "EC" -> 0.25*^9, "Coupling" -> 100.*^6,
   "ResonatorFrequency" -> 7.*^9, "T1" -> 50.*^-6, "T2" -> 60.*^-6]
```

Its qubit frequency and anharmonicity come from the exact diagonalization, not the perturbative formulas, so a chip with $E_C = 250$ MHz reports an anharmonicity about fifteen percent stronger than the naive $-E_C$:

```wl
{sys["QubitFrequency"], sys["Anharmonicity"]}
```

These feed straight into the time-domain solver, carrying the exact anharmonicity correction and the higher-level dispersive-shift terms into every simulated observable. For back-of-envelope work the perturbative functions ([TransmonFrequencyApprox](), [TransmonAnharmonicityApprox](), [ChargeMatrixElementApprox](), [ChargeDispersionWKB]()) stay available, and TransmonRegimePlot shows where they can be trusted; for real design, let TransmonSpectrum do the diagonalization. Either way, the same Hamiltonian diagonalized at the top of this note is the one that drives every TransmonLab simulation.

## References

[1] Koch, J., et al. "Charge-insensitive qubit design derived from the Cooper pair box." Physical Review A 76, 042319 (2007). arXiv:cond-mat/0703002.

[2] Krantz, P., et al. "A quantum engineer's guide to superconducting qubits." Applied Physics Reviews 6, 021318 (2019). arXiv:1904.06560.

[3] Bishop, L. S. "Circuit quantum electrodynamics." PhD thesis, Yale University, 2010. arXiv:1007.3520.

[4] Girvin, S. M. "Circuit QED: Superconducting qubits coupled to microwave photons." In Quantum Machines (Les Houches Session XCVI), 113-256. Oxford University Press, 2014.
