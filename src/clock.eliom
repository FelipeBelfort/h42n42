[%%client

open Js_of_ocaml

let real_now () = Js.to_float (new%js Js.date_now)##getTime /. 1000.

let paused = ref false
let paused_at = ref 0.
let paused_total = ref 0.

let now () =
  if !paused then !paused_at -. !paused_total
  else real_now () -. !paused_total

let pause () =
  if not !paused then begin
    paused := true;
    paused_at := real_now ()
  end

let resume () =
  if !paused then begin
    paused := false;
    paused_total := !paused_total +. (real_now () -. !paused_at)
  end

]
