# TA Guide

This guide covers installing, configuring, and maintaining the cars.

- **Setting up a new car:** start at [Getting Started](#getting-started).
- **Starting a new semester:** see [Setting up for a semester](#setting-up-for-a-semester).
- **Can't reach a car:** see [Connecting to the Jetson](#connecting-to-the-jetson).
- **Changing one thing on a car:** see [How do I...](#how-do-i).

## Getting Started

### You will need...

- Jetson Orin Nano
- 16GB or larger USB drive
- DisplayPort cable, compatible monitor, and USB keyboard *(if this is infeasible, see [What if I don't have a compatible monitor/keyboard?](#what-if-i-dont-have-a-compatible-monitorkeyboard))*
- USB-C cable
- A Linux laptop with [pixi](https://pixi.prefix.dev/latest/installation/), `git`, `ssh`, and `curl`

### Install Jetson Linux

The Jetson Orin dev kit does not come with an operating system pre-installed, so you must first install NVIDIA's Jetson Linux.

**For full step-by-step instructions, including photos, see [the official Jetson Orin Nano quick start guide](https://docs.nvidia.com/jetson/orin-nano-devkit/user-guide/latest/quick_start.html). This section is a highly abbreviated summary, for reference only.**

1. Using your PC, download [the Jetpack ISO Image](https://developer.nvidia.com/embedded/jetson-linux-archive) for Jetson Linux 39.2.1 (used in this guide) or later.
2. Create a bootable USB disk from the image (use Balena Etcher or your favorite tool).
3. Connect the Jetson to a monitor and USB keyboard.
4. Plug the USB drive into the Jetson.
5. Plug in the Jetson's power cable and press `ESC` repeatedly until a menu appears. Select `Boot Manager`, then your USB drive.
6. **If the installer asks to update the firmware, press `y`.** The Jetson may reboot several times while updating the firmware.
7. At the menu, select `Install Jetson ISO r39.*`, then select `Install on NVMe`.
8. When setup is finished, the Jetson will reboot into the first-time setup wizard. Remove the USB drive.
9. Proceed with the first-time setup wizard. **Do not connect to any network.** Write down the hostname you enter. Set the username to `f1`, and record the password you enter.
10. When you are presented with a login prompt, the install is complete. Continue on to configuring the system.

### Configure the system

1. Connect the Jetson to your laptop with the USB-C cable. If you can, share your laptop's internet with it. See [Connect via USB-C](#connect-via-usb-c).
2. On your laptop, open a terminal in this directory.
3. Copy `config.example` to `config`, and edit it. Each option is explained in the file. At minimum, set the Wi-Fi network (`WIFI_SSID`, `WIFI_PASS`). Leave `TEAMS` empty for now (`TEAMS=()`). See [Setting up for a semester](#setting-up-for-a-semester) for teams. Git ignores `config`, since it holds passwords.
4. Run, with the car's hostname instead of `vader`:
   ```shell
   ./remote-setup.sh vader
   ```
5. Follow the prompts. You will be asked for the `f1` password once, to copy your SSH key.
6. At the end, setup offers to pair a controller. If you don't have one now, say no. See [Changing a controller](#changing-a-controller) to do it later.
7. Reboot the car. It joins the Wi-Fi network from `config`.

`remote-setup.sh` looks for the car at `vader.local`, then at `192.168.55.1` (USB-C). If it can't find the car, give the address yourself:
```shell
./remote-setup.sh vader --addr 192.168.55.1
```

If the car has no internet, setup notices and skips the apt steps. If you could not share your internet with it, you can also say so up front:
```shell
./remote-setup.sh vader --offline
```

To change anything later, see [Changing settings](#changing-settings).

## Connecting to the Jetson

### Connect via USB-C

Plug the USB-C cable into the Jetson and your laptop. The Jetson is `192.168.55.1`, and it gives your laptop `192.168.55.100` over DHCP. <!-- TODO: test the DHCP from a laptop with no manual address -->

#### SSH

Use the car's hostname with `.local`, or its USB-C address:
```shell
ssh f1@vader.local
ssh f1@192.168.55.1
```
The hostname works over USB-C and over Wi-Fi (if the network allows mDNS). If `vader.local` gives `Invalid argument`, add `-4` (it can resolve to an IPv6 address ssh can't use).

#### What if SSH doesn't connect?

Wait a minute after the Jetson boots for the link to initialize. Then check your laptop's side:
```shell
ip addr
```
The Jetson shows up as a new `enp...` or `usb0` interface. If it has no `192.168.55.100` address, you'll have to give it one.

- **Ubuntu (GUI):** *Settings* → *Network* → the new wired connection → *IPv4* → *Manual*. Address `192.168.55.100`, netmask `255.255.255.0`, no gateway. <!-- TODO: check on a real Ubuntu desktop -->
- **Linux (other):** as root, with the interface name instead of `IFACE`:
  ```shell
  ip link set IFACE up
  ip addr add 192.168.55.100/24 dev IFACE
  ```
  This lasts until you unplug the cable or reboot the laptop.

To check that it worked, `ping 192.168.55.1`, then try SSH again.

#### Share internet from your laptop or phone

With your laptop or phone connected via the USB-C port on the Jetson:

- **Ubuntu (GUI):** *Settings* → *Network* → the Jetson's wired connection → *IPv4* → *Shared to other computers*. <!-- TODO: check on Ubuntu. Does the address stay 192.168.55.100? -->
- **Linux (other):** enable IP forwarding and NAT from the Jetson's interface to your internet interface. <!-- TODO: exact commands -->
- **Android:** enable *USB tethering*.

## Setting up for a semester

Each team has one account on one car and a unique `ROS_DOMAIN_ID` (0 to 100). Since we need ROS traffic to cross machines, unique domain IDs prevent crosstalk.

1. In `config`, set `DEFAULT_TEAM_PASS` and add one `TEAMS` line per team, as `car:username:id`:
   ```shell
   DEFAULT_TEAM_PASS="..."
   TEAMS=(
       "vader:team1:1"
       "vader:team2:2"
   )
   ```
   Usernames and IDs must be unique across all cars.
2. Re-run `./remote-setup.sh CAR` for each car. Your laptop must be on the same Wi-Fi network as the car, or connected via USB-C.
3. Give each team their username, car, and `DEFAULT_TEAM_PASS`. They must change the password at first login. The student workspace will pick up their domain ID.

**Add and remove team accounts only through `TEAMS`.** Setup deletes any student account that is no longer in `TEAMS`, including any you may create on the car manually.

<!-- TODO: other checklist items. Ideas: remove last semester's teams; check each car's controller; check the Wi-Fi network still works; update the stack (STACK_BRANCH). -->

## How do I...

### Changing the Wi-Fi network

The permanent network comes from `config`. Edit `WIFI_SSID` and `WIFI_PASS` and re-run `./remote-setup.sh CAR`.

To join another network until the next reboot, log in to the car as the admin account and run:
```shell
wifi-connect SSID
```
If the car doesn't successfully connect in 30 seconds, or you press Ctrl-C, it goes back to the network in `config`. **The Jetson Orin Nano only supports WPA/WPA2 networks.**

### Changing settings

Edit `config` and re-run `./remote-setup.sh CAR`. The setup is declarative, so it will change the car's state to match the config. Existing team passwords are left alone.

### Changing a controller

Re-run `./remote-setup.sh CAR` and pair the controller at the end. This works offline.

Or, on the car:
```shell
sudo setup-controller
```

The setup asks whether to forget the old controllers first, then it will guide you through pairing the controller.

### Test the stack on the bench

Put the car on a stand, with the wheels off the ground. Log in to the car and run:
```shell
f1tenth-unlv
```
Press Ctrl-C to stop it.

This starts the car's drivers and teleop: the VESC (motor and steering), the Hokuyo lidar, the controller, and the mux that chooses between the controller and autonomous commands. Nothing moves unless you hold a button on the controller (see [Driving controls](#driving-controls)).

If a device isn't plugged in, its node logs errors and the rest keeps running.

To check that it is running, in another terminal:
```shell
ros2 topic list
ros2 topic echo /scan --once
```
<!-- TODO: how to get ros2 on the car outside f1tenth-unlv (source /opt/f1tenth-unlv/activate.sh?) -->

The admin account can run it too. It has the hardware groups (`dialout`, `input`) but no file in `/etc/f1tenth/ros-env/`, so it runs with ROS's default domain ID (0). A team with ID 0 would see it. <!-- TODO: not tested as admin. Run 7 tested it as a team account. Maybe give TEAMS IDs from 1. -->

### Run the stack on the car

From your laptop, as a team account:
```shell
ssh team1@vader.local f1tenth-unlv
```
The stack uses that team's `ROS_DOMAIN_ID`. To see the car from your laptop (RViz, Foxglove, or `ros2 topic`), set the same `ROS_DOMAIN_ID` there.

Each part has a config file. Give your own with launch arguments:
```shell
f1tenth-unlv vesc_config:=/home/team1/config/vesc.yaml
```
The arguments are `vesc_config`, `sensors_config`, `joy_config`, and `mux_config`. The defaults are in `f1tenth_system/f1tenth_stack/config`.

<!-- TODO: untested with real hardware plugged in -->

## Driving controls

With the stack running and a controller paired:

- **Hold L1** and use the sticks to drive by hand.
- **Hold R1** to let the car follow commands on `/drive` (a student's node). Let go to stop.
- The controller always wins over `/drive`.

## Installed tools

Setup installs these on every car:

- `f1tenth-unlv`: starts the car stack. See [Test the stack on the bench](#test-the-stack-on-the-bench).
- `wifi-connect`: joins a Wi-Fi network until reboot. See [Changing the Wi-Fi network](#changing-the-wi-fi-network).
- `setup-controller`: pairs a PS4/PS5 controller. See [Changing a controller](#changing-a-controller).

## Troubleshooting

### Controller doesn't work

```shell
ls /dev/input # "controller" should be listed
evtest  # press buttons to confirm
```
If it isn't listed, pair it again. See [Changing a controller](#changing-a-controller).

### Wi-Fi won't connect

The Jetson Orin Nano only supports WPA/WPA2 networks. If you are sure the password is correct, check the antenna connection, try another network, or connect via USB-C (see [Connect via USB-C](#connect-via-usb-c)).

### What if I don't have a compatible monitor/keyboard?

If you have an HDMI monitor, use a DisplayPort-to-HDMI cable.

If you don't have a monitor at all, use a 3.3V UART debugger for installation up until initial setup, then use a USB-C cable for the rest. See [UART](#uart).

## Appendix

### Hardware

- Hokuyo lidar: Lidar is `192.168.0.10:10940`. We assign the Jetson `192.168.0.1`.
- USB-C: the Jetson is `192.168.55.1`, your laptop `192.168.55.100`.
- Wi-Fi: `wlP1p1s0`, address from the network's DHCP.
- VESC: symlinked to `/dev/sensors/vesc`.
- Controller: `/dev/input/js0`, symlinked to `/dev/input/controller`.

**Boot in recovery mode**: Put a jumper across pins 9 and 10.

**Restart while on**: Put a jumper across pins 7 and 8.

### UART

Use a 3.3V UART ([like this](https://www.amazon.com/dp/B0CX55K4RG)) to connect your computer directly to the Jetson:

| Jetson      | UART |
| ----------- | ---- |
| RXD (pin 3) | TX   |
| TXD (pin 4) | RX   |
| GND (pin 7) | GND  |

Unlike the USB-C connection, this terminal exposes the UEFI firmware and boot menu. However, it does NOT provide access to first-time setup.

Open a serial terminal to the device (`/dev/ttyUSB*`):
```shell
# sudo is unnecessary if your user is in the `dialout` group
sudo screen /dev/ttyUSB0
```

The USB-C port has a serial terminal too, at `/dev/ttyACM*`, once the system boots.

### Pairing a controller by hand

Use this if `setup-controller` doesn't work.

Open a terminal and run:
```shell
bluetoothctl
```
At the `[bluetoothctl]>` prompt, run:
```
agent on
default-agent
power on
scan on
```
Now put the controller in pairing mode. Many lines will scroll by. Look for one like this:
```
[NEW] Device AC:FD:93:14:25:D3 Wireless Controller
```
Note its MAC address, then run:
```shell
trust MAC_ADDRESS
pair MAC_ADDRESS
connect MAC_ADDRESS
```
Check it with `ls /dev/input` and `evtest` (see [Controller doesn't work](#controller-doesnt-work)).

### How the stack is set up for students

- The car stack is unpacked to `/opt/f1tenth-unlv`. It is owned by root and shared by all teams. `f1tenth-unlv` runs it.
- Each team account has `/etc/f1tenth/ros-env/TEAM`, which sets its `ROS_DOMAIN_ID`. It's owned by root, so the team can read it but not change it. Login shells read it through `/etc/profile.d/ros-env.sh`, and `f1tenth-unlv` reads it directly.
- **`ssh car 'cmd'` is not a login shell, so it does not set `ROS_DOMAIN_ID`.**
- <!-- TODO: where a student's deployed project lives and how it uses the shared stack. Depends on the student workflow. -->

# Student guide

<!-- NOT FINAL. The f1tenth_student workflow (task names, deploy and run steps) is still being decided. Everything below is a skeleton. Command names are placeholders. -->

## Getting started

1. Download the `f1tenth_student` repo:
   ```shell
   git clone TODO-URL
   ```
2. Install pixi from [the pixi installation page](https://pixi.prefix.dev/latest/installation/).
3. In the repo, run `pixi install`.

Pixi is a package manager based on Conda, like `apt` or `pip`, and it replaces `rosdep`. In Pixi, each environment is self-contained, so you can deploy *many different environments* side-by-side. See [Using Pixi for Robotics](https://pixi.prefix.dev/latest/robotics/) for a brief ROS-focused introduction, or [First Workspace](https://pixi.prefix.dev/latest/first_workspace/) for general usage information.

(Optional: with [direnv](TODO-link), your shell picks up the pixi environment when you `cd` into the repo.)

Note that this course supports Linux. A Mac or WSL may work, but you are on your own.

## Run your first project locally

<!-- TODO: depends on the student workflow -->

Run your node by itself:
```shell
pixi run TODO
```

Run it with RViz:
```shell
pixi run TODO
```

## How to run on the car

<!-- TODO: define exactly what each step does. What gets copied, what replaces what, what keeps running after you disconnect, and how to stop it. -->

1. Stage your project. **This needs internet.**
   ```shell
   pixi run TODO-stage
   ```
2. Deploy it to the car:
   ```shell
   pixi run TODO-deploy
   ```
3. Run it on the car:
   ```shell
   TODO
   ```

To see your robot, run RViz or Foxglove on your laptop with your team's `ROS_DOMAIN_ID`. To drive, see [Driving controls](#driving-controls).

## Extras

<!-- TODO: list of all commands, once the task names are final -->

Run your node with the simulator:
```shell
pixi run TODO
```

Give the simulator a config file:
```shell
TODO
```

Make a task for your launch file. In `pixi.toml`, under `[tasks]`:
```toml
TODO
```
