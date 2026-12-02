(* ::Package:: *)
(* Paclet boot loader. The PacletInfo Context entry references this file.   *)
(* It installs the modern Package[]-based loader, which discovers and       *)
(* processes every Kernel/*.wl file with a Package[...] directive.          *)

Begin["WolframQuantumComputation`TransmonLab`Loader`"]

PacletManager`Package`loadWolframLanguageCode[
  "WolframQuantumComputation/TransmonLab",
  "WolframQuantumComputation`TransmonLab`",
  ParentDirectory[DirectoryName[$InputFileName]],
  "Kernel/TransmonLab.wl",
  "AutoUpdate" -> False,
  "AutoloadSymbols" -> {},
  "HiddenImports" -> {},
  "SymbolsToProtect" -> {}
]

End[]

(* Register the PackageScope context so external code can do
   Needs["WolframQuantumComputation`TransmonLab`PackageScope`"] to access internal helpers. *)
Block[{$ContextPath},
  BeginPackage["WolframQuantumComputation`TransmonLab`PackageScope`"];
  EndPackage[];

  Get["WolframQuantumComputation`TransmonLab`Init`"]
]
