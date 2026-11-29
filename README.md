# Multi-Robot Search and Rescue: Drone + BoomBot Navigation

**Author:** Kyaw Linn Khant

![Python](https://img.shields.io/badge/Python-3-3776AB?style=flat-square&logo=python)
![PyQt5](https://img.shields.io/badge/PyQt5-GUI-41CD52?style=flat-square&logo=qt)
![CoppeliaSim](https://img.shields.io/badge/CoppeliaSim-ZMQ_Remote_API-444444?style=flat-square)
![OMPL](https://img.shields.io/badge/OMPL-Path_Planning-444444?style=flat-square)
![OpenCV](https://img.shields.io/badge/OpenCV-Camera_Feeds-5C3EE8?style=flat-square&logo=opencv)

A simulated search-and-rescue mission in CoppeliaSim. A quadcopter flies a spiral search over the disaster area and marks each person it finds. A ground robot, BoomBot, then plans a collision-free path to each marked location with OMPL and drives there. A PyQt5 ground-control app ties it together: live camera feeds, an aerial map you can click to set goals, mission controls and manual driving.

This is the final version of the project. The first version, focused on BoomBot's path planning, is in [MobileRobot_Drone](https://github.com/KyawLinnKhant/MobileRobot_Drone).

Portfolio page: [kyawlinnkhant.github.io/KyawLinnKhant/project.html?id=searchrescue](https://kyawlinnkhant.github.io/KyawLinnKhant/project.html?id=searchrescue)

---

## How the mission runs

```
 PyQt5 ground control  ──ZMQ Remote API──►  CoppeliaSim scene
        │                                        │
        │ SET / START / STOP_WAYPOINTS           ▼
        ├──────────────────────────────►  Floor.lua: spiral waypoints for the quadcopter
        │                                        │
        │                                Quadcopter + Nose.lua: proximity sensor finds a person,
        │   victimLocationMessage  ◄─────  drops a GoalDummy at their position
        │                                        │
        │ goal, planner, speed, pause            ▼
        └──────────────────────────────►  BoomBot.lua: OMPL path to the goal, drive, avoid obstacles
```

1. **Search.** The GUI sends `SET_WAYPOINTS` and `START_WAYPOINTS` to the floor script, which generates a spiral of waypoints for the quadcopter to sweep. The search can be paused and resumed without losing its place.
2. **Detect.** A proximity sensor on the drone's nose (`Nose.lua`) checks for people below it. Each new detection spawns a numbered `GoalDummy` on the floor and sends a message such as "2nd human: X = 1.20, Y = -0.85" back to the GUI.
3. **Rescue.** The operator picks a detected location (or clicks a point on the aerial map). BoomBot plans a path with OMPL, draws it in the scene and drives it, with local obstacle avoidance from three proximity sensors on its front.

## Ground-control app (`kk23acu_mrnd_nav.py`)

- Live RGB camera, depth camera and drone camera feeds, with snapshot and rotate buttons
- Aerial shot of the map; clicking on it converts the click to world coordinates and sets the goal
- Up to five stored target points, which can be listed and sent to BoomBot one after another
- Planner selection: any of 21 OMPL planners, including RRT*, RRTConnect, BIT*, PRM*, FMT and KPIECE1
- Speed control with a manual slider, and pause and resume for both the robot and the drone
- A manual mode toggle, then driving with W, A, S and D
- A mission log showing search status and each victim location

## Files

| File | Role |
|------|------|
| `kk23acu_mrnd_nav.py` | Main PyQt5 application, talks to CoppeliaSim over the ZMQ Remote API |
| `kk23acu.py`, `kk23acu.ui` | GUI layout (Qt Designer file and its generated Python) |
| `BoomBot.lua` | Ground robot: OMPL planning, path following, obstacle avoidance, manual commands |
| `Quadcopter.lua` | Quadcopter flight control |
| `Floor.lua` | Spiral search waypoints for the drone |
| `Nose.lua` | Human detection and goal marker spawning |
| `dronecam.lua`, `kinect.lua` | Drone camera and RGB-D camera |
| `SickTIM310.lua` | SICK TiM310 laser scanner model on BoomBot |
| `Person_To_Detect.lua`, `siren.lua` | Scene props |

## Running

1. Install the Python dependencies:
   ```bash
   pip install PyQt5 opencv-python numpy icecream coppeliasim-zmqremoteapi-client
   ```
2. Open the CoppeliaSim scene and attach each Lua script to the object of the same name. The scene file itself is not included in this repo.
3. Start the app with `python kk23acu_mrnd_nav.py`, then use the menu to start the simulation and the drone search.
