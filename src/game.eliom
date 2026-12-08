[%%client

open Js_of_ocaml_lwt
open Eliom.Content
open Lwt.Syntax

let over = ref false

let rec spawner board =
  let* () = Lwt_js.sleep Config.spawn_interval in
  if !over then Lwt.return ()
  else begin
    if Creet.healthy_left () then Creet.spawn board;
    spawner board
  end

let rec refresher refresh =
  let* () = Lwt_js.sleep Config.stats_refresh in
  refresh ();
  if !over then Lwt.return () else refresher refresh

let end_game board refresh =
  over := true;
  Creet.stop_all ();
  refresh ();
  let results = Stats.record_score () in
  Html.Manip.appendChild board (Dashboard.game_over_screen results)

let rec watch board refresh start =
  let* () = Lwt_js.sleep Config.tick in
  let elapsed = Creet.now () -. start in
  Stats.time := elapsed;
  Creet.speed_factor := 1. +. elapsed *. Config.acceleration;
  if Creet.healthy_left () then watch board refresh start
  else begin
    end_game board refresh;
    Lwt.return ()
  end

let run board layout =
  let (panel, refresh) = Dashboard.create () in
  Html.Manip.appendChild layout panel;
  for _i = 1 to Config.initial_creets do
    Creet.spawn board
  done;
  refresh ();
  Lwt.async (fun () -> spawner board);
  Lwt.async (fun () -> refresher refresh);
  watch board refresh (Creet.now ())

]
