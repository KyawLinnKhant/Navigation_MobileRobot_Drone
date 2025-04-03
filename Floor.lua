function sysCall_init()
    sim = require('sim')

    -- Get object handles
    targetObj = sim.getObject('/Quadcopter/target')

    -- Path-following parameters
    pathSpeed = 1
    running = false
    returnToStart = false -- Flag for returning to start position

    -- Shrinking parameters
    minSize = 0  -- Stop shrinking at this size
    currentSize = 4.5  -- Start with outermost layer (4.5)
    stepSize = 1  -- Shrinking step size

    -- Generate initial waypoints in a natural inward spiral
    waypoints = generateSpiralWaypoints(currentSize)

    -- Track the current position (DO NOT RESET THIS IN THE COMMAND HANDLER)
    currentPos = 1
end

function sysCall_actuation()
    if running and #waypoints > 0 then
        -- Update position along waypoints
        local step = pathSpeed * sim.getSimulationTimeStep()
        currentPos = currentPos + step

        -- If we reach the end of the path, trigger process complete
        if currentPos > #waypoints then
            print("Search Complete")
            sim.setStringSignal("searchMessage", "Search Complete")  -- Send message to Python terminal

            running = false
            returnToStart = true -- Start the return process
            return
        end

        -- Interpolate between waypoints for smooth movement
        local i1 = math.floor(math.max(1, math.min(currentPos, #waypoints)))
        local i2 = (i1 % #waypoints) + 1
        local t = currentPos - i1
        local pos = {
            waypoints[i1][1] * (1 - t) + waypoints[i2][1] * t,
            waypoints[i1][2] * (1 - t) + waypoints[i2][2] * t,
            waypoints[i1][3] * (1 - t) + waypoints[i2][3] * t
        }

        -- Update target position
        sim.setObjectPosition(targetObj, -1, pos)
    end

    -- Handle return to start process
    if returnToStart then
        local step = 0.4 * sim.getSimulationTimeStep() -- Return speed
        local pos = sim.getObjectPosition(targetObj, -1)
        local targetPos = {4.5, 4.5, 1} -- Desired resting position (4.5, 4.5, 1)

        -- Move towards the target position
        for i = 1, 3 do
            if math.abs(pos[i] - targetPos[i]) > 0.01 then
                pos[i] = pos[i] + math.sign(targetPos[i] - pos[i]) * step
            end
        end

        sim.setObjectPosition(targetObj, -1, pos)

        -- Check if the position is reached (check for 4.5, 4.5, 1)
        if math.abs(pos[1] - 4.5) < 0.01 and math.abs(pos[2] - 4.5) < 0.01 and math.abs(pos[3] - 1) < 0.01 then
            print("[Drone] Returned to Initial Position (4.5, 4.5, 1).")
            sim.setStringSignal("searchMessage", "[Drone] Returned to Initial Position (4.5, 4.5, 1).")  -- Send message to Python terminal
            returnToStart = false
        end
    end
end

function generateSpiralWaypoints(size)
    local wp = {}

    if size <= 0 then
        table.insert(wp, {0, 0, 2})  -- Center point
        print("Process Complete")
        return wp
    end

    local x, y = size, size

    while size >= 0 do
        -- Move left along the top row
        for i = size, -size, -1 do table.insert(wp, {size, i, 2}) end
        -- Move down along the right column
        for i = size - 1, -size, -1 do table.insert(wp, {i, -size, 2}) end
        -- Move right along the bottom row
        for i = -size + 1, size, 1 do table.insert(wp, {-size, i, 2}) end
        -- Move up along the left column
        for i = -size + 1, size - 1, 1 do table.insert(wp, {i, size, 2}) end

        -- Reduce the size for the next inner spiral
        size = size - stepSize
    end

    return wp
end

function handleCommand(inData)
    local command = inData.command
    if command == "SET_WAYPOINTS" then
        currentSize = 4.5
        waypoints = generateSpiralWaypoints(currentSize)
        currentPos = 1  -- Reset position when setting new waypoints
        return "Waypoints set"
    elseif command == "START_WAYPOINTS" then
        running = true  -- Only start or resume, don't reset `currentPos`
        return "Searching"
    elseif command == "STOP_WAYPOINTS" then
        running = false  -- Pause the process, but don't reset `currentPos`
        return "Search Interrupted"
    else
        return "Unknown command"
    end
end

function math.sign(x)
    if x < 0 then
        return -1
    elseif x > 0 then
        return 1
    else
        return 0
    end
end
