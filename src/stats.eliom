[%%client

open Js_of_ocaml

let time = ref 0.
let saved = ref 0
let lost = ref 0
let died = ref 0
let berserk = ref 0
let mean = ref 0
let max_alive = ref 0

let reset () =
  time := 0.;
  saved := 0;
  lost := 0;
  died := 0;
  berserk := 0;
  mean := 0;
  max_alive := 0

let efficiency () =
  let total = !saved + !lost in
  if total = 0 then 0. else float_of_int !saved /. float_of_int total

let time_points () = int_of_float !time * Config.points_per_second

let save_points () = !saved * Config.points_per_save

let efficiency_points () =
  int_of_float (efficiency () *. float_of_int Config.efficiency_points)

let score () = time_points () + save_points () + efficiency_points ()

type entry = { score : int; seconds : int }

let storage_key = Js.string "h42n42-scores"

let parse_entry text =
  match String.split_on_char ':' text with
  | [score; seconds] ->
    (match int_of_string_opt score, int_of_string_opt seconds with
     | Some score, Some seconds -> Some { score; seconds }
     | _ -> None)
  | _ -> None

let load_scores () =
  try
    match Js.Optdef.to_option Dom_html.window##.localStorage with
    | None -> []
    | Some storage ->
      match Js.Opt.to_option (storage##getItem storage_key) with
      | None -> []
      | Some text ->
        String.split_on_char ';' (Js.to_string text)
        |> List.filter_map parse_entry
        |> List.sort (fun a b -> compare b.score a.score)
  with _ -> []

let save_scores entries =
  let text =
    String.concat ";"
      (List.map (fun e -> Printf.sprintf "%d:%d" e.score e.seconds) entries)
  in
  try
    match Js.Optdef.to_option Dom_html.window##.localStorage with
    | None -> ()
    | Some storage -> storage##setItem storage_key (Js.string text)
  with _ -> ()

let record_score () =
  let entry = { score = score (); seconds = int_of_float !time } in
  let old = load_scores () in
  let better = List.filter (fun e -> e.score > entry.score) old in
  let others = List.filter (fun e -> e.score <= entry.score) old in
  let top =
    List.filteri (fun i _ -> i < Config.leaderboard_size)
      (better @ [entry] @ others)
  in
  save_scores top;
  let rank = List.length better in
  (top, if rank < Config.leaderboard_size then Some rank else None)

]
