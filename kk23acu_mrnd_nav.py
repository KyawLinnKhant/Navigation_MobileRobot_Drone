# main.py
# from PyQt5.QtWidgets import QMainWindow, QApplication, QDialog
from PyQt5 import QtWidgets, QtGui, QtCore
from PyQt5.QtGui import QDoubleValidator
from coppeliasim_zmqremoteapi_client import RemoteAPIClient
from PyQt5.QtCore import QTimer, Qt
from PyQt5.uic import loadUi
import cv2
# from PyQt5.QtGui import QImage, QPixmap
from icecream import ic
import sys
import base64
import numpy as np
from PyQt5.QtWidgets import QGraphicsScene, QGraphicsEllipseItem
from PyQt5.QtGui import QPen, QBrush
from PyQt5.QtCore import Qt
from kk23acu import Ui_MainWindow  # Assuming your converted file defines a class Ui_MainWindow

class MainApp(QtWidgets.QMainWindow, Ui_MainWindow):
    def __init__(self):
        super(MainApp, self).__init__()
        self.setupUi(self)
        self.apply_number_only_validation()
        # Key states to track whether a key is being held down
        self.key_states = {
            "W": False,
            "A": False,
            "S": False,
            "D": False
        }
        self.timer = QTimer()
        self.timer.timeout.connect(self.send_manual_command)
        self.timer.start(100)  # Send commands every 100 ms (adjust as needed)

        self.comboBox.currentIndexChanged.connect(self.set_points)  # multi
        self.comboBox_2.currentIndexChanged.connect(lambda: self.go_points(self.comboBox_2.currentIndex() + 1))  # multi
        self.list_points_but.clicked.connect(self.list_all_coord)  # multi
        self.coordinates = {
            1: (0, 0),
            2: (0, 0),
            3: (0, 0),
            4: (0, 0),
            5: (0, 0)
        }
        self.actionCall_CS_sript.setCheckable(True)
        # self.actionStart_Simulation.setCheckable(True)
        self.actionLive_camera.setCheckable(True)
        self.actionDepth_camera.setCheckable(True)
        self.actionDrone_camera.setCheckable(True)

        self.actionCall_CS_sript.triggered.connect(self.on_call_cs_script)
        self.actionStart_Simulation.triggered.connect(self.on_start_simulation)
        self.actionStop_Simulation.triggered.connect(self.on_stop_simulation)
        self.actionArialShot.triggered.connect(self.on_arialshot)
        self.actionSnapShot.triggered.connect(self.on_snapshot)
        self.actionSnapDrocam.triggered.connect(self.on_snap_dronecam)
        self.actionRotate_camera.triggered.connect(self.on_rotate_cam)
        self.actionLive_camera.triggered.connect(self.on_live_cam)
        self.actionDepth_camera.triggered.connect(self.on_depth_cam)
        self.actionDrone_camera.triggered.connect(self.on_drone_cam)
        self.actionAll_Camera_On.triggered.connect(self.on_all_camera_on)
        self.actionRotate_depth.triggered.connect(self.on_rotate_depthcam)
        self.actionRotate_drocam.triggered.connect(self.on_rotate_dronecam)
        self.actionWaypoint_init1.clicked.connect(self.on_Waypt_init)
        self.actionPetrol_drone1.clicked.connect(self.on_petrol_drone)
        self.actionDrone_pause1.clicked.connect(self.on_pause_drone)
        self.actionmove_Dummy.triggered.connect(self.on_move_goal)
        self.actionmove_Robot.triggered.connect(self.on_move_robot)
        self.actionpause_Robot.triggered.connect(self.on_pause_robot)
        self.actionset_Algo_num.triggered.connect(self.nav_setnum)
        self.clear_terminal_but.clicked.connect(self.clearTerminal)
        self.my_terminal.append("click Call_CS_sript")
        # Init all the event-driven click to be disabled
        self.falsify_click()
        self.mapView = self.findChild(QtWidgets.QGraphicsView, "mapView")
        self.mapView.__class__ = ClickableGView
        self.mapView.parent().registerClick = self.registerClick

        self.timer = QTimer()
        self.timer.timeout.connect(self.perform_task)
        self.robArrtimer = QTimer()
        self.robArrtimer.timeout.connect(self.query_arr)

        self.depthCamTimer = QTimer()
        self.depthCamTimer.timeout.connect(self.update_depth_cam)

        self.droneCamTimer = QTimer()
        self.droneCamTimer.timeout.connect(self.update_drone_cam)

        self.victimLocationTimer = QTimer()
        self.victimLocationTimer.timeout.connect(self.listen_for_victim_location)


        # Set fixed sizes for each QGraphicsView
        self.graphicsView.setFixedSize(291, 201)  # RGB Camera
        self.depthView.setFixedSize(291, 201)  # Depth Camera
        self.droneView.setFixedSize(331, 161)  # Drone Camera
        self.mapView.setFixedSize(271, 271)  # Arial Shot

        self.sliderBeingDragged = False  # Track if slider is being manually adjusted
        self.isManualControl = False  # Track if the slider is being manually controlled

        self.speedSlider.setMinimum(0)
        self.speedSlider.setMaximum(200)
        self.speedSlider.setValue(100)  # Default value representing speed factor
        self.speedSlider.sliderPressed.connect(self.start_dragging)
        self.speedSlider.sliderReleased.connect(self.stop_dragging)
        self.speedSlider.valueChanged.connect(self.adjust_speed)

        # Connect your Toggle Button and Speed Slider
        self.actionToggle.clicked.connect(self.toggle_mode)
        self.speedSlider.sliderPressed.connect(self.start_dragging)
        self.speedSlider.sliderReleased.connect(self.stop_dragging)
        self.speedSlider.valueChanged.connect(self.adjust_speed)


    def nav_setnum(self):
        strnum = self.nav_val.text()
        result = self.sim.callScriptFunction("updateSearchAlgorithm", self.childRobotHandle, strnum)
        self.nav_selected.setText(result)
        ic(result)

    def set_points(self, index):  # multi
        if index >= 1 and index <= 5:  # Ensure index is between 1 and 5
            endRefX_txt = self.x_val.text()
            endRefX = float(endRefX_txt)
            endRefX = format(endRefX, ".2f")
            endRefY_txt = self.y_val.text()
            endRefY = float(endRefY_txt)
            endRefY = format(endRefY, ".2f")
            self.coordinates[index] = (endRefX, endRefY)
            self.x_val_2.setText(f"{endRefX}")
            self.y_val_2.setText(f"{endRefY}")
            self.my_terminal.append(f"Point {index} set to X = {endRefX}, Y = {endRefY}")

    def go_points(self, index):  # multi
        # Ensure index is between 1 and 5
        if index >= 1 and index <= 5:
            # Retrieve the coordinates from the dictionary
            x, y = self.coordinates.get(index, (0, 0))

            # Check if the coordinates are set
            if (x, y) != (0, 0):
                self.x_val.setText(f"{x}")
                self.y_val.setText(f"{y}")
                self.on_move_goal()  # Move the goal to these coordinates
                self.on_move_robot()
                self.my_terminal.append(f"Going to Point {index}: X = {x}, Y = {y}")
            else:
                self.my_terminal.append(f"Point {index} is not yet set.")

    def list_all_coord(self):  # multi
        self.my_terminal.append("Listing All Coordinates:")
        for point in range(1, 6):  # Fix the range to be 1 to 5
            x, y = self.coordinates.get(point, (0, 0))
            self.my_terminal.append(f"Point {point}: X = {x}, Y = {y}")

    def clearTerminal(self):
        self.my_terminal.clear()

    def falsify_click(self):
        # Disable all main actions initially
        self.actionStart_Simulation.setEnabled(False)
        self.actionStop_Simulation.setEnabled(False)
        self.actionArialShot.setEnabled(False)
        self.actionLive_camera.setEnabled(False)
        self.actionDepth_camera.setEnabled(False)
        self.actionDrone_camera.setEnabled(False)
        self.actionSnapShot.setEnabled(False)
        self.actionSnapDrocam.setEnabled(False)
        self.actionRotate_camera.setEnabled(False)
        self.actionWaypoint_init.setEnabled(False)
        self.actionPetrol_drone.setEnabled(False)
        self.actionDrone_pause.setEnabled(False)
        self.actionmove_Dummy.setEnabled(False)
        self.actionmove_Robot.setEnabled(False)
        self.actionpause_Robot.setEnabled(False)
        self.actionset_Algo_num.setEnabled(False)
        self.actionRotate_depth.setEnabled(False)
        self.actionRotate_drocam.setEnabled(False)
        self.actionAll_Camera_On.setEnabled(False)

        # Disable all QPushButtons and QComboBoxes
        for widget in self.findChildren(QtWidgets.QPushButton):
            widget.setEnabled(False)

        for widget in self.findChildren(QtWidgets.QComboBox):
            widget.setEnabled(False)

        # Lock the speed slider and toggle button
        self.speedSlider.setEnabled(False)
        self.actionToggle.setEnabled(False)

    def drone_command(self, command, data=None):
        input_data = {"command": command, "data": data}
        result2 = self.sim.callScriptFunction("handleCommand", self.floorHandle, input_data)
        ic(result2)
        return (result2)

    def on_call_cs_script(self):
        self.client = RemoteAPIClient()
        self.sim = self.client.require('sim')
        self.sim.loadScene(self.sim.getStringParam(
            self.sim.stringparam_scenedefaultdir) + '/mrnd/kk23acu_mrnd_application.ttt')  # zmq_py_drone_pioneer_tmp_nav.ttt
        self.visionSensorHandle = self.sim.getObject('/rgb')
        self.depthSensorHandle = self.sim.getObject('/depth')
        self.droneSensorHandle = self.sim.getObject('/Quadcopter/sphericalVisionRGB/sensor')
        self.floorHandle = self.sim.getScript(self.sim.scripttype_childscript, "/Floor")
        self.myDummyHandle = self.sim.getObject('./goalDummy')
        self.childRobotHandle = self.sim.getScript(self.sim.scripttype_childscript, "/BoomBot")
        self.mapSensorHandle = self.sim.getObject('/Vision_sensor')
        self.cam_angle_val.setText("90")
        self.dep_angle_val.setText("90")
        self.drone_angle_val.setText("90")

        self.x_val.setText("0.0")
        self.y_val.setText("0.0")
        self.z_val.setText("0.0")
        self.actionCall_CS_sript.setEnabled(False)
        self.actionStart_Simulation.setEnabled(True)
        status = "Script Loaded"
        ic(status)
        self.status.setText(status)
        self.comboBox.setCurrentIndex(-1)  # multi
        self.comboBox_2.setCurrentIndex(-1)  # multi
        self.my_terminal.append("click Start_Simulation")
        self.my_terminal.append("click Stop_Simulation (if necessary)")

    def on_Waypt_init(self):
        self.waypoints = [
            [2.5, -2.5, 2],
            [-2.5, -2.5, 2],
            [-2.5, 2.5, 2],
            [2.5, 2.5, 2],
            [2.5, -2.5, 2]
        ]
        status = self.drone_command("SET_WAYPOINTS", self.waypoints)
        self.actionWaypoint_init.setEnabled(False)
        self.actionPetrol_drone.setEnabled(True)
        ic(status)
        self.status.setText(status)

    def on_petrol_drone(self):
        status = self.drone_command("START_WAYPOINTS")
        self.actionPetrol_drone.setEnabled(False)
        self.actionDrone_pause.setEnabled(True)
        ic(status)
        self.status.setText(status)

    def on_pause_drone(self):
        status = self.drone_command("STOP_WAYPOINTS")
        self.actionDrone_pause.setEnabled(False)
        self.actionPetrol_drone.setEnabled(True)
        ic(status)
        self.status.setText(status)

    def on_start_simulation(self):
        self.sim.startSimulation()
        self.actionStart_Simulation.setEnabled(False)
        self.actionStop_Simulation.setEnabled(True)
        self.actionArialShot.setEnabled(True)
        self.actionLive_camera.setEnabled(True)
        self.actionDepth_camera.setEnabled(True)
        self.actionDrone_camera.setEnabled(True)
        self.actionSnapShot.setEnabled(True)
        self.actionSnapDrocam.setEnabled(True)
        self.actionWaypoint_init.setEnabled(True)
        self.actionmove_Dummy.setEnabled(True)
        self.actionset_Algo_num.setEnabled(True)
        self.actionAll_Camera_On.setEnabled(True)

        # Enable only specific buttons and controls
        self.comboBox.setEnabled(True)
        self.comboBox_2.setEnabled(True)
        self.actionWaypoint_init1.setEnabled(True)
        self.actionPetrol_drone1.setEnabled(True)
        self.actionDrone_pause1.setEnabled(True)
        self.clear_terminal_but.setEnabled(True)
        self.list_points_but.setEnabled(True)


        # Disable speed controls until robot starts moving
        self.speedSlider.setEnabled(False)
        self.actionToggle.setEnabled(False)
        self.speed_fraction.setEnabled(False)

        self.isManualControl = False  # Make sure it's in auto mode by default
        self.nav_selected.setText("Default Nav")

        status = "Simulation Started"
        ic(status)
        self.status.setText(status)

        # Start the victim location timer (every 500 ms)
        self.victimLocationTimer.start(500)
        self.searchMessageTimer = QTimer()
        self.searchMessageTimer.timeout.connect(self.listen_for_search_message)
        self.searchMessageTimer.start(500)  # Check for messages every 500 ms

    def on_stop_simulation(self):
        if self.robArrtimer.isActive():
            self.robArrtimer.stop()
        self.sim.stopSimulation()
        self.falsify_click()
        self.actionStart_Simulation.setEnabled(True)

        # Stop all timers for Continuous Display
        self.depthCamTimer.stop()
        self.droneCamTimer.stop()
        self.victimLocationTimer.stop()  # Stop listening for messages

        status = "Simulation Stopped"
        ic(status)
        self.status.setText(status)

    def on_arialshot(self):  # Arial Shot Display
        img, [self.resX, self.resY] = self.sim.getVisionSensorImg(self.mapSensorHandle)
        img = np.frombuffer(img, dtype=np.uint8).reshape(self.resY, self.resX, 3)
        img = cv2.flip(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), 0)
        self.img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(self.img_rgb.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)

        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.mapView.setScene(scene)
        self.mapView.fitInView(scene.itemsBoundingRect(), Qt.KeepAspectRatio)

    def registerClick(self, x, y):
        display_Width = self.mapView.width()
        display_Height = self.mapView.height()
        displayWidth = 250
        displayHeight = 250
        centerX = displayWidth // 2
        centerY = displayHeight // 2
        temp_X = ((x - centerX) / displayWidth) * 10.0
        temp_Y = ((centerY - y) / displayHeight) * 10.0
        coordX = temp_X - 0.16
        coordY = temp_Y + 0.16
        self.x_val.setText(f"{coordX:.2f}")
        self.y_val.setText(f"{coordY:.2f}")
        ic(displayWidth, displayHeight, self.x_val.text(), self.y_val.text())
        imgX = int(((temp_X / 10) * display_Width + centerX) / display_Width * self.resX)
        imgY = int((-(temp_Y / 10) * display_Height + centerY) / display_Height * self.resY)
        img = np.copy(self.img_rgb)  # GET THE MAP COPY
        img = cv2.circle(img, (imgX, imgY), 3, (255, 0, 0), -1)  # RED DOT
        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(img.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)
        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.mapView.setScene(scene)
        status = "Goal Shifted"
        ic(status)
        self.status.setText(status)

    def listen_for_search_message(self):
        message = self.sim.getStringSignal("searchMessage")
        if message:
            if "Search Complete" in message:
                self.status.setText("Search Complete")  # Display in Status Label
            else:
                self.my_terminal.append(message)  # Only append to terminal

            # Clear the message signal after reading
            self.sim.clearStringSignal("searchMessage")

    def on_all_camera_on(self):
        # Check all camera actions to simulate them being turned on
        self.actionLive_camera.setChecked(True)
        self.actionDepth_camera.setChecked(True)
        self.actionDrone_camera.setChecked(True)

        # Call the individual camera functions to turn them on
        self.on_live_cam()
        self.on_depth_cam()
        self.on_drone_cam()

        # Activate Arial Shot
        self.on_arialshot()

        # Optionally, update the status to show all cameras are active
        status = "All Cameras Activated"
        ic(status)
        self.status.setText(status)

    def on_snapshot(self):
        img, [resX, resY] = self.sim.getVisionSensorImg(self.visionSensorHandle)
        img = np.frombuffer(img, dtype=np.uint8).reshape(resY, resX, 3)
        img = cv2.flip(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), 0)
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        img = cv2.resize(img, (271, 271))  # Resize to fit the view size (Arial Shot size)
        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(img_rgb.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)
        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.graphicsView.setScene(scene)
        status = "Snap_shot Robot Camera"
        ic(status)
        self.status.setText(status)

    def on_snap_dronecam(self):  # Drone Camera Snapshot
        img, [resX, resY] = self.sim.getVisionSensorImg(self.droneSensorHandle)
        img = np.frombuffer(img, dtype=np.uint8).reshape(resY, resX, 3)
        img = cv2.flip(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), 0)
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
        img = cv2.resize(img, (331, 161))  # Resize to fit the view size (Drone Camera size)

        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(img_rgb.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)

        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.droneView.setScene(scene)

        status = "Snapshot from Drone Camera Taken"
        ic(status)
        self.status.setText(status)

    def on_rotate_cam(self):
        camera_rotate_angle_text = self.cam_angle_val.text()
        camera_rotate_angle = float(camera_rotate_angle_text)
        camera_rotate_angle_formatted = format(camera_rotate_angle, ".1f")
        current_pose = self.sim.getObjectPose(self.visionSensorHandle, -1)
        # current_pose = position and an orientation (quaternion) has 7 float values
        rotation_axis = [0, 0, 1];  # y-axis
        axis_pos = current_pose[:3]  # Extracting the first three elements (position part)
        camera_rotate_angle
        new_pose = self.sim.rotateAroundAxis(current_pose, rotation_axis, axis_pos, (camera_rotate_angle / 360) * 6.28)
        self.sim.setObjectPose(self.visionSensorHandle, -1, new_pose)
        status = f'Camera {camera_rotate_angle_text} rotated'
        ic(status)
        self.status.setText(status)

    def on_rotate_depthcam(self):
        camera_rotate_angle_text = self.dep_angle_val.text()
        camera_rotate_angle = float(camera_rotate_angle_text)
        current_pose = self.sim.getObjectPose(self.depthSensorHandle, -1)
        rotation_axis = [0, 0, 1]
        axis_pos = current_pose[:3]
        new_pose = self.sim.rotateAroundAxis(current_pose, rotation_axis, axis_pos, (camera_rotate_angle / 360) * 6.28)
        self.sim.setObjectPose(self.depthSensorHandle, -1, new_pose)
        status = f'Depth Camera rotated by {camera_rotate_angle_text} deg'
        ic(status)
        self.status.setText(status)

    def on_rotate_dronecam(self):
        camera_rotate_angle_text = self.drone_angle_val.text()
        camera_rotate_angle = float(camera_rotate_angle_text)
        current_pose = self.sim.getObjectPose(self.droneSensorHandle, -1)
        rotation_axis = [0, 0, 1]
        axis_pos = current_pose[:3]
        new_pose = self.sim.rotateAroundAxis(current_pose, rotation_axis, axis_pos, (camera_rotate_angle / 360) * 6.28)
        self.sim.setObjectPose(self.droneSensorHandle, -1, new_pose)
        status = f'Drone Camera rotated by {camera_rotate_angle_text} deg'
        ic(status)
        self.status.setText(status)

    def query_arr(self):
        rob_velocity = self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, "")
        rob_status = self.sim.callScriptFunction("pauseRunSetnavQuery", self.childRobotHandle, "QUERY")

        if (rob_status == "NAV"):
            self.actionmove_Robot.setEnabled(False)
            self.actionpause_Robot.setEnabled(False)
            self.robArrtimer.stop()
            status = "Destination Reached"
            self.status.setText(status)
            self.speed_fraction.setText("0")
            self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, "RESET")
        else:
            rob_velocity = rob_velocity * 100
            formatted_velocity = f"{rob_velocity:.2f}"  # Format to 2 decimal places
            self.speed_fraction.setText(formatted_velocity)

            # Automatically update to AUTO mode if the robot is running
            if not self.isManualControl:
                self.speedMode.setText("AUTO")

            # Update the slider position based on Lua's speed factor
            self.speedSlider.setValue(int(rob_velocity))

    def perform_task(self):
        img, [resX, resY] = self.sim.getVisionSensorImg(self.visionSensorHandle)
        img = np.frombuffer(img, dtype=np.uint8).reshape(resY, resX, 3)
        img = cv2.flip(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), 0)
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(img_rgb.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)

        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.graphicsView.setScene(scene)
        self.graphicsView.fitInView(scene.itemsBoundingRect(), Qt.KeepAspectRatio)

    def on_live_cam(self):
        self.actionRotate_camera.setEnabled(True)
        if self.actionLive_camera.isChecked():
            self.timer.start(300)
            status = "Robot Camera goes Live"
            ic(status)
            self.status.setText(status)
        else:
            self.timer.stop()
            status = "Robot Camera Off"
            ic(status)
            self.status.setText(status)

    def on_depth_cam(self):
        self.actionRotate_depth.setEnabled(True)
        if self.actionDepth_camera.isChecked():
            self.depthCamTimer.start(300)
            status = "Depth Camera Live"
            ic(status)
            self.status.setText(status)
        else:
            self.depthCamTimer.stop()
            status = "Depth Camera Off"
            ic(status)
            self.status.setText(status)

    def update_depth_cam(self):  # Depth Camera Display
        img, [resX, resY] = self.sim.getVisionSensorImg(self.depthSensorHandle)
        img = np.frombuffer(img, dtype=np.uint8).reshape(resY, resX, 3)
        img = cv2.flip(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), 0)
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(img_rgb.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)

        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.depthView.setScene(scene)
        self.depthView.fitInView(scene.itemsBoundingRect(), Qt.KeepAspectRatio)

    def on_drone_cam(self):
        self.actionRotate_drocam.setEnabled(True)
        if self.actionDrone_camera.isChecked():
            self.droneCamTimer.start(300)
            status = "Drone Camera Live"
            ic(status)
            self.status.setText(status)
        else:
            self.droneCamTimer.stop()
            status = "Drone Camera Off"
            ic(status)
            self.status.setText(status)

    def update_drone_cam(self):  # Drone Camera Display
        img, [resX, resY] = self.sim.getVisionSensorImg(self.droneSensorHandle)
        img = np.frombuffer(img, dtype=np.uint8).reshape(resY, resX, 3)
        img = cv2.flip(cv2.cvtColor(img, cv2.COLOR_BGR2RGB), 0)
        img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

        height, width, channel = img.shape
        bytes_per_line = 3 * width
        q_img = QtGui.QImage(img_rgb.data, width, height, bytes_per_line, QtGui.QImage.Format_RGB888)
        pixmap = QtGui.QPixmap.fromImage(q_img)

        scene = QtWidgets.QGraphicsScene()
        scene.addPixmap(pixmap)
        self.droneView.setScene(scene)
        self.droneView.fitInView(scene.itemsBoundingRect(), Qt.KeepAspectRatio)

    def on_move_goal(self):
        endRefX_txt = self.x_val.text()
        endRefX = float(endRefX_txt)
        endRefX = format(endRefX, ".2f")
        endRefY_txt = self.y_val.text()
        endRefY = float(endRefY_txt)
        endRefY = format(endRefY, ".2f")
        new_position = [endRefX, endRefY, 0]
        self.sim.setObjectPosition(self.myDummyHandle, -1, new_position)
        status = "Goal Dummy is moved"
        self.actionmove_Robot.setEnabled(True)
        ic(status)
        self.status.setText(status)

    def on_move_robot(self):
        self.speedMode.setText("AUTO")  # Show AUTO mode when simulation starts
        result = self.sim.callScriptFunction("pauseRunSetnavQuery", self.childRobotHandle, "PAUSE")
        self.actionmove_Robot.setEnabled(False)
        self.actionpause_Robot.setEnabled(True)

        # Unlock the speed slider and mode toggle
        self.speedSlider.setEnabled(True)
        self.actionToggle.setEnabled(True)
        self.speed_fraction.setEnabled(True)

        if not self.robArrtimer.isActive():
            self.robArrtimer.start(1000)
        ic(result)
        self.status.setText(result)

    def on_pause_robot(self):
        result = self.sim.callScriptFunction("pauseRunSetnavQuery", self.childRobotHandle, "PAUSE")
        self.actionpause_Robot.setEnabled(False)
        self.actionmove_Robot.setEnabled(True)
        ic(result)
        self.status.setText(result)

    def handle_simulation_message(self, message):
        """
        This function appends the message received from Lua to the QTextEdit named 'victimLocation'.
        """
        self.victimLocation.append(message)  # Display the message in the QTextEdit

    def listen_for_victim_location(self):
        """
        Continuously listens for messages sent by the Lua script via a String Signal.
        """
        message = self.sim.getStringSignal("victimLocationMessage")

        if message:
            # Adding timestamp to the message
            timestamp = QtCore.QDateTime.currentDateTime().toString("dd-MM-yyyy HH:mm:ss")
            formatted_message = f"[{timestamp}] {message}"

            self.victimLocation.append(formatted_message)  # Display the message in the QTextEdit
            self.sim.clearStringSignal("victimLocationMessage")  # Clear the signal after reading

            # Extracting coordinates from the message
            if "X =" in message and "Y =" in message:
                try:
                    parts = message.split(",")
                    x_str = parts[0].split("=")[-1].strip()
                    y_str = parts[1].split("=")[-1].strip()

                    x = round(float(x_str), 2)
                    y = round(float(y_str), 2)

                    # Find the next available slot (1 to 5)
                    for i in range(1, 6):  # Fix the range to be 1 to 5, not 0 to 4
                        if self.coordinates[i] == (0, 0):  # Empty spot
                            self.coordinates[i] = (x, y)
                            self.my_terminal.append(f"Point {i}: X = {x}, Y = {y} (Auto-registered)")
                            break
                except ValueError:
                    print("Error parsing victim location message.")

    def register_point(self, x, y):
        """
        Register a point in the available slot from 1 to 5.
        """
        for i in range(1, 6):  # Iterate over keys 1 to 5
            if self.coordinates[i] == (0, 0):  # Find the first empty slot
                self.coordinates[i] = (x, y)
                self.my_terminal.append(f"Point {i}: X = {x}, Y = {y} (Auto-registered)")
                return  # Successfully registered the point
        self.my_terminal.append("No empty slot available for new point. Maximum of 5 points reached.")

    def drone_command1(self, command, data=None):
        input_data = {"command": command, "data": data}
        result2 = self.sim.callScriptFunction("handleCommand", self.floorHandle, input_data)

        if isinstance(result2, str) and "Human" in result2:
            self.handle_simulation_message(result2)  # Print detected location to QTextEdit

        ic(result2)
        return result2

    def toggle_mode(self):
        current_mode = self.speedMode.text()

        if current_mode == "AUTO":
            # Switching to MANUAL Mode
            self.speedMode.setText("MANUAL")
            self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, "MANUAL")
            self.isManualControl = True  # Now in manual mode

            # Add this line to notify in the terminal
            self.my_terminal.append("Switched to MANUAL control mode.\nUse WASD to control the robot.")

        else:
            # Switching to AUTO Mode
            self.speedMode.setText("AUTO")
            self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, "AUTO")
            self.isManualControl = False  # Back to auto mode

            # Fetch the current speed factor from Lua when switching back to AUTO mode
            result = self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, "")
            speed_value = float(result) * 100  # Convert to 0 - 200 range
            self.speedSlider.setValue(int(speed_value))  # Update the slider position
            self.speed_fraction.setText(f"{speed_value / 100:.2f}")

            # Add this line to notify in the terminal
            self.my_terminal.append("Switched to AUTO control mode. The robot will follow the set path.")

    def start_dragging(self):
        self.sliderBeingDragged = True

    def stop_dragging(self):
        self.sliderBeingDragged = False
        if self.isManualControl:
            value = self.speedSlider.value()
            speed_factor = value / 100

            # Send the manually set speed to Lua
            result = self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, speed_factor)
            ic(f"Speed Factor Set: {speed_factor}")
            ic(result)

    def adjust_speed(self, value):
        speed_factor = value / 100  # Scale to match Lua's 0.5 to 2.0 range
        self.speed_fraction.setText(f"{speed_factor:.2f}")

        if self.speedMode.text() == "MANUAL":
            # Send the speed factor update to Lua
            result = self.sim.callScriptFunction("velocityQuery", self.childRobotHandle, speed_factor)
            ic(f"Speed Factor Updated (Manual Mode): {speed_factor}")
            ic(result)

    def keyPressEvent(self, event):
        key = event.key()
        if key == QtCore.Qt.Key_W:
            self.key_states["W"] = True
        elif key == QtCore.Qt.Key_A:
            self.key_states["A"] = True
        elif key == QtCore.Qt.Key_S:
            self.key_states["S"] = True
        elif key == QtCore.Qt.Key_D:
            self.key_states["D"] = True
        elif key == QtCore.Qt.Key_Space:
            self.key_states["SPACE"] = True  # Stop the robot
        self.send_manual_command()

    def keyReleaseEvent(self, event):
        key = event.key()
        if key == QtCore.Qt.Key_W:
            self.key_states["W"] = False
        elif key == QtCore.Qt.Key_A:
            self.key_states["A"] = False
        elif key == QtCore.Qt.Key_S:
            self.key_states["S"] = False
        elif key == QtCore.Qt.Key_D:
            self.key_states["D"] = False
        elif key == QtCore.Qt.Key_Space:
            self.key_states["SPACE"] = False  # Release stop key
        self.send_manual_command()

    def send_manual_command(self):
        if self.speedMode.text() == "MANUAL":  # Ensure manual mode is active
            command = None
            speed_factor = self.speedSlider.value() / 100  # Get speed factor from slider (0 to 2.0)

            # Handle diagonal movements first
            if self.key_states["W"] and self.key_states["A"]:
                command = "FORWARD_LEFT"
            elif self.key_states["W"] and self.key_states["D"]:
                command = "FORWARD_RIGHT"
            elif self.key_states["S"] and self.key_states["A"]:
                command = "BACKWARD_LEFT"
            elif self.key_states["S"] and self.key_states["D"]:
                command = "BACKWARD_RIGHT"
            # Handle straight movements
            elif self.key_states["W"]:
                command = "FORWARD"
            elif self.key_states["S"]:
                command = "BACKWARD"
            elif self.key_states["A"]:
                command = "LEFT"
            elif self.key_states["D"]:
                command = "RIGHT"

            # Stop if no keys are pressed or if Space is pressed
            if command is None or self.key_states.get("SPACE", False):
                command = "STOP"

            # Send the command along with speed_factor to Lua script
            result = self.sim.callScriptFunction("manualControlCommand", self.childRobotHandle, command, speed_factor)
            ic(f"Command Sent: {command} with Speed Factor: {speed_factor}")
            ic(result)


    def apply_number_only_validation(self):
        # Create a QDoubleValidator to allow only numbers (decimals and integers)
        number_validator = QDoubleValidator(-9999.0, 9999.0, 2)  # Allow a wide range of numbers with 2 decimal places

        # Ensure validator allows both negative and positive numbers
        number_validator.setNotation(QDoubleValidator.StandardNotation)

        # Apply the validator to all QLineEdit widgets
        for widget in self.findChildren(QtWidgets.QLineEdit):
            widget.setValidator(number_validator)

class ClickableGView(QtWidgets.QGraphicsView):
    def __init__(self, parent=None):
        super().__init__(parent)
        self.setAlignment(Qt.AlignCenter)
        self.setMouseTracking(True)

    def mousePressEvent(self, event):
        if event.button() == Qt.LeftButton:
            x = event.pos().x()
            y = event.pos().y()
            self.parent().registerClick(x, y)


if __name__ == "__main__":
    import sys

    app = QtWidgets.QApplication(sys.argv)
    main_app = MainApp()
    main_app.show()
    sys.exit(app.exec_())
