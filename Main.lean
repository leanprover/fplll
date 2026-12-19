import FPLLL
open FPLLL

/-- A small asymmetric basis (negative, multi-digit entries) — exercises the
    marshalling and makes the transform orientation observable. -/
def basis : IntMatrix := #[#[12, -7, 3], #[-5, 40, 11], #[100, 2, -89]]

/-- Entries beyond 64 bits, so the bignum path back from fplll (decimal via
    `lean_cstr_to_nat`) is exercised, including negative values. -/
def bigBasis : IntMatrix :=
  #[#[2^80 + 1, -(2^70) + 3, 7], #[-(2^75), 2^90, -11], #[5, 3^50, 2^64 + 13]]

/-- Naive integer matrix multiply for rectangular matrices. -/
def matmul (X Y : IntMatrix) : IntMatrix := Id.run do
  let n := X.size
  let m := Y[0]!.size
  let k := Y.size
  let mut out := #[]
  for i in [0:n] do
    let mut row := #[]
    for j in [0:m] do
      let mut s : Int := 0
      for t in [0:k] do
        s := s + X[i]![t]! * Y[t]![j]!
      row := row.push s
    out := out.push row
  return out

/-- Reduce `b` and check both transform identities in pure Lean. -/
def check (name : String) (b : IntMatrix) : IO UInt32 := do
  match lllReduce b { withInverse := true } with
  | .error e => IO.eprintln s!"FAIL ({name}): reduce error: {e}"; return (1 : UInt32)
  | .ok res =>
    IO.println s!"[{name}] status  = {res.status}"
    IO.println s!"[{name}] basis   = {b}"
    IO.println s!"[{name}] reduced = {res.reduced}"
    IO.println s!"[{name}] u       = {res.u}"
    IO.println s!"[{name}] uInv    = {res.uInv}"
    -- Pure-Lean self-check of BOTH transform identities.
    let okU := matmul res.u b == res.reduced
    let okUinv := match res.uInv with
      | some ui => matmul ui res.reduced == b
      | none => false
    IO.println s!"[{name}] u * basis  == reduced : {okU}"
    IO.println s!"[{name}] uInv * reduced == basis : {okUinv}"
    if res.status != 0 then IO.eprintln s!"FAIL ({name}): nonzero status"; return (2 : UInt32)
    unless okU do IO.eprintln s!"FAIL ({name}): u * basis != reduced"; return (3 : UInt32)
    unless okUinv do IO.eprintln s!"FAIL ({name}): uInv * reduced != basis"; return (4 : UInt32)
    return (0 : UInt32)

def main : IO UInt32 := do
  let ec := exceptionCheck ()
  IO.println s!"fplll exception canary = {ec} (expect 0)"
  if ec != 0 then IO.eprintln "FAIL: cross-stdlib exception ABI"; return (5 : UInt32)
  let r ← check "small" basis
  if r != 0 then return r
  let r ← check "big" bigBasis
  if r != 0 then return r
  IO.println "OK"
  return (0 : UInt32)
