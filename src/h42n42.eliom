[%%shared
open Eliom.Lib
open Eliom.Content
open Html.D
]

(* The application: a service registered with [App] also ships the
   client-side program (the compiled JavaScript) with the page. *)
module H42n42_app =
  Eliom.Registration.App (
  struct
    let application_name = "h42n42"
    let global_data_path = None
  end)

(* The page at "/", taking no parameters. *)
let main_service =
  Eliom.Service.create
    ~path:(Eliom.Service.Path [])
    ~meth:(Eliom.Service.Get Eliom.Parameter.unit)
    ()

(* Client-side code: compiled to JavaScript by Js_of_ocaml and run by the
   browser when the page loads. *)
let%client () =
  Js_of_ocaml.Console.console##log
    (Js_of_ocaml.Js.string "H42N42: OCaml is running in the browser")

let () =
  H42n42_app.register
    ~service:main_service
    (fun () () ->
       Lwt.return
         (Eliom.Tools.F.html
            ~title:"H42N42"
            ~css:[["css";"h42n42.css"]]
            Html.F.(body [
              h1 [txt "Hello, H42N42!"];
            ])))
