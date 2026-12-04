# TA Guide

This guide covers installing, configuring, and maintaining the cars.

- **Setting up a new car:** start at [Setting up a fresh Jetson Orin Nano](#setting-up-a-fresh-jetson-orin-nano).
- **Starting a new semester:** see [Setting up for a semester](#setting-up-for-a-semester).
- **Can't reach a car:** see [Connecting to the Jetson](#connecting-to-the-jetson).
- **Changing one thing on a car:** see [How do I...](#how-do-i).

## Setting up a fresh Jetson Orin Nano

This assumes that you have already [physically assembled](https://f1tenth.readthedocs.io/en/main/getting_started/build_car/index.html) the rest of the car [and tuned the VESC](docs/vesc-setup.md). After setting up the Jetson and installing it in the car, proceed to [calibrating the steering and odometry](https://f1tenth.readthedocs.io/en/main/getting_started/driving/drive_calib_odom.html).

### You will need...

- Jetson Orin Nano, configured with >= 256GB SSD (on the back)
- 16GB or larger USB drive
- DisplayPort cable, compatible monitor, and USB keyboard *(if this is infeasible, see [What if I don't have a compatible monitor/keyboard?](#what-if-i-dont-have-a-compatible-monitorkeyboard))*
- USB-C cable
- A Linux laptop with [pixi](https://pixi.prefix.dev/latest/installation/), `git`, `ssh`, and `curl` installed

### Install Jetson Linux

The Jetson Orin dev kit does not come with an operating system pre-installed, so you must first install NVIDIA's Jetson Linux.

**For full step-by-step instructions, including photos, see [the official Jetson Orin Nano quick start guide](https://docs.nvidia.com/jetson/orin-nano-devkit/user-guide/latest/quick_start.html). This section is a highly abbreviated summary, for reference only.**

1. Using your PC, download [the Jetpack ISO Image](https://developer.nvidia.com/embedded/jetson-linux-archive) for Jetson Linux 39.2.1 (used in this guide) or later.
2. Create a bootable USB disk from the image (the official guide uses Balena Etcher).
3. Connect the Jetson to a monitor via DisplayPort and USB keyboard.
4. Plug the USB drive into the Jetson.
5. Plug in the Jetson's power cable and press `ESC` repeatedly until a menu appears. Select `Boot Manager`, then your USB drive.
6. **If the installer asks to update the firmware, press `y`.** The Jetson may reboot several times while updating the firmware.
7. At the menu, select `Install Jetson ISO r39.*`, then select `Install on NVMe`.
8. When setup is finished, the Jetson will reboot into the first-time setup wizard. Remove the USB drive.
9. Proceed with the first-time setup wizard. **Do not connect to any network.** Set the hostname to a unique name for the car (no spaces or punctuation). Set the username to `f1`, and record the password you enter.
10. When you are presented with a login prompt, the install is complete. Continue on to configuring the system.

### Configure the system

This repository provides a script which automates most of the tedious initial and ongoing configuration required for the Jetson. The script is idempotent and its configuration is declarative, so you can safely run the script again to retry on a failure or to update configuration.

The following steps will assume you gave the car the hostname `vader`; substitute the hostname you entered above.

1. Connect the Jetson to your laptop with the USB-C cable. You will then be able to access the Jetson at the fixed IP address `192.168.55.1` and (sometimes by the hostname you entered in the initial install above, depending on your laptop's configuration).
   
   > Check: Open a terminal and `ssh 192.168.55.1`. If you are connected, you will see a prompt asking you to accept the host key. If you do not, you can try [manually setting your interface's IP address](#usb-c-manual-setup) following the instructions in [Connect via USB-C](#connect-via-usb-c) so you can see the Jetson.  

2. If you can, share your laptop's internet with it so the system can perform an initial update. See [Share internet from your laptop or phone](#share-internet-from-your-laptop-or-phone) for further instructions. If you cannot give it internet access now, you can always do so later and re-run the setup.
   
   > Check: Open a terminal and `ssh 192.168.55.1 "ping -c 2 8.8.8.8"`. If the Jetson has internet access, you will see many `64 bytes from 8.8.8.8` lines.

3. Open a terminal. If you have not already downloaded a copy of this repository, run `git clone https://github.com/unlv-f1/f1tenth_setup` to download a copy to `f1tenth_setup` in the current directory. Navigate to the repository.

4. Edit the configuration: copy `config.example` to `config`, and edit it. Each option is explained in the file. Set the Wi-Fi network (`WIFI_SSID`, `WIFI_PASS`) that the car will automatically connect to. Leave `TEAMS` empty for now (`TEAMS=()`). See [Setting up for a semester](#setting-up-for-a-semester) for more information on configuring teams.
   
   > Git is set up to ignore `config` in this repository, since it holds passwords. If you need to commit the configuration to a private repository, remove it from `.gitignore` first.

5. Run, with the car's hostname instead of `vader`:
   
   ```shell
   ./remote-setup.sh vader
   ```
   
   The setup looks for the car at `vader.local`, then at `192.168.55.1` (default address over USB-C). If you gave it a different address, supply it manually:
   
   ```shell
   ./remote-setup.sh vader --addr 192.168.x.x
   ```

6. Follow the prompts. You may be asked for the `f1` password to add your SSH key to the `f1` account or to set up `sudo` access. After that, neither this script nor ssh will ask for the password. 
   
   The setup will offer to pair a controller. If you don't have one now, press `n` at the prompt. Run `setup-controller` on the Jetson at any time to do it later (see [Change the controller](#change-the-controller)).
   
   At the end, setup prompts you to reboot the car. Press `y`. When the car starts back up, it will join the Wi-Fi network from `config`.

To update the configuration later, just edit `config` and then re-run `remote-setup.sh` (see [Change other settings](#change-other-settings)).

## Connecting to the Jetson

### Monitor

The Jetson supports DisplayPort connection only. There is no HDMI output, and the USB-C port does not support video signals. If your monitor is only HDMI, you can purchase a DisplayPort-to-HDMI cable (note that some are unidirectional).

### Connect via USB-C

Plug the USB-C cable into the Jetson and your laptop. The Jetson is `192.168.55.1`, and it should assign your laptop `192.168.55.100` over DHCP. The Jetson is also accessible over IPv6 at `fe80::1%usb0` (where `usb0` is the name of the interface on your laptop).

> Check: Open a terminal and `ssh 192.168.55.1`. If it does not connect, continue to the manual setup below.

#### USB-C Manual Setup

Wait a minute for the Jetson to completely boot, then check your laptop's side:

```shell
ip addr
```

The Jetson shows up as a new `enp...` or `usb0` interface. If there is no `192.168.55.100` address listed on that interface, you'll have to give it one.

- **Ubuntu (GUI):** *Settings* → *Network* → the new wired connection → *IPv4* → *Manual*. Address `192.168.55.100`, netmask `255.255.255.0`, no gateway. 

- **Linux (other):** with the new interface name instead of `IFACE`:
  
  ```shell
  sudo ip link set IFACE up
  sudo ip addr add 192.168.55.100/24 dev IFACE
  ```
  
  This lasts until you unplug the cable or reboot the laptop.

To check that it worked, verify that `ip addr` shows the address. Then try connecting via SSH.

### SSH

Use the car's hostname with `.local`, or its USB-C address:

```shell
ssh f1@vader.local
ssh f1@192.168.55.1
```

The hostname works over USB-C and over Wi-Fi (if the network allows mDNS). If `vader.local` gives `Invalid argument`, try adding `-4` (it can resolve to an IPv6 address ssh can't use).

### Share internet from your laptop or phone

With your laptop connected via the USB-C port on the Jetson:

- **Ubuntu (GUI):** *Settings* → *Network* → the Jetson's wired connection → *IPv4* → check *Shared to other computers*. 

- **Linux (other):** enable IP forwarding and NAT from the Jetson's interface to your internet interface. First, enable IP forwarding and Network Address Translation (NAT):
  
  ```shell
  echo 1 > /proc/sys/net/ipv4/ip_forward
  sudo iptables -t nat -A POSTROUTING -o IFACE -j MASQUERADE
  ```
  
  where `IFACE` is the name of the interface connected to the internet. Then, on the Jetson:
  
  ```shell
  ip route add default via 192.168.55.100
  ```
  
  Both sides of this configuration will only last until restart.

- **Windows:**
  
  1. Click Control Panel -> Network and Internet -> Network Connections.
  2. Edit the "Remote NDIS Compatible Device" interface and configure "Property".
  3. Ensure that the IP address is 192.168.55.100.
  4. In Network Connections, edit the interface of your public interface and configure "Property".
  5. On the Sharing tab, enable the "Allow other network users to connect through this computer's internet connection" option.
  6. In the "Home networking connection" menu, select the RNDIS interface.

Or, with your phone connected via the USB-C port on the Jetson:

- **Android:** enable *USB tethering*.
- **iPhone**: follow [the official instructions](https://support.apple.com/guide/iphone/share-your-internet-connection-iph45447ca6/ios).

## Setting up for a semester

Make sure you have done the physical set up and tuning as mentioned above. Calibration can drift if the car has been sitting for a while, or through use. If necessary, update the stack on the car to a different branch by changing `STACK_BRANCH` in config.

### Team configuration

Each team has one account on one car and a unique `ROS_DOMAIN_ID` (0 to 100). Since we need ROS traffic to cross machines, unique domain IDs prevent crosstalk.

1. In `config`, set `DEFAULT_TEAM_PASS` and add one `TEAMS` line per team, as `car:username:id`:
   
   ```shell
   DEFAULT_TEAM_PASS="..."
   TEAMS=(
       "vader:team1:1"
       "vader:team2:2"
   )
   ```
   
   Usernames and IDs must be unique across all cars. Students' workspaces will automatically use the associated `ROS_DOMAIN_ID`, so their workspace will only see their team's remote nodes.

2. Re-run `./remote-setup.sh CAR` for each car. Your laptop must be on the same Wi-Fi network as the car, or connected via USB-C.

3. Give each team their username, car, domain ID, and `DEFAULT_TEAM_PASS`. They must change the password at first login. The environment variable `ROS_DOMAIN_ID` must be set to their domain ID in order to see the car's topics on their laptops.

**Add and remove team accounts only through `TEAMS`.** Setup deletes any student account that is no longer in `TEAMS`, including any you may create on the car manually.

### Test the stack

Log in to the car as the admin account and run:

```shell
f1-stack
```

Press Ctrl-C to stop it.

This starts the car's drivers and teleop. If a device isn't plugged in, its node logs errors and the rest keeps running. To check that it is running, in another terminal:

```shell
ros2 topic list
ros2 topic echo /scan --once
```

Then turn on the controller and test movement. If the controller is not paired, run `setup-controller` on the car. For the controls, see [Driving controls](#driving-controls).

### Run the stack on the car

<!-- TODO f1: Students run the stack with `f1 ready` and `f1 go` (see [How to run on the car](#how-to-run-on-the-car)). Each team's stack runs as a systemd user service, which holds the car's lock, so only one team drives at a time. -->

Each part of the stack has a config file. Temporarily give your own with launch arguments:

```shell
f1-stack vesc_config:=/home/f1/vesc.yaml
```

The arguments are `vesc_config`, `sensors_config`, `joy_config`, and `mux_config`. The defaults are in `f1tenth_system/f1tenth_stack/config`. `f1-stack` always starts the stack with the defaults.

To update the defaults, change them, push, update the `STACK_REPO` and/or `STACK_BRANCH`, and re-run `remote-setup.sh`. To use the checkout on your laptop at `/home/me/f1tenth_system`, set `STACK_REPO` to `file:///home/me/f1tenth_system`. Note that your changes must be committed, even when using a local checkout.

<!-- TODO: untested with real hardware plugged in -->

### Free a car

A team's stack stops on its own 10 minutes after their last `f1` command, or when they run `f1 stop-all`. Another team can take the car once the holder has been idle for 2 minutes (see [Sharing a car](#sharing-a-car)).

If neither works, restart the car. 

## How do I...

### Change the Wi-Fi network?

The permanent network comes from `config`. Edit `WIFI_SSID` and `WIFI_PASS` and re-run `./remote-setup.sh CAR`.

To join another network until the next reboot, log in to the car as the admin account and run:

```shell
wifi-connect SSID
```

If the car doesn't successfully connect in 30 seconds, or you press Ctrl-C, it goes back to the network in `config`. **The Jetson Orin Nano only supports WPA/WPA2 networks.**

### Change other settings?

Edit `config` and re-run `./remote-setup.sh CAR`. The setup is declarative, so it will change the car's state to match the config. Existing team passwords are left alone. See [`config` file reference](#config-file-reference).

### Change the controller?

Re-run `./remote-setup.sh CAR` and pair the controller at the end. This works offline.

Or, on the car, as the admin account:

```shell
setup-controller
```

The setup asks whether to forget the old controllers first, then it will guide you through pairing the controller.

### Modify the stack?

To update the stack, 

```shell
git clone STACK_REPO -b STACK_BRANCH
```

where `STACK_REPO` and `STACK_BRANCH` are the values in `config` (see [`config` file reference](#config-file-reference)). Make your changes and commit them. If you have commit access, push them and re-run `remote-setup.sh`. To use a checkout on your laptop at `/home/me/f1tenth_system` instead, update `STACK_REPO` to `file:///home/me/f1tenth_system`. 

**Your changes must be committed first**, even when using a local checkout.

## Driving controls

With the stack running and a controller paired:

- **Hold L1** and use the sticks to drive by hand.
- **Hold R1** to let the car follow commands on `/drive`. Let go to stop.
- If both are held, the controller takes priority.

## Installed tools

Setup installs these on every car:

- `f1-stack`: starts the car stack. See [Test the stack](#test-the-stack).
- `wifi-connect`: joins a Wi-Fi network until reboot. See [Change the Wi-Fi network](#change-the-wi-fi-network).
- `setup-controller`: pairs a PS4/PS5 controller. See [Change the controller](#change-the-controller).
- `pixi-unpack`: unpacks the environments that students send.
- `f1-takeover`: stops an idle team's stack that they left running. Teams run it on the car in their `ssh` session.

## Troubleshooting

### Controller doesn't work

```shell
ls /dev/input # "controller" should be listed
evtest  # press buttons to confirm
```

If it isn't listed, pair it again. See [Change the controller](#change-the-controller).

If `setup-controller` doesn't work, see [Pairing a controller by hand](#pairing-a-controller-by-hand).

### Wi-Fi won't connect

The Jetson Orin Nano **only supports WPA/WPA2 networks**. If you are sure the password is correct, check the antenna connection, try another network, or connect via USB-C (see [Connect via USB-C](#connect-via-usb-c)).

### What if I don't have a compatible monitor/keyboard?

If you have an HDMI monitor, use a DisplayPort-to-HDMI cable.

If you don't have a monitor at all, use a 3.3V UART debugger for installation up until initial setup, then use a USB-C cable for the rest. See [UART connection](#uart-connection).

### The clock resets to 1970 every reboot

This happens because there is no battery to keep the time while the Jetson is off. The remedies are to either connect it to a network or solder a coin-cell battery to J3.

## Appendix

### `config` file reference

`config` is a shell file with configuration that `remote-setup.sh` uses. Copy it from `config.example`, which also explains each option. After you change it, re-run `./remote-setup.sh CAR` for each car.

| Option                   | What it sets                                                                                                                   |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------ |
| `WIFI_SSID`, `WIFI_PASS` | The Wi-Fi network the car joins at boot. **WPA/WPA2 only.**                                                                    |
| `CAR_ADMIN`              | The admin account on the car. It must match the username from the first-time setup wizard (`f1` in this guide).                |
| `STACK_REPO`             | The `f1tenth_system` repository to install. For a checkout on your laptop, use `file:///path/to/f1tenth_system`.               |
| `STACK_BRANCH`           | The branch of `STACK_REPO` to install. Only committed work is used.                                                            |
| `DEFAULT_TEAM_PASS`      | The first password for new team accounts. Teams must change it at first login.                                                 |
| `TEAMS`                  | One `"car:username:id"` line per team account, with a `ROS_DOMAIN_ID` from 0 to 100. Leave it empty (`TEAMS=()`) for no teams. |

`car` in `TEAMS` is the car's hostname, as given to `remote-setup.sh`. Usernames and IDs must be unique across all cars. **Each run of setup removes team accounts missing from `TEAMS`** and creates the new ones. Existing accounts keep their passwords. See [Team configuration](#team-configuration).

### Hardware

- Hokuyo lidar: Lidar is `192.168.0.10:10940`. We assign the Jetson `192.168.0.1`.
- USB-C: the Jetson is `192.168.55.1`, your laptop `192.168.55.100`.
- Wi-Fi: `wlP1p1s0`, address from the network's DHCP.
- VESC: symlinked to `/dev/sensors/vesc`.
- Controller: `/dev/input/js0`, symlinked to `/dev/input/controller`.

**Boot in recovery mode**: Put a jumper across pins 9 and 10.

**Restart while on**: Put a jumper across pins 7 and 8.

### UART connection

**This is an advanced method. Only use when access to a monitor is infeasible.**

Use a 3.3V UART ([like this](https://www.amazon.com/dp/B0CX55K4RG)) to connect your computer directly to the Jetson:

| Jetson      | UART |
| ----------- | ---- |
| RXD (pin 3) | TX   |
| TXD (pin 4) | RX   |
| GND (pin 7) | GND  |

Unlike the USB-C connection, this terminal exposes the UEFI firmware, boot menu, and installation. However, it does NOT provide access to first-time setup.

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

<!-- TODO f1:
- The car stack is unpacked to `/opt/f1tenth-unlv`. It is owned by root and shared by all teams. `f1-stack` runs it.
- Each team account has `/etc/f1tenth/ros-env/TEAM`, which sets its `ROS_DOMAIN_ID`. It's owned by root, so the team can read it but not change it. Login shells read it through `/etc/profile.d/ros-env.sh`, and `f1-stack` reads it directly.
- **`ssh car 'cmd'` is not a login shell, so it does not set `ROS_DOMAIN_ID`.**
- Team accounts get no interactive shell. `/etc/profile.d/f1tenth-gate.sh` logs them out and tells them to use `f1`. Commands over ssh still work, which is how `f1` runs. (A student can get around it with `ssh -t car bash`. It only guards against accidents.)
- `f1 ready` sends a team's lab environment to `~/f1` on the car and unpacks it with `pixi-unpack`. It replaces the last one.
- The team's stack and nodes run under process-compose, as the systemd user service `f1.service`. It holds `/run/lock/f1tenth.lock`, which setup makes at each boot.
- A logind drop-in sets `UserStopDelaySec=10min`, so a team's service stops 10 minutes after their last ssh session closes.
-->

# Student guide

<!-- f1 is at f1tenth_student d690e60. Tested so far: f1 init and the pack. Not tested: f1 setup, f1 sim, and the whole car side. -->

You work on each lab in its own directory, with pixi and one command, `f1`. `f1` runs your lab in the simulator on your laptop, and sends it to the car and runs it there.

Note that this course supports Linux. A Mac or WSL may work, but you are on your own.

## Getting started

Once, before your first lab:

1. Install pixi from [the pixi installation page](https://pixi.prefix.dev/latest/installation/).

2. Install `f1`:
   
   ```shell
   pixi global install --git TODO-URL --subdirectory f1
   ```
   
   To update it later, run `pixi global update`.

3. Make a directory for your labs, and set up your car there:
   
   ```shell
   mkdir labs && cd labs
   f1 setup
   ```
   
   It asks for the car's address (for example `vader.local`) and your team account. Your TA gives you both, and the team's first password. Then it copies your SSH key to the car (it makes a key first if you don't have one). **The first time your team logs in, you must change the team's password.** `f1 setup` walks you through it.

`f1 setup` saves the car and team in a file named `.f1`. Every `f1` command looks for it in the current directory, then in the directories above it, so every lab under `labs` uses it. To use a different car for one lab, run `f1 setup` in that lab's directory.

Pixi is a package manager based on Conda, like `apt` or `pip`, and it replaces `rosdep`. In Pixi, each environment is self-contained, so each lab has *its own environment*, and an old lab keeps working when a new one changes. See [Using Pixi for Robotics](https://pixi.prefix.dev/latest/robotics/) for a brief ROS-focused introduction, or [First Workspace](https://pixi.prefix.dev/latest/first_workspace/) for general usage information.

## Start a lab

1. Clone the lab's starter repo into your labs directory, and go into it:
   
   ```shell
   git clone TODO-URL lab1
   cd lab1
   ```

2. Write the lab's `pixi.toml`:
   
   ```shell
   f1 init
   ```
   
   It uses the first `*/package.xml` it finds. If the lab has more than one package, name the one to run: `f1 init my_pkg`.

3. Install the environment, then commit `pixi.toml` and `pixi.lock` with your lab:
   
   ```shell
   pixi install
   git add pixi.toml pixi.lock
   ```

`pixi.toml` has one task, `go`, which launches your package:

```toml
go = "ros2 launch my_pkg launch.py"
```

`f1 sim` and `f1 go` both start this task. Edit it to run what you need.

## Run your first project locally

Run it in the simulator:

```shell
f1 sim
```

This starts the simulator, waits until it publishes `/scan`, then starts your `go` task. Both run in one window, with a log for each. The simulator opens Foxglove in your browser to visualize your robot! The simulator's topics stay on your laptop, so you won't see other teams' robots (or drive them).

Anything after `f1 sim` is added to the end of the `go` task, so you can change a launch argument without editing `pixi.toml`:

```shell
f1 sim speed:=2.0
```

Run your node by itself, with no simulator:

```shell
pixi run go
```

Run RViz, in another terminal in the lab directory:

```shell
pixi run rviz2
```

<!-- TODO: check that rviz2 in another terminal sees the sim (f1 sim sets ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST) -->

## How to run on the car

Your laptop must be on the same Wi-Fi network as the car.

1. Send your lab to the car:
   
   ```shell
   f1 ready
   ```
   
   This builds your packages for the car, sends the lab's whole environment, and starts the car's stack (the drivers for the motor, steering, lidar, and controller). The first time, it sends 100 to 300 MB. After that, it only sends what changed. **This needs internet on your laptop**, the first time and whenever your dependencies change.

2. Start your nodes:
   
   ```shell
   f1 go
   ```
   
   This starts the stack if it isn't running, then starts (or restarts) your `go` task on the car. It shows the stack and your nodes, each with its log. As with `f1 sim`, anything after `f1 go` is added to the `go` task (`f1 go speed:=2.0`).

3. Hold R1 on the controller to let your node drive. Let go to stop. See [Driving controls](#driving-controls).

4. When you're done:
   
   ```shell
   f1 stop-all
   ```

What each one leaves behind:

- **`f1 ready` replaces what your team had on the car.** Each team has one place on the car, and the last `f1 ready` wins, from any lab and any teammate.
- **Quitting the `f1 go` view leaves everything running**, and so does losing Wi-Fi. Run `f1 go` again to see it.
- `f1 stop` stops your nodes. The stack keeps running, and the car stays yours.
- `f1 stop-all` stops your nodes and the stack, and frees the car for other teams.
- If you forget, everything stops 10 minutes after your last `f1` command finishes.

Note that you can't log in to the car for a shell. Use `f1` for everything.

### Sharing a car

One team uses a car at a time. If another team has it, `f1` tells you who.

If they have run no `f1` command for 2 minutes, `f1` offers to take the car from them. **Taking it stops their stack and nodes right away.** Only do it if you're sure they've left. You must type `TAKE` to confirm. If taking the car doesn't work, ask a TA to restart it.

### Seeing your robot

To see the car's topics on your laptop (RViz, Foxglove, or `ros2 topic`), set your team's `ROS_DOMAIN_ID` first. Your TA gives it to you.

```shell
export ROS_DOMAIN_ID=N
pixi run rviz2
```

## Extras

All the `f1` commands:

| Command           | What it does                                                               |
| ----------------- | -------------------------------------------------------------------------- |
| `f1 setup`        | Save the car and team account, and copy your SSH key to it.                |
| `f1 init [PKG]`   | Write `pixi.toml` for the package in `PKG` (or the first `*/package.xml`). |
| `f1 sim [ARG]...` | Start the simulator, then the `go` task, on your laptop.                   |
| `f1 ready`        | Send this lab to the car and start the stack.                              |
| `f1 go [ARG]...`  | Start the `go` task on the car, and show it and the stack.                 |
| `f1 stop`         | Stop the `go` task on the car. The stack keeps running.                    |
| `f1 stop-all`     | Stop the `go` task and the stack, and free the car for other teams.        |

### Change what `go` runs

Edit the `go` task in `pixi.toml`. Put the launch arguments that don't change there, and give the ones that do to `f1 go`:

```toml
go = "ros2 launch my_pkg launch.py ttc_thresh:=0.3"
```

Note that `go` must be a plain command. It can't use pixi's task arguments (`{{ arg }}`), since the car has no pixi.

### Add a dependency

```shell
pixi add ros-jazzy-PACKAGE
```

`f1 ready` sends it to the car with the rest. Use conda packages only. `f1` can't send PyPI packages to the car yet.

### Add another package of your own

Add it to `[dependencies]` in `pixi.toml`, next to the one `f1 init` wrote:

```toml
ros-jazzy-my-other-pkg = { path = "my_other_pkg/package.xml" }
```

### Give the simulator a config file

<!-- TODO: f1 sim always runs gym_bridge_launch.py with its defaults, and passes ARGs only to the go task. The launch file takes config:= and map_path:=, but f1 sim can't pass them yet. -->

### See the car's logs after you quit

```shell
ssh team1@vader.local journalctl --user -u f1
```
