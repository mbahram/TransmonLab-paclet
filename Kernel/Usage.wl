(* ::Package:: *)

Package["WolframQuantumComputation`TransmonLab`"]


(* ::Section:: *)
(*System & sequence primitives*)


TransmonSystem::usage = "\!\(\*RowBox[{\"TransmonSystem\", \"[\", RowBox[{\"\\\"QubitFrequency\\\"\", \"\[Rule]\", StyleBox[\"freq\", \"TI\"], \",\", \"\\\"ResonatorFrequency\\\"\", \"\[Rule]\", StyleBox[\"freq\", \"TI\"], \",\", \"\\\"Anharmonicity\\\"\", \"\[Rule]\", StyleBox[\"alpha\", \"TI\"], \",\", \"\\\"Coupling\\\"\", \"\[Rule]\", StyleBox[\"g\", \"TI\"], \",\", \"\\\"CavityLinewidth\\\"\", \"\[Rule]\", StyleBox[\"kappa\", \"TI\"], \",\", \"\\\"T1\\\"\", \"\[Rule]\", StyleBox[\"t1\", \"TI\"], \",\", \"\\\"T2\\\"\", \"\[Rule]\", StyleBox[\"t2\", \"TI\"], \",\", \"\\\"OmegaMax\\\"\", \"\[Rule]\", StyleBox[\"omega\", \"TI\"], \",\", \"\\\"EpsilonMax\\\"\", \"\[Rule]\", StyleBox[\"eps\", \"TI\"], \",\", \"\\\"NMax\\\"\", \"\[Rule]\", StyleBox[\"n\", \"TI\"], \",\", \"\\\"DriveElement\\\"\", \"\[Rule]\", StyleBox[\"name\", \"TI\"], \",\", \"\\\"ReadoutElement\\\"\", \"\[Rule]\", StyleBox[\"name\", \"TI\"]}], \"]\"}]\) All keys are optional.
TransmonSystem[] creates a system with all default parameters.";

Pulse::usage =
"Pulse[shape, duration, options] defines a named-shape pulse (Gaussian, DRAG, FlatTop, Cosine, Square).
Pulse[name, shape, duration, options] defines a named-shape pulse with a custom name.
Pulse[function, duration, options] defines a pulse from a pure function envelope.
Pulse[name, function, duration, options] defines a named pulse from a pure function.
Pulse[amplitude, duration] defines a constant-amplitude pulse.
Pulse[samples] defines a pulse from a numeric sample list.
Pulse[name, samples] defines a named pulse from a numeric sample list.
Pulse[interpolatingFunction] defines a pulse from an InterpolatingFunction.
Pulse[{expr, {var, tMin, tMax}}] defines a pulse from a symbolic expression.";

PulseSequence::usage = "PulseSequence[op1, op2, ...] defines an ordered sequence of pulse operations.";

Sweep::usage = "Sweep[key, values, options] defines a parameter sweep over amplitude, duration, wait, frequency, or custom.";

BuildTimeline::usage =
"BuildTimeline[sys, seq] converts a PulseSequence into a Timeline for physics simulation.
BuildTimeline[sys, seq, sweep] builds a Timeline with a parameter sweep.
BuildTimeline[sys, seq, {sweep1, sweep2}] builds a Timeline with a multi-dimensional sweep.";

Timeline::usage = "Timeline[data] represents compiled timeline data from BuildTimeline.";


(* ::Section:: *)
(*Operation heads*)


Drive::usage =
"Drive[pulse, element] plays a pulse on an element in a PulseSequence.
Drive[pulse, element, duration] plays a pulse with a duration override (ns).";

Delay::usage =
"Delay[dt] inserts a global time delay (ns) in a PulseSequence.
Delay[dt, element] inserts an element-specific delay (ns).";

Sync::usage = "Sync[elem1, elem2, ...] aligns element clocks in a PulseSequence.";

Readout::usage =
"Readout[element] records a measurement with default duration.
Readout[element, duration] records a measurement window (ns).
Readout[pulse, element] records a measurement with an explicit readout pulse.
Readout[pulse, element, duration] records with explicit pulse and duration override.";

SetFrequency::usage = "SetFrequency[element, freq] updates IF frequency mid-sequence.";

FrameRotation::usage = "FrameRotation[element, angle] applies a phase rotation on an element.";

Amplitude::usage = "Amplitude[a] creates a pulse amplitude scaler, producing a ScaledPulse.";

ScaledPulse::usage = "ScaledPulse[pulse, amplitude] is an amplitude-scaled pulse.";


(* ::Section:: *)
(*Physics: dynamics, dispersive readout, trajectories*)


TransmonPhysics::usage =
"TransmonPhysics[sys, seq, options] runs quantum dynamics on a pulse sequence (single shot).
TransmonPhysics[sys, seq, sweep, options] runs quantum dynamics with a parameter sweep.
TransmonPhysics[sys, seq, {sweep1, sweep2}, options] runs with a multi-dimensional sweep.
TransmonPhysics[spec, options] runs from a named Association with keys System, Sequence, Sweep.
TransmonPhysics[timeline, options] runs from a pre-built Timeline object.
TransmonPhysics[timeline, sys, options] runs from a Timeline with TransmonSystem parameters.";

TransmonPhysicsFit::usage =
"TransmonPhysicsFit[hw, tl, options] fits physics parameters to hardware I/Q data using a pre-built Timeline.
TransmonPhysicsFit[hw, sys, seq, options] builds a Timeline from TransmonSystem + PulseSequence and fits.
TransmonPhysicsFit[hw, sys, seq, sweep, options] builds a swept Timeline and fits across sweep points.
hw is an Association: <|\"I\" -> {...}, \"Q\" -> {...}, \"SweepValues\" -> {...}|>.
Options:
  \"FitParameters\" \[Rule] {\"OmegaMax\", \"T1\", ...}  Parameters to optimize
  \"Model\" \[Rule] \"QubitOnly\" | \"Dispersive\" | \"JaynesCummings\" | \"Duffing\"
  \"InitialGuess\" \[Rule] <|...|>                        Starting values (physical units)
  \"FixedParameters\" \[Rule] <|...|>                     Parameters held constant
  \"Method\" \[Rule] \"NelderMead\"                        NMinimize method
  \"Tolerance\" \[Rule] 10^-6, \"MaxIterations\" \[Rule] 200
Returns TransmonPhysicsFit[<data>] with BestFit, FittedResult, RMSError,
Residuals, Converged, Iterations, Model, FitParameters, FixedParameters,
HardwareData, Timeline, ExecutionTime properties.";

DispersiveReadout::usage =
"DispersiveReadout[sys, pulse, options] solves the semiclassical dispersive readout ODEs.
DispersiveReadout[sys, scaledPulse, options] solves with an amplitude-scaled readout pulse.";

QuantumTrajectory::usage =
"QuantumTrajectory[sys, dr, options] simulates quantum trajectories of the qubit state
conditioned on a homodyne measurement, using spherical Bloch coordinates to preserve
density-matrix positivity. Takes a TransmonSystem and DispersiveReadout result.";

IQTrajectory::usage =
"IQTrajectory[sys, dr, options] generates physics-based single-shot IQ measurement data
by combining QuantumTrajectory (qubit SDE) with DispersiveReadout (cavity ring-up).
Uses a shared Wiener process to ensure exact noise correlations between qubit dynamics
and the homodyne measurement record (Gambetta07 Eq. 4.5, 4.8, 4.11).
Options: \"NShots\", \"NSteps\", \"Seed\", \"MeasurementEfficiency\", \"LOPhase\",
\"RabiFrequency\", \"Bases\" (e.g. {\"x\",\"y\",\"z\"}), \"InitialStates\".
Properties: \"MeasurementData\" (IQAnalysis-ready), \"RunIQAnalysis\", \"ScatterPlot\",
\"BasisResults\" (includes QuantumTrajectory objects).";


(* ::Section:: *)
(*Noise model*)


NoisePSD::usage =
"NoisePSD[type, params...] creates a noise power spectral density.
Types: \"1/f\", \"White\", \"Lorentzian\", \"Custom\".
Callable: noisePSD[omega] evaluates S(omega).";

FilterFunction::usage =
"FilterFunction[protocol, params...] creates a dynamical decoupling filter function.
Protocols: \"Ramsey\", \"Echo\", \"CPMG\".
Callable: filterFunc[omega, tau] evaluates the filter.";

T1FromNoise::usage =
"T1FromNoise[sys, noisePSD, matrixElement] computes T1 via Fermi's golden rule.";

TphiFromNoise::usage =
"TphiFromNoise[sys, noisePSD, susceptibility] computes the pure dephasing time Tphi from longitudinal noise via the filter-function overlap integral (Krantz19). susceptibility is the angular susceptibility d omega_q/d lambda (rad/s per unit lambda).
TphiFromNoise[sys, noisePSD] uses 2 Pi FluxSensitivity from sys automatically.
Options: \"Protocol\" (\"Ramsey\", \"Echo\", {\"CPMG\", n}, or a FilterFunction) selects the pulse sequence; \"InfraredCutoff\" sets the low-frequency regulator (rad/s); Method -> \"SinglePoint\" selects the legacy single-frequency proxy.
The estimator assumes a broadband (smooth) longitudinal spectrum; for a strongly peaked or narrow-band Custom spectrum the free-induction decay is not a single 1/e time and the result is only the first-crossing estimate.";

SweetSpotAnalysis::usage =
"SweetSpotAnalysis[sys] analyzes flux sensitivity at the current operating point.";


(* ::Section:: *)
(*IQ analysis*)


IQAnalysis::usage =
"IQAnalysis[data, options] analyzes raw IQ shot data from dispersive readout.
data is an Association with keys from {\"x\", \"y\", \"z\"}, each mapping to
<|\"i\" -> {shots}, \"q\" -> {shots}|>. With all three bases, performs full
state tomography (linear inversion + maximum likelihood). Self-calibrates
readout parameters from blob geometry, no external calibration runs needed.
Options: \"SignConvention\" (\"Majority\", \"Higher\", \"Calibration\"),
\"TargetState\" (density matrix or state vector),
\"CalibrationData\" (<|\"ground\" -> <|\"i\"->...,\"q\"->...|>, \"excited\" -> ...|>)
  replaces Gaussian-estimated assignment errors with empirical confusion matrix,
\"DecodingMethod\" (\"Hard\" or \"Soft\")
  \"Soft\" uses continuous IQ likelihoods instead of threshold classification.";

IQSyntheticData::usage =
"IQSyntheticData[{rx, ry, rz}] generates synthetic IQ measurement data for a qubit
with the given Bloch vector. Returns an IQSyntheticData[<|...|>] object whose
\"MeasurementData\" and \"CalibrationData\" are directly compatible with IQAnalysis.
IQSyntheticData[{rx, ry, rz}, sys, dr] derives blob geometry and SNR from
TransmonSystem + DispersiveReadout physics (accepts \"MeasurementEfficiency\" option).
IQSyntheticData[{rx, ry, rz}, sys] pulls T1 from a TransmonSystem.
IQSyntheticData[rho] accepts a 2\[Times]2 density matrix.
Error model is separated by physical stage:
  Stage 1 (preparation): \"ResetError\", \"GateDepolarization\", \"IdleDephasing\".
  Stage 2 (readout dynamics): \"T1DecayProbability\", \"T1DecayModel\" (\"WeightedCentroid\" or
    \"BinaryFlip\"), \"MeasurementInducedExcitation\".
  Stage 3 (blob geometry): \"BlobSeparation\", \"SNR\", \"ReadoutAngle\",
    \"ExcitedBroadening\", \"CovarianceShape\".
Sampling: \"NShots\", \"NCalibrationShots\", \"Bases\", \"IncludeCalibration\", \"RandomSeed\".";

ReadoutInference::usage =
"ReadoutInference[iqResult, sys] infers readout physics from IQAnalysis + TransmonSystem:
measurement efficiency \[Eta], photon number, dephasing rates, thermal population,
T\:2081-backaction correction, and readout optimality.
ReadoutInference[iqResult, sys, timeline] adds gate fidelity and error decomposition (Tier 2).
ReadoutInference[rawData, sys] runs IQAnalysis internally from raw IQ shot data.
Options: \"ReadoutDuration\", \"ReadoutAmplitude\", \"ResonatorDetuning\".";


(* ::Section:: *)
(*Bloch utilities*)


BlochVector::usage =
"BlochVector[v] computes the Bloch vector {x,y,z} from a 2-element state vector.
BlochVector[\[Rho]] computes the Bloch vector from a 2\[Times]2 density matrix.";


(* ::Section:: *)
(*Charge-basis spectrum*)


CPBHamiltonian::usage =
"CPBHamiltonian[ejec, ng, nmax] builds the Cooper-pair box Hamiltonian in the charge basis.
Returns a (2 nmax+1)\[Times](2 nmax+1) tridiagonal SparseArray in units of EC.
ejec = EJ/EC ratio. Default: ng = 0, nmax = 20.";

TransmonSpectrum::usage =
"TransmonSpectrum[ejec, nLevels, options] diagonalizes the CPB Hamiltonian exactly in the
charge basis and returns a TransmonSpectrum object with eigenvalues (in units of EC),
eigenvectors, and precomputed charge matrix elements.
TransmonSpectrum[ejec] uses 4 levels with ng = 0.
Properties: spec[\"Frequency\"], spec[\"Anharmonicity\"], spec[\"ChargeDispersion\"],
spec[\"MatrixElement\"], spec[\"Plot\"], spec[\"Properties\"].";

ChargeMatrixElement::usage =
"ChargeMatrixElement[spec, i, j] returns \[LeftAngleBracket]i|\!\(\*OverscriptBox[\(n\), \(^\)]\)|j\[RightAngleBracket] from a TransmonSpectrum object.
Uses 0-based indexing: i = 0 is the ground state.";

TransmonFrequency::usage =
"TransmonFrequency[spec] returns the 0\[Rule]1 transition frequency \[Omega]01/EC from exact diagonalization.";

TransmonAnharmonicity::usage =
"TransmonAnharmonicity[spec] returns the exact anharmonicity \[Alpha]/EC = \[Omega]12 \[Minus] \[Omega]01 (requires \[GreaterEqual] 3 levels).";

ChargeDispersion::usage =
"ChargeDispersion[spec, level] returns the charge dispersion \[CurlyEpsilon]m/EC = Em(ng=1/2) \[Minus] Em(ng=0).
ChargeDispersion[ejec, level] computes directly from the EJ/EC ratio.";

TransmonCoupling::usage =
"TransmonCoupling[spec, options] returns the vacuum Rabi coupling from exact matrix elements.
Without circuit parameters, returns the dimensionless |\[LeftAngleBracket]0|\!\(\*OverscriptBox[\(n\), \(^\)]\)|1\[RightAngleBracket]|.
With \"CouplingRatio\" (Cg/C\[CapitalSigma]), \"ResonatorFrequency\", \"EC\", returns g in Hz.";

DispersiveShiftExact::usage =
"DispersiveShiftExact[spec, g, \[Omega]r, EC] computes the multi-level dispersive shift \[Chi] in Hz
from exact eigenvalues and matrix elements (Bishop10 Eq.2.71).";

TransmonFrequencyApprox::usage =
"TransmonFrequencyApprox[ejec] returns the perturbative \[Omega]01/EC \[TildeTilde] \[Sqrt](8\[CenterDot]EJ/EC) \[Minus] 1.";

TransmonAnharmonicityApprox::usage =
"TransmonAnharmonicityApprox[] returns the perturbative \[Alpha]/EC \[TildeTilde] \[Minus]1.";

ChargeDispersionWKB::usage =
"ChargeDispersionWKB[ejec, m] returns the WKB charge dispersion \[CurlyEpsilon]m/EC (Koch07/Girvin14).";

ChargeMatrixElementApprox::usage =
"ChargeMatrixElementApprox[ejec, j] returns the perturbative |\[LeftAngleBracket]j+1|\!\(\*OverscriptBox[\(n\), \(^\)]\)|j\[RightAngleBracket]| \[TildeTilde] \[Sqrt]((j+1)/2) (EJ/8EC)^(1/4).";


(* ::Section:: *)
(*Visualization*)


BlochSpherePlot::usage =
"BlochSpherePlot[points, options] plots one or more Bloch vectors on a 3D Bloch sphere.
Points can be 3D vectors {x,y,z}, 2-element state vectors, or 2\[Times]2 density matrices.
BlochSpherePlot[] draws an empty Bloch sphere.";

IQPlot::usage =
"IQPlot[dr, options] plots the IQ trajectories from a DispersiveReadout result.
Accepts all standard ListLinePlot options (PlotRange, ImageSize, PlotStyle, etc.).";

IQBlochSpherePlot::usage =
"IQBlochSpherePlot[iq] or IQBlochSpherePlot[data] plots a Bloch sphere with posterior cloud and credible ellipsoid.";

IQBlochVectorAround::usage =
"IQBlochVectorAround[iq] or IQBlochVectorAround[data] returns the Bayesian posterior mean \[PlusMinus] std for each Bloch component.";

PulseSequencePlot::usage =
"PulseSequencePlot[seq] produces a multi-lane waveform diagram of a PulseSequence.
Each element gets a horizontal lane showing pulse envelopes, readout windows,
sync markers, frame rotations, and frequency updates.
Options: any standard Graphics option (ImageSize, PlotLabel, etc.).";

CPBSpectrumPlot::usage =
"CPBSpectrumPlot[ejec, options] plots energy levels vs gate offset charge ng.
Options: \"NLevels\", \"NGPoints\", \"ChargeMax\", plus standard plot options.";

TransmonRegimePlot::usage =
"TransmonRegimePlot[options] plots exact vs perturbative comparison as function of EJ/EC.
Options: \"EJECRange\", \"NPoints\", \"Quantity\" (\"Frequency\", \"Anharmonicity\", \"MatrixElement\").";

TransmonCircuitPlot::usage =
"TransmonCircuitPlot[] displays an interactive transmon cQED circuit diagram with three
Hamiltonian levels (rotating frame, dispersive, effective qubit + Lindblad). Hover over
circuit sections to highlight terms and see explanations.";


(* ::Section:: *)
(*Placeholder symbols for AdditionalEquations injection in TransmonPhysics.*)
(*Users write WhenEvent[$t - tMid, $Ry[$t] -> -$Ry[$t]] etc.*)
(*These are substituted to internal NDSolve variables at solve time.*)


$Rx::usage = "Placeholder for the Bloch X component in AdditionalEquations.";

$Ry::usage = "Placeholder for the Bloch Y component in AdditionalEquations.";

$Rz::usage = "Placeholder for the Bloch Z component in AdditionalEquations.";

$t::usage  = "Placeholder for the time variable in AdditionalEquations.";

$rho::usage = "Placeholder for the density matrix in AdditionalEquations (JC model).";
