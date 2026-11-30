# Automatically installed by f1tenth_setup

# Per-user ROS environment variables, written by f1tenth_setup.
ros_env=/etc/f1tenth/ros-env/$(id -un)
if [ -f "$ros_env" ]; then
    . "$ros_env"
fi
unset ros_env
