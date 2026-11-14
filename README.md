# Getting Started

## Install Jetson Linux
Most of this section paraphrased from the [quick start guide](https://docs.nvidia.com/jetson/orin-nano-devkit/user-guide/latest/quick_start.html).

For all of the following steps interfacing with the Jetson, you can either connect a keyboard and mouse to the Jetson, or you can use a 3.3V UART debugger to open a direct serial console.

**1. Create installation media**

In the [download center](https://developer.nvidia.com/embedded/jetson-linux-archive), choose the latest version, then "Download JetPack ISO Image." Create a bootable USB disk from the downloaded image. On Linux, you can use Startup Disk Creator (Ubuntu), Balena Etcher, `writedisk`, etc.

**2. Install from installation media

Plug the USB disk into the Jetson, press `ESC` while booting, select `Boot Manager`, then the USB disk. **If the installer asks to update the firmware, press `Y`** (the Jetson may reboot several times).

At the GRUB menu, select `Install Jetson ISO r39.*`, then select where the OS will be installed (NVMe in our case). Reboot when prompted, and remove the USB disk.

**3. Perform Jetson Linux first-time setup**
> *If you exit the setup at any time, you will have to restart the Jetson and start over.*

On first boot, you will have to complete a first-time setup. Make sure you connect to a network with internet access, and select an appropriate username for the main administrative account. 

Once setup is complete, you may disconnect keyboard/monitor/UART.

## Configure the system

**1. Perform our system modifications**

Connect via SSH, copy our setup, run it, and reboot.

```shell
ssh-copy-id user@robot # so you don't have to keep entering the password
scp -r jetson_setup user@robot:~/jetson_setup
# or: git clone jetson_setup
ssh user@robot
sudo ./jetson_setup/setup.sh
sudo reboot
```

**2. Setup the controller**

Pair the controller:
```shell
bluetoothctl
power on
scan on

# Wait for the "Wireless Controller" (DUALSENSE) to appear
trust <MAC_ADDRESS>
pair <MAC_ADDRESS>
connect <MAC_ADDRESS>
```

Test if it worked: 
```shell
ls /dev/input # "controller" should be listed
evtest  # press buttons to confirm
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

# Useful info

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

Open a serial terminal to the device (`/dev/ttyACM*` or `/dev/ttyUSB*`):
```shell
# sudo is unnecessary if your user is in the `dialout` group
sudo screen /dev/ttyACM0
