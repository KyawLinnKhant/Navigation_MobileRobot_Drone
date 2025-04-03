sim=require'sim'

local hasFoundTarget = false
local humanCount = 0 -- Counter for number of humans found
local detectedHumans = {} -- Store already detected humans by handle
local detectedHumanPositions = {} -- Store already detected positions
local lastDetectionTime = nil -- Track the last detection time for color reset

function sysCall_init()
    targetDetectionSensor = sim.getObjectHandle('/Quadcopter/base/Nose')

    -- Set sensor color to blue initially
    sim.setObjectColor(targetDetectionSensor, 0, sim.colorcomponent_ambient_diffuse, {0.75, 0.75, 1})

    print("Searching for humans...")
end

function releaseObject()
    if closing then
        sim.setJointTargetForce(closingJointHandles[1], 10)
        sim.setJointTargetVelocity(closingJointHandles[1], 0.05)
        sim.setJointTargetForce(closingJointHandles[2], 10)
        sim.setJointTargetVelocity(closingJointHandles[2], 0.05)
        closing = false
    end
end

function spawnGoalDummy(position)
    humanCount = humanCount + 1 -- Increment human counter
    local dummyHandle = sim.createDummy(0.1)
    
    if dummyHandle ~= -1 then
        local floorZ = 0  -- Adjust if needed
        local adjustedPosition = {position[1], position[2], floorZ}

        sim.setObjectPosition(dummyHandle, -1, adjustedPosition)
        sim.setObjectAlias(dummyHandle, "GoalDummy" .. humanCount)

        -- Make dummy visible
        sim.setObjectInt32Param(dummyHandle, sim.objintparam_visibility_layer, 1)

        local ordinal = getOrdinalNumber(humanCount)
        print(string.format("%d human(s) found. Dummy %d spawned at: %.3f, %.3f, %.3f", 
            humanCount, humanCount, adjustedPosition[1], adjustedPosition[2], adjustedPosition[3]))
        
        -- Send position to Python through a string signal
        local message = string.format("\n%s human: X = %.2f, Y = %.2f\n", ordinal, adjustedPosition[1], adjustedPosition[2])
        sim.setStringSignal("victimLocationMessage", message)
    else
        print("Failed to create a dummy object. Dummy handle returned -1.")
    end
end

-- Function to return the ordinal representation of a number (1st, 2nd, 3rd, etc.)
function getOrdinalNumber(number)
    local lastDigit = number % 10
    local lastTwoDigits = number % 100

    if lastDigit == 1 and lastTwoDigits ~= 11 then
        return tostring(number) .. "st"
    elseif lastDigit == 2 and lastTwoDigits ~= 12 then
        return tostring(number) .. "nd"
    elseif lastDigit == 3 and lastTwoDigits ~= 13 then
        return tostring(number) .. "rd"
    else
        return tostring(number) .. "th"
    end
end

function isNewDetection(position)
    for _, prevPos in ipairs(detectedHumanPositions) do
        local dx = math.abs(prevPos[1] - position[1])
        local dy = math.abs(prevPos[2] - position[2])
        if dx < 0.2 and dy < 0.2 then -- Small threshold to ignore close detections
            return false
        end
    end
    return true
end

function sysCall_cleanup()
end

function sysCall_actuation()
    local result, _, _, detectedObjectHandle = sim.readProximitySensor(targetDetectionSensor)

    if result > 0 then
        if detectedObjectHandle == -1 then
            print("Warning: Invalid detection. No valid object detected.")
            return  -- Exit if invalid handle
        end

        local detectedAlias = sim.getObjectAlias(detectedObjectHandle)
        local detectedPosition = sim.getObjectPosition(detectedObjectHandle, -1)

        if detectedAlias == "head" and not detectedHumans[detectedObjectHandle] and isNewDetection(detectedPosition) then
            -- First time detecting this human at a new location
            detectedHumans[detectedObjectHandle] = true
            table.insert(detectedHumanPositions, detectedPosition)
            spawnGoalDummy(detectedPosition)

            -- Change sensor color to green when detecting a human
            sim.setObjectColor(targetDetectionSensor, 0, sim.colorcomponent_ambient_diffuse, {0, 1, 0})

            -- Store the time when a human was last detected
            lastDetectionTime = sim.getSimulationTime()
        end
    else
        -- Check if enough time has passed since the last detection
        if lastDetectionTime and (sim.getSimulationTime() - lastDetectionTime) > 1 then
            -- Change sensor color back to blue when no human is detected for 1 second
            sim.setObjectColor(targetDetectionSensor, 0, sim.colorcomponent_ambient_diffuse, {0.75, 0.75, 1})
            lastDetectionTime = nil -- Reset detection timer
        end
    end
end
