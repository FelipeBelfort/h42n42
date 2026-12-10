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
  mutable diameter : float;
  mutable last_roll : float;
  mutable special_since : float;
  mutable dragged : bool;
  mutable returning : bool;
  dead : unit Lwt.t;
  kill : unit Lwt.u;
}

let creets : t list ref = ref []

let speed_factor = ref 1.

let scale = ref 1.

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

let count_change c state =
  if c.state = Healthy && state <> Healthy then incr Stats.lost;
  match state with
  | Berserk -> incr Stats.berserk
  | Mean -> incr Stats.mean
  | Healthy | Sick -> ()

let particle c i =
  let angle =
    2. *. Float.pi *. float_of_int i /. float_of_int Config.particles
    +. Random.float 0.5
  in
  let distance = Config.particle_distance *. (0.6 +. Random.float 0.6) in
  let style =
    Printf.sprintf "left: %.1fpx; top: %.1fpx; --dx: %.1fpx; --dy: %.1fpx"
      c.x c.y (distance *. cos angle) (distance *. sin angle)
  in
  let elt =
    Html.To_dom.of_div
      (Html.D.div ~a:[Html.D.a_class ["particle"]; Html.D.a_style style] [])
  in
  Lwt.async (fun () ->
    let* _ = Lwt_js_events.make_event Dom_html.Event.animationend elt in
    Js.Opt.iter elt##.parentNode (fun parent -> Dom.removeChild parent elt);
    Lwt.return ());
  elt

let burst c =
  Js.Opt.iter (Html.To_dom.of_div c.elt)##.parentNode (fun board ->
    for i = 1 to Config.particles do
      Dom.appendChild board (particle c i)
    done)

let set_state c state =
  if c.state = Healthy && state <> Healthy then burst c;
  count_change c state;
  c.state <- state;
  update_class c;
  (match state with
   | Healthy | Sick -> c.diameter <- Config.creet_diameter
   | Mean -> c.diameter <- Config.creet_diameter *. Config.mean_size_factor
   | Berserk -> ());
  (match state with
   | Sick -> c.last_roll <- Clock.now ()
   | Berserk | Mean -> c.special_since <- Clock.now ()
   | Healthy -> ());
  render c

let random_direction () =
  let angle = Random.float (2. *. Float.pi) in
  (cos angle, sin angle)

let create x y =
  let elt = Html.D.div ~a:[Html.D.a_class ["creet"; "healthy"]] [] in
  let (dx, dy) = random_direction () in
  let (dead, kill) = Lwt.wait () in
  let c = { elt; state = Healthy; x; y; dx; dy;
            diameter = Config.creet_diameter; last_roll = 0.;
            special_since = 0.; dragged = false; returning = false;
            dead; kill } in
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

let aim c x y =
  let dx = x -. c.x in
  let dy = y -. c.y in
  let length = sqrt (dx *. dx +. dy *. dy) in
  if length > 0. then begin
    c.dx <- dx /. length;
    c.dy <- dy /. length
  end

let head_back c =
  let b = Config.board in
  let r = c.diameter /. 2. in
  let target_x = Float.min (Float.max c.x r) (float_of_int b.width -. r) in
  let target_y = Float.min (Float.max c.y r) (float_of_int b.height -. r) in
  aim c target_x target_y;
  c.returning <- true

let distance a b =
  let dx = a.x -. b.x in
  let dy = a.y -. b.y in
  sqrt (dx *. dx +. dy *. dy)

let touches a b =
  distance a b <= (a.diameter +. b.diameter) /. 2.

let nearest_healthy c =
  List.fold_left
    (fun best other ->
       if other.state <> Healthy || other.dragged then best
       else
         match best with
         | Some b when distance c b <= distance c other -> best
         | _ -> Some other)
    None !creets

let turn_randomly c =
  if Random.float 1. < Config.turn_chance then begin
    let (dx, dy) = random_direction () in
    c.dx <- dx;
    c.dy <- dy
  end

let chase c =
  match nearest_healthy c with
  | Some target -> aim c target.x target.y
  | None -> turn_randomly c

let speed c =
  let base = Config.creet_speed *. !Settings.current.speed in
  match c.state with
  | Healthy -> base
  | Sick | Berserk | Mean -> base *. Config.sick_speed_factor

let move c =
  if c.returning then begin
    if is_inside c then c.returning <- false
  end
  else if c.state = Mean then chase c
  else turn_randomly c;
  c.x <- c.x +. c.dx *. speed c *. !speed_factor;
  c.y <- c.y +. c.dy *. speed c *. !speed_factor;
  bounce c

let in_river c =
  c.y -. c.diameter /. 2. <= float_of_int Config.board.river_height

let in_hospital c =
  let b = Config.board in
  c.y +. c.diameter /. 2. >= float_of_int (b.height - b.hospital_height)

let heal c =
  incr Stats.saved;
  set_state c Healthy;
  (Html.To_dom.of_div c.elt)##.classList##add (Js.string "healed")

let infect_others c =
  List.iter
    (fun other ->
       if other != c && other.state = Healthy && not other.dragged
          && touches c other
          && Random.float 1. < !Settings.current.infection_chance
       then set_state other Sick)
    !creets

let roll_special c =
  if Clock.now () -. c.last_roll >= Config.roll_interval then begin
    c.last_roll <- Clock.now ();
    let s = !Settings.current in
    let r = Random.float 1. in
    if r < s.berserk_chance then set_state c Berserk
    else if r < s.berserk_chance +. s.mean_chance then set_state c Mean
  end

let stop c =
  if Lwt.is_sleeping c.dead then Lwt.wakeup c.kill ()

let die c =
  incr Stats.died;
  stop c;
  creets := List.filter (fun other -> other != c) !creets;
  let elt = Html.To_dom.of_div c.elt in
  elt##.classList##add (Js.string "dead");
  Lwt.async (fun () ->
    let* _ = Lwt_js_events.make_event Dom_html.Event.animationend elt in
    Html.Manip.removeSelf c.elt;
    Lwt.return ())

let grow c =
  let elapsed = Clock.now () -. c.special_since in
  let growths = Float.floor (elapsed /. Config.berserk_growth_interval) in
  c.diameter <- Config.creet_diameter *. (Config.berserk_growth ** growths);
  if c.diameter >= Config.creet_diameter *. Config.berserk_max_factor then die c

let update_state c =
  match c.state with
  | Healthy -> if in_river c then set_state c Sick
  | Sick -> infect_others c; roll_special c
  | Berserk -> infect_others c; grow c
  | Mean ->
    infect_others c;
    if Clock.now () -. c.special_since >= Config.mean_lifetime then die c

let rec live c =
  if not c.dragged && not !Clock.paused then begin
    move c;
    update_state c;
    render c
  end;
  if Lwt.is_sleeping c.dead then begin
    let* () = Lwt_js.sleep Config.tick in
    live c
  end
  else Lwt.return ()

let can_be_grabbed c =
  match c.state with
  | Healthy | Sick -> true
  | Berserk | Mean -> false

let board_coords board ev =
  let b = Html.To_dom.of_div board in
  let rect = b##getBoundingClientRect in
  let x = (Js.to_float ev##.clientX -. Js.to_float rect##.left) /. !scale
          -. float_of_int b##.clientLeft in
  let y = (Js.to_float ev##.clientY -. Js.to_float rect##.top) /. !scale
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
    if can_be_grabbed c && not !Clock.paused then begin
      Dom.preventDefault ev;
      drag board c ev
    end
    else Lwt.return ())

let spawn board =
  let (x, y) = random_position () in
  let c = create x y in
  Html.Manip.appendChild board c.elt;
  creets := c :: !creets;
  Stats.max_alive := max !Stats.max_alive (List.length !creets);
  Lwt.async (fun () -> live c);
  Lwt.async (fun () -> Lwt.pick [handle_mouse board c; c.dead])

let healthy_left () =
  List.exists (fun c -> c.state = Healthy) !creets

let stop_all () =
  List.iter
    (fun c ->
       stop c;
       c.dragged <- false;
       update_class c)
    !creets

let remove_all () =
  List.iter
    (fun c ->
       stop c;
       Html.Manip.removeSelf c.elt)
    !creets;
  creets := []

]
