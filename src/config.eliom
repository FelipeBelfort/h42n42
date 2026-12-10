[%%shared

  type board = {
    width : int;
    height : int;
    river_height : int;
    hospital_height : int;
  }

  (* board pixels; the board is scaled to fit the window *)
  let board_width = 800
  let board_height = 600

  let board = {
    width = board_width;
    height = board_height;
    river_height = board_height / 10;
    hospital_height = board_height * 2 / 15;
  }

  let unit_size = float_of_int board_height

  let initial_creets = 5
  let creet_diameter = unit_size *. 0.08
  let tick = 0.02                         (* seconds between two steps *)
  let creet_speed = unit_size *. 0.005    (* per step, at speed 1x *)
  let turn_chance = 0.004    (* per step *)

  let sick_speed_factor = 0.85
  let mean_size_factor = 0.85
  let infection_chance = 0.02  (* per step, while touching *)
  let roll_interval = 10.      (* seconds between two berserk/mean draws *)
  let berserk_chance = 0.1
  let mean_chance = 0.1

  let berserk_growth = 1.1             (* diameter factor per growth *)
  let berserk_growth_interval = 10.    (* seconds *)
  let berserk_max_factor = 4.          (* dies at this size *)
  let mean_lifetime = 60.              (* seconds *)

  let spawn_interval = 3.      (* seconds between two births *)
  let acceleration = 0.005     (* speed factor gained per second *)

  let particles = 10           (* dots in a contamination burst *)
  let particle_distance = unit_size *. 0.05

  let stats_refresh = 0.25     (* seconds between two dashboard updates *)
  let points_per_second = 10
  let points_per_save = 50
  let efficiency_points = 500  (* for a perfect saved / (saved + lost) ratio *)
  let leaderboard_size = 5

]
