# H42N42

> Simulate the life of a population of creatures threatened by a terrifying virus.

![A game in progress](screenshots/game.png)

**Status:** mandatory part complete. Bonuses: control panel (2), statistics and score (4), and graphics (1: images, shadows, particles, rotting death, responsive board). See [Bonuses](#bonuses).

## Description

H42N42 is an interactive browser game written entirely in [OCaml](https://ocaml.org) with the [Ocsigen](https://ocsigen.org) framework. Small creatures called **Creets** live in a land bordered by a river polluted by the H42N42 virus. The player keeps the population alive as long as possible by keeping Creets away from the river and carrying the sick ones to the hospital.

### Objectives

This project is an introduction to client-side web programming in OCaml:

- Run an OCaml program in the browser with the **Js_of_ocaml** compiler
- Generate statically validated HTML with **TyXML** (through **Eliom**)
- Manipulate the DOM and call JavaScript methods from OCaml
- Handle mouse events with `Lwt_js_events`
- Program cooperative threads in monadic style with **Lwt** (one thread per Creet)

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/)
- [Docker Compose](https://docs.docker.com/compose/install/)

Nothing else is needed on the host: OCaml, Eliom and Js_of_ocaml are installed inside the container.

| Component | Version |
|-----------|---------|
| OCaml | 5.5.2 |
| Eliom | 13.0.0 |
| Js_of_ocaml | 6.5.0 |
| Ocsigen Server | 8.0.0 |
| Lwt | 6.1.2 |
| TyXML | 5.0.0 |

The image is built from `ocaml/opam:debian-13-ocaml-5.5`, which exists for both amd64 and arm64.

## Installation

```sh
git clone https://github.com/FelipeBelfort/h42n42.git h42n42
cd h42n42
```

## Running the application

```sh
docker compose up --build
```

The first build installs Eliom and its dependencies and can take several minutes. Later builds reuse that layer and only recompile the project.

If your machine only has the older standalone Compose, use `docker-compose up --build`. Both read the same `docker-compose.yml`.

To stop the application:

```sh
docker compose down
```

### Makefile shortcuts

The Makefile wraps the Docker commands so they do not have to be typed in full:

| Command | Equivalent |
|---------|------------|
| `make up` | `docker compose up --build -d` (builds, then runs in the background) |
| `make down` | `docker compose down` |
| `make logs` | `docker compose logs -f` (follow the server's output; Ctrl+C stops following, not the server) |
| `make dclean` | `docker compose down --remove-orphans` |
| `make dfclean` | `docker compose down --remove-orphans --rmi all` (also deletes the `h42n42` image) |
| `make dre` | `dfclean` then `up` |

`clean`, `fclean` and `re` are the compilation rules (see below). Docker never needs them, since each image build starts from a clean copy of the sources.

## Accessing the application

Open <http://localhost:8080> in a web browser.

## Building without Docker

The compilation rules are the ones the Dockerfile uses inside the container. They can also be run on the host with a local opam switch containing `eliom` and `ocsipersist-sqlite-config`:

| Command | Effect |
|---------|--------|
| `make` / `make all` | Build the application into `local/` |
| `make run` | Build, then start the server on <http://localhost:8080> |
| `make clean` | Remove intermediate build files |
| `make fclean` | Remove everything that was generated |
| `make re` | `fclean` then `all` |

The settings (project name, port, source list, directories) are the variables at the top of the `Makefile`. `h42n42.conf.in` is the Ocsigen Server configuration template the Makefile fills in.

## Game rules

**Goal:** keep at least one healthy Creet alive for as long as possible.

### The world

- The **toxic river** runs along the top of the play area.
- The **hospital** sits at the bottom.
- Creets move in straight lines, sometimes change direction, and bounce off the edges.
- The game starts with 5 Creets. As long as one healthy Creet exists, a new one is born every 3 seconds.
- All Creets speed up over time.

### Contamination

- A Creet that touches the river becomes **sick**: it changes colour and moves 15 % slower.
- A sick Creet touching a healthy one has a 2 % chance per iteration to infect it.
- Every 10 seconds, a sick Creet may turn into a special type, permanently (one draw: 10 % berserk, 10 % mean, 80 % stays sick):

| Type | Chance | Behaviour | Death |
|------|--------|-----------|-------|
| **Berserk** | 10 % | Diameter grows by 10 % every 10 seconds | At 4 times its original diameter |
| **Mean** | 10 % | 15 % smaller, chases the nearest healthy Creet | After 1 minute |

### What the player can do

- **Drag and drop** a Creet anywhere with the mouse, even outside the play area: it walks back in from where it is dropped. A Creet being dragged cannot be infected; dropped in the river, it gets sick.
- **Heal** a sick Creet by dropping it on the hospital (or below it, outside the play area). A sick Creet that wanders into the hospital by itself is not healed.
- Berserk and mean Creets cannot be grabbed or healed.

### Looks (bonus)

Each state has its own picture, shown on a round plate with a coloured border and a shadow. A burst of yellow particles marks each new contamination. A berserk or mean Creet that dies rots in place: it turns brown-green, slumps, gives off stink clouds and fades away.

| State | Picture | Border |
|-------|---------|--------|
| Healthy | Salad | Green |
| Sick | Cheese board | Yellow |
| Berserk | Roast chicken | Purple |
| Mean | Steak | Red |

The board grows or shrinks to fill the window; the game itself does not change.

### Game over

The game ends when no healthy Creet remains: everything freezes and a "GAME OVER" message shows how long the Creets survived. A healthy Creet held by the player still counts. "Play again" starts a new game with the current settings.

### Keyboard shortcuts

| Key | Action |
|-----|--------|
| P | Pause / resume |
| R | Reset (new game with the current settings) |
| S | Hide / show the statistics panel |

### Control panel (bonus)

Above the board, a control panel changes the game while it runs:

- **Sliders:** Creet speed (0.5× to 2× the normal speed), contamination chance, time between births, berserk and mean chances take effect immediately. The number of initial Creets applies from the next game.
- **Difficulty:** Easy, Normal and Hard set all the sliders at once (speed 0.7×, 1× and 1.3×).
- **Pause / Resume** (key **P**): everything freezes, including the timers (sickness draws, berserk growth, mean lifetime, births, survival time). Creets cannot be grabbed while paused. The game also pauses by itself when you switch to another tab or window.
- **Reset** (key **R**): starts a new game with the current settings.

### Statistics and score (bonus)

A panel on the right of the board shows the live statistics and a chart of the population by state. Hide or show it with its button or the **S** key.

| Statistic | Meaning |
|-----------|---------|
| Saved | Sick Creets healed at the hospital |
| Lost | Times a healthy Creet stopped being healthy (river or contact) |
| Efficiency | Saved / (saved + lost) |
| Max alive | Largest number of Creets alive at the same time |
| Berserk seen / Mean seen | Creets that turned berserk / mean |
| Died | Berserk and mean Creets that died |

**Score** = seconds survived × 10 + saved × 50 + efficiency × 500.

The game-over screen shows the final statistics, the details of the score, and the 5 best scores, kept in the browser (`localStorage`) between games.

![The game-over screen](screenshots/game-over.png)

## Bonuses

| Bonus | Status | What is implemented |
|-------|--------|---------------------|
| 1. Advanced graphics | Done | A picture per Creet type, shadows, contamination particles, a green ring on healing, a rotting death animation, a board that scales to the window |
| 2. Control panel | Done | Sliders for speed, contamination, birth rate, initial Creets, berserk and mean chances; Easy / Normal / Hard; pause (also automatic when the page loses focus); reset |
| 3. Sound | Not done | |
| 4. Statistics and score | Done | Live statistics panel with a population chart, score, detailed game-over screen, top-5 leaderboard in `localStorage` |
| 5. Optimised collisions | Not done | |

## Project structure

```
.
├── Dockerfile           # image: OCaml + Eliom, builds the project, starts the server
├── docker-compose.yml   # one service, port 8080
├── Makefile             # settings, build rules (all, clean, fclean, re, run), Docker shortcuts
├── h42n42.conf.in       # Ocsigen Server configuration template
├── src/                 # .eliom source files
│   ├── config.eliom     # game settings (sizes, ...), shared by server and client
│   ├── clock.eliom      # game time, stopped during a pause (client)
│   ├── settings.eliom   # current settings and difficulty presets (client)
│   ├── stats.eliom      # counters, score, leaderboard (client)
│   ├── creet.eliom      # a Creet: states, movement, drag and drop, death (client)
│   ├── dashboard.eliom  # statistics panel, game-over results (client)
│   ├── controls.eliom   # control panel: sliders, presets, pause, reset (client)
│   ├── game.eliom       # births, speed-up, game over (client)
│   └── h42n42.eliom     # the page and the client entry point
├── static/              # files served as-is (CSS, images)
│   ├── css/h42n42.css
│   └── images/          # Creets, river, hospital
├── screenshots/         # pictures used in this README
└── README.md
```

Build output goes to `obj/` (intermediate files, removed by `make clean`) and `local/` (compiled application, generated configuration, server runtime files, removed by `make fclean`). None of it is committed.

## Resources

- [Ocsigen](https://ocsigen.org): Eliom, Js_of_ocaml, Lwt, TyXML documentation
- [Writing a client/server Eliom application](https://ocsigen.org/tuto/latest/application.html)
- [OCaml documentation](https://ocaml.org/docs)

