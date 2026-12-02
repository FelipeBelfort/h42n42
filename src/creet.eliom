[%%client

open Js_of_ocaml
open Eliom.Content
open Lwt.Syntax

type t = {
  elt : Html_types.div Html.elt;
  mutable x : float;
  mutable y : float;
  mutable dx : float;
  mutable dy : float;
  mutable speed : float;
  mutable diameter : float;
}

let px v = Js.string (Printf.sprintf "%.2fpx" v)

let render c =
  let style = (Html.To_dom.of_div c.elt)##.style in
  let r = c.diameter /. 2. in
  style##.left := px (c.x -. r);
  style##.top := px (c.y -. r);
  style##.width := px c.diameter;
  style##.height := px c.diameter

let random_direction () =
  let angle = Random.float (2. *. Float.pi) in
  (cos angle, sin angle)

let create x y =
  let elt = Html.D.div ~a:[Html.D.a_class ["creet"; "healthy"]] [] in
  let (dx, dy) = random_direction () in
  let c = { elt; x; y; dx; dy; speed = Config.creet_speed;
            diameter = Config.creet_diameter } in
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

let spawn board =
  let (x, y) = random_position () in
  let c = create x y in
  Html.Manip.appendChild board c.elt;
  c

let bounce c =
  let b = Config.board in
  let r = c.diameter /. 2. in
  let max_x = float_of_int b.width -. r in
  let max_y = float_of_int b.height -. r in
  if c.x < r then begin c.x <- r; c.dx <- Float.abs c.dx end;
  if c.x > max_x then begin c.x <- max_x; c.dx <- -. Float.abs c.dx end;
  if c.y < r then begin c.y <- r; c.dy <- Float.abs c.dy end;
  if c.y > max_y then begin c.y <- max_y; c.dy <- -. Float.abs c.dy end

let move c =
  if Random.float 1. < Config.turn_chance then begin
    let (dx, dy) = random_direction () in
    c.dx <- dx;
    c.dy <- dy
  end;
  c.x <- c.x +. c.dx *. c.speed;
  c.y <- c.y +. c.dy *. c.speed;
  bounce c

let rec live c =
  move c;
  render c;
  let* () = Js_of_ocaml_lwt.Lwt_js.sleep Config.tick in
  live c

]
