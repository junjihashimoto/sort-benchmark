/-! The three `U32Array` axioms of variant (f) hold in a concrete model:
    an `Array UInt32` that fits `USize`. Same statements, here theorems
    (`lake env lean ModelCheck.lean`). This shows the axioms are consistent;
    it does not check that the C accessors behave like the model. -/

structure Model where
  a : Array UInt32
  small : a.size < USize.size

namespace Model

abbrev toArray (m : Model) : Array UInt32 := m.a
def usize (m : Model) : USize := m.a.usize
def uget (m : Model) (i : USize) (h : i.toNat < m.toArray.size) : UInt32 := m.a[i.toNat]'h
def uset (m : Model) (i : USize) (v : UInt32) (h : i.toNat < m.toArray.size) : Model :=
  ⟨m.a.set i.toNat v h, by rw [Array.size_set]; exact m.small⟩

theorem uget_eq (m : Model) (i : USize) (h : i.toNat < m.toArray.size) :
    m.uget i h = m.toArray[i.toNat]'h := rfl

theorem toArray_uset (m : Model) (i : USize) (v : UInt32) (h : i.toNat < m.toArray.size) :
    (m.uset i v h).toArray = m.toArray.set i.toNat v h := rfl

theorem usize_eq (m : Model) : m.usize.toNat = m.toArray.size := by
  simp only [usize, toArray, Array.usize]
  exact USize.toNat_ofNat_of_lt' m.small

end Model

#print axioms Model.uget_eq
#print axioms Model.toArray_uset
#print axioms Model.usize_eq
