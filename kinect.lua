sim=require'sim'

function sysCall_init() 
    depthCam=sim.getObject('../depth')
    colorCam=sim.getObject('../rgb')
    closestPtDummy=sim.getObject('../closestDetectedPoint')

    -- The camera was set to resolution 64X48 on purpose (faster processing in Lua)
    camXAngleInDegrees=57
    camXResolution=64
    camYResolution=48
    camXHalfAngle=camXAngleInDegrees*0.5*math.pi/180
    camYHalfAngle=(camXAngleInDegrees*0.5*math.pi/180)*48/64
    nearClippingPlane=0.2
    depthAmplitude=3.3
end

function sysCall_cleanup() 
 
end 

function sysCall_sensing() 
    local depthBuffer=sim.getVisionSensorDepth(depthCam)
    depthBuffer=sim.unpackFloatTable(depthBuffer)
    local closestDist=10
    local closestXYZ={0,0,0}
    for i=1,64,1 do
        local xAngle=((32-i-0.5)/32)*camXHalfAngle
        for j=1,48,1 do
            local yAngle=((j-24+0.5)/24)*camYHalfAngle
            local depthValue=depthBuffer[i+(j-1)*64]
            local zCoord=nearClippingPlane+depthAmplitude*depthValue
            local xCoord=math.tan(xAngle)*zCoord
            local yCoord=math.tan(yAngle)*zCoord
            local dist=math.sqrt(xCoord*xCoord+yCoord*yCoord+zCoord*zCoord)
    
            if (dist<closestDist) then
                closestDist=dist
                closestXYZ[1]=xCoord
                closestXYZ[2]=yCoord
                closestXYZ[3]=zCoord
            end
        end
    end
    
    if (closestDist>3.4) then
        sim.setIntProperty(closestPtDummy, 'layer',0) -- hide the sphere!
        sim.setObjectPosition(closestPtDummy,{0,0,0},depthCam)
    else
        sim.setIntProperty(closestPtDummy, 'layer',1) -- show the sphere in layer 1!
        sim.setObjectPosition(closestPtDummy,closestXYZ,depthCam)
    end
    
    if (sim.getSimulationState()==sim.simulation_advancing_lastbeforestop) then
        sim.setIntProperty(closestPtDummy, 'layer',0) -- hide the sphere!
    end
end 
