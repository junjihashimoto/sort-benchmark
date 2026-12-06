import QsMain

-- The axioms each proved variant depends on (`lake env lean PrintAxioms.lean`).
-- `quicksort` is `partial`: its body, with the proofs, is `quicksort._unsafe_rec`.
#print axioms Proved.sort
#print axioms Proved.quicksort._unsafe_rec
#print axioms Proved.partition
#print axioms ProvedUnboxed.sort
#print axioms ProvedUnboxed.quicksort._unsafe_rec
#print axioms ProvedUnboxed.partition
