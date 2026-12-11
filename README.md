# UNLV F1TENTH Platform

This repository sets up and manages the F1TENTH cars for *CS440: Autonomous Racing* at UNLV. It replaces the old Xavier NX / ROS2 Foxy (end-of-life was June 2023) setup with ROS2 Jazzy (end-of-life is 2029) on the Jetson Orin Nano, and provides a simple roadmap to upgrade to Lyrical.

It also provides a simplified workflow for student setup, testing deployment.

- **Students:** start with the [student guide](docs/student-guide.md).
- **TAs:** start with the [TA guide](docs/ta-guide.md).

## What it does

- **Student setup is fast.** Students install [pixi](https://pixi.prefix.dev), clone the first lab shell, run `pixi shell`, and have a fully-working ROS2 Jazzy environment with native performance, graphics and CUDA support. In the shell, `go` runs their package in a simulator, `deploy` sends their package and its dependencies to the car, and `drive` runs their package on the car.
- **Reproducible environments.** With `pixi.lock` committed, every team member and every deployment runs the same package versions, without containerization. 
- **Build on the laptop, run on the car.** `deploy` packs the team's workspace, `rsync`s to the car, unpacks it, and atomically switches them to the new environment. Students spend time on the car racing, not building. Pixi never runs on the car, so the performance is still native.
- **Declarative provisioning.** One config file describes every car and every team. The setup scripts configure each car from first boot over the USB-C connection (updates, Wi-Fi with automatic rollback, team accounts). The scripts are idempotent, so you just re-run the setup after changing the config.
- **Sharing a car.** We give each team its own account on the car and a unique `ROS_DOMAIN_ID`, so each team's ROS traffic is isolated. A lock lets only one team onto the car at a time. If a team's connection drops, or they log out, the car automatically frees itself for others within about a minute.

|               | Before                                                                       | After                                                                                  |
| ------------- | ---------------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| Compute       | Jetson Xavier NX (end-of-life)                                               | Jetson Orin Nano                                                                       |
| ROS2          | Foxy                                                                         | Jazzy                                                                                  |
| Environment   | System-wide install or Docker                                                | RoboStack via pixi, nothing installed system-wide, environments don't touch each other |
| Setup         | up to 3 weeks in some cases                                                  | one class session, about 1-3 hours                                                     |
| Visualization | RViz over VNC                                                                | Foxglove or RViz directly on your machine                                              |
| Deploy        | `scp` > `ssh` > `colon build` > `source install/setup.sh`                    | `pixi run deploy` on your machine                                                      |
| Drive         | `ssh` > `ros2 launch stack stack_launch.py` > `ros2 launch my_pkg launch.py` | `pixi run drive` on your machine                                                       |
| Provisioning  | Everything by hand                                                           | `./remote-setup.sh CAR`                                                                |

## Status

Ready for the next offering of CS440.

**Ready for ROS2 Lyrical:** ROS2 Lyrical is [only released with tier 1 support on Ubuntu 26.04](https://docs.ros.org/en/lyrical/Releases/lyrical/supported-platforms.html), and Jetson Linux for the Orin is [only released on Ubuntu 24.04](https://docs.nvidia.com/jetson/archives/r39.2.2/DeveloperGuide/index.html). Normally, using Lyrical on Ubuntu 24.04 would mean compiling from source, but with RoboStack/pixi, upgrading is just as simple as changing `jazzy` to `lyrical`.

## Related

- [f1tenth_system](https://github.com/iskarian/f1tenth_system): car stack installed by `f1tenth_platform`
- [f1tenth/f1tenth_system](https://github.com/f1tenth/f1tenth_system): the upstream car stack
- [f1tenth-dev-tools](https://github.com/iskarian/f1tenth-dev-tools): the Docker and Nix simulator tooling I built while taking CS 440; superseded by this

# 
