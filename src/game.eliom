[%%client

open Js_of_ocaml_lwt
open Eliom.Content
open Lwt.Syntax

type game = {
  mutable over : bool;
  mutable screen : Html_types.div Html.elt option;
}

let current = ref { over = false; screen = None }

let refresh = ref (fun () -> ())

let rec spawner g board last_birth =
  let* () = Lwt_js.sleep Config.tick in
  if g.over then Lwt.return ()
  else if Clock.now () -. last_birth >= !Settings.current.spawn_interval
  then begin
    if Creet.healthy_left () then Creet.spawn board;
    spawner g board (Clock.now ())
  end
  else spawner g board last_birth

let rec refresher g =
  let* () = Lwt_js.sleep Config.stats_refresh in
  !refresh ();
  if g.over then Lwt.return () else refresher g

let rec start_game board =
  let g = { over = false; screen = None } in
  current := g;
  for _i = 1 to !Settings.current.initial_creets do
    Creet.spawn board
  done;
  !refresh ();
  let start = Clock.now () in
  Lwt.async (fun () -> spawner g board start);
  Lwt.async (fun () -> refresher g);
  Lwt.async (fun () -> watch g board start)

and reset board =
  let g = !current in
  g.over <- true;
  (match g.screen with
   | Some screen -> Html.Manip.removeSelf screen
   | None -> ());
  Creet.remove_all ();
  Stats.reset ();
  Clock.resume ();
  Creet.speed_factor := 1.;
  start_game board

and end_game g board =
  g.over <- true;
  Creet.stop_all ();
  !refresh ();
  let results = Stats.record_score () in
  let screen = Dashboard.game_over_screen results (fun () -> reset board) in
  g.screen <- Some screen;
  Html.Manip.appendChild board screen

and watch g board start =
  let* () = Lwt_js.sleep Config.tick in
  if g.over then Lwt.return ()
  else begin
    let elapsed = Clock.now () -. start in
    Stats.time := elapsed;
    Creet.speed_factor := 1. +. elapsed *. Config.acceleration;
    if Creet.healthy_left () then watch g board start
    else begin
      end_game g board;
      Lwt.return ()
    end
  end

let run board main layout =
  let (stats, refresh_stats) = Dashboard.create () in
  let controls =
    Controls.create board
      ~on_reset:(fun () -> reset board)
      ~is_over:(fun () -> !current.over)
  in
  refresh := refresh_stats;
  Html.Manip.insertBefore ~before:board controls;
  Html.Manip.appendChild layout stats;
  start_game board

]
