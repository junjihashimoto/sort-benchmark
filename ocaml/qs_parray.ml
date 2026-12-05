(* Diagnostic: the same quicksort hand-written in OCaml over Rocq's kernel
   Parray (persistent array, threaded functionally like the Rocq code) with
   plain int indices and no fuel. Separates the cost of Parray from the cost
   of the extracted code (fuel, Uint63 wrappers). *)
let n = 1_000_000
let seed = 2463534242
let get a i = Parray.get a (Uint63.of_int i)
let set a i v = Parray.set a (Uint63.of_int i) v

let swap a i j = let x = get a i in let y = get a j in set (set a i y) j x

let rec shift a lo j v =
  if j > lo && v < get a (j - 1) then shift (set a j (get a (j - 1))) lo (j - 1) v
  else set a j v

let rec insertion a i hi lo =
  if i > hi then a else insertion (shift a lo i (get a i)) (i + 1) hi lo

let rec scan_up a p i = if get a i < p then scan_up a p (i + 1) else i
let rec scan_down a p j = if p < get a j then scan_down a p (j - 1) else j

let rec partition a p i j =
  let i = scan_up a p i in
  let j = scan_down a p j in
  if j <= i then (a, j) else partition (swap a i j) p (i + 1) (j - 1)

let rec quicksort a lo hi =
  if hi - lo < 16 then insertion a (lo + 1) hi lo
  else begin
    let mid = lo + (hi - lo) / 2 in
    let a = if get a mid < get a lo then swap a lo mid else a in
    let a = if get a hi < get a lo then swap a lo hi else a in
    let a = if get a hi < get a mid then swap a mid hi else a in
    let p = get a mid in
    let a, j = partition a p lo hi in
    if j - lo < hi - j then quicksort (quicksort a lo j) (j + 1) hi
    else quicksort (quicksort a (j + 1) hi) lo j
  end

let () =
  let x = ref seed in
  let init =
    Array.init n (fun _ ->
        let v = !x in
        let v = v lxor ((v lsl 13) land 0xFFFFFFFF) in
        let v = v lxor (v lsr 17) in
        let v = v lxor ((v lsl 5) land 0xFFFFFFFF) in
        x := v; v)
  in
  let a = Parray.of_array init 0 in
  let t0 = Unix.gettimeofday () in
  let s = quicksort a 0 (n - 1) in
  let t1 = Unix.gettimeofday () in
  let arr, _ = Parray.to_array s in
  let h = ref 0 and ok = ref true in
  Array.iteri
    (fun i v ->
      h := (!h * 31 + v) land 0xFFFFFFFF;
      if i > 0 && arr.(i - 1) > v then ok := false)
    arr;
  Printf.printf "hand_ocaml_parray,%.3f,%d,%d,%d,%d\n" ((t1 -. t0) *. 1e3) !h arr.(0)
    arr.(n - 1) (if !ok then 1 else 0)
