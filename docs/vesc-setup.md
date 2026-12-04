# Setting up the VESC

The VESC is the electronic speed control for the car. See [the official guide](https://f1tenth.readthedocs.io/en/main/getting_started/firmware/firmware_vesc.html) for more in-depth instructions, but note that some of it, such as the motor configuration XML, may be out of date. 

## You will need
- [VESC Tool](https://vesc-project.com/vesc_tool)
- micro-USB cable
- Patience

## Basic setup
All current instructions for the VESC setup point to a motor configuration XML that was written for a much older firmware, with different options. So, the best way is to start fresh:

1. Connect battery to car
2. Connect your laptop to VESC with micro-USB cable
3. Following [the official instructions](https://vesc-project.com/node/179), flash the newest firmware
4. Set motor poles (2 for older smooth wire motors, part 3351; 4 for newer braided wire motors), gear ratio (check the manual), wheel diameter (measure), battery type (LIPO), battery capacity (on the battery label)
5. Warm up the motor & *then* run detection
6. In App Cfg > General > General:
  - Timeout = 100ms
  - Timeout Brake Current = a pretty high value
  - If the vesc driver crashes, this will bring the car to a stop safely
7. In Motor Cfg > FOC > Sensorless:
  - Start type = "Fast start"
  - Openloop Hyst / Ramp Time / Lock Time / Time = 0.1 / 0.1 / 0.0 / 0.1 s
  - Openloop ERPM at Min Current = 0.1-0.2
8. Click Motor Write to write the configuration.

Now the VESC will work, but the default configuration may exhibit some unwanted behaviors. We have experienced jerky starts and the car not being able to move at low speed. To improve the behavior, proceed to tuning the VESC.

## Tuning the VESC
1. In Motor Cfg > PID Controllers > General > Speed Controller:
  - Minimum ERPM = 500
  - Speed PID Kd = 0.0
  - Speed PID Ki = 0.0 (for testing only, set after in PID tuning)
  and write the configuration.
2. Now test it with wheels off the ground w/ 1500 RPM. Look at the RT graph for ERPM vs IQ. If IQ is closer to 15A than 0A, this means that the VESC is sending current but the motor isn't turning, so we will increase the min current. In Motor Cfg > FOC > Sensorless:
  - raise Openloop Current Max until wheels still move at ~800-1000 ERPM (raise from below), then
  - raise Openloop Current Boost to 2-4A.
4. Finally, tune the PID controller with wheels off the ground as the official guide instructs. Make sure to write the configuration after changing any values. Looking at the ERPM vs Time graph:
  - Tune Kp, expect ~0.004 - 0.006
  - Set Ki = 3e-5
  - If there are still lots of oscillations, increase Kd.

At this point, the car should be able to crawl on the ground at about ~0.2m/s, and starts should be relatively smooth but fast. If there are still issues, try raising Motor Cfg > FOC > VSS > Openloop ERPM in increments of 500.

