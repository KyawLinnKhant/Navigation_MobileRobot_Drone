sim=require'sim'
simVision=require'simVision'

-- Note: the spherical vision sensor is supported via the plugin simExtVision, which exports a
-- custom Lua function: simVision.handleSpherical (see further down for the documentation of this function)
-- The source code of the plugin is located in CoppeliaSim's programming folder, and you can freely
-- adapt it. If you add some specific filter or other useful feature to that plugin, let us know, so that we can add it too.

function sysCall_init() 
    local model=sim.getObject('..')
    p=sim.getObject('../sensor')
    a={-1,-1,-1,-1,-1,-1}
    a[1]=sim.getObject('../front')
    a[2]=sim.getObject('../top')
    a[3]=sim.getObject('../back')
    a[4]=sim.getObject('../bottom')
    a[5]=sim.getObject('../left')
    a[6]=sim.getObject('../right')
    local coll=sim.createCollection(0)
    sim.addItemToCollection(coll,sim.handle_all,-1,0)
    sim.addItemToCollection(coll,sim.handle_tree,model,1)
    for i=1,#a,1 do
        sim.setObjectInt32Param(a[i],sim.visionintparam_entity_to_render,coll)
    end

    resX=512
    resY=256
    resXY=128
    horizontalAngle=360
    verticalAngle=180
    updateEveryXSimulationPass=1

    for i=1,6,1 do
        sim.setObjectInt32Param(a[i],sim.visionintparam_resolution_x,resXY)
        sim.setObjectInt32Param(a[i],sim.visionintparam_resolution_y,resXY)
    end
    sim.setObjectInt32Param(p,sim.visionintparam_resolution_x,resX)
    sim.setObjectInt32Param(p,sim.visionintparam_resolution_y,resY)
    
    pass=0
end

function sysCall_sensing() 
    pass=pass+1
    
    if pass>=updateEveryXSimulationPass then
        result=simVision.handleSpherical(p,a,horizontalAngle*math.pi/180,verticalAngle*math.pi/180,-1)
        pass=0
    end
    
    -- How to use the simVision.handleSpherical function:
    -- result=simVision.handleSpherical(passiveVisionSensorHandle,tableOfSixVisionSensorHandles,
    --                                     horizontalSweepAngle,verticalSweepAngle)
    -- In total there are 7 vision sensor objects needed: one passive vision sensor, that will be used to
    -- store the calculated image, and 6 active vision sensors that will look into the 6 direction of space
    -- in following order: front, top, back, bottom, left, right
    -- All vision sensors need to be flagged as 'explicit handling'. The active vision sensor's resolution
    -- need to be all the same, and resolutionX==resolutionY
    --
    -- If you open the hierarchy tree branch of the spherical vision model, you will notice a model
    -- named 'sphericalVision_box'. If you open its model properties, you can make it visible, and 
    -- display the images recorded by the 6 active sensors
    --
    -- Currently, the spherical vision model will disable the specular lighting during operation.
end 
