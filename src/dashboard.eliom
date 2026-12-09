[%%client

open Js_of_ocaml
open Js_of_ocaml_lwt
open Eliom.Content
open Lwt.Syntax

let int_of r () = string_of_int !r

let seconds () = Printf.sprintf "%d s" (int_of_float !Stats.time)

let percent x = Printf.sprintf "%d %%" (int_of_float (x *. 100.))

let alive () = List.length !Creet.creets

let live_rows = [
  ("Time", seconds);
  ("Score", fun () -> string_of_int (Stats.score ()));
  ("Alive", fun () -> string_of_int (alive ()));
  ("Max alive", int_of Stats.max_alive);
  ("Saved", int_of Stats.saved);
  ("Lost", int_of Stats.lost);
  ("Efficiency", fun () -> percent (Stats.efficiency ()));
  ("Berserk seen", int_of Stats.berserk);
  ("Mean seen", int_of Stats.mean);
  ("Died", int_of Stats.died);
]

let states = [Creet.Healthy; Creet.Sick; Creet.Berserk; Creet.Mean]

let count_state state =
  List.length (List.filter (fun c -> c.Creet.state = state) !Creet.creets)

let live_row (label, value) =
  let cell = Html.D.td [] in
  let update () = Html.Manip.replaceChildren cell [Html.D.txt (value ())] in
  (Html.D.tr [Html.D.th [Html.D.txt label]; cell], update)

let bar state =
  let name = Creet.class_of_state state in
  let fill = Html.D.div ~a:[Html.D.a_class ["fill"; name]] [] in
  let number = Html.D.span ~a:[Html.D.a_class ["number"]] [] in
  let line =
    Html.D.div ~a:[Html.D.a_class ["bar"]] [
      Html.D.span ~a:[Html.D.a_class ["label"]]
        [Html.D.txt (String.capitalize_ascii name)];
      Html.D.div ~a:[Html.D.a_class ["track"]] [fill];
      number;
    ]
  in
  let update () =
    let n = count_state state in
    let total = alive () in
    let width =
      if total = 0 then 0. else 100. *. float_of_int n /. float_of_int total
    in
    (Html.To_dom.of_div fill)##.style##.width :=
      Js.string (Printf.sprintf "%.1f%%" width);
    Html.Manip.replaceChildren number [Html.D.txt (string_of_int n)]
  in
  (line, update)

let create () =
  let rows = List.map live_row live_rows in
  let bars = List.map bar states in
  let button = Html.D.button [Html.D.txt "Hide (S)"] in
  let panel =
    Html.D.div ~a:[Html.D.a_class ["stats"]] [
      Html.D.div ~a:[Html.D.a_class ["stats-header"]] [
        Html.D.h2 [Html.D.txt "Statistics"];
        button;
      ];
      Html.D.div ~a:[Html.D.a_class ["stats-body"]] [
        Html.D.table (List.map fst rows);
        Html.D.h3 [Html.D.txt "Population"];
        Html.D.div (List.map fst bars);
      ];
    ]
  in
  let refresh () =
    List.iter (fun (_, update) -> update ()) rows;
    List.iter (fun (_, update) -> update ()) bars
  in
  let toggle () =
    let classes = (Html.To_dom.of_div panel)##.classList in
    let hidden = Js.to_bool (classes##toggle (Js.string "collapsed")) in
    Html.Manip.replaceChildren button
      [Html.D.txt (if hidden then "Show (S)" else "Hide (S)")]
  in
  Lwt.async (fun () ->
    Lwt_js_events.clicks (Html.To_dom.of_button button) (fun _ _ ->
      toggle ();
      Lwt.return ()));
  Lwt.async (fun () ->
    Lwt_js_events.keydowns Dom_html.document (fun ev _ ->
      if Dom_html.Keyboard_code.of_event ev = Dom_html.Keyboard_code.KeyS
         && not (Js.to_bool ev##.ctrlKey) && not (Js.to_bool ev##.metaKey)
      then toggle ();
      Lwt.return ()));
  (panel, refresh)

let table rows =
  Html.D.table
    (List.map
       (fun (label, value) ->
          Html.D.tr [Html.D.th [Html.D.txt label]; Html.D.td [Html.D.txt value]])
       rows)

let block name title content =
  Html.D.div ~a:[Html.D.a_class ["block"; name]]
    (Html.D.h3 [Html.D.txt title] :: content)

let final_stats () =
  table [
    ("Saved", string_of_int !Stats.saved);
    ("Lost", string_of_int !Stats.lost);
    ("Efficiency", percent (Stats.efficiency ()));
    ("Max alive", string_of_int !Stats.max_alive);
    ("Berserk seen", string_of_int !Stats.berserk);
    ("Mean seen", string_of_int !Stats.mean);
    ("Died", string_of_int !Stats.died);
  ]

let score_details () =
  table [
    ("Time", Printf.sprintf "%s × %d = %d" (seconds ())
       Config.points_per_second (Stats.time_points ()));
    ("Saves", Printf.sprintf "%d × %d = %d" !Stats.saved
       Config.points_per_save (Stats.save_points ()));
    ("Efficiency", Printf.sprintf "%s × %d = %d" (percent (Stats.efficiency ()))
       Config.efficiency_points (Stats.efficiency_points ()));
    ("Score", string_of_int (Stats.score ()));
  ]

let leaderboard (top, rank) =
  let entry i (e : Stats.entry) =
    let a = if rank = Some i then [Html.D.a_class ["current"]] else [] in
    Html.D.li ~a [Html.D.txt (Printf.sprintf "%d pts (%d s)" e.score e.seconds)]
  in
  let note =
    match rank with
    | Some _ -> []
    | None -> [Html.D.p [Html.D.txt "Not in the top this time"]]
  in
  Html.D.ol (List.mapi entry top) :: note

let game_over_screen results on_play_again =
  let button = Html.D.button [Html.D.txt "Play again"] in
  let message =
    Printf.sprintf "The Creets survived for %d seconds" (int_of_float !Stats.time)
  in
  let screen =
    Html.D.div ~a:[Html.D.a_class ["game-over"]] [
      Html.D.h2 [Html.D.txt "GAME OVER"];
      Html.D.p [Html.D.txt message];
      Html.D.div ~a:[Html.D.a_class ["results"]] [
        block "final" "Final stats" [final_stats ()];
        block "score" "Score" [score_details ()];
        block "top" (Printf.sprintf "Top %d" Config.leaderboard_size)
          (leaderboard results);
      ];
      button;
    ]
  in
  Lwt.async (fun () ->
    let* _ = Lwt_js_events.click (Html.To_dom.of_button button) in
    on_play_again ();
    Lwt.return ());
  screen

]
