(* ::Package:: *)
(* Standalone IQ plotting function. *)

Package["WolframQuantumComputation`TransmonLab`"]

PackageExport[IQPlot]

(* IQPlot[dr] plots IQ trajectories from a DispersiveReadout result. *)
IQPlot[dr_DispersiveReadout, opts___Rule] := dr["IQPlot", opts];
