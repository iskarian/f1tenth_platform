# Getting Started

## You will need...

- Jetson Orin Nano
- 16GB or larger USB drive
- Displayport cable, compatible monitor, and USB keyboard *(if this is infeasible, see [Direct connections](#direct-connections) for alternatives)*
- Internet access (ethernet or password-authenticated wifi)
- Optional: USB-C to C or USB-C to A cable

## Install Jetson Linux

The Jetson Orin dev kit does not come with an operating system pre-installed, so you must first install NVIDIA's Jetson Linux.

**For full step-by-step instructions, including photos, see [the official Jetson Orin Nano quick start guide](https://docs.nvidia.com/jetson/orin-nano-devkit/user-guide/latest/quick_start.html). This section is a highly abbreviated summary, for reference only.**

1. Using your PC, download [the Jetpack ISO Image](https://developer.nvidia.com/embedded/jetson-linux-archive) for Jetson Linux 39.2.1 (used in this guide) or later.
2. Create a bootable USB disk from the image (use Balena Etcher or your favorite tool; for guidance, refer to full instructions linked above).
3. Connect the Jetson to an HDMI monitor and USB keyboard.
4. Plug the USB drive into the Jetson.
5. Plug in the Jetson's power cable and press `ESC` repeatedly until a menu appears. Select `Boot Manager`, then your USB drive.
6. **If the installer asks to update the firmware, press `Y`.** The Jetson may reboot several times while updating the firmware.
7. At the menu, select `Install Jetson ISO r39.*`, then select `Install on NVMe`.
8. When setup is finished, the Jetson will reboot into the first-time setup wizard. You may remove the USB drive at this point.
9. Proceed with the first-time setup wizard. Make sure you connect to a network with internet access and write down the hostname, username, and password you enter.
10. When you are presented with a login prompt, setup is complete.
11. Remove the USB drive. You can now continue on to configuring the system.

## Configure the system

1. At the login prompt, log in.
2. Clone this repository and run the setup:
   ```shell
   f1-unlv@robot:~$ git clone https://github.com/unlv-f1/f1tenth_setup
   f1-unlv@robot:~$ sudo f1tenth_setup/setup.sh
   ```
3. If you see "Setup complete. Please reboot ...", the setup was successful. Reboot to finish:
   ```shell
   f1-unlv@robot:~$ sudo reboot
   ```

## Deploy a stack with Pixi

Pixi is a package manager based on Conda, like `apt` or `pip`, and it replaces `rosdep`. In Pixi, each environment (stack) is self-contained, so you can deploy *many different environments* side-by-side. Common packages between environments are shared, so you don't have to worry about disk space from keeping several versions around.

See [Using Pixi for Robotics](https://pixi.prefix.dev/latest/robotics/) for a brief ROS-focused introduction, or [First Workspace](https://pixi.prefix.dev/latest/first_workspace/) for general usage information. 

### Define your environment
Use this one (#TODO) or follow [an example](https://github.com/ruben-arts/ros_workspace) and make your own.

> If your workspace contains packages of your own, you must either
> - define them as pixi packages (so `pixi install` installs them); or
> - build on the Jetson with `colcon build`, `source install/local_setup.sh`.
> Do not do both! One will silently shadow the other.

### Deploy to a Jetson with internet access

Assuming that you've copied your environment to `~/ros_ws` on the Jetson:
```shell
cd ~/ros_ws
pixi install
pixi run ros2 launch ...
# or: `pixi shell` then `ros launch ...`
# or:
#   pixi shell-hook > activate.sh
#   source activate.sh
#   ros2 launch ...
```

### Deploy to a Jetson without internet access

On your machine:
```shell
cd my_ros_ws
pixi pack --platform jetson-orin --create-executable
rsync -av --exclude='/build/' --exclude='/install/' ./ user@robot:~/ros_ws
ssh user@robot
(robot) cd ~/ros_ws
(robot) source activate.sh
(robot) ros2 launch ...
```


# Installed tools

# Appendix

### Hardware
Hokuyo is `192.168.0.10:10940`
### Programs

`tegrastats` monitors clocks/temps/power
### Jumpers/buttons

**Boot in recovery mode**: Put a jumper across pins 9 and 10.

**Restart while on**: Put a jumper across pins 7 and 8.

## Direct connections

### USB-C

The Jetson's USB-C port supports internet sharing, SSH/other networking, and serial terminals. These are only available after the operating system boots.

#### SSH
`ssh user@192.168.55.1`

#### Internet sharing
Connect a phone or laptop to share its internet to the Jetson.

- **Android:** enable *USB tethering*

- **Linux (NetworkManager):** click *NetworkManager* icon → *Edit Connections* → select your ethernet port → *IPv4 Settings* → *Method*: "Shared to other computers"

* **Linux (other):** enable IP forwarding, NAT, and start dnsmasq

* **Windows:** *Network Connections* → right-click your wifi connection → *Properties* → *Sharing* → check "Allow other network users to connect through this computer's Internet connection" → select your ethernet port

#### Serial terminal
Open a serial terminal to the device (`/dev/ttyACM*` or `/dev/ttyUSB*`):
```shell
# sudo is unnecessary if your user is in the `dialout` group
sudo screen /dev/ttyACM0
```

### UART

Use a 3.3V UART ([like this](https://www.amazon.com/dp/B0CX55K4RG)) to connect your computer directly to the Jetson:

| Jetson      | UART |
| ----------- | ---- |
| RXD (pin 3) | TX   |
| TXD (pin 4) | RX   |
| GND (pin 7) | GND  |

#### Serial terminal (with access to boot menu or UEFI)
Unlike the USB-C connection, this terminal exposes the UEFI firmware, boot menu, etc.
However, it does NOT provide access to first-time setup.

Open a serial terminal to the device (`/dev/ttyACM*` or `/dev/ttyUSB*`):
```shell
# sudo is unnecessary if your user is in the `dialout` group
sudo screen /dev/ttyACM0
```

### Pairing a controller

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
Now put the controller in pairing mode. You will see many lines scroll by. You are looking for a line that looks like
```
[NEW] Device AC:FD:93:14:25:D3 Wireless Controller
```
 scroll by. When you see a line with "Wireless Controller" appears, note the colon-separated MAC address (``), then run:
```shell
trust MAC_ADDRESS
pair MAC_ADDRESS
connect MAC_ADDRESS
```

Test if it worked: 
```shell
ls /dev/input # "controller" should be listed
evtest  # press buttons to confirm
```

## Troubleshooting

### Controller doesn't work
```shell
ls /dev/input # "controller" should be listed
evtest  # press buttons to confirm
```

### Wifi won't connect

Jetson Orin Nano only supports WPA/WPA2 networks. If the network won't connect, and you are sure the
password is correct, then try another network, or try sharing network (see [Internet sharing](#internet-sharing)).

### What if I don't have a compatible monitor/keyboard?

If you have an HDMI monitor: use a DisplayPort-to-HDMI cable.

If you don't have a monitor at all, you can use a 3.3V UART debugger for installation up until initial setup, then use a USB-C cable for the rest. See [Direct connections](#direct-connections) for details.

## Changing the wifi network

Edit `/etc/netplan/01-netcfg.yaml`, change the SSID and password; reboot.

