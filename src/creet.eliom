[%%client

open Js_of_ocaml
open Eliom.Content
open Js_of_ocaml_lwt
open Lwt.Syntax

type state = Healthy | Sick | Berserk | Mean

type t = {
  elt : Html_types.div Html.elt;
  mutable state : state;
  mutable x : float;
  mutable y : float;
  mutable dx : float;
  mutable dy : float;
  mutable speed : float;
  mutable diameter : float;
  mutable last_roll : float;
  mutable dragged : bool;
  mutable returning : bool;
}

let creets : t list ref = ref []

let now () = Js.to_float (new%js Js.date_now)##getTime /. 1000.

let px v = Js.string (Printf.sprintf "%.2fpx" v)

let render c =
  let style = (Html.To_dom.of_div c.elt)##.style in
  let r = c.diameter /. 2. in
  style##.left := px (c.x -. r);
  style##.top := px (c.y -. r);
  style##.width := px c.diameter;
  style##.height := px c.diameter

let class_of_state = function
  | Healthy -> "healthy"
  | Sick -> "sick"
  | Berserk -> "berserk"
  | Mean -> "mean"

let update_class c =
  let dragged = if c.dragged then " dragged" else "" in
  (Html.To_dom.of_div c.elt)##.className :=
    Js.string ("creet " ^ class_of_state c.state ^ dragged)

let set_state c state =
  c.state <- state;
  update_class c;
  (match state with
   | Healthy -> c.speed <- Config.creet_speed
   | Sick | Berserk | Mean ->
     c.speed <- Config.creet_speed *. Config.sick_speed_factor);
  (match state with
   | Healthy | Sick -> c.diameter <- Config.creet_diameter
   | Mean -> c.diameter <- Config.creet_diameter *. Config.mean_size_factor
   | Berserk -> ());
  if state = Sick then c.last_roll <- now ();
  render c

let random_direction () =
  let angle = Random.float (2. *. Float.pi) in
  (cos angle, sin angle)

let create x y =
  let elt = Html.D.div ~a:[Html.D.a_class ["creet"; "healthy"]] [] in
  let (dx, dy) = random_direction () in
  let c = { elt; state = Healthy; x; y; dx; dy; speed = Config.creet_speed;
            diameter = Config.creet_diameter; last_roll = 0.;
            dragged = false; returning = false } in
  render c;
  c

let random_position () =
  let b = Config.board in
  let r = Config.creet_diameter /. 2. in
  let min_y = float_of_int b.river_height +. r in
  let max_y = float_of_int (b.height - b.hospital_height) -. r in
  let x = r +. Random.float (float_of_int b.width -. 2. *. r) in
  let y = min_y +. Random.float (max_y -. min_y) in
  (x, y)

let bounce c =
  let b = Config.board in
  let r = c.diameter /. 2. in
  let max_x = float_of_int b.width -. r in
  let max_y = float_of_int b.height -. r in
  if c.x < r then c.dx <- Float.abs c.dx;
  if c.x > max_x then c.dx <- -. Float.abs c.dx;
  if c.y < r then c.dy <- Float.abs c.dy;
  if c.y > max_y then c.dy <- -. Float.abs c.dy

let is_inside c =
  let b = Config.board in
  let r = c.diameter /. 2. in
  c.x >= r && c.x <= float_of_int b.width -. r
  && c.y >= r && c.y <= float_of_int b.height -. r

let head_back c =
  let b = Config.board in
  let r = c.diameter /. 2. in
  let target_x = Float.min (Float.max c.x r) (float_of_int b.width -. r) in
  let target_y = Float.min (Float.max c.y r) (float_of_int b.height -. r) in
  let dx = target_x -. c.x in
  let dy = target_y -. c.y in
  let distance = sqrt (dx *. dx +. dy *. dy) in
  c.dx <- dx /. distance;
  c.dy <- dy /. distance;
  c.returning <- true

let move c =
  if c.returning then begin
    if is_inside c then c.returning <- false
  end
  else if Random.float 1. < Config.turn_chance then begin
    let (dx, dy) = random_direction () in
    c.dx <- dx;
    c.dy <- dy
  end;
  c.x <- c.x +. c.dx *. c.speed;
  c.y <- c.y +. c.dy *. c.speed;
  bounce c

let touches a b =
  let dx = a.x -. b.x in
  let dy = a.y -. b.y in
  sqrt (dx *. dx +. dy *. dy) <= (a.diameter +. b.diameter) /. 2.

let in_river c =
  c.y -. c.diameter /. 2. <= float_of_int Config.board.river_height

let in_hospital c =
  let b = Config.board in
  c.y +. c.diameter /. 2. >= float_of_int (b.height - b.hospital_height)

let heal c =
  set_state c Healthy;
  (Html.To_dom.of_div c.elt)##.classList##add (Js.string "healed")

let infect_others c =
  List.iter
    (fun other ->
       if other != c && other.state = Healthy && not other.dragged
          && touches c other
          && Random.float 1. < Config.infection_chance
       then set_state other Sick)
    !creets

let roll_special c =
  if now () -. c.last_roll >= Config.roll_interval then begin
    c.last_roll <- now ();
    let r = Random.float 1. in
    if r < Config.berserk_chance then set_state c Berserk
    else if r < Config.berserk_chance +. Config.mean_chance then set_state c Mean
  end

let update_state c =
  match c.state with
  | Healthy -> if in_river c then set_state c Sick
  | Sick -> infect_others c; roll_special c
  | Berserk | Mean -> infect_others c

let rec live c =
  if not c.dragged then begin
    move c;
    update_state c;
    render c
  end;
  let* () = Lwt_js.sleep Config.tick in
  live c

let can_be_grabbed c =
  match c.state with
  | Healthy | Sick -> true
  | Berserk | Mean -> false

let board_coords board ev =
  let b = Html.To_dom.of_div board in
  let rect = b##getBoundingClientRect in
  let x = Js.to_float ev##.clientX -. Js.to_float rect##.left
          -. float_of_int b##.clientLeft in
  let y = Js.to_float ev##.clientY -. Js.to_float rect##.top
          -. float_of_int b##.clientTop in
  (x, y)

let drag board c ev =
  let (mx, my) = board_coords board ev in
  let offset_x = c.x -. mx in
  let offset_y = c.y -. my in
  let follow ev =
    let (mx, my) = board_coords board ev in
    c.x <- mx +. offset_x;
    c.y <- my +. offset_y;
    render c
  in
  c.dragged <- true;
  update_class c;
  let* () =
    Lwt.pick [
      Lwt_js_events.mousemoves Dom_html.document (fun ev _ ->
        follow ev;
        Lwt.return ());
      (let* ev = Lwt_js_events.mouseup Dom_html.document in
       follow ev;
       Lwt.return ());
    ]
  in
  c.dragged <- false;
  update_class c;
  if not (is_inside c) then head_back c;
  if c.state = Sick && in_hospital c then heal c;
  Lwt.return ()

let handle_mouse board c =
  Lwt_js_events.mousedowns (Html.To_dom.of_div c.elt) (fun ev _ ->
    if can_be_grabbed c then begin
      Dom.preventDefault ev;
      drag board c ev
    end
    else Lwt.return ())

let spawn board =
  let (x, y) = random_position () in
  let c = create x y in
  Html.Manip.appendChild board c.elt;
  creets := c :: !creets;
  Lwt.async (fun () -> live c);
  Lwt.async (fun () -> handle_mouse board c)

]
