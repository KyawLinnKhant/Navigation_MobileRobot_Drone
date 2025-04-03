sim = require 'sim'

function sysCall_init() 
    -- Initialize handles for sensors, joints, and reference point
    visionSensor1Handle = sim.getObjectHandle("./sensor1")
    visionSensor2Handle = sim.getObjectHandle("./sensor2")
    joint1Handle = sim.getObjectHandle("./joint1")
    joint2Handle = sim.getObjectHandle("./joint2")
    sensorRefHandle = sim.getObjectHandle("./ref")

    maxScanDistance = 4
    sim.setObjectFloatParam(visionSensor1Handle, sim.visionfloatparam_far_clipping, maxScanDistance)
    sim.setObjectFloatParam(visionSensor2Handle, sim.visionfloatparam_far_clipping, maxScanDistance)
    maxScanDistance_ = maxScanDistance * 0.9999

    scanningAngle = 270 * math.pi / 180
    sim.setObjectFloatParam(visionSensor1Handle, sim.visionfloatparam_perspective_angle, scanningAngle / 2)
    sim.setObjectFloatParam(visionSensor2Handle, sim.visionfloatparam_perspective_angle, scanningAngle / 2)

    sim.setJointPosition(joint1Handle, -scanningAngle / 4)
    sim.setJointPosition(joint2Handle, scanningAngle / 4)

    notFirstHere = false
end

function sysCall_cleanup() 
    -- Cleanup actions (none needed here)
end 

function sysCall_sensing() 
    measuredData = {}

    if notFirstHere then
        -- Read data from both vision sensors
        local r1, t1, u1 = sim.readVisionSensor(visionSensor1Handle)
        local r2, t2, u2 = sim.readVisionSensor(visionSensor2Handle)

        -- Process data from both sensors
        if u1 then processSensorData(u1, visionSensor1Handle, sensorRefHandle, measuredData) end
        if u2 then processSensorData(u2, visionSensor2Handle, sensorRefHandle, measuredData) end
    end

    notFirstHere = true
    if measuredData and #measuredData > 0 then
        local packedData = sim.packFloatTable(measuredData)
        sim.setStringSignal("measuredDataAtThisTime", packedData) -- Direct binary transmission
    else
        sim.clearStringSignal("measuredDataAtThisTime")
    end
end

function processSensorData(u, sensorHandle, refHandle, measuredData)
    local mSensor = sim.getObjectMatrix(sensorHandle)
    local mRef = sim.getMatrixInverse(sim.getObjectMatrix(refHandle))
    local mTransform = sim.multiplyMatrices(mRef, mSensor)

    for j = 0, u[2] - 1 do
        for i = 0, u[1] - 1 do
            local w = 2 + 4 * (j * u[1] + i)
            local v1, v2, v3, v4 = u[w+1], u[w+2], u[w+3], u[w+4]
            if v4 < maxScanDistance_ then
                local p = sim.multiplyVector(mTransform, {v1, v2, v3})
                table.insert(measuredData, p[1])
                table.insert(measuredData, p[2])
                table.insert(measuredData, p[3])
            end
        end
    end
end
