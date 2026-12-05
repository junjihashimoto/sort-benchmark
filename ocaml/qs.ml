(* Hand-written quicksort (same algorithm in every language), 1,000,000 values
   in an OCaml int array. Built twice: with bounds checks and with -unsafe. *)
let n = 1_000_000
let seed = 2463534242

let swap (a : int array) i j =
  let t = a.(i) in
  a.(i) <- a.(j);
  a.(j) <- t

let insertion (a : int array) lo hi =
  for i = lo + 1 to hi do
    let v = a.(i) in
    let j = ref i in
    while !j > lo && a.(!j - 1) > v do
      a.(!j) <- a.(!j - 1);
      decr j
    done;
    a.(!j) <- v
  done

let rec partition (a : int array) p i j =
  let i = ref i and j = ref j in
  while a.(!i) < p do incr i done;
  while a.(!j) > p do decr j done;
  if !i >= !j then !j
  else begin
    swap a !i !j;
    partition a p (!i + 1) (!j - 1)
  end

let rec quicksort (a : int array) lo hi =
  if hi - lo < 16 then insertion a lo hi
  else begin
    let mid = lo + (hi - lo) / 2 in
    if a.(mid) < a.(lo) then swap a lo mid;
    if a.(hi) < a.(lo) then swap a lo hi;
    if a.(hi) < a.(mid) then swap a mid hi;
    let p = a.(mid) in
    let j = partition a p lo hi in
    if j - lo < hi - j then (quicksort a lo j; quicksort a (j + 1) hi)
    else (quicksort a (j + 1) hi; quicksort a lo j)
  end

let () =
  let name = if Array.length Sys.argv > 1 then Sys.argv.(1) else "hand_ocaml" in
  let x = ref seed in
  let a =
    Array.init n (fun _ ->
        let v = !x in
        let v = v lxor ((v lsl 13) land 0xFFFFFFFF) in
        let v = v lxor (v lsr 17) in
        let v = v lxor ((v lsl 5) land 0xFFFFFFFF) in
        x := v;
        v)
  in
  let t0 = Unix.gettimeofday () in
  quicksort a 0 (n - 1);
  let t1 = Unix.gettimeofday () in
  let h = ref 0 and ok = ref true in
  Array.iteri
    (fun i v ->
      h := (!h * 31 + v) land 0xFFFFFFFF;
      if i > 0 && a.(i - 1) > v then ok := false)
    a;
  Printf.printf "%s,%.3f,%d,%d,%d,%d\n" name ((t1 -. t0) *. 1e3) !h a.(0)
    a.(n - 1) (if !ok then 1 else 0)
