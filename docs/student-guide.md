# Student guide

<!-- f1 init is on main, in f1/. The other f1 commands are on the f1 branch. Not tested there: f1 setup, f1 sim, and the whole car side. -->

You work on each lab in its own directory, with pixi. You run your lab in the simulator on your laptop, then send it to the car and run it there over `ssh`.

<!-- TODO f1: You work on each lab in its own directory, with pixi and one command, `f1`. `f1` runs your lab in the simulator on your laptop, and sends it to the car and runs it there. -->

Note that this course supports Linux. WSL may work, but you are on your own. macOS isn't supported, since packing a lab for the car needs Linux.

## Getting started

Your TA gives you a team account, a car, a domain ID, and the team's first password. The examples below use the team account `team1` on the car `vader`.

Once, before your first lab:

1. Install pixi from [the pixi installation page](https://pixi.prefix.dev/latest/installation/). You also need `git` and `ssh`, which most Linux systems already have.

2. If you don't have an SSH key yet, make one:
   
   ```shell
   ssh-keygen -t ed25519
   ```

3. Log in to the car once:
   
   ```shell
   ssh team1@vader.local
   ```
   
   If your laptop sees `vader`, you will get a prompt like this:
   ```shell
   The authenticity of host 'vader.local (192.168.88.104)' can't be established.
   ED25519 key fingerprint is: SHA256:ASfvjjFyNGYcKpgLIl6rJ9FIsGmihFzQ85c0tP3T7Hw
   Are you sure you want to continue connecting (yes/no/[fingerprint])?
   ```
   Enter `yes`, and you will be logged into the car.
   
   **The first time your team logs in, you must change the team's password.** Enter the current one, then a new one. Give the new password to the rest of your team.

   If the connection fails, try `vader` (without the `.local`), or ask your TA for the IP address of the car, and use that instead of `vader.local`.

4. Copy your SSH key to the car, so `ssh` stops asking for the password:
   
   ```shell
   ssh-copy-id team1@vader.local
   ```

<!-- TODO f1:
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
-->

Pixi is a package manager based on Conda, like `apt` or `pip`, and it replaces `rosdep`. In Pixi, each environment is self-contained, so each lab has *its own environment*, and an old lab keeps working when a new one changes. See [Using Pixi for Robotics](https://pixi.prefix.dev/latest/robotics/) for a brief ROS-focused introduction, or [First Workspace](https://pixi.prefix.dev/latest/first_workspace/) for general usage information.

## Start a lab

1. Clone the lab's starter repo, and go into it. Your TA gives you its URL (`STARTER_URL` here):
   
   ```shell
   git clone STARTER_URL lab1
   cd lab1
   ```
   
   <!-- TODO: the starter repos don't exist yet. Put a real URL here once they do. -->

   If the starter has no `pixi.toml`, set it up with `f1 init` first (see [Start a lab without a starter](#start-a-lab-without-a-starter)), then continue here.

2. Install the environment, then commit `pixi.lock` with your lab:
   
   ```shell
   pixi install
   git add pixi.lock
   git commit -m "Add pixi.lock"
   ```
   
   `pixi.lock` records the exact version of every package in the lab's environment. With it committed, your teammates and the car get the same packages you tested with. Without it, `pixi install` may pick newer versions, and code that worked yesterday can break.

3. Set your team's settings in `pixi.toml`, under `[activation.env]`. Your TA gives you all three:
   
   ```toml
   [activation.env]
   TEAM = "team1"
   CAR = "vader.local"
   ROS_DOMAIN_ID = "1"
   ```
   
   Commit them with the lab, so your teammates get them too. To use another car, change `CAR`.

4. Open a pixi shell:
   
   ```shell
   pixi shell
   ```
   
   This activates the lab's environment in your terminal, so `ros2`, `rviz2` and your packages are on your `PATH`, and your team's settings are set. The rest of this guide runs commands in a pixi shell. Type `exit` to leave it.
   
   You can also run any command in a one-time pixi shell with `pixi run`, for example `pixi run rviz2`. Each new terminal needs its own `pixi shell` (or `pixi run`). To have your editor see the environment too, see [Use an editor with the lab's environment](#use-an-editor-with-the-labs-environment).

The starter comes with:

- `pixi.toml`: the lab's environment and tasks, for your laptop and the car.
- `tools/pack.sh`: packs the lab for the car. `pixi run deploy` and `pixi run drive` run it when the lab has changed.
- `tools/deploy.sh`: sends the lab to the car. `pixi run deploy` and `pixi run drive` run it.
- `config/lab.rviz`: the lab's RViz layout, which `pixi run rviz` opens.
- `tools/particle_filter/pixi.toml`: particle_filter, for labs that use it (see [Use a ROS package from git](#use-a-ros-package-from-git)).
- `.gitignore`: keeps `.pixi/` and `.pack/` out of git (and off the car).

`pixi.toml` has a task, `go`, which launches your package:

```toml
go = "ros2 launch my_pkg launch.py"
```

Edit it to run what you need. `go` runs your code in the lab's *car environment*, with only the packages your `package.xml` lists plus basics like `ros2 launch`. If it runs on your laptop, it will run on the car. Everything else (`pixi shell`, the simulator, `rviz2`) uses the full environment, with the ROS desktop and the simulator.

### pixi builds your packages

You don't run `colcon build`, and you don't source `install/setup.bash`. Each of your packages is listed in `pixi.toml` by its `package.xml`:

<!-- TODO: rename to ros2-* once pixi names a package.xml path dependency ros2-* (pixi 0.86.0 still requires ros-jazzy-*). -->

```toml
[dependencies]
ros-jazzy-my-pkg = { path = "my_pkg/package.xml" }
```

So pixi builds it with the ROS build tools and installs it into the lab's environment, like any other package. `pixi run` and `pixi shell` rebuild it first when its files have changed, and a pixi shell has already set up everything `setup.bash` would. The car gets the same build, made for its processor. If the build fails, pixi prints the error and stops. Fix it and run the command again. Note that a syntax error in a Python file can show up last as a missing `.pyc` file (`... listed in $RATTLER_BUILD_PACKAGE_FILES does not exist`). The real `SyntaxError` is further up in the output.

A pixi shell that is already open doesn't see your changes. Run `pixi install` in it, use `pixi run go`, which rebuilds first, or open a new pixi shell.

### Start a lab without a starter

If your lab doesn't come with a `pixi.toml`, `f1 init` writes one, with `tools/pack.sh`, `tools/deploy.sh`, the simulator's RViz layout as `config/lab.rviz`, and `tools/particle_filter/pixi.toml` for labs that use particle_filter.

1. Install `f1` once:
   
   ```shell
   pixi global install --git https://github.com/unlv-f1/f1tenth_platform --branch main --subdirectory f1 f1
   ```
   
   To update it later, run `pixi global update f1`.

2. Put your package in a directory of its own inside the lab, so its `package.xml` is at `my_pkg/package.xml`. Then, in the lab directory:
   
   ```shell
   git init
   f1 init
   ```
   
   It uses the first `*/package.xml` it finds. If the lab has more than one package, name the one to run (`f1 init my_pkg`), then add the others by hand (see [Add another package of your own](#add-another-package-of-your-own)).

3. **Edit the `go` and `drive` tasks in `pixi.toml`.** Both launch `launch.py` from your package, which may not be the name of your launch file. See [Change what `go` runs](#change-what-go-runs). `f1 init` also writes placeholder team settings (`team1`, `vader.local`, `1`), which you set in step 3 of Start a lab.

4. Commit `pixi.toml`, `tools/`, `config/` and `.gitignore` with your lab.

Then continue from step 2 of [Start a lab](#start-a-lab).

<!-- TODO f1: `f1 sim` and `f1 go` both start the `go` task. -->


## Run your first project locally

Start the simulator, in a pixi shell:

```shell
ros2 launch f1tenth_gym_ros gym_bridge_launch.py
```

The simulator opens Foxglove in your browser to visualize your robot! To start it without opening a browser, for example to use RViz instead, add `open_foxglove:=False`:

```shell
ros2 launch f1tenth_gym_ros gym_bridge_launch.py open_foxglove:=False
```

Your team's `ROS_DOMAIN_ID` keeps your topics apart from other teams', so you won't see their robots (or drive them). Note that the simulator and your car share it, so don't run both at once.

Then start your nodes, in another pixi shell:

```shell
pixi run go
```

Anything after `pixi run go` is added to the end of the `go` task, so you can change a launch argument without editing `pixi.toml`:

```shell
pixi run go speed:=2.0
```

Start RViz:

```shell
pixi run rviz
```

It starts in the background, so you can keep using the terminal, and it keeps running after you close it. It opens the lab's layout, `config/lab.rviz`. **Remember to save your changes to the layout when you make them** (*File* → *Save Config*), and commit them with your lab. If RViz doesn't appear, its output is in `.pixi/rviz.log`.

<!-- TODO f1:
Run it in the simulator:

```shell
f1 sim
```

This starts the simulator, waits until it publishes `/scan`, then starts your `go` task. Both run in one window, with a log for each. The simulator opens Foxglove in your browser to visualize your robot! The simulator's topics stay on your laptop, so you won't see other teams' robots (or drive them).

Anything after `f1 sim` is added to the end of the `go` task (`f1 sim speed:=2.0`).
-->

## How to run on the car

Your laptop must be on the same Wi-Fi network as the car. Run these in the lab directory. They use the car and team account from `pixi.toml`.

1. Send your lab to the car, and run it:
   
   ```shell
   pixi run drive
   ```
   
   This sends your lab to the car if it changed, then runs the car's stack (the drivers for the motor, steering, lidar, and controller). After 5 seconds, it starts your launch file. Both run in this terminal, and their output is mixed together. It packs and sends your lab first, so the first time can take a few minutes before any output from the car appears.
   
   The first time, it sends about 300 MB. After that, it only sends what changed. **Packing needs internet on your laptop**, the first time and whenever your lab changes.

2. Turn on the controller: press the PS button until its light comes on. It's connected to the car when the light stops flashing and stays solid.

3. Hold R1 on the controller to let your node drive. Let go to stop. See [Driving controls](#driving-controls).

4. When you're done, press Ctrl-C. This stops your nodes and the stack, and frees the car for other teams. Losing the connection does the same, within about a minute.

To send your lab without running it, use `pixi run deploy`.

- **Sending your lab replaces what your team had on the car.** Each team has one place on the car, and the last one sent wins, from any lab and any teammate. While anyone is driving the car, including a teammate, `deploy` and `drive` stop without sending anything.
- Commands on the car run in `f1/lab`, so relative paths like `config/fast.yaml` work the same as on your laptop. The car gets every file git sees (tracked files, and new files that aren't ignored).
- `drive` runs its own command on the car, not your `go` task. See [Change what `go` runs](#change-what-go-runs).

`tools/deploy.sh` lists the commands it runs, if you want to run them by hand.

<!-- TODO f1:
1. Send your lab to the car with `f1 ready`. This builds your packages for the car, sends the lab's whole environment, and starts the car's stack. The first time, it sends about 300 MB. After that, it only sends what changed. **This needs internet on your laptop**, the first time and whenever your dependencies change.
2. Start your nodes with `f1 go`. This starts the stack if it isn't running, then starts (or restarts) your `go` task on the car. It shows the stack and your nodes, each with its log. As with `f1 sim`, anything after `f1 go` is added to the `go` task (`f1 go speed:=2.0`).
3. Hold R1 on the controller to let your node drive.
4. When you're done, run `f1 stop-all`.

- **`f1 ready` replaces what your team had on the car.** Each team has one place on the car, and the last `f1 ready` wins, from any lab and any teammate.
- **Quitting the `f1 go` view leaves everything running**, and so does losing Wi-Fi. Run `f1 go` again to see it.
- `f1 stop` stops your nodes. The stack keeps running, and the car stays yours.
- `f1 stop-all` stops your nodes and the stack, and frees the car for other teams.
- If you forget, everything stops 10 minutes after your last `f1` command finishes.
-->

### Driving controls

With the stack running and a controller paired:

- **Hold L1** and use the sticks to drive by hand.
- **Hold R1** to let the car follow commands on `/drive`. Let go to stop.
- If both are held, the controller takes priority.

### Sharing a car

One team uses a car at a time. If someone is using the car (another team, or a teammate), `pixi run deploy` and `pixi run drive` tell you and stop, before sending anything. Try again when they're done, or use another car. If nobody is using it and it stays taken, ask a TA to restart it.

<!-- TODO f1:
If another team has it, `f1` tells you who.

If they've left and it stays taken, ask a TA to restart it.
-->

### Seeing your robot

While your nodes run on the car, you can see its topics on your laptop with RViz, Foxglove, or `ros2 topic`. `pixi run` already has your team's `ROS_DOMAIN_ID` from `pixi.toml`, so run:

```shell
pixi run rviz
```

If you see no topics from the car, check your laptop's firewall. ROS 2 needs the car's UDP traffic, including multicast, to reach your laptop.

<!-- Tested 2026-12-04 (TESTING-SETUP.md): the laptop saw all of the car's nodes and topics with the same ROS_DOMAIN_ID once its firewall allowed the car's traffic. Tested again 2026-12-04 over USB-C during pixi run drive: with the same ROS_DOMAIN_ID, the laptop saw the car's 8 nodes and 18 topics with default discovery and no firewall change. -->

## Extras

All the commands, run in the lab directory. In a pixi shell, you can leave out `pixi run` for everything but the tasks (`go`, `rviz`, `pack`, `deploy`, and `drive`).

| Command                                                     | What it does                                  |
| ----------------------------------------------------------- | --------------------------------------------- |
| `pixi install`                                              | Install the lab's environment on your laptop. |
| `pixi run ros2 launch f1tenth_gym_ros gym_bridge_launch.py` | Start the simulator.                          |
| `pixi run go [ARG]...`                                      | Start the `go` task on your laptop.           |
| `pixi run rviz`                                             | Start RViz in the background.                 |
| `pixi run pack`                                             | Pack the lab for the car into `.pack/env`.    |
| `pixi shell`                                                | Activate the lab's environment.               |
| `pixi run COMMAND`                                          | Run `COMMAND` in a one-time pixi shell.       |
| `pixi run deploy`                                           | Pack the lab if it changed, and send it.      |
| `pixi run drive`                                            | Deploy, then run the stack and your nodes.    |
| `ssh -tt TEAM@CAR f1-run COMMAND`                           | Run the stack and `COMMAND` on the car.       |

<!-- TODO f1:
| Command           | What it does                                                               |
| ----------------- | -------------------------------------------------------------------------- |
| `f1 setup`        | Save the car and team account, and copy your SSH key to it.                |
| `f1 init [PKG]`   | Write `pixi.toml` for the package in `PKG` (or the first `*/package.xml`). |
| `f1 sim [ARG]...` | Start the simulator, then the `go` task, on your laptop.                   |
| `f1 ready`        | Send this lab to the car and start the stack.                              |
| `f1 go [ARG]...`  | Start the `go` task on the car, and show it and the stack.                 |
| `f1 stop`         | Stop the `go` task on the car. The stack keeps running.                    |
| `f1 stop-all`     | Stop the `go` task and the stack, and free the car for other teams.        |
-->

### Use an editor with the lab's environment

Your editor needs the lab's environment to find `rclpy`, your messages, and your other packages. Without it, the editor marks every ROS import as missing, and it can't complete or look them up. Use the `default` environment (`.pixi/envs/default`), which has everything the car environment has, plus the simulator. Run `pixi install` first, so it exists.

The quickest way is to start the editor from a pixi shell, so it inherits the environment:

```shell
pixi shell
code .
```

If VS Code or PyCharm is already running, this opens a window in the running editor, which doesn't see the environment. Quit it first. If `pixi shell` doesn't activate the environment (for example, your `~/.bashrc` starts another shell), see [Shell](https://pixi.prefix.dev/latest/advanced/pixi_shell/) for `pixi shell-hook` instead.

To set up your editor once instead, so it finds the environment however you start it:

- **VS Code:** The [Python extension](https://marketplace.visualstudio.com/items?itemName=ms-python.python) finds the environment in `.pixi` on its own. If it doesn't, run *Python: Select Interpreter* from the Command Palette, and choose `.pixi/envs/default/bin/python`. See [VSCode](https://pixi.prefix.dev/latest/integration/editor/vscode/).
- **PyCharm (and other JetBrains IDEs):** PyCharm doesn't support pixi yet, so add the `pixi-pycharm` shim to the lab's `sim` feature (not to `[dependencies]`, which the car gets too):
  
  ```shell
  pixi add --feature sim pixi-pycharm
  ```
  
  Then open *Add Python Interpreter*, choose *Conda Environment*, and set *Conda Executable* to the path this prints:
  
  ```shell
  pixi run 'echo $CONDA_PREFIX/libexec/conda'
  ```
  
  Each lab has its own shim, so set this again for each lab. Mark `.pixi` as excluded (right-click it, then *Mark Directory as* → *Excluded*), so PyCharm doesn't index the whole environment. Don't add or remove packages from PyCharm. Edit `package.xml` instead (see [Add a dependency](#add-a-dependency)). See [JetBrains](https://pixi.prefix.dev/latest/integration/editor/jetbrains/) for screenshots, and for a way without the shim.
- **Zed:** Zed supports pixi on its own. If it hasn't picked the lab's environment, choose `default` in its environment selector. See [Zed](https://pixi.prefix.dev/latest/integration/editor/zed/).

#### With direnv

[direnv](https://direnv.net/) activates the lab's environment whenever you `cd` into the lab, so you don't need `pixi shell`. Editors with direnv support use it too. VS Code has the [direnv extension](https://marketplace.visualstudio.com/items?itemName=mkhl.direnv), JetBrains IDEs have the [Direnv plugin](https://plugins.jetbrains.com/plugin/15285-direnv-integration), and Zed supports it on its own.

1. Install direnv, and hook it into your shell (see [Setup](https://direnv.net/docs/hook.html)):
   
   ```shell
   pixi global install direnv
   ```

2. In the lab directory, tell direnv to use the lab's environment:
   
   ```shell
   echo 'layout pixi' > .envrc
   direnv allow
   ```

**When `pixi.toml` or `pixi.lock` changes (for example after `git pull`), direnv stops until you run `direnv allow` again.** Activating an environment can run code, so look at the change first. See [Direnv](https://pixi.prefix.dev/latest/integration/third_party/direnv/).

### Change what `go` runs

Edit the `go` task in `pixi.toml`, under `[feature.car.tasks]`. Put the launch arguments that don't change there, and give the ones that do on the command line (`pixi run go speed:=2.0`):

```toml
go = "ros2 launch my_pkg launch.py ttc_thresh:=0.3"
```

The `drive` task runs its own command on the car. Edit it too. It can launch a different file than `go` (for example a car launch file with the car's frame names):

```toml
drive = { cmd = "ssh -tt $TEAM@$CAR f1-run ros2 launch my_pkg launch.py ttc_thresh:=0.3", depends-on = ["deploy"] }
```

`drive` runs one command on the car. To run several nodes there, put them in a launch file. (`go` can run several commands joined with `&`, but `drive` can't.) Use paths relative to the lab directory in `drive`, not `$PWD`, since `$PWD` is your laptop's directory.

<!-- TODO f1: Note that `go` must be a plain command. It can't use pixi's task arguments (`{{ arg }}`), since the car has no pixi. -->

### Add a dependency

Add it to your package's `package.xml`, as in any ROS package, with the package's rosdep key. pixi reads `package.xml` and installs the matching packages on your laptop and the car, the next time you run `pixi install`, `pixi run` or `pixi shell`. You don't need to add it to `pixi.toml`.

```xml
<depend>ackermann_msgs</depend>
<exec_depend>python3-scipy</exec_depend>
```

**List everything your code imports in `package.xml`.** The car only has what you list, so a missing dependency fails there with `ModuleNotFoundError`. `pixi run go` uses the same packages as the car, so if it runs on your laptop, it will run on the car.

If pixi says it can't find a package for a rosdep key, check the key's spelling on [the rosdep key lists](https://github.com/ros/rosdistro/tree/master/rosdep), then ask your TA.

### Add another package of your own

<!-- TODO: rename to ros2-* once pixi names a package.xml path dependency ros2-* (pixi 0.86.0 still requires ros-jazzy-*). -->

Add it to `[dependencies]` in `pixi.toml`, next to the first one. The name must be `ros-jazzy-` and the package's name, with `-` instead of `_`:

```toml
ros-jazzy-my-other-pkg = { path = "my_other_pkg/package.xml" }
```

Then add its directory to the `inputs` of the `pack` task, so a change to it gets packed:

```toml
pack = { cmd = "bash tools/pack.sh", inputs = ["pixi.toml", "pixi.lock", "tools/**", "my_pkg/**", "my_other_pkg/**"], outputs = [".pack/env/**"] }
```

### Use a ROS package from git

Some labs use a ROS package that isn't on the package channels, such as [particle_filter](https://github.com/f1tenth/particle_filter). You don't clone it. pixi builds it from git, for your laptop and for the car.

For particle_filter, `f1 init` already wrote the package for it, `tools/particle_filter/pixi.toml`. To use it, uncomment this line in `[dependencies]` in `pixi.toml`, then run `pixi install`:

```toml
ros2-particle-filter = { path = "tools/particle_filter" }
```

If your lab doesn't have `tools/particle_filter/pixi.toml`, make it:

```toml
[package.build]
backend = { name = "pixi-build-ros", version = "*" }

[package.build.source]
git = "https://github.com/f1tenth/particle_filter.git"
branch = "jazzy-rmgpu"

[package.build.config]
distro = "jazzy"
# rosdep keys that pixi doesn't know yet
extra-package-mappings = [
  { cython3 = { conda = ["cython"] } },
  { python3-dev = { conda = ["python"] } },
]

# range_libc's CMakeLists.txt adds -march=native, which the car's compiler
# rejects when it builds on your laptop. The last -march wins. CUDAARCHS is
# the car's GPU (Orin).
[package.build.target.linux-aarch64.config]
env = { CXXFLAGS = "-march=armv8.2-a", CUDAARCHS = "87" }

# CUDA for the car's GPU (range_method rmgpu). The cars have CUDA 13.
[package.target.linux-aarch64.build-dependencies]
cuda-nvcc_linux-aarch64 = "13.*"

[package.target.linux-aarch64.run-dependencies]
cuda-cudart = "13.*"
```

Then add the line above to `[dependencies]`. Check that the `inputs` of the `pack` task include `tools/**`, so it packs again when the wrapper changes:

```toml
pack = { cmd = "bash tools/pack.sh", inputs = ["pixi.toml", "pixi.lock", "tools/**", "my_pkg/**"], outputs = [".pack/env/**"] }
```

For another package from git, the name must be `ros2-` and the package's name, with `-` instead of `_`. Put it in `[dependencies]`, not in a feature, so the car gets it too.

Note that your own `package.xml` must not list it (no `<depend>particle_filter</depend>`). pixi would look for a `ros2-particle-filter` package on the package channels, which doesn't exist, and the build fails.

**On the car, particle_filter is built with CUDA**, so `range_method: rmgpu` (its default) runs on the GPU. On your laptop it is built without CUDA, so use `rm` (or another CPU method) in the simulator's config. `rmgpu` stops with an error there.

### Give the simulator a config file

Give the launch file a config file, a map, or both, with absolute paths. A relative path is read from inside the simulator's package instead of your lab. `$PWD` makes the path absolute:

```shell
ros2 launch f1tenth_gym_ros gym_bridge_launch.py config:=$PWD/config/sim.yaml map_path:=$PWD/maps/my_map.yaml
```

- Start your config from a copy of the simulator's `sim.yaml`, and keep its `bridge: ros__parameters:` layout. A `sim.yaml` from an older config may not work. For example, `num_agent` is now `num_agents`, and the old name fails with `KeyError: 'num_agents'`.
- Keep the map's yaml, its image and any csv files it references in one directory.
- A map from slam_toolbox (its `.yaml` and `.pgm`) works as it is. Without a centerline, the simulator says "Map has no centerline/raceline" and turns off lap counting, and everything else works.
- Set the car's start pose in your config to a free spot on your map. The default start can be outside a custom map, and the simulator doesn't warn you.
- A centerline is optional. If you want lap counting, name it in the yaml (`centerline: my_map_centerline.csv`, as the simulator's `levine.yaml` does), or put `my_map_centerline.csv` next to `my_map.yaml`. Its first line is a header with at least `x_m` and `y_m` (such as `# x_m, y_m, w_tr_right_m, w_tr_left_m`), then one point per line. A `centerline:` key that names a missing file stops the simulator with a `FileNotFoundError`.
- Turn off Foxglove with `open_foxglove:=False` on the command line. The simulator ignores that setting in your own config.

### Give your nodes a config file

Keep your nodes' parameters in a file in your lab, such as `config/params.yaml`, and commit it. `pixi run deploy` sends every file git sees to the car, and commands on the car run in `f1/lab`. Tasks on your laptop run in the lab directory. So the same relative path works in both places.

The file uses the usual ROS parameter layout, with your node's name at the top:

```yaml
safety_node:
  ros__parameters:
    ttc_thresh: 0.3
```

Let your launch file take the file as an argument:

```python
from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node


def generate_launch_description():
    return LaunchDescription([
        DeclareLaunchArgument("params", default_value="config/params.yaml"),
        Node(
            package="my_pkg",
            executable="safety_node",
            parameters=[LaunchConfiguration("params")],
        ),
    ])
```

Then pick a file when you run it, on your laptop or in the `drive` task:

```shell
pixi run go params:=config/fast.yaml
```

To run one node without a launch file, give the file with `--ros-args`:

```shell
ros2 run my_pkg safety_node --ros-args --params-file config/params.yaml
```

A relative path is read from where the command runs, so run these from the lab directory.

<!-- TODO f1:
### See the car's logs after you quit

```shell
ssh team1@vader.local journalctl --user -u f1
```
-->
