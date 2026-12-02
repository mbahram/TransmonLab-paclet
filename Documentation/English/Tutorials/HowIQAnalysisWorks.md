---
Template: TechNote
Name: HowIQAnalysisWorks
Title: How IQAnalysis Works
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/tutorial/HowIQAnalysisWorks
Keywords: [IQ analysis, dispersive readout, state tomography, blob fitting, EM, MLE, Bayesian posterior, Bloch vector, density matrix, soft decoding]
RelatedGuides: [ReadoutAndStateAnalysis, TransmonLab]
RelatedTutorials: [DispersiveReadoutInPractice, QuantumTrajectoriesGuide]
---

IQAnalysis is the measurement-inversion engine of TransmonLab. It takes raw single-shot IQ data from dispersive readout and reconstructs the qubit state: blobs and SNR, assignment errors, hard or soft classification, populations, linear inversion to the Bloch vector, MLE for a guaranteed-physical density matrix, derived quantities (purity, entropy, fidelity), Bayesian credible regions, and self-consistency diagnostics. This tutorial walks the full pipeline, generating each input with IQSyntheticData so every claim is reproducible. Throughout, we use RandomSeed so the numbers are deterministic.

```wl
Needs["WolframQuantumComputation`TransmonLab`"]
```

## 1. What IQAnalysis is

Where TransmonPhysics predicts what IQ data to expect, IQAnalysis inverts that map. A transmon couples dispersively to a readout resonator, and a probe tone acquires a qubit-state-dependent phase shift $\phi_k = \arctan(2\chi_k/\kappa)$, where $\chi_k$ is the dispersive shift for state $|k\rangle$ and $\kappa$ is the cavity linewidth. After heterodyne demodulation each single shot is a point $(I, Q)$, and shots from $|0\rangle$ and $|1\rangle$ form two Gaussian clusters (blobs) whose separation encodes the readout SNR and whose populations encode the qubit state.

The reconstruction pipeline has eleven layers, each building on the previous:

<!-- #| style: DefinitionBox -->
|   |   |   |
|---|---|---|
| Layer | Name | What It Computes |
| 1 | Blob Fitting | Two-component 2D Gaussian mixture (EM) per basis |
| 1.5 | Cross-Calibration | Rescue degenerate EM fits using a reference basis |
| 2 | Readout Characterization | Optimal axis, SNR, Mahalanobis distance |
| 3 | Assignment Errors | Confusion matrix M from blob overlap or calibration data |
| 4 | Classification | Hard (threshold) or soft (Gaussian posterior) labeling |
| 5 | Populations | Raw and corrected populations per basis |
| 6 | Linear Inversion | Bloch vector and density matrix from corrected Paulis |
| 7 | MLE Tomography | Maximum-likelihood positive-semidefinite density matrix |
| 8 | Derived Quantities | Purity, von Neumann entropy, Bloch angles, fidelity |
| 9 | Error Analysis | Shot noise, Bayesian posterior over the Bloch ball |
| 10 | Self-Consistency | Blob drift, physicality, EM convergence |
| 11 | Target Fidelity | Optional fidelity to a specified target state |

## 2. Generating test data with IQSyntheticData

IQSyntheticData is the forward counterpart of the analysis pipeline: it runs the full measurement chain (state preparation, T1 decay during readout, measurement-induced excitation, blob geometry) that IQAnalysis inverts, producing per-basis IQ shots plus calibration data, all with a recorded ground truth.

Generate single-shot IQ data for a qubit with Bloch vector (0.1, 0.85, $-0.2$). This state lies mostly along $+\hat{y}$ on the Bloch sphere with a modest excited-state bias ($\langle \, \sigma_{z}\, \rangle =-0.2$ means 60% excited, 40% ground):

```wl
synth = IQSyntheticData[{0.1, 0.85, -0.2}, "RandomSeed" -> 42]
```

Inspect the ground truth: input Bloch vector, IQ-plane centroids of the two blobs (cavity pointer states for ground and excited qubit), and the signal-to-noise ratio:

```wl
synth["GroundTruth", "BlochVector"]
```

```wl
synth["GroundTruth", "Centroids"]
```

```wl
synth["GroundTruth", "SNR"]
```

Access the raw shots: measurement data organized per basis (X, Y, Z) and calibration data from known-state preparations:

```wl
synth["MeasurementData"]
```

```wl
synth["CalibrationData"]
```

```wl
synth["Bases"]
```

Visualize the Z-basis IQ plane. The two clusters are the cavity pointer states; their separation determines how well we can distinguish $|0\rangle $ from $|1\rangle $:

```wl
SmoothDensityHistogram[
   Transpose[{
       synth["MeasurementData"][All, ExtendedKey["z", "i"]],
       synth["MeasurementData"][All, ExtendedKey["z", "q"]]
     }],
   FrameLabel -> {"I quadrature", "Q quadrature"},
   AspectRatio -> 1,
   PlotLabel -> "Z basis: 2000 single shots"
 ]
```

The full property reference is available programmatically:

```wl
synth["PropertyGuide"]
```

### 2.1. IQSyntheticData options

All options use string keys. The defaults shipped by the kernel are:

<!-- #| style: DefinitionBox -->
|   |   |   |
|---|---|---|
| Option | Default | What it controls |
| NShots | 2000 | Shots per basis |
| NCalibrationShots | 1000 | Shots in each calibration class (ground / excited) |
| Bases | {"x","y","z"} | Subset of measurement bases to simulate |
| IncludeCalibration | True | Generate calibration shots from |0〉 and |1〉 |
| RandomSeed | None | BlockRandom seed for reproducibility |
| BlobSeparation | 1.0 | Distance between blob centroids (a.u.) |
| SNR | 4.0 | Signal-to-noise ratio (sets blob width) |
| ReadoutAngle | 0.0 | Rotation of the IQ plane (radians) |
| ExcitedBroadening | 1.2 | |1〉 blob width relative to |0〉 |
| CovarianceShape | "Circular" | "Circular" or {"Elliptical", aspectRatio} |
| ResetError | 0.0 | Fraction of shots that start in |1〉 |
| GateDepolarization | 0.015 | Depolarizing channel before measurement |
| IdleDephasing | 0.0 | Transverse-component decay (T2*) |
| T1DecayProbability | 0.03 | Probability of |1〉 decaying during readout |
| T1DecayModel | "WeightedCentroid" | "WeightedCentroid" or "BinaryFlip" |
| MeasurementInducedExcitation | 0.0 | Probability of MIE during readout |

A customised generation: higher SNR (6.0 vs default 4.0), more shots (5000), stronger T1 decay (5%), and a rotated IQ plane (0.3 rad):

```wl
synthCustom = IQSyntheticData[
    {0., 0., 1.},
    "SNR" -> 6.0,
    "NShots" -> 5000,
    "T1DecayProbability" -> 0.05,
    "ReadoutAngle" -> 0.3,
    "RandomSeed" -> 123
  ]
```

A density matrix may be passed in place of a Bloch vector. This state is mixed, its purity $\text{Tr}(\rho^2)$ below one, and it also carries off-diagonal coherences (0.1 - 0.2 i):

```wl
rho = {{0.7, 0.1 - 0.2 I}, {0.1 + 0.2 I, 0.3}};
synthFromRho = IQSyntheticData[rho, "RandomSeed" -> 99]
```

### 2.2. Four ways to pass IQSyntheticData to IQAnalysis

IQSyntheticData objects feed IQAnalysis directly. When calibration data is present, the analysis uses it automatically and switches to the Calibration sign convention. The four equivalent forms are:

Pass the synthetic data object; IQAnalysis detects calibration and uses it:

```wl
IQAnalysis[synth]
```

Pass measurement and calibration separately with explicit options:

```wl
IQAnalysis[
   synth["MeasurementData"],
   "CalibrationData" -> synth["CalibrationData"],
   "SignConvention" -> "Calibration"
 ]
```

Force the Majority sign convention (the IQAnalysis default), which labels the more-populated blob as ground:

```wl
IQAnalysis[synth, "SignConvention" -> "Majority"]
```

Use the property-shortcut on the synthetic-data object:

```wl
synth["RunIQAnalysis"]
```

### IQAnalysis options

IQAnalysis accepts four string-valued options:

<!-- #| style: DefinitionBox -->
|   |   |   |   |
|---|---|---|---|
| Option | Default | Allowed values | Purpose |
| SignConvention | "Majority" | "Majority", "Higher", "Calibration" | How to identify which blob is |0〉 vs |1〉 |
| CalibrationData | None | None or assoc of ground/excited shots | Empirical calibration; needed for "Calibration" sign and empirical M |
| DecodingMethod | "Hard" | "Hard", "Soft" | Hard threshold vs Bayesian-soft per-shot posterior |
| TargetState | None | None, state vector, or density matrix | Optional target for fidelity reporting |

## 3. Blob fitting (Layer 1)

After heterodyne detection each single-shot measurement adds vacuum noise to the cavity pointer state, producing Gaussian blobs centred at $(I_{0},Q_{0})$ and $(I_{1},Q_{1})$ with covariances $\Sigma_{0}$ and $\Sigma_{1}$. A vectorised two-component 2D Gaussian mixture EM recovers centroids, covariances, and mixing weights. Initialisation is k-means++ style; convergence is log-likelihood change below $10^{-8}$ or 200 iterations.

Cross-calibration (Layer 1.5): when the qubit state is near an eigenstate of the measurement basis (e.g. $|+\rangle $ measured in X), nearly all shots fall in one blob and a free EM fit collapses. IQAnalysis detects this and re-fits using the reference-basis centroids.

Generate Z-only data for $|+\rangle $, the Bloch vector (1, 0, 0), giving a 50/50 Z-population split that is ideal for blob fitting:

```wl
synthBlob = 
 IQSyntheticData[{1., 0., 0.}, "Bases" -> {"z"}, "RandomSeed" -> 42]
```

With a single basis, IQAnalysis runs blob fitting and readout characterisation but cannot do full tomography:

```wl
resultBlob = IQAnalysis[synthBlob]
```

A human-readable summary:

```wl
resultBlob["Summary"]
```

Extract the EM fit: centroids (pointer locations), covariances (noise shape), and weights (relative populations):

```wl
AssociationMap[
 resultBlob[#]["z"] &, {"BlobCentroids", "BlobCovariances", 
  "BlobWeights"}]
```

Visualise the fitted centroids in the IQ plane:

```wl
resultBlob["IQPlot"]
```

Blob separation divided by the rms blob width $\sqrt{(\sigma_0^2 + \sigma_1^2)/2}$ is the SNR. SNR above 3 means the readout reliably distinguishes the two states in a single shot. Layer-by-layer diagnostics:

```wl
resultBlob["Diagnostics"]
```

## 4. Readout characterisation and assignment errors (Layers 2-3)

Given the blob fit, the readout is characterised by projecting onto the optimal discrimination axis (the line joining the two centroids). The SNR along that axis is

$$\text{SNR} = \frac{|\mu_1 - \mu_0|}{\sqrt{(\sigma_0^2 + \sigma_1^2)/2}}.$$

The assignment errors $\varepsilon_0 = P(\hat{1}|0)$ and $\varepsilon_1 = P(\hat{0}|1)$ build the confusion matrix $M$. In self-calibration mode (default), these come from Gaussian-tail integrals over the fitted blobs. With calibration data they come from counting actual misclassifications in known-state shots, which is more honest because it captures T1 decay and gate errors the Gaussian model misses.

Generate data with realistic imperfections: 3% T1 decay during readout, 1.5% gate depolarisation, and a rotated IQ plane:

```wl
synth = IQSyntheticData[{0.1, 0.85, -0.2}, "ReadoutAngle" -> 0.3, 
  "RandomSeed" -> 42]
```

```wl
result = IQAnalysis[synth]
```

Per-basis diagnostics. With empirical calibration, the assignment fidelities come out lower than self-calibration reports:

```wl
result["Diagnostics"]
```

The same call with explicit option passing:

```wl
IQAnalysis[
   synth["MeasurementData"],
   "CalibrationData" -> synth["CalibrationData"],
   "SignConvention" -> "Calibration"
 ]
```

## 5. Sign convention: blob identity resolution

The EM algorithm labels the two components arbitrarily as 0 and 1. To recover physical Pauli expectations we must decide which blob corresponds to $|0\rangle $ and which to $|1\rangle $. Three conventions are supported:

<!-- #| style: DefinitionBox -->
|   |   |   |
|---|---|---|
| Convention | Rule | Best when |
| "Majority" | Larger-weight blob is labelled |0〉 | No calibration available and excited-state population is < 0.5 |
| "Higher" | Higher-I blob is labelled |0〉 | Default IQ phase (ReadoutAngle near 0) |
| "Calibration" | Use the known-state shots in CalibrationData | Always preferred when calibration data exists |

Calibration is the most robust because it makes no geometric assumption. Generate data and compare the three conventions:

```wl
synth = IQSyntheticData[{0.1, 0.85, -0.2}, "ReadoutAngle" -> 0.3, 
  "RandomSeed" -> 42]
```

```wl
resultMaj = 
  IQAnalysis[synth["MeasurementData"], "SignConvention" -> "Majority"];
resultHi  = 
  IQAnalysis[synth["MeasurementData"], "SignConvention" -> "Higher"];
resultCal = IQAnalysis[
     synth["MeasurementData"],
     "SignConvention" -> "Calibration",
     "CalibrationData" -> synth["CalibrationData"]
   ];
```

Reconstructed Bloch vectors against the ground truth (0.1, 0.85, $-0.2$):

```wl
{resultMaj["BlochVector"], resultHi["BlochVector"], 
 resultCal["BlochVector"]}
```

With a rotated IQ plane the Majority and Higher conventions can systematically flip blob labels and produce wrong Bloch-vector signs. The Calibration convention is immune to this. Whenever calibration shots are available, use Calibration.

IQAnalysis falls back to Majority with a warning when Calibration is requested without calibration data:

```wl
resultFallback = 
  IQAnalysis[synth["MeasurementData"], 
   "SignConvention" -> "Calibration"];
{resultFallback["CalibrationSource"], resultFallback["SignConvention"]}
```

## 6. Classification: hard vs soft decoding (Layer 4)

Hard decoding (the default): each shot is projected onto the optimal axis and compared to a threshold. Deterministic binary classification.

Soft decoding: instead of a sharp boundary, compute the per-shot Bayesian posterior probability that shot $i$ came from blob $k$:

$$\gamma_{i,k} = \frac{w_k\, N(x_i \mid \mu_k, \Sigma_k)}{\sum_j w_j\, N(x_i \mid \mu_j, \Sigma_j)}.$$

The soft counts are continuous and preserve the full IQ information.

Compare hard and soft decoding on the same data:

```wl
resultHard = 
  IQAnalysis[synth["MeasurementData"], "DecodingMethod" -> "Hard"];
resultSoft = 
  IQAnalysis[synth["MeasurementData"], "DecodingMethod" -> "Soft"];
```

```wl
TableForm[
   {{resultHard["SigmaZ"], resultSoft["SigmaZ"]},
     {resultHard["Purity"], resultSoft["Purity"]}},
   TableHeadings -> {{"SigmaZ", "Purity"}, {"Hard", "Soft"}}
 ]
```

Now drop the SNR to 1.5, where blob overlap is large and the two methods diverge:

```wl
synthLowSNR = 
  IQSyntheticData[{1., 0., 0.}, "SNR" -> 1.5, "NShots" -> 5000, 
   "RandomSeed" -> 42];
hardLow = 
  IQAnalysis[synthLowSNR["MeasurementData"], 
   "DecodingMethod" -> "Hard"];
softLow = 
  IQAnalysis[synthLowSNR["MeasurementData"], 
   "DecodingMethod" -> "Soft"];
```

```wl
{hardLow["SigmaX"], softLow["SigmaX"]}
```

```wl
{hardLow["Purity"], softLow["Purity"]}
```

At SNR = 1.5 the two blobs overlap heavily. Hard thresholding discards information from shots near the boundary; soft decoding uses the full posterior, yielding $\langle \, \sigma_{x}\, \rangle $ closer to the true value 1 and a more accurate purity. At high SNR (> 4) the two methods converge.

## 7. Populations and linear inversion (Layers 5-6)

For each basis $b$ the raw populations are corrected via the inverse confusion matrix $M^{-1}$. The corrected Pauli expectation is $\langle \, \sigma_{b}\, \rangle =P_{0}^{corr}-P_{1}^{corr}$. Given all three components, the Bloch vector is $\vec{R}=(\langle \, \sigma_{x}\, \rangle ,\langle \, \sigma_{y}\, \rangle ,\langle \, \sigma_{z}\, \rangle )$ and the density matrix is

$\rho =\frac{1}{2}(I+\vec{R}\cdot \vec{\sigma })$

Linear inversion is fast but can give an unphysical state ($\, \vec{R}\, >1$) when shot noise pushes the estimate outside the unit ball. MLE (next section) handles that case.

Perform full three-basis tomography on a pure state at $\theta =\pi /3$, $\phi =\pi /5$:

```wl
synthArb = IQSyntheticData[
    {Sin[Pi/3] Cos[Pi/5], Sin[Pi/3] Sin[Pi/5], Cos[Pi/3]},
    "RandomSeed" -> 42
  ]
```

```wl
resultArb = IQAnalysis[synthArb]
```

Bloch vector, its magnitude (1 for a pure state), the linear-inversion density matrix, and the physicality flag:

```wl
AssociationMap[
   resultArb[#] &,
   {"BlochVector", "BlochVectorMagnitude", "DensityMatrixLinear", 
  "PhysicalityFlag"}
 ]
```

The Bloch sphere with the reconstructed state:

```wl
IQBlochSpherePlot[resultArb]
```

## 8. Maximum-likelihood estimation (Layer 7)

Linear inversion can return a density matrix with negative eigenvalues. MLE constrains $\rho $ to be Hermitian, positive semidefinite, and trace-one using a Cholesky parametrisation

$$\rho = \frac{T^\dagger T}{\text{Tr}(T^\dagger T)},$$

where $T$ is lower-triangular (four real parameters for a qubit). The POVM-based multinomial log-likelihood is maximized by BFGS.

Inspect the MLE outputs and convergence diagnostics:

```wl
AssociationMap[
   resultArb[#] &,
   {"DensityMatrixMLE", "MLEConverged", "MLENegLogLikelihood"}
 ]
```

Compare the eigenvalues of linear inversion and MLE. Linear inversion can show a small negative eigenvalue; MLE guarantees both are non-negative:

```wl
Eigenvalues[resultArb["DensityMatrixLinear"]]
```

```wl
Eigenvalues[resultArb["DensityMatrixMLE"]]
```

For near-pure states with enough statistics both methods agree. MLE's advantage shows up when shot noise pushes the linear result outside the physical state space, since MLE always returns a valid $\rho \, ≽\, 0$, which is the safer choice for downstream calculations like fidelity and entropy.

## 9. Derived quantities (Layer 8)

From the MLE density matrix come the purity $\gamma = \text{Tr}(\rho^2) \in [\tfrac{1}{2}, 1]$, the von Neumann entropy $S = -\text{Tr}(\rho \log_2 \rho)$, the Bloch angles $\theta = \arccos(R_z/|\vec{R}|)$ and $\phi = \operatorname{arctan2}(R_y, R_x)$, and optionally the state fidelity to a target.

Provide a target state to obtain a fidelity readout:

```wl
targetPsi = {Cos[Pi/6], Exp[I Pi/5] Sin[Pi/6]};
resultTgt = IQAnalysis[synthArb, "TargetState" -> targetPsi]
```

The diagnostics table summarises every layer in one view:

```wl
resultTgt["Diagnostics"]
```

## 10. Error analysis and Bayesian posterior (Layer 9)

Shot-noise uncertainty on a Pauli expectation from finite sampling is

$$\Delta\langle\sigma_b\rangle = \sqrt{\frac{1 - \langle\sigma_b\rangle^2}{N_b}}.$$

For a maximally uncertain expectation and a few thousand shots this is at the percent level: readout tomography is a counting experiment, and its error bars shrink only as $1/\sqrt{N}$. The Bayesian posterior $P(\vec{R} \mid \text{data})$ is built by sampling independent per-basis Beta posteriors and rejecting samples outside the Bloch ball, which gives credible regions and error bars that respect $|\vec{R}| \le 1$.

The Bloch vector with Bayesian uncertainties (posterior mean ± posterior s.d.):

```wl
IQBlochVectorAround[resultArb]
```

The 95% credible-ellipsoid centre and semi-axes:

```wl
cred = resultArb["BlochCredibleRegion"];
{cred["Center"], cred["SemiAxes95"]}
```

The full Bayesian visualisation: 3D posterior cloud on the sphere, per-component marginals, radial distribution, purity distribution:

```wl
resultArb["BlochDistributionPlot"]
```

The Bloch sphere with the reconstructed state plus uncertainty:

```wl
IQBlochSpherePlot[resultArb, PlotLegends -> Automatic]
```

## 11. Self-consistency checks (Layer 10)

IQAnalysis runs three automatic consistency checks. Blob-separation drift: if separation varies by more than 20% across bases, a blobdrift warning flags possible calibration instability. Physicality: if $\, \vec{R}\, >1.01$, a nonphysical warning recommends MLE. EM convergence: if EM did not converge for any basis, an emnoconverge warning is emitted.

Retrieve warnings and diagnostics:

```wl
resultArb["Warnings"]
```

```wl
resultArb["Diagnostics"]
```

## 12. Worked examples

Each example uses IQSyntheticData to generate data and ends with a visualisation that extracts the key physical result.

### 12.1. Ground-state characterisation

Verify that a qubit initialises to $|0\rangle $. The Bloch vector should point to the north pole (0, 0, 1):

```wl
synthGnd = IQSyntheticData[{0., 0., 1.}, "RandomSeed" -> 42];
iqGnd = IQAnalysis[synthGnd]
```

```wl
iqGnd["Diagnostics"]
```

```wl
iqGnd["BlochDistributionPlot"]
```

### 12.2. Superposition with Bayesian uncertainty

Prepare $|+\rangle =(|0\rangle +|1\rangle )/\sqrt{2}$ and quantify reconstruction uncertainty:

```wl
synthPlus = IQSyntheticData[{1., 0., 0.}, "RandomSeed" -> 101];
iqPlus = IQAnalysis[synthPlus]
```

```wl
IQBlochVectorAround[iqPlus]
```

```wl
iqPlus["BlochDistributionPlot"]
```

### 12.3. Mixed-state identification

Distinguish a mixed state from a pure one. The Bloch vector $(0, 0, 0.6)$ has $|\vec{R}| = 0.6$, so through $|\vec{R}|^2 = 2\gamma - 1$ its purity sits clearly below one:

```wl
synthMixed = IQSyntheticData[{0., 0., 0.6}, "RandomSeed" -> 303];
iqMixed = IQAnalysis[synthMixed]
```

```wl
iqMixed["Summary"]
```

Compare eigenvalues of linear inversion vs MLE:

```wl
Eigenvalues[iqMixed["DensityMatrixLinear"]]
```

```wl
Eigenvalues[iqMixed["DensityMatrixMLE"]]
```

```wl
iqMixed["BlochDistributionPlot"]
```

### 12.4. Soft decoding at low SNR

When blob overlap is large, soft decoding extracts more information than hard thresholding. Test with SNR = 1.5:

```wl
synthLow = 
  IQSyntheticData[{1., 0., 0.}, "SNR" -> 1.5, "NShots" -> 5000, 
   "RandomSeed" -> 42];
hard = IQAnalysis[synthLow["MeasurementData"], 
   "DecodingMethod" -> "Hard"];
soft = IQAnalysis[synthLow["MeasurementData"], 
   "DecodingMethod" -> "Soft"];
```

```wl
{hard["SNR"], soft["SNR"]}
```

```wl
{hard["SigmaX"], soft["SigmaX"]}
```

```wl
{hard["Purity"], soft["Purity"]}
```

At SNR 1.5, soft decoding recovers a $\langle \, \sigma_{x}\, \rangle $ closer to the true value 1 than hard decoding. The gain comes from the blob overlap at low SNR: soft decoding uses the shots near the boundary that hard thresholding discards, so it helps most when the clouds overlap and fades once they separate cleanly at high SNR.

## 13. Quick reference

### Measurement bases

Three single-qubit measurements together determine the density matrix:

<!-- #| style: DefinitionBox -->
|   |   |   |
|---|---|---|
| Basis | Measures | Pre-readout rotation |
| Z (computational) | {|0〉, |1〉} | None (direct readout) |
| X | {|+〉, |-〉} | -π/2 pulse about Y |
| Y | {|+i〉, |-i〉} | +π/2 pulse about X |

### State-quality rules of thumb

<!-- #| style: DefinitionBox -->
|   |   |   |   |
|---|---|---|---|
| Quantity | Pure | Mixed | Comment |
| Purity γ | ≈ 1 | < 1, floor 1/2 | γ = Tr(ρ^2) |
| Bloch radius |R| | ≈ 1 | < 1 | |R|^2 = 2γ − 1 |
| Entropy S | ≈ 0 | > 0, max 1 bit | S = -Tr(ρ log_2 ρ) |
| Assignment fidelity | > 0.95 | n/a | Per-basis; lower means readout error |

### Property reference

The full property guide is available programmatically on every IQAnalysis result:

```wl
resultArb["PropertyGuide"]
```