[%%client

open Js_of_ocaml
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

let show_game_over board seconds =
  let button = Html.D.button [Html.D.txt "Play again"] in
  let message =
    Printf.sprintf "The Creets survived for %d seconds" (int_of_float seconds)
  in
  let screen =
    Html.D.div ~a:[Html.D.a_class ["game-over"]] [
      Html.D.h2 [Html.D.txt "GAME OVER"];
      Html.D.p [Html.D.txt message];
      button;
    ]
  in
  Html.Manip.appendChild board screen;
  Lwt.async (fun () ->
    Lwt_js_events.clicks (Html.To_dom.of_button button) (fun _ _ ->
      Dom_html.window##.location##reload;
      Lwt.return ()))

let rec watch board start =
  let* () = Lwt_js.sleep Config.tick in
  let elapsed = Creet.now () -. start in
  Creet.speed_factor := 1. +. elapsed *. Config.acceleration;
  if Creet.healthy_left () then watch board start
  else begin
    over := true;
    Creet.stop_all ();
    show_game_over board elapsed;
    Lwt.return ()
  end

let run board =
  for _i = 1 to Config.initial_creets do
    Creet.spawn board
  done;
  Lwt.async (fun () -> spawner board);
  watch board (Creet.now ())

]
