[%%shared
open Eliom.Lib
open Eliom.Content
open Html.D
]

module H42n42_app =
  Eliom.Registration.App (
  struct
    let application_name = "h42n42"
    let global_data_path = None
  end)

let main_service =
  Eliom.Service.create
    ~path:(Eliom.Service.Path [])
    ~meth:(Eliom.Service.Get Eliom.Parameter.unit)
    ()

let px n = Printf.sprintf "%dpx" n

let board () =
  let b = Config.board in
  div ~a:[a_class ["board"];
          a_style ("width: " ^ px b.width ^ "; height: " ^ px b.height)] [
    div ~a:[a_class ["river"]; a_style ("height: " ^ px b.river_height)]
      [span [txt "Toxic river"]];
    div ~a:[a_class ["hospital"]; a_style ("height: " ^ px b.hospital_height)]
      [span [txt "Hospital"]];
  ]

let%client start board main layout =
  Random.self_init ();
  Game.run board main layout

let () =
  H42n42_app.register
    ~service:main_service
    (fun () () ->
       let b = board () in
       let main = div ~a:[a_class ["main"]] [b] in
       let layout = div ~a:[a_class ["game"]] [main] in
       let _ = [%client (start ~%b ~%main ~%layout : unit)] in
       Lwt.return
         (Eliom.Tools.F.html
            ~title:"H42N42"
            ~css:[["css";"h42n42.css"]]
            (body [
              h1 [txt "H42N42"];
              layout;
            ])))
