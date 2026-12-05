(* Driver: rocq_mergesort | ocaml_list_sort | ocaml_array_sort | ocaml_array_stable_sort *)
let n = 1_000_000
let seed = 2463534242

let gen () =
  let x = ref seed in
  Array.init n (fun _ ->
      let v = !x in
      let v = v lxor ((v lsl 13) land 0xFFFFFFFF) in
      let v = v lxor (v lsr 17) in
      let v = v lxor ((v lsl 5) land 0xFFFFFFFF) in
      x := v;
      v)

let report name ms (a : int array) =
  let h = ref 0 and ok = ref true in
  Array.iteri
    (fun i v ->
      h := (!h * 31 + v) land 0xFFFFFFFF;
      if i > 0 && a.(i - 1) > v then ok := false)
    a;
  Printf.printf "%s,%.3f,%d,%d,%d,%d\n" name ms !h a.(0) a.(n - 1)
    (if !ok then 1 else 0);
  exit (if !ok then 0 else 1)

let () =
  let v = if Array.length Sys.argv > 1 then Sys.argv.(1) else "rocq_mergesort" in
  let a = gen () in
  match v with
  | "rocq_mergesort" ->
      let l = Array.to_list a in
      let t0 = Unix.gettimeofday () in
      let s = SortN.sort_N l in
      let t1 = Unix.gettimeofday () in
      report v ((t1 -. t0) *. 1e3) (Array.of_list s)
  | "ocaml_list_sort" ->
      let l = Array.to_list a in
      let t0 = Unix.gettimeofday () in
      let s = List.sort Int.compare l in
      let t1 = Unix.gettimeofday () in
      report v ((t1 -. t0) *. 1e3) (Array.of_list s)
  | "ocaml_array_sort" ->
      let t0 = Unix.gettimeofday () in
      Array.sort Int.compare a;
      let t1 = Unix.gettimeofday () in
      report v ((t1 -. t0) *. 1e3) a
  | "ocaml_array_stable_sort" ->
      let t0 = Unix.gettimeofday () in
      Array.stable_sort Int.compare a;
      let t1 = Unix.gettimeofday () in
      report v ((t1 -. t0) *. 1e3) a
  | _ -> prerr_endline "unknown variant"; exit 2
