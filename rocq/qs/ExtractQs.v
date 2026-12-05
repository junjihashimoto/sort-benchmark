From QS Require Import QsRocq.
From Stdlib Require Extraction ExtrOcamlBasic ExtrOcamlNatInt ExtrOCamlInt63 ExtrOCamlPArray.
(* Workaround: with Stdlib 9.0.0's ExtrOCamlPArray (which also says
   `Extraction Inline PrimArray.array`), Rocq 9.1.1 prints the ill-formed type
   `'a1 'a Parray.t`. Re-declaring the mapping yields `type 'a array = 'a Parray.t`. *)
Extract Constant PrimArray.array "'a" => "'a Parray.t".
Set Extraction Output Directory ".".
Extraction "qsRocq.ml" sort gen summary seed.
