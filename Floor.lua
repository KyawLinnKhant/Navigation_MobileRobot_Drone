function sysCall_init()
    sim = require('sim')

    -- Get object handles
    targetObj = sim.getObject('/Quadcopter/target')

    -- Path-following parameters
    pathSpeed = 0.5
    currentPos = 1
    running = false
    reverseMode = false -- Flag to indicate reverse mode
    doubleCheckComplete = false -- Flag to stop after double checking

    -- Shrinking parameters
    minSize = 0  -- Stop shrinking at this size
    currentSize = 4.5  -- Start with outermost layer (4.5)
    stepSize = 1  -- Shrinking step size

    -- Generate initial waypoints in a natural inward spiral
    waypoints = generateSpiralWaypoints(currentSize)
end

function sysCall_actuation()
    if running and #waypoints > 0 and not doubleCheckComplete then
        -- Update position along waypoints
        local step = pathSpeed * sim.getSimulationTimeStep()
        if reverseMode then
            currentPos = currentPos - step
        else
            currentPos = currentPos + step
        end

        -- If we complete the forward round, switch to reverse mode
        if currentPos > #waypoints and not reverseMode then
            print("Search complete. Double checking...")
            reverseMode = true
            currentPos = #waypoints -- Start from the last waypoint
        elseif currentPos < 1 and reverseMode then
            print("Double checking complete. Stopping...")
            running = false -- Stop movement after double checking
            doubleCheckComplete = true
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
end

function generateSpiralWaypoints(size)
    local wp = {}

    if size <= 0 then
        table.insert(wp, {0, 0, 2})  -- Center point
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
        return "Waypoints set"
    elseif command == "START_WAYPOINTS" then
        running = true
        return "Waypoints started"
    elseif command == "STOP_WAYPOINTS" then
        running = false
        return "Waypoints stopped"
    else
        return "Unknown command"
    end
end
