---
Template: Symbol
Name: TransmonSystem
Context: WolframQuantumComputation`TransmonLab`
Paclet: WolframQuantumComputation/TransmonLab
URI: WolframQuantumComputation/TransmonLab/ref/TransmonSystem
Keywords: [transmon, cQED, circuit QED, dispersive, Cooper-pair box, Josephson junction, Krantz, Koch, Bishop, Gambetta, EJ EC, sweet spot, SQUID, Purcell, anharmonicity, qubit-resonator coupling, flux tunable, readout cavity, T1 T2, superconducting qubit, dispersive readout]
SeeAlso: [TransmonPhysics, DispersiveReadout, QuantumTrajectory, TransmonSpectrum, TphiFromNoise, Pulse, PulseSequence]
RelatedGuides: [TransmonLab]
RelatedTutorials: ["[TransmonLab Overview](TransmonLabOverview)"]
---

## Usage

<code>[TransmonSystem]()[]</code> creates a transmon cQED system with all default parameters.

<code>[TransmonSystem]()["QubitFrequency"*freq*,"Coupling"*g*,"T1"*t1*,…]</code> creates a system overriding the named defaults with the given values.

<code>[TransmonSystem]()["EJ"*ej*,"EC"*ec*,…]</code> creates a system from Josephson and charging energies, overriding *QubitFrequency* and *Anharmonicity*.

## Details & Options

- All frequencies are in Hz, times in seconds. The angular-frequency drives "OmegaMax" and "EpsilonMax" are stored in rad/s; the derived "ChiRadPerSec", "gRadPerSec", and "KappaRadPerSec" properties are also rad/s.
- Access properties with sys["PropertyName"]. Multi-key access sys["K1", "K2", "K3"] returns a list. The full parameter Association is sys["Parameters"]; the human-readable one-liner is sys["Summary"]; sys["Properties"] returns the sorted list of 33 available property names, and sys["PropertyGuide"] returns a Dataset that documents each one.
- When called with only laboratory parameters, the secondary quantities \- detuning, dispersive shift, Purcell rate, decoherence rates, self-Kerr \- are derived by a single functional pipeline that augments the parameter Association. No raw inputs are ever overwritten.
- When both "EJ" and "EC" are supplied, TransmonSystem switches to microscopic-parameter mode: "QubitFrequency" and "Anharmonicity" are computed by exact charge-basis diagonalization (TransmonSpectrum, 3 levels), replacing the perturbative \[Omega]_q \[TildeTilde] \[Sqrt](8 EJ EC) - EC formula. An "EJOverEC" key and a "TransmonSpectrum" object are added to "Parameters".
- Supplying "EJMax" turns the junction into a SQUID. The effective Josephson energy EJ_eff(\[CurlyPhi]) = EJMax\[CenterDot]\[Sqrt](Cos[\[Pi]\[CurlyPhi]]^2 + d^2 Sin[\[Pi]\[CurlyPhi]]^2) is recomputed at every "FluxBias" \[CurlyPhi] = \[CapitalPhi]_ext/\[CapitalPhi]_0, and "FluxSensitivity" = d\[Omega]_q/d\[CurlyPhi] is derived by finite-difference of the exact diagonalization.
- Derived quantities (computed automatically): Detuning \[CapitalDelta] = \[Omega]_q - \[Omega]_r; Chi = g^2\[Alpha]/[\[CapitalDelta](\[CapitalDelta]+\[Alpha])] (Koch dispersive shift); CriticalPhotonNumber n_crit = \[CapitalDelta]^2/(4g^2); PurcellRate \[Kappa](g/\[CapitalDelta])^2; Gamma1 = 1/T_1; GammaPhi = max(1/T_2 - 1/(2T_1), 0); SelfKerr \[Zeta] = -g^4/\[CapitalDelta]^3; NKappa = \[Kappa]/|\[Zeta]|.
- Validation messages fire at construction time without halting the result: TransmonSystem::t2bound when T_2 > 2T_1; TransmonSystem::dispersive when |g| > |\[CapitalDelta]|; TransmonSystem::ejecratio when EJ/EC < 20.
- TransmonSystem is the upstream object for TransmonPhysics (dynamics on pulse sequences), DispersiveReadout (semiclassical cavity ODEs), QuantumTrajectory (stochastic master equation), and TphiFromNoise (Fermi golden-rule lifetimes).
- FluxSensitivity is None when EJMax is not provided, because the SQUID effective-EJ formula does not apply. The TransmonSystem object is still well-formed; downstream consumers like SweetSpotAnalysis and TphiFromNoise emit their own messages when they hit a None FluxSensitivity.

|   |   |   |
|---|---|---|
| "QubitFrequency" | 5.10 GHz | qubit transition ω_q/2π |
| "ResonatorFrequency" | 6.00 GHz | bare cavity ω_r/2π |
| "Anharmonicity" | -220 MHz | α/2π, negative for transmon |
| "Coupling" | 100 MHz | qubit-resonator coupling g/2π |
| "CavityLinewidth" | 1 MHz | κ/2π |
| "T1" | 50 μs | energy relaxation time |
| "T2" | 30 μs | total dephasing time, must satisfy T_2 ≤ 2T_1 |
| "OmegaMax" | 2π×30 MHz | peak qubit-drive Rabi rate, rad/s |
| "EpsilonMax" | 2π×5 MHz | peak readout drive amplitude, rad/s |
| "NMax" | 5 | Fock-space truncation dimension |
| "DriveElement" | "Qubit" | port name for qubit drive |
| "ReadoutElement" | "Resonator" | port name for readout drive |
| "EJ" | None | Josephson energy, Hz; enables EJ/EC mode |
| "EC" | None | charging energy, Hz; enables EJ/EC mode |
| "EJMax" | None | EJ at the sweet spot for a SQUID transmon |
| "JunctionAsymmetry" | 0 | SQUID asymmetry d = (E_J2 - E_J1)/(E_J2 + E_J1) |
| "FluxBias" | 0 | external flux bias Φ_ext/Φ_0 |

- See "Properties and Relations" for the complete 33-property native ladder, organized by category with one kernel-verified rung per property.

## Basic Examples

Create the default transmon system, dispersive regime, typical lab parameters:

```wl
TransmonSystem[]
```

---

Override defaults to define a non-standard system; the constructor renders as the same summary box:

```wl
sys = TransmonSystem["QubitFrequency" -> 4.5*^9, 
  "ResonatorFrequency" -> 7.0*^9, "Coupling" -> 80*^6, 
  "T1" -> 100*^-6]
```

---

Build a system from microscopic Josephson and charging energies; QubitFrequency and Anharmonicity are derived by exact charge-basis diagonalization:

```wl
sysEJ = TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6]
```
<!-- => TransmonSystem[<|"QubitFrequency" -> 5.682575677295092`*^9, "Anharmonicity" -> -3.4476690876761895`*^8, "EJOverEC" -> 50.`, \[Ellipsis]|>] -->

---

Access a single derived property by string key:

```wl
sys["Chi"]
```
<!-- => -207058.82352941175` -->

---

Multi-key access returns a list of values in the order given:

```wl
sys["QubitFrequency", "Chi", "Detuning", "CriticalPhotonNumber"]
```
<!-- => {4.5`*^9, -207058.82352941175`, -2.5`*^9, 244.140625`} -->

## Scope

### Parameter overrides

Any of the 17 keyword parameters may be overridden by name. Unspecified keys keep their default values:

```wl
sys1 = TransmonSystem["QubitFrequency" -> 5.5*^9, "T1" -> 80*^-6, 
  "T2" -> 60*^-6]
```
<!-- => TransmonSystem[<|"QubitFrequency" -> 5.5`*^9, "T1" -> 4/50000, "T2" ->  3/50000, \[Ellipsis]|>] -->

---

Read the resulting Summary string:

```wl
sys1["Summary"]
```
<!-- => "TransmonSystem: \[Omega]_q/2\[Pi] = 5.50 GHz, \[Omega]_r/2\[Pi] = \ 6.00 GHz, g/2\[Pi] = 100 MHz, \[Chi]/2\[Pi] = -49.06 kHz, T_1 = 80.0 \ \[Mu]s, T_2 = 60.0 \[Mu]s" -->

### EJ-EC microscopic mode

Supplying both EJ and EC switches to microscopic mode. QubitFrequency and Anharmonicity are then derived by exact charge-basis diagonalization (TransmonSpectrum, 3 levels). The perturbative formula \[Omega]_q \[TildeTilde] \[Sqrt](8 E_J E_C) - E_C is replaced by the exact result:

```wl
sysEJ = TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6]
```
<!-- => TransmonSystem[<|"QubitFrequency" -> 5.682575677295092`*^9, "Anharmonicity" -> -3.4476690876761895`*^8, "EJOverEC" -> 50.`, \[Ellipsis]|>] -->

---

Read off the exact qubit frequency:

```wl
sysEJ["QubitFrequency"]
```
<!-- => 5.682575677295092`*^9 -->

---

And the exact anharmonicity, no longer simply \[Minus]E_C:

```wl
sysEJ["Anharmonicity"]
```
<!-- => -3.4476690876761895`*^8 -->

---

The ratio EJ/EC is the relevant transmon-regime parameter:

```wl
sysEJ["EJOverEC"]
```
<!-- => 50.` -->

### SQUID flux tuning

Specifying EJMax along with EJ and EC turns the junction into an asymmetric SQUID. Flux bias modifies the effective EJ and recomputes the qubit spectrum:

```wl
sysSQ = TransmonSystem["EJ" -> 20*^9, "EC" -> 250*^6, 
  "EJMax" -> 20*^9, "JunctionAsymmetry" -> 0.1, "FluxBias" -> 0.3]
```
<!-- => TransmonSystem[<|"QubitFrequency" -> 4.606690673621028`*^9, "EJOverEC" -> 73.27`, "FluxBias" -> 0.3`, \[Ellipsis]|>] -->

---

The qubit frequency at flux bias \[CurlyPhi] = 0.3:

```wl
sysSQ["QubitFrequency"]
```
<!-- => 4.606690673621028`*^9 -->

---

Flux sensitivity d\[Omega]_q/d\[CurlyPhi] in Hz per unit of \[CapitalPhi]_ext/\[CapitalPhi]_0, computed by finite-difference of the exact diagonalization:

```wl
sysSQ["FluxSensitivity"]
```
<!-- => -1.0270279952049255`*^10 -->

### Multi-property access

Pass several keys at once to receive a list in the order given:

```wl
TransmonSystem[]["QubitFrequency", "Chi", "PurcellRate", "Gamma1"]
```
<!-- => {5.1`*^9, -2.182539682539683`*^6, 12345.679012345678`, 20000.`} -->

---

The full parameter Association, with 29 keys when no EJ-EC mode is engaged:

```wl
TransmonSystem[]["Parameters"]
```
<!-- => <|"QubitFrequency" -> 5.1`*^9, "ResonatorFrequency" -> 6.`*^9, \[Ellipsis], "FluxSensitivity" -> None|> -->

## Generalizations and Extensions

Feed the system into TransmonPhysics to run a Rabi-oscillation sequence. The TransmonSystem provides every parameter the dynamics needs:

```wl
seq = PulseSequence[Drive[Pulse["Gaussian", 40], "Qubit"]]
```
<!-- => PulseSequence[\[Ellipsis]] -->

---

Build a parameter sweep over the qubit-drive amplitude, then compose with both system and sequence. TransmonSystem plays the role of the physical-parameter carrier through every layer:

```wl
sw = Sweep["Amplitude", {0.0, 0.5, 1.0}]
```
<!-- => Sweep[\[Ellipsis]] -->

## Applications

Purcell-limited Purcell rate versus qubit frequency, reproducing the saturation regime of Krantz Fig. 9. Vary the qubit frequency holding the resonator and coupling fixed, then read off PurcellRate:

```wl
data = Table[
  TransmonSystem["QubitFrequency" -> \[Omega]q, 
    "ResonatorFrequency" -> 6.0*^9, "Coupling" -> 80*^6][
   "PurcellRate"], {\[Omega]q, 4.5*^9, 5.5*^9, 0.1*^9}]
```
<!-- => {2844.4444444444443`, 3265.3061224489793`, 3786.9822485207105`, \ 4444.444444444444`, 5289.256198347107`, 6400.0`, 7901.234567901233`, \ 10000.000000000002`, 13061.224489795917`, 17777.777777777777`, \ 25600.0`} -->

---

Sweet-spot vs detuned-spot flux sensitivity. With JunctionAsymmetry d > 0, a finite-d transmon sits at a first-order sweet spot only when FluxBias = 0; moving away from \[CurlyPhi]=0 turns on the linear flux-noise channel.

Build the sweet-spot operating point:

```wl
sweet = TransmonSystem["EJ" -> 20*^9, "EC" -> 250*^6, 
  "EJMax" -> 20*^9, "JunctionAsymmetry" -> 0.1, "FluxBias" -> 0.0]
```
<!-- => TransmonSystem[<|"EJ" -> 2.`*^10, "FluxBias" -> 0.`, "FluxSensitivity" -> 0.`, \[Ellipsis]|>] -->

---

Flux sensitivity is zero by symmetry at the sweet spot:

```wl
sweet["FluxSensitivity"]
```
<!-- => 0.` -->

---

Move the operating point off the sweet spot; flux sensitivity grows by ~10 orders of magnitude:

```wl
detuned = 
 TransmonSystem["EJ" -> 20*^9, "EC" -> 250*^6, "EJMax" -> 20*^9, 
  "JunctionAsymmetry" -> 0.1, "FluxBias" -> 0.25]
```
<!-- => TransmonSystem[<|"FluxBias" -> 0.25`, "FluxSensitivity" -> -8.232951457023621`*^9, \[Ellipsis]|>] -->

---

Read off the detuned-spot flux sensitivity directly:

```wl
detuned["FluxSensitivity"]
```
<!-- => -8.232951457023621`*^9 -->

## Properties and Relations

### System parameters

Seven raw input keys, stored verbatim in the parameter Association. Each round-trips exactly through the constructor.

QubitFrequency \- qubit transition \[Omega]_q/2\[Pi] (Hz). Round-trip exact-equality:

```wl
TransmonSystem["QubitFrequency" -> 4.5*^9][
  "QubitFrequency"] === 4.5*^9
```
<!-- => True -->

---

ResonatorFrequency \- bare cavity \[Omega]_r/2\[Pi] (Hz):

```wl
TransmonSystem[]["ResonatorFrequency"]
```
<!-- => 6.`*^9 -->

---

Anharmonicity \- qubit anharmonicity \[Alpha]/2\[Pi] (Hz), negative for transmons:

```wl
TransmonSystem[]["Anharmonicity"]
```
<!-- => -220000000 -->

---

Coupling \- qubit-resonator coupling g/2\[Pi] (Hz):

```wl
TransmonSystem[]["Coupling"]
```
<!-- => 100000000 -->

---

CavityLinewidth \- cavity decay rate \[Kappa]/2\[Pi] (Hz):

```wl
TransmonSystem[]["CavityLinewidth"]
```
<!-- => 1000000 -->

---

T1 \- energy-relaxation time (s); kept as an exact Rational when given as such:

```wl
TransmonSystem[]["T1"]
```
<!-- => 1/20000 -->

---

T2 \- total dephasing time (s); validated against T_2 \[LessEqual] 2T_1:

```wl
TransmonSystem[]["T2"]
```
<!-- => 3/100000 -->

### Drive parameters

Five keys describing the drives fed downstream to TransmonPhysics and DispersiveReadout. OmegaMax and EpsilonMax are stored in rad/s (not Hz).

OmegaMax \- peak qubit-drive Rabi frequency, rad/s:

```wl
TransmonSystem[]["OmegaMax"]
```
<!-- => 60000000 \[Pi] -->

---

EpsilonMax \- peak readout-drive amplitude, rad/s:

```wl
TransmonSystem[]["EpsilonMax"]
```
<!-- => 10000000 \[Pi] -->

---

DriveElement \- string name of the port carrying qubit drive:

```wl
TransmonSystem[]["DriveElement"]
```
<!-- => "Qubit" -->

---

ReadoutElement \- string name of the port carrying readout drive:

```wl
TransmonSystem[]["ReadoutElement"]
```
<!-- => "Resonator" -->

---

NMax \- Fock-space truncation dimension used by TransmonPhysics when solving the Jaynes-Cummings model:

```wl
TransmonSystem[]["NMax"]
```
<!-- => 5 -->

### Dispersive regime (derived)

Six derived quantities quantifying the strength and validity of the dispersive approximation. All are recomputed from the raw inputs through the derivation pipeline.

Detuning \[CapitalDelta] = \[Omega]_q - \[Omega]_r:

```wl
TransmonSystem[]["Detuning"]
```
<!-- => -9.`*^8 -->

---

Chi \- Koch's dispersive shift \[Chi]/2\[Pi] = g^2\[Alpha] / [\[CapitalDelta](\[CapitalDelta]+\[Alpha])] (Hz):

```wl
TransmonSystem[]["Chi"]
```
<!-- => -2.182539682539683`*^6 -->

---

Round-trip equality of Chi with Koch's formula evaluated on the raw inputs:

```wl
TransmonSystem[]["Chi"] === 
 TransmonSystem[]["Coupling"]^2*
  TransmonSystem[][
   "Anharmonicity"]/(TransmonSystem[][
     "Detuning"]*(TransmonSystem[]["Detuning"] + 
      TransmonSystem[]["Anharmonicity"]))
```
<!-- => True -->

---

ChiRadPerSec \- dispersive shift in rad/s (= 2\[Pi] Chi):

```wl
TransmonSystem[]["ChiRadPerSec"]
```
<!-- => -1.3713301265669733`*^7 -->

---

CriticalPhotonNumber n_crit = \[CapitalDelta]^2/(4g^2); readout drives below this stay in the linear dispersive regime:

```wl
TransmonSystem[]["CriticalPhotonNumber"]
```
<!-- => 20.25` -->

---

SelfKerr \[Zeta] = -g^4/\[CapitalDelta]^3 (Hz); the Kerr nonlinearity inherited by the readout cavity:

```wl
TransmonSystem[]["SelfKerr"]
```
<!-- => 137174.21124828534` -->

---

NKappa \- photon-number scale n_\[Kappa] = \[Kappa]/|\[Zeta]| below which the resonator stays linear:

```wl
TransmonSystem[]["NKappa"]
```
<!-- => 7.289999999999999` -->

### Decoherence rates

Three derived rates capture the lifetime budget.

Gamma1 = 1/T_1, the energy-relaxation rate (1/s):

```wl
TransmonSystem[]["Gamma1"]
```
<!-- => 20000.` -->

---

GammaPhi = max(1/T_2 - 1/(2T_1), 0), the pure-dephasing rate (1/s). Floored at zero when T_2 saturates the bound:

```wl
TransmonSystem[]["GammaPhi"]
```
<!-- => 23333.333333333336` -->

---

PurcellRate \[Kappa](g/\[CapitalDelta])^2 (Hz) \- the T_1 bound imposed by spontaneous emission through the cavity:

```wl
TransmonSystem[]["PurcellRate"]
```
<!-- => 12345.679012345678` -->

### Microscopic Josephson parameters

Seven keys that live in the Cooper-pair-box layer. Their default values are mostly None; they activate only when the user supplies EJ, EC, or EJMax.

EJ and EC \- Josephson and charging energies (Hz). When both are provided, QubitFrequency and Anharmonicity are derived by exact diagonalization:

```wl
TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6]["EJ", "EC"]
```
<!-- => {1.5`*^10, 3.`*^8} -->

---

EJOverEC \- the dimensionless transmon-regime parameter; populated only when both EJ and EC are given:

```wl
TransmonSystem["EJ" -> 15*^9, "EC" -> 300*^6]["EJOverEC"]
```
<!-- => 50.` -->

---

EJMax \- maximum effective EJ of a SQUID transmon (Hz); enables flux tuning:

```wl
TransmonSystem["EJ" -> 20*^9, "EC" -> 250*^6, 
  "EJMax" -> 20*^9]["EJMax"]
```
<!-- => 2.`*^10 -->

---

JunctionAsymmetry d \- SQUID asymmetry (E_J,2 - E_J,1)/(E_J,2 + E_J,1); 0 = symmetric (no flux protection at sweet spot):

```wl
TransmonSystem["JunctionAsymmetry" -> 0.1]["JunctionAsymmetry"]
```
<!-- => 0.1` -->

---

FluxBias \[CapitalPhi]_ext/\[CapitalPhi]_0 \- dimensionless external flux:

```wl
TransmonSystem["FluxBias" -> 0.3]["FluxBias"]
```
<!-- => 0.3` -->

---

FluxSensitivity d\[Omega]_q/d\[CurlyPhi] \- derivative of qubit frequency with respect to flux bias. Computed by symmetric finite-difference of the exact diagonalization; populated only when both EJMax and EC are given:

```wl
TransmonSystem["EJ" -> 20*^9, "EC" -> 250*^6, "EJMax" -> 20*^9, 
  "JunctionAsymmetry" -> 0.1, "FluxBias" -> 0.3]["FluxSensitivity"]
```
<!-- => -1.0270279952049255`*^10 -->

### Angular-frequency variants

Two derived keys expose lab-frequency parameters in rad/s for direct use in equations of motion.

gRadPerSec = 2\[Pi] Coupling:

```wl
TransmonSystem[]["gRadPerSec"]
```
<!-- => 200000000 \[Pi] -->

---

KappaRadPerSec = 2\[Pi] CavityLinewidth:

```wl
TransmonSystem[]["KappaRadPerSec"]
```
<!-- => 2000000 \[Pi] -->

### Object accessors

Four object-level utilities that expose the underlying Association, a human-readable summary, the property list, and a documented Dataset.

Parameters \- the full Association (29 entries for a defaults-only system; more when EJ-EC or SQUID modes are engaged):

```wl
TransmonSystem[]["Parameters"]
```
<!-- => Association[29 entries] -->

---

Summary \- one-line printable summary built by the formatter:

```wl
TransmonSystem[]["Summary"]
```
<!-- => "TransmonSystem: \[Omega]_q/2\[Pi] = 5.10 GHz, \[Omega]_r/2\[Pi] = \ 6.00 GHz, g/2\[Pi] = 100 MHz, \[Chi]/2\[Pi] = -2.18 MHz, T_1 = 50 \ \[Mu]s, T_2 = 30 \[Mu]s" -->

---

Properties \- sorted list of all 33 available property names. The length is fixed; EJ-EC mode adds EJOverEC and TransmonSpectrum as parameter keys but the Properties list still counts 33 unique sorted names:

```wl
TransmonSystem[]["Properties"] // Length
```
<!-- => 33 -->

---

PropertyGuide \- a Dataset documenting every property with its type and physical meaning. Used for interactive exploration:

```wl
TransmonSystem[]["PropertyGuide"] // Head
```
<!-- => Dataset -->

## Possible Issues

Setting T_2 above the quantum bound 2 T_1 fires TransmonSystem::t2bound. The constructor still returns a usable object so that the user can inspect the warning context:

```wl
TransmonSystem["T1" -> 10*^-6, "T2" -> 30*^-6]
```

---

Coupling stronger than the magnitude of the detuning fires TransmonSystem::dispersive, signalling that the dispersive approximation no longer holds:

```wl
TransmonSystem["Coupling" -> 600*^6, "QubitFrequency" -> 5.5*^9, 
 "ResonatorFrequency" -> 6.0*^9]
```

---

An EJ/EC ratio below 20 fires TransmonSystem::ejecratio, since the transmon regime is conventionally taken to begin at E_J / E_C \[GreaterEqual] 20:

```wl
TransmonSystem["EJ" -> 5*^9, "EC" -> 500*^6]
```
<!-- => TransmonSystem[<|"EJ" -> 5.`*^9, "EC" -> 5.`*^8, "EJOverEC" -> 10.`, \[Ellipsis]|>] -->

## Neat Examples

TransmonSystem propagates symbolic parameters through every closed-form derivation. Define a system with symbolic frequencies and read off the symbolic detuning:

```wl
TransmonSystem["QubitFrequency" -> \[Omega]q, 
  "ResonatorFrequency" -> \[Omega]r, "Coupling" -> g, 
  "Anharmonicity" -> \[Alpha]]["Detuning"]
```
<!-- => \[Omega]q - \[Omega]r -->

---

The dispersive shift Chi appears as the full symbolic Koch expression g^2 \[Alpha] / [(\[Omega]_q - \[Omega]_r)(\[Omega]_q - \[Omega]_r + \[Alpha])]:

```wl
TransmonSystem["QubitFrequency" -> \[Omega]q, 
  "ResonatorFrequency" -> \[Omega]r, "Coupling" -> g, 
  "Anharmonicity" -> \[Alpha]]["Chi"]
```
<!-- => (g^2 \[Alpha])/((\[Omega]q - \[Omega]r) (\[Omega]q - \[Omega]r + \ \[Alpha])) -->