[%%client

type t = {
  speed : float;
  infection_chance : float;
  spawn_interval : float;
  initial_creets : int;
  berserk_chance : float;
  mean_chance : float;
}

let normal = {
  speed = Config.creet_speed;
  infection_chance = Config.infection_chance;
  spawn_interval = Config.spawn_interval;
  initial_creets = Config.initial_creets;
  berserk_chance = Config.berserk_chance;
  mean_chance = Config.mean_chance;
}

let easy = {
  speed = 2.;
  infection_chance = 0.01;
  spawn_interval = 2.;
  initial_creets = 8;
  berserk_chance = 0.05;
  mean_chance = 0.05;
}

let hard = {
  speed = 4.;
  infection_chance = 0.04;
  spawn_interval = 5.;
  initial_creets = 3;
  berserk_chance = 0.2;
  mean_chance = 0.2;
}

let presets = [("Easy", easy); ("Normal", normal); ("Hard", hard)]

let current = ref normal

]
