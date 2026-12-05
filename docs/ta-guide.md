# TA Guide

This guide covers installing, configuring, and maintaining the cars. Students have their own guide, [student-guide.md](student-guide.md).

- **Setting up a new car:** start at [Setting up a fresh Jetson Orin Nano](#setting-up-a-fresh-jetson-orin-nano).
- **Starting a new semester:** see [Setting up for a semester](#setting-up-for-a-semester).
- **Can't reach a car:** see [Connecting to the Jetson](#connecting-to-the-jetson).
- **Changing one thing on a car:** see [How do I...](#how-do-i).

## Setting up a fresh Jetson Orin Nano

This assumes that you have already [physically assembled](https://f1tenth.readthedocs.io/en/main/getting_started/build_car/index.html) the rest of the car [and tuned the VESC](vesc-setup.md). After setting up the Jetson and installing it in the car, proceed to [calibrating the steering and odometry](https://f1tenth.readthedocs.io/en/main/getting_started/driving/drive_calib_odom.html).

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
9. Proceed with the first-time setup wizard. **If you press Cancel at any point, reboot the Jetson and start the first-time setup over.**
10. Set the username to `f1`, and record the password you enter.
11. When the wizard asks for a network, pick the one that gives the Jetson internet if possible. This choice is only for the first-time setup. Our setup replaces it later.
    - **Wi-Fi:** select `wlP1p1s0`.
    - **Wired ethernet:**: select `enP8p1s0`. 
    - **Your laptop's internet:** connect the USB-C cable and [share your laptop's internet](#share-internet-from-your-laptop-or-phone) with the Jetson. Then select `usb0`.
   
     If the automatic configuration fails, choose *Configure network manually*. If you gave your laptop's interface to the Jetson the address `192.168.90.1/24`, enter:
     - IP address: `192.168.90.2` (or any other number from 2 to 254)
     - Netmask: `255.255.255.0`
     - Gateway: `192.168.90.1`
     - Name server addresses: `8.8.8.8`
    - **No internet:** select any connection (such as `enP8p1s0`), wait for it to check for a connection, then choose to skip the network configuration.

    Note that if the Jetson can reach your laptop but not the internet, the wizard carries on anyway, and finishes the setup offline.

11. Set the hostname to a unique name for the car (no spaces or punctuation). Leave the domain name blank. 
12. When you are presented with a login prompt, the install is complete. Continue on to configuring the system.

### Configure the system

This repository provides a script which automates most of the tedious initial and ongoing configuration required for the Jetson. The script is idempotent and its configuration is declarative, so you can safely run the script again to retry on a failure or to update configuration.

The following steps will assume you gave the car the hostname `vader`; substitute the hostname you entered above.

1. Connect the Jetson to your laptop with the USB-C cable. You will then be able to access the Jetson at the fixed IP address `192.168.55.1` and (sometimes by the hostname you entered in the initial install above, depending on your laptop's configuration).
   
   > Check: Open a terminal and `ssh f1@192.168.55.1`. If you are connected, you will see a prompt asking you to accept the host key. If you do not, you can try [manually setting your interface's IP address](#usb-c-manual-setup) following the instructions in [Connect via USB-C](#connect-via-usb-c) so you can see the Jetson.  

2. If you can, share your laptop's internet with it so the system can perform an initial update. See [Share internet from your laptop or phone](#share-internet-from-your-laptop-or-phone) for further instructions. If you cannot give it internet access now, you can always do so later and re-run the setup.
   
   > Check: Open a terminal and `ssh f1@192.168.55.1 "ping -c 2 8.8.8.8"`. If the Jetson has internet access, you will see many `64 bytes from 8.8.8.8` lines.

3. Open a terminal. If you have not already downloaded a copy of this repository, run `git clone https://github.com/unlv-f1/f1tenth_platform` to download a copy to `f1tenth_platform` in the current directory. Navigate to the repository.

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
   
   The setup will offer to pair a controller. If you don't have one now, answer `n` to "Pair a PS4 or PS5 controller now?". Run `setup-controller` on the Jetson at any time to do it later (see [Change the controller](#change-the-controller)).
   
   At the end, setup says the changes apply after a reboot. Reboot the car with `ssh f1@vader.local sudo reboot` (or `ssh f1@192.168.55.1 sudo reboot` over USB-C). When the car starts back up, it will join the Wi-Fi network from `config`.

To update the configuration later, just edit `config` and then re-run `remote-setup.sh` (see [Change other settings](#change-other-settings)).

## Connecting to the Jetson

### Monitor

The Jetson supports DisplayPort connection only. There is no HDMI output, and the USB-C port does not support video signals. If your monitor is only HDMI, you can purchase a DisplayPort-to-HDMI cable (note that some are unidirectional).

### Connect via USB-C

Plug the USB-C cable into the Jetson and your laptop. The Jetson is `192.168.55.1`, and it should assign your laptop `192.168.55.100` over DHCP. The Jetson is also accessible over IPv6 at `fe80::1%usb0` (where `usb0` is the name of the interface on your laptop).

> Check: Open a terminal and `ssh f1@192.168.55.1`. If it does not connect, continue to the manual setup below.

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
  sudo sysctl -w net.ipv4.ip_forward=1
  sudo iptables -t nat -A POSTROUTING -o IFACE -j MASQUERADE
  ```
  
  where `IFACE` is the name of the interface connected to the internet. Then, on the Jetson:
  
  ```shell
  sudo ip route add default via 192.168.55.100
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
   
   Usernames and IDs must be unique across all cars. The team's account on the car gets its `ROS_DOMAIN_ID` automatically. On their laptops, students set it themselves in `pixi.toml` (see [Start a lab](student-guide.md#start-a-lab), step 3), so they only see their own team's nodes.

2. Re-run `./remote-setup.sh CAR` for each car. Your laptop must be on the same Wi-Fi network as the car, or connected via USB-C.

3. Give each team their username, car, domain ID, and `DEFAULT_TEAM_PASS`. They must change the password at first login. The environment variable `ROS_DOMAIN_ID` must be set to their domain ID in order to see the car's topics on their laptops.

**Add and remove team accounts only through `TEAMS`.** Setup deletes any student account that is no longer in `TEAMS`, including any you may create on the car manually.

### Make a lab starter

Each lab's starter repo needs a `pixi.toml`, `tools/pack.sh` and `tools/deploy.sh`, so students can run it in the simulator and send it to the car. `f1 init` writes all three from the package's `package.xml`. Install it and run it in the lab repo, as in [Start a lab without a starter](student-guide.md#start-a-lab-without-a-starter). Then set the `go` and `drive` tasks to the lab's launch files, run `pixi install`, and commit everything, including `pixi.lock`. `f1 init` also saves the simulator's RViz layout as `config/lab.rviz`, which `pixi run rviz` opens. Replace it with the lab's own layout if it has one.

Note that `f1 init` only writes the first package into `pixi.toml`. Add the others by hand (see [Add another package of your own](student-guide.md#add-another-package-of-your-own)).

### Test the stack

Log in to the car as the admin account and run:

```shell
f1-stack
```

Press Ctrl-C to stop it.

This starts the car's drivers and teleop. If a device isn't plugged in, its node logs errors and the rest keeps running. To check that it is running, in another terminal (ROS isn't installed system-wide, so load the stack's environment first):

```shell
source /opt/f1tenth-unlv/activate.sh
ros2 topic list
ros2 topic echo /scan --once
```

Then turn on the controller and test movement. If the controller is not paired, run `setup-controller` on the car. For the controls, see [Driving controls](#driving-controls).

### Run the stack on the car

<!-- TODO f1: Students run the stack with `f1 ready` and `f1 go` (see [How to run on the car](student-guide.md#how-to-run-on-the-car)). Each team's stack runs as a systemd user service, which holds the car's lock, so only one team drives at a time. -->

Each part of the stack has a config file. Temporarily give your own with launch arguments:

```shell
f1-stack vesc_config:=/home/f1/vesc.yaml
```

The arguments are `vesc_config`, `sensors_config`, `joy_config`, and `mux_config`. The defaults are in `f1tenth_system/f1tenth_stack/config`. `f1-run` (what students run with `pixi run drive`) always starts the stack with the defaults.

To update the defaults, change them, push, update the `STACK_REPO` and/or `STACK_BRANCH`, and re-run `remote-setup.sh`. To use the checkout on your laptop at `/home/me/f1tenth_system`, set `STACK_REPO` to `file:///home/me/f1tenth_system`. Note that your changes must be committed, even when using a local checkout.

<!-- TODO: untested with real hardware plugged in -->

### Free a car

A team's stack stops when they press Ctrl-C, or within about a minute of their connection dropping. **If a car stays taken, or anything is left running on it, restart the car.** That is the fix for any leftover process.

<!-- TODO f1: A team's stack stops on its own 10 minutes after their last `f1` command, or when they run `f1 stop-all`. If a car stays taken, restart it. -->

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

Re-run `./remote-setup.sh CAR` and pair the controller at the end. This works even if the car is offline.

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

- `f1-stack`: starts the car stack, and takes the car's lock. See [Test the stack](#test-the-stack).
- `f1-run`: starts the car stack, then a team's command from their lab, and holds the car's lock while they run. Students run it with `pixi run drive`.
- `wifi-connect`: joins a Wi-Fi network until reboot. See [Change the Wi-Fi network](#change-the-wi-fi-network).
- `setup-controller`: pairs a PS4 or PS5 controller. See [Change the controller](#change-the-controller).
- `pixi-unpack`: unpacks the environments that students send.
## Troubleshooting

### Controller doesn't work

```shell
ls /dev/input/js0  # the controller, once it's connected
evtest  # press buttons to confirm
```

`evtest` is installed by a setup run while the car has internet.

If it isn't listed, pair it again. See [Change the controller](#change-the-controller).

If `setup-controller` doesn't work, see [Pairing a controller by hand](#pairing-a-controller-by-hand).

### Wi-Fi won't connect

The Jetson Orin Nano **only supports WPA/WPA2 networks**. If you are sure the password is correct, check the antenna connection, try another network, or connect via USB-C (see [Connect via USB-C](#connect-via-usb-c)).

### What if I don't have a compatible monitor/keyboard?

If you have an HDMI monitor, use a DisplayPort-to-HDMI cable.

If you don't have a monitor at all, use a 3.3V UART debugger for the installation (see [UART connection](#uart-connection)). For the first-time setup wizard, connect the USB-C cable and open the serial console it provides once the Jetson boots (`sudo screen /dev/ttyACM0 115200`). After the wizard, use SSH over USB-C for the rest.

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
- Controller: `/dev/input/js0`.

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

Check it with `ls /dev/input/js0` and `evtest` (see [Controller doesn't work](#controller-doesnt-work)).

### How the stack is set up for students

- The car stack is unpacked to `/opt/f1tenth-unlv`. It is owned by root and shared by all teams. `f1-stack` runs it.
- Each team account has `/etc/f1tenth/ros-env/TEAM`, which sets its `ROS_DOMAIN_ID`. It's owned by root, so the team can read it but not change it. Login shells read it through `/etc/profile.d/ros-env.sh`, and `f1-stack` and `f1-run` read it directly.
- **`ssh car 'cmd'` is not a login shell, so it does not set `ROS_DOMAIN_ID`.** Commands run through `f1-run` get it.
- `pixi run deploy` sends a team's lab to `~/f1` on the car. `~/f1/pack` is the packed environment, `~/f1/env` and `~/f1/activate.sh` are the unpacked one (only unpacked again when the pack changed, or an earlier deploy stopped before unpacking), and `~/f1/lab` is the lab's files as git sees them (replaced on every deploy). Deploy sends nothing while the car's lock is held, and holds the lock while it unpacks and replaces the lab.
- `pixi run drive` runs `ssh -tt TEAM@CAR f1-run COMMAND`. `f1-run` takes `/run/lock/f1tenth.lock` (which setup makes at each boot), starts `f1-stack`, waits 5 seconds, then runs `COMMAND` in `~/f1/lab` with the team's environment. Ctrl-C stops both and frees the car. A dropped connection does the same within about a minute, since an sshd drop-in closes dead sessions.
- To clear what a team sent, remove `~TEAM/f1` as the admin account. Their next deploy sends it all again.

<!-- TODO f1:
- The car stack is unpacked to `/opt/f1tenth-unlv`. It is owned by root and shared by all teams. `f1-stack` runs it.
- Each team account has `/etc/f1tenth/ros-env/TEAM`, which sets its `ROS_DOMAIN_ID`. It's owned by root, so the team can read it but not change it. Login shells read it through `/etc/profile.d/ros-env.sh`, and `f1-stack` reads it directly.
- **`ssh car 'cmd'` is not a login shell, so it does not set `ROS_DOMAIN_ID`.**
- Team accounts get no interactive shell. `/etc/profile.d/f1tenth-gate.sh` logs them out and tells them to use `f1`. Commands over ssh still work, which is how `f1` runs. (A student can get around it with `ssh -t car bash`. It only guards against accidents.)
- `f1 ready` sends a team's lab environment to `~/f1` on the car and unpacks it with `pixi-unpack`. It replaces the last one.
- The team's stack and nodes run under process-compose, as the systemd user service `f1.service`. It holds `/run/lock/f1tenth.lock`, which setup makes at each boot.
- A logind drop-in sets `UserStopDelaySec=10min`, so a team's service stops 10 minutes after their last ssh session closes. (It is on the `f1` branch, not main.)
-->
