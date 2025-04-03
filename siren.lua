function sysCall_init()
    sim = require('sim')
    receivedBoolean = true
end

function sysCall_thread()
local red = {1, 1, 0}  -- RGB values for red
local white = {1, 1, 1}  -- RGB values for white
local interval = 1  -- Change color every 1 second
local lastSwitchTime = sim.getSimulationTime()
-- Get the handle of the 'Siren' object
local h = sim.getObject('/BoomBot/body0/Siren')
sim.setShapeColor(h, '', sim.colorcomponent_ambient_diffuse, white)
local flag = 2
print("Started Blinking")
    while true do
        local currentTime = sim.getSimulationTime()
        if currentTime - lastSwitchTime >= interval and receivedBoolean == true then  -- TUTORIAL 3
            lastSwitchTime = currentTime
            -- local currentColor = sim.getShapeColor(h, '', sim.colorcomponent_ambient_diffuse)
            if flag == 2 then
                sim.setShapeColor(h, '', sim.colorcomponent_ambient_diffuse, white)
                flag = 1
            else
                sim.setShapeColor(h, '', sim.colorcomponent_ambient_diffuse, red)
                flag = 2
            end
        end
        sim.handleGraph(sim.handle_all_except_explicit, -1)  -- Force a redraw
        sim.switchThread()  -- Yield execution to avoid blocking the simulation
    end
end

function sirenCom(boolval)
    receivedBoolean = boolval
    print(receivedBoolean)
    return "Ok"
end
-- See the user manual or the available code snippets for additional callback functions and details
