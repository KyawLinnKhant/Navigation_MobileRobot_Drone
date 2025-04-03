sim=require'sim'
simOMPL=require'simOMPL'

function sysCall_init()
    robotHandle=sim.getObject('..')
    refHandle=sim.getObject('../ref')
    frontRefHandle=sim.getObject('../frontRef')
    leftMotorHandle=sim.getObject('../leftMotor')
    rightMotorHandle=sim.getObject('../rightMotor')
    collVolumeHandle=sim.getObject('../coll')
    goalDummyHandle=sim.getObject('../goalDummy')
    sensorMiddle = sim.getObjectHandle('/BoomBot/sensingNose')
    sensorLeft = sim.getObjectHandle('/BoomBot/sensingNose1')
    sensorRight = sim.getObjectHandle('/BoomBot/sensingNose2')
    turnDirection = 1  -- Start by turning left
    
    local mode = "AUTO"  -- Default mode is AUTO
    currentSpeed = 1.2  -- Starting speed in AUTO mode

    robotObstaclesCollection=sim.createCollection(0)
    sim.addItemToCollection(robotObstaclesCollection,sim.handle_all,-1,0)
    sim.addItemToCollection(robotObstaclesCollection,sim.handle_tree,robotHandle,1)
    collPairs={collVolumeHandle,robotObstaclesCollection}
    
    sim.setObjectParent(goalDummyHandle,-1,true)

    velocity=5
    searchRange=15 -- i.e. +- in x and y searchRange = 12
    searchDuration=12 -- for each simulation pass, when searching DESMOND OPTIMIZE, ORIGINAL searchDuration=1
    -- searchAlgo=simOMPL.Algorithm.BiTRRT -- ORIGINAL
    searchAlgo=simOMPL.Algorithm.RRTstar
    -- searchAlgo=simOMPL.Algorithm.PRMstar -- OPTIMIZE
    speed_factor = 1.0

    displayCollisionFreeNodes=true
    showRealTarget=true
    showTrackPos=true
    clearanceRadius=0.17
    sim.setShapeBB(collVolumeHandle,{clearanceRadius*2,clearanceRadius*2,0.15})
    sim.setStepping(true)
end

function sysCall_cleanup() 
    sim.setObjectParent(goalDummyHandle,robotHandle,true)
end


local minSpeed = 0.5       -- Minimum speed factor when near the goal
local maxSpeed = 2.0       -- Maximum speed factor (manually adjustable)
local normalSpeed = 1.2    -- Normal driving speed when far from the goal
local slowDownDistance = 3.0  -- Distance at which the robot starts slowing down

-- Distance-based speed control
function updateSpeed(sp, gp)
    if mode == "MANUAL" then
        return  -- Do nothing if in manual mode
    end

    local distanceToGoal = (gp - sp):norm()

    if distanceToGoal > slowDownDistance then
        speed_factor = normalSpeed  -- Drive at normal speed when far from the goal
    else
        -- Slow down smoothly based on proximity to the goal
        local scale = distanceToGoal / slowDownDistance  -- Scale between 0 and 1
        speed_factor = minSpeed + (normalSpeed - minSpeed) * scale

        -- Make sure speed_factor does not exceed maximum speed
        if speed_factor > maxSpeed then
            speed_factor = maxSpeed
        end

        -- Make sure speed_factor does not drop below the minimum speed
        if speed_factor < minSpeed then
            speed_factor = minSpeed
        end
    end
end

function getLaserData(inData)
    local data = sim.getStringSignal('bubbleRobLaserData')
    if data then
        local points = sim.unpackFloatTable(data)
        local result = {}

        for i = 1, #points, 2 do
            table.insert(result, {points[i], points[i + 1]})
        end
        
        return result
    else
        return {}  -- Return an empty list if no data is found
    end
end

function checkCollidesAt(pos)
    local tmp=sim.getObjectPosition(collVolumeHandle)
    sim.setObjectPosition(collVolumeHandle,pos)
    local r=sim.checkCollision(collPairs[1],collPairs[2])
    sim.setObjectPosition(collVolumeHandle,tmp)
    return r>0
end

function visualizeCollisionFreeNodes(states)
    if ptCont then
        sim.addDrawingObjectItem(ptCont,nil)
    else
        ptCont=sim.addDrawingObject(sim.drawing_spherepts,0.05,0,-1,1000,{0,1,0})
    end
    if states then
        for i=0,#states/2-1,1 do
            sim.addDrawingObjectItem(ptCont,{states[2*i+1],states[2*i+2],0.025})
        end
    end
end

function getTargetPosition()
    -- we add some latency
    local p=Vector3(sim.getObjectPosition(goalDummyHandle))
    local t=sim.getSystemTime()
    if prevTargetPosStable==nil then
        prevTargetPosStable=p
        prevTargetPos=p
        prevTimeDiff=t
    end
    if (prevTargetPos-p):norm()>0.01 then
        prevTimeDiff=t
    end
    prevTargetPos=p
    if sim.getSystemTime()-prevTimeDiff>0.25 then
        prevTargetPosStable=p
    end
    return prevTargetPosStable:data()
end

function visualizePath(path)
    if not _lineContainer then
        _lineContainer=sim.addDrawingObject(sim.drawing_lines,3,0,-1,99999,{0.2,0.2,0.2})
    end
    sim.addDrawingObjectItem(_lineContainer,nil)
    if path then
        for i=1,(#path/2)-1,1 do
            local lineDat={path[(i-1)*2+1],path[(i-1)*2+2],0.001,path[i*2+1],path[i*2+2],0.001}
            sim.addDrawingObjectItem(_lineContainer,lineDat)
        end
    end
end

function handleObstacleAvoidance()
    local resultMiddle = sim.readProximitySensor(sensorMiddle)
    local resultRight = sim.readProximitySensor(sensorRight)
    local resultLeft = sim.readProximitySensor(sensorLeft)

    if resultMiddle > 0 then  -- Obstacle detected in front
        print("Obstacle Detected: In Front")
        
        if resultLeft > 0 then  -- If left is also blocked, reverse and go right
            print("Obstacle Also Detected on Left. Reversing and Going Right.")
            sim.setJointTargetVelocity(leftMotorHandle, -velocity * speed_factor)
            sim.setJointTargetVelocity(rightMotorHandle, -velocity * speed_factor)
            sim.wait(1.0)
            
            sim.setJointTargetVelocity(leftMotorHandle, velocity * speed_factor)
            sim.setJointTargetVelocity(rightMotorHandle, -velocity * speed_factor)
            sim.wait(1.0)
        else  -- Otherwise, turn left to go around the obstacle
            print("Turning Left to Avoid Obstacle.")
            sim.setJointTargetVelocity(leftMotorHandle, -velocity * speed_factor / 2)
            sim.setJointTargetVelocity(rightMotorHandle, velocity * speed_factor)
            sim.wait(1.0)
        end
        return true  -- Obstacle avoidance in progress
    elseif resultLeft > 0 then  -- Something detected on the left
        print("Obstacle Detected: On Left. Adjusting Right.")
        sim.setJointTargetVelocity(leftMotorHandle, velocity * speed_factor)
        sim.setJointTargetVelocity(rightMotorHandle, velocity * speed_factor / 2)
        sim.wait(0.5)
        return true
    elseif resultRight > 0 then  -- Something detected on the right
        print("Obstacle Detected: On Right. Adjusting Left.")
        sim.setJointTargetVelocity(leftMotorHandle, velocity * speed_factor / 2)
        sim.setJointTargetVelocity(rightMotorHandle, velocity * speed_factor)
        sim.wait(0.5)
        return true
    end

    return false  -- No obstacle detected, proceed with normal path following
end

function sysCall_thread()
    i=0
    pyCom_global = "PAUSE"
    local prevL = 0  -- Initialize prevL here to avoid nil comparison
    
    while true do
        i=i+1
        print("Wait for Python RUNNING command")
        while pyCom_global ~= "RUNNING" do 
            prevTargetPosStable = nil   -- THIS IS TO RESET WHEN MOVEMENT REQUEST COMPLETED
            sim.switchThread() -- PAUSE HERE
        end
        print("Start Navigate and Move.")
        -- Make sure the robot's collision volume doesn't start in a colliding state:
        while checkCollidesAt(sim.getObjectPosition(refHandle)) do
            local sp=Vector3(sim.getObjectPosition(refHandle))
            local gp=Vector3(getTargetPosition())
            local dx=(gp-sp):normalized()
            updateSpeed(sp, gp)
            local l=(gp-sp):norm()
            if l>0.1 then
                sp=sp+dx*sim.getSimulationTimeStep()*velocity
                sim.setObjectPosition(BillHandle,sp:data())
                sim.setObjectOrientation(BillHandle,{0,0,math.atan2(dx[2],dx[1])})
            end
            sim.step()
        end
        
        local sp=Vector3(sim.getObjectPosition(refHandle))
        local gp=Vector3(getTargetPosition())
        local ogp=Vector3(getTargetPosition())
        local l=(gp-sp):norm()
        local ngo

        -- Try to move the goal a bit if in a colliding state or not within reach:
        while l>0.1 and (l>searchRange or checkCollidesAt(gp:data())) do
            local dx=(sp-gp):normalized()
            l=(gp-sp):norm()
            gp=gp+dx*0.09
            if showRealTarget then
                ngo=true
            end
        end
        if ngo then
            ngo=sim.copyPasteObjects({goalDummyHandle},1)[1]
            local s=sim.getObjectsInTree(ngo,sim.handle_all)
            for i=1,#s,1 do
                -- Only change color if the object is a shape
                if sim.getObjectType(s[i]) == sim.object_shape_type then
                    sim.setShapeColor(s[i],nil,sim.colorcomponent_ambient_diffuse,{1,0,0})
                end
            end
            sim.setObjectPosition(ngo,gp:data())
        end
    
        if l>0.1 and not checkCollidesAt(gp:data()) then
            local t=simOMPL.createTask('t')
            simOMPL.setAlgorithm(t,searchAlgo)
            local ss={simOMPL.createStateSpace('2d',simOMPL.StateSpaceType.position2d,collVolumeHandle,{sp[1]-searchRange,sp[2]-searchRange},{sp[1]+searchRange,sp[2]+searchRange},1)}
            simOMPL.setStateSpace(t,ss)
            simOMPL.setCollisionPairs(t,collPairs)
            simOMPL.setStartState(t,{sp:data()[1],sp:data()[2]})
            simOMPL.setGoalState(t,{gp:data()[1],gp:data()[2]})
            simOMPL.setStateValidityCheckingResolution(t,0.0001)
            simOMPL.setup(t)
            
            local path
            while path==nil do
                if simOMPL.solve(t,searchDuration) then
                    sim.step()
                    simOMPL.simplifyPath(t,searchDuration)
                    sim.step()
                    path=simOMPL.getPath(t)
                    visualizePath(path)
                    path_global=path
                end
                
                if displayCollisionFreeNodes then
                    local states=simOMPL.getPlannerData(t)
                    visualizeCollisionFreeNodes(states)
                end
                sim.step()
                
                local gp2=Vector3(getTargetPosition())
                local l=(gp2-ogp):norm()
                if l>0.1 then -- the goal was moved
                    break
                end
            end
            
            if path then
                local tmp=path
                path={}
                for i=0,#tmp/2-1,1 do
                    path[#path+1]=tmp[2*i+1]
                    path[#path+1]=tmp[2*i+2]
                    path[#path+1]=0.0
                end
                
                local trackPosCont
                if showTrackPos then
                    trackPosCont=sim.addDrawingObject(sim.drawing_spherepts|sim.drawing_cyclic,0.02,0,-1,1,{1,0,1})
                end
                
                -- Smooth movement control variables
                local prevError = 0
                local integral = 0
                local kP = 1.2  -- Proportional gain
                local kI = 0.01 -- Integral gain
                local kD = 0.5  -- Derivative gain
                local maxTurnRate = 2.0  -- Maximum turning rate adjustment
                prevL = 0  -- Reset prevL for new path
                
                while true do
                    local sp=Vector3(sim.getObjectPosition(refHandle))
                    local gp=Vector3(getTargetPosition())
                    updateSpeed(sp, gp)
                    
                    if handleObstacleAvoidance() then
                        sim.step()
                        goto continuePathFollowing
                    end
                    
                    ::continuePathFollowing::
                    while pyCom_global ~= "RUNNING" do 
                        sim.setJointTargetVelocity(leftMotorHandle,0.0)
                        sim.setJointTargetVelocity(rightMotorHandle,0.0)
                        sim.switchThread()
                    end
                    
                    local pathLengths,totalDist=sim.getPathLengths(path,3)
                    local l=sim.getClosestPosOnPath(path,pathLengths,sim.getObjectPosition(frontRefHandle))
                    if l<=prevL then
                        l=l+totalDist/200
                    end
                    prevL=l
                    local p=sim.getPathInterpolatedConfig(path,pathLengths,l)
                    if trackPosCont then
                        sim.addDrawingObjectItem(trackPosCont,p)
                    end
                    
                    -- Compute point p relative to the robot's frame with PID control
                    local m=sim.getObjectMatrix(refHandle)
                    m=sim.getMatrixInverse(m)
                    p=sim.multiplyVector(m,p)
                    
                    -- Calculate angle error
                    local angleError=math.atan2(p[2],p[1])
                    
                    -- PID controller for smoother turning
                    integral = integral + angleError * sim.getSimulationTimeStep()
                    local derivative = (angleError - prevError) / sim.getSimulationTimeStep()
                    prevError = angleError
                    
                    local turnAdjustment = kP * angleError + kI * integral + kD * derivative
                    turnAdjustment = math.max(-maxTurnRate, math.min(maxTurnRate, turnAdjustment))
                    
                    -- Apply the adjustment to wheel speeds
                    local baseSpeed = velocity * speed_factor
                    local leftV = baseSpeed - turnAdjustment
                    local rightV = baseSpeed + turnAdjustment
                    
                    -- Normalize speeds to maintain consistent forward motion
                    local maxSpeed = math.max(math.abs(leftV), math.abs(rightV))
                    if maxSpeed > baseSpeed then
                        leftV = leftV * baseSpeed / maxSpeed
                        rightV = rightV * baseSpeed / maxSpeed
                    end
                    
                    sim.setJointTargetVelocity(leftMotorHandle,leftV)
                    sim.setJointTargetVelocity(rightMotorHandle,rightV)
                    sim.step()
                    
                    local gp2=Vector3(getTargetPosition())
                    local l=(gp2-ogp):norm()
                    if l>0.1 then
                        break
                    end
                    
                    local pp=Vector3(sim.getObjectPosition(refHandle))
                    local l=(gp2-pp):norm()
                    if l<0.1 then
                        pyCom_global = "NAV"
                        break
                    end
                end
                
                if trackPosCont then
                    sim.removeDrawingObject(trackPosCont)
                end
            end
            
            visualizePath()
            path_global=nil
            visualizeCollisionFreeNodes()
            sim.setJointTargetVelocity(leftMotorHandle,0.0)
            sim.setJointTargetVelocity(rightMotorHandle,0.0)
        end
        if ngo then
            sim.removeModel(ngo)
        end
        sim.step()
    end
end

function pathQuery()
    return path_global
end
-- function pauseRunSetnavQuery(command,inFloats,inStrings)
function pauseRunSetnavQuery(command)
    if command == "FORCED PAUSE" then -- PYTHON SCRIPT ISSUE THIS TO PREVENT RUNNING RIGHT AFTER NAV
       pyCom_global = "PAUSE"
    end
    -- SEQUENCE MUST BE PAUSE FOLLOW NAV
    if command == "PAUSE" then
        if pyCom_global == "NAV" then
           pyCom_global = "RUNNING"         
        elseif pyCom_global == "PAUSE" then 
            pyCom_global = "RUNNING"
        elseif pyCom_global == "RUNNING" then
            pyCom_global = "PAUSE"
        end
	end 
    --print(command)
    --print(inFloats)
    --print(inStrings)
    return pyCom_global
end

function velocityQuery(command)
    if type(command) == "string" then
        if command == "MANUAL" then
            mode = "MANUAL"
        elseif command == "AUTO" then
            mode = "AUTO"
        end
    elseif type(command) == "number" and mode == "MANUAL" then
        speed_factor = command
    end
    return speed_factor
end

-- Table to store the original visibility status
originalVisibility = {}
originalVisibilityEnd = {}

function makeObjectVisble(inStrings)
	if inStrings == "true" then
        print("Restore Visible")
        sim.setObjectInt32Parameter(robotHandle, 10, originalVisibility[robotHandle])
        local childObjects = sim.getObjectsInTree(robotHandle)
        for i = 1, #childObjects do
            -- Restore the visibility layer of the child object
            sim.setObjectInt32Parameter(childObjects[i], 10, originalVisibility[childObjects[i]])
        end
        sim.setObjectInt32Parameter(goalDummyHandle, 10, originalVisibilityEnd[goalDummyHandle])
        local childObjects = sim.getObjectsInTree(goalDummyHandle)
        for i = 1, #childObjects do
            -- Restore the visibility layer of the child object
            sim.setObjectInt32Parameter(childObjects[i], 10, originalVisibilityEnd[childObjects[i]])
        end
    else 
        print("Make Invisible")
        originalVisibility[robotHandle] = sim.getObjectInt32Param(robotHandle, 10)
        originalVisibilityEnd[goalDummyHandle] = sim.getObjectInt32Param(goalDummyHandle, 10)
        -- Get all the child objects of the object
        local childObjects = sim.getObjectsInTree(robotHandle)
        for i = 1, #childObjects do
            originalVisibility[childObjects[i]] = sim.getObjectInt32Param(childObjects[i], 10)
        end
        local childObjects = sim.getObjectsInTree(goalDummyHandle)
        for i = 1, #childObjects do
            originalVisibilityEnd[childObjects[i]] = sim.getObjectInt32Param(childObjects[i], 10)
        end
        sim.setObjectInt32Param(robotHandle, 10, 0)
        local childObjects = sim.getObjectsInTree(robotHandle)
        for i = 1, #childObjects do
            sim.setObjectInt32Param(childObjects[i], 10, 0)
        end
        sim.setObjectInt32Param(goalDummyHandle, 10, 0)
        local childObjects = sim.getObjectsInTree(goalDummyHandle)
        for i = 1, #childObjects do
            sim.setObjectInt32Param(childObjects[i], 10, 0)
        end
    end
    return 'Mobile Robot Layer Changed'
end

function updateSearchAlgorithm(newAlgoID)
     -- Check if the new algorithm is different from the current one
     if newAlgoID == "1" then
         searchAlgo = simOMPL.Algorithm.BITstar
         print('Algorithm 1')
         return '1'
     elseif newAlgoID == "2" then
         searchAlgo = simOMPL.Algorithm.BKPIECE1
         print('Algorithm 2')
         return '2'
     elseif newAlgoID == "3" then
         searchAlgo = simOMPL.Algorithm.BiTRRT
         print('Algorithm 3')
         return '3'
     elseif newAlgoID == "4" then
         searchAlgo = simOMPL.Algorithm.CForest
         print('Algorithm 4')
         return '4'
     elseif newAlgoID == "5" then
         searchAlgo = simOMPL.Algorithm.EST
        print('Algorithm 5')
         return '5'
     elseif newAlgoID == "6" then
         searchAlgo = simOMPL.Algorithm.FMT
         print('Algorithm 6')
        return '6'
     elseif newAlgoID == "7" then
         searchAlgo = simOMPL.Algorithm.KPIECE1
         print('Algorithm 7')
         return '7'
     elseif newAlgoID == "8" then
         searchAlgo = simOMPL.Algorithm.LBKPIECE1
         print('Algorithm 8')
         return '8'
     elseif newAlgoID == "9" then
         searchAlgo = simOMPL.Algorithm.LBTRRT
         print('Algorithm 9')
         return '9'
     elseif newAlgoID == "10" then
         searchAlgo = simOMPL.Algorithm.LazyPRM
         print('Algorithm 10')
         return '10'
     elseif newAlgoID == "11" then
         searchAlgo = simOMPL.Algorithm.PDST
         print('Algorithm 11')
         return '11'
     elseif newAlgoID == "12" then
         searchAlgo = simOMPL.Algorithm.PRM
         print('Algorithm 12')
         return '12'
     elseif newAlgoID == "13" then
         searchAlgo = simOMPL.Algorithm.PRMstar
         print('Algorithm 13')
         return '13'
     elseif newAlgoID == "14" then
         searchAlgo = simOMPL.Algorithm.RRT
         print('Algorithm 14')
         return '14'
     elseif newAlgoID == "15" then
         searchAlgo = simOMPL.Algorithm.RRTConnect
         print('Algorithm 15')
         return '15'
     elseif newAlgoID == "16" then
         searchAlgo = simOMPL.Algorithm.RRTstar
         print('Algorithm 16')
         return '16'
     elseif newAlgoID == "17" then
         searchAlgo = simOMPL.Algorithm.SBL
         print('Algorithm 17')
         return '17'
     elseif newAlgoID == "18" then
         searchAlgo = simOMPL.Algorithm.SPARS
         print('Algorithm 18')
         return '18'
     elseif newAlgoID == "19" then
         searchAlgo = simOMPL.Algorithm.SPARStwo
         print('Algorithm 19')
         return '19'
     elseif newAlgoID == "20" then
         searchAlgo = simOMPL.Algorithm.STRIDE
         print('Algorithm 20')
         return '20'
     elseif newAlgoID == "21" then
         searchAlgo = simOMPL.Algorithm.TRRT
         print('Algorithm 21')
         return '21'
     end
 end
 
function manualControlCommand(command, speed_factor)
    local leftSpeed = 0
    local rightSpeed = 0
    local baseSpeed = 2.0 * speed_factor  -- Adjust speed based on the speed slider

    if command == "FORWARD" then
        leftSpeed = baseSpeed
        rightSpeed = baseSpeed
    elseif command == "BACKWARD" then
        leftSpeed = -baseSpeed
        rightSpeed = -baseSpeed
    elseif command == "LEFT" then
        leftSpeed = -baseSpeed
        rightSpeed = baseSpeed
    elseif command == "RIGHT" then
        leftSpeed = baseSpeed
        rightSpeed = -baseSpeed
    elseif command == "FORWARD_LEFT" then
        leftSpeed = baseSpeed * 0.7
        rightSpeed = baseSpeed
    elseif command == "FORWARD_RIGHT" then
        leftSpeed = baseSpeed
        rightSpeed = baseSpeed * 0.7
    elseif command == "BACKWARD_LEFT" then
        leftSpeed = -baseSpeed * 0.7
        rightSpeed = -baseSpeed
    elseif command == "BACKWARD_RIGHT" then
        leftSpeed = -baseSpeed
        rightSpeed = -baseSpeed * 0.7
    elseif command == "STOP" then
        leftSpeed = 0
        rightSpeed = 0
    end

    -- Send speeds to the robot's motors
    sim.setJointTargetVelocity(leftMotorHandle, leftSpeed)
    sim.setJointTargetVelocity(rightMotorHandle, rightSpeed)

    return 'Manual Control: '..command
end
