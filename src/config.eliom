[%%shared

  type board = {
    width : int;
    height : int;
    river_height : int;
    hospital_height : int;
  }

  (* pixels *)
  let board = {
    width = 800;
    height = 600;
    river_height = 60;
    hospital_height = 80;
  }

  let creet_diameter = 30.   (* pixels *)
  let tick = 0.02            (* seconds between two steps *)
  let creet_speed = 3.       (* pixels per step *)
  let turn_chance = 0.004    (* per step *)

]
