# f1tenth_platform

This repo sets up and runs the UNLV F1TENTH cars (Jetson Orin Nano) for the autonomous racing course. It has the scripts TAs use to install and configure a car, and the `f1` tool and lab template students use to run their labs in the simulator on their laptops and then on a car. Everything is installed with pixi, so neither the cars nor the students' laptops need a system install of ROS.

- **TAs:** [TA guide](docs/ta-guide.md)
- **Students:** [Student guide](docs/student-guide.md)

## How it fits together

- `remote-setup.sh` runs on the TA's laptop. It builds the car stack (`f1tenth_system`, from `STACK_REPO` in `config`) for the car with pixi and packs it. Then it copies the pack and this repo to the car and runs `setup.sh` there.
- `setup.sh` makes the car match `config`. It creates the team accounts from `TEAMS` (each with its own `ROS_DOMAIN_ID`), sets up the Wi-Fi, unpacks the stack to `/opt/f1tenth-unlv`, and installs the car's tools (`f1-stack`, `f1-run`, `wifi-connect`, `setup-controller` and `pixi-unpack`). The car has no pixi.
- `f1 init` (in `f1/`) sets up a lab with a `pixi.toml` and `tools/`. Students run the lab in the simulator on their laptops with pixi.
- `pixi run deploy` builds and packs the lab for the car, then sends it to the team's `~/f1` on the car.
- `pixi run drive` deploys, then runs `f1-run` on the car over ssh. `f1-run` takes the car's lock (one team at a time), starts the stack, then starts the team's launch file.
