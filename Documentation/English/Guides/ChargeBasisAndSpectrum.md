---
Template: Guide
Name: ChargeBasisAndSpectrum
Title: Charge-Basis & Spectrum Analytics
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/guide/ChargeBasisAndSpectrum
Keywords: [Cooper-pair box, charge basis, transmon, charge dispersion, anharmonicity, dispersive shift, matrix element, EJ/EC]
RelatedGuides: [TransmonLab]
Links: ["[Koch et al., Charge insensitive qubit design (arXiv:cond-mat/0703002)](https://arxiv.org/abs/cond-mat/0703002)", "[Krantz et al., A Quantum Engineer’s Guide (arXiv:1904.06560)](https://arxiv.org/abs/1904.06560)"]
---

## Abstract

Diagonalize the Cooper-pair-box Hamiltonian and extract every quantity that characterizes the transmon regime: eigenenergies, anharmonicity, charge matrix elements, charge dispersion, dispersive shift, and qubit-resonator coupling. Both exact-numerical and asymptotic-analytic forms are provided so that one can be validated against the other and the regime boundaries identified.

## Functions

### Hamiltonians & Spectra

- `CPBHamiltonian` — Cooper-pair-box Hamiltonian in the charge basis

- `TransmonSpectrum` — exact eigenenergies and eigenstates from charge-basis diagonalization

### Frequencies & Anharmonicity (Exact)

- `TransmonFrequency` — exact transition frequency $\omega _{01}$

- `TransmonAnharmonicity` — exact anharmonicity $\alpha$ = $\omega _{12}$ − $\omega _{01}$

- `ChargeMatrixElement` — dipole moment 〈i|$\hat{n}$|j〉 between transmon levels

- `ChargeDispersion` — level sensitivity $\varepsilon _{m}$ to the gate offset charge $n_{g}$

- `TransmonCoupling` — qubit–resonator vacuum Rabi coupling g from the exact dipole matrix element

- `DispersiveShiftExact` — exact dispersive shift $\chi$ from multi-level second-order perturbation theory

### Asymptotic Approximations

- `TransmonFrequencyApprox` — perturbative $\omega _{01}$ $\approx$ √(8 $E_{J}$ $E_{C}$) − $E_{C}$

- `TransmonAnharmonicityApprox` — perturbative anharmonicity $\alpha$ $\approx$ −$E_{C}$

- `ChargeMatrixElementApprox` — perturbative |〈j+1|$\hat{n}$|j〉| $\approx$ √((j+1)/2)$\cdot$($E_{J}$/8$E_{C}$)$^{1/4}$

- `ChargeDispersionWKB` — WKB-asymptotic charge dispersion (exponentially small in √(8$E_{J}$/$E_{C}$))

### Visualizations

- `CPBSpectrumPlot` — energy levels vs gate offset charge $n_{g}$

- `TransmonRegimePlot` — exact vs perturbative crossover quantities as a function of $E_{J}$/$E_{C}$

<!-- #| style: GuideTutorial -->
[TransmonLab Overview]()

<!-- #| style: GuideTutorial -->
[From Cooper-Pair Box to Transmon]()