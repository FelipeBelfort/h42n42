[%%client

open Js_of_ocaml
open Js_of_ocaml_lwt
open Eliom.Content

type slider = {
  name : string;
  unit_text : string;
  min : float;
  max : float;
  step : float;
  get : Settings.t -> float;
  set : Settings.t -> float -> Settings.t;
}

let sliders = [
  { name = "Speed"; unit_text = "×"; min = 0.5; max = 2.; step = 0.1;
    get = (fun s -> s.Settings.speed);
    set = (fun s v -> { s with Settings.speed = v }) };
  { name = "Contamination"; unit_text = " %"; min = 0.; max = 20.; step = 0.5;
    get = (fun s -> s.Settings.infection_chance *. 100.);
    set = (fun s v -> { s with Settings.infection_chance = v /. 100. }) };
  { name = "Birth every"; unit_text = " s"; min = 1.; max = 10.; step = 0.5;
    get = (fun s -> s.Settings.spawn_interval);
    set = (fun s v -> { s with Settings.spawn_interval = v }) };
  { name = "Initial Creets (next game)"; unit_text = ""; min = 1.; max = 20.;
    step = 1.;
    get = (fun s -> float_of_int s.Settings.initial_creets);
    set = (fun s v -> { s with Settings.initial_creets = int_of_float v }) };
  { name = "Berserk chance"; unit_text = " %"; min = 0.; max = 50.; step = 1.;
    get = (fun s -> s.Settings.berserk_chance *. 100.);
    set = (fun s v -> { s with Settings.berserk_chance = v /. 100. }) };
  { name = "Mean chance"; unit_text = " %"; min = 0.; max = 50.; step = 1.;
    get = (fun s -> s.Settings.mean_chance *. 100.);
    set = (fun s v -> { s with Settings.mean_chance = v /. 100. }) };
]

let set_class elt name on =
  let classes = elt##.classList in
  if on then classes##add (Js.string name) else classes##remove (Js.string name)

let slider_row on_change spec =
  let value = Html.D.span ~a:[Html.D.a_class ["value"]] [] in
  let input =
    Html.D.input ~a:[
      Html.D.a_input_type `Range;
      Html.D.Unsafe.string_attrib "min" (Printf.sprintf "%g" spec.min);
      Html.D.Unsafe.string_attrib "max" (Printf.sprintf "%g" spec.max);
      Html.D.a_step (Some spec.step);
    ] ()
  in
  let dom = Html.To_dom.of_input input in
  let show_value v =
    Html.Manip.replaceChildren value
      [Html.D.txt (Printf.sprintf "%g%s" v spec.unit_text)]
  in
  let show () =
    let v = spec.get !Settings.current in
    dom##.value := Js.string (Printf.sprintf "%g" v);
    show_value v
  in
  Lwt.async (fun () ->
    Lwt_js_events.inputs dom (fun _ _ ->
      (match float_of_string_opt (Js.to_string dom##.value) with
       | Some v ->
         Settings.current := spec.set !Settings.current v;
         show_value v
       | None -> ());
      on_change ();
      Lwt.return ()));
  let row =
    Html.D.label ~a:[Html.D.a_class ["slider"]] [
      Html.D.span ~a:[Html.D.a_class ["name"]] [Html.D.txt spec.name];
      value;
      input;
    ]
  in
  (row, show)

let create board ~on_reset ~is_over =
  let presets =
    List.map
      (fun (name, preset) -> (Html.D.button [Html.D.txt name], preset))
      Settings.presets
  in
  let highlight () =
    List.iter
      (fun (button, preset) ->
         set_class (Html.To_dom.of_button button) "active"
           (!Settings.current = preset))
      presets
  in
  let rows = List.map (slider_row highlight) sliders in
  let show_all () =
    List.iter (fun (_, show) -> show ()) rows;
    highlight ()
  in
  let pause_button = Html.D.button [Html.D.txt "Pause (P)"] in
  let reset_button = Html.D.button [Html.D.txt "Reset (R)"] in
  let show_pause () =
    Html.Manip.replaceChildren pause_button
      [Html.D.txt (if !Clock.paused then "Resume (P)" else "Pause (P)")];
    set_class (Html.To_dom.of_div board) "paused" !Clock.paused
  in
  let toggle_pause () =
    if not (is_over ()) then begin
      if !Clock.paused then Clock.resume () else Clock.pause ();
      show_pause ()
    end
  in
  let reset () =
    on_reset ();
    show_pause ()
  in
  let panel =
    Html.D.div ~a:[Html.D.a_class ["controls"]] [
      Html.D.div ~a:[Html.D.a_class ["buttons"]] [
        pause_button;
        reset_button;
        Html.D.span ~a:[Html.D.a_class ["presets"]] (List.map fst presets);
      ];
      Html.D.div ~a:[Html.D.a_class ["sliders"]] (List.map fst rows);
    ]
  in
  let on_click button f =
    Lwt.async (fun () ->
      Lwt_js_events.clicks (Html.To_dom.of_button button) (fun _ _ ->
        f ();
        Lwt.return ()))
  in
  on_click pause_button toggle_pause;
  Lwt.async (fun () ->
    Lwt_js_events.blurs Dom_html.window (fun _ _ ->
      if not !Clock.paused then toggle_pause ();
      Lwt.return ()));
  on_click reset_button reset;
  List.iter
    (fun (button, preset) ->
       on_click button (fun () ->
         Settings.current := preset;
         show_all ()))
    presets;
  Lwt.async (fun () ->
    Lwt_js_events.keydowns Dom_html.document (fun ev _ ->
      if not (Js.to_bool ev##.ctrlKey) && not (Js.to_bool ev##.metaKey) then begin
        match Dom_html.Keyboard_code.of_event ev with
        | Dom_html.Keyboard_code.KeyP -> toggle_pause ()
        | Dom_html.Keyboard_code.KeyR -> reset ()
        | _ -> ()
      end;
      Lwt.return ()));
  show_all ();
  panel

]
