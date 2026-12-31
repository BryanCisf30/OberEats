-- Ober Eats 0.6.1 | MIT License, see OberEats-LICENSE.txt and OberEats-CREDITS.md
if type(vise.gameui)~="table" or type(vise.gameui.save_get)~="function" then
    vise.log("[OberEats] VISE 1.2.0 or newer is needed / Hace falta VISE 1.2.0 o una versión más nueva")
    return
end
local BodyProp = require("body_prop")
local text = require("OberEats_Text")
local tr = text.tr
local enabled, renew, wide = true, false, true
local lift, distance, mode = 0, 28, 2
local function setting(key,fallback,low,high)
    local ok,value=pcall(vise.storage.get,"oe28_"..key)
    if not ok or type(value)~=type(fallback) then return fallback end
    if low then return math.clamp(math.floor(value+.5),low,high) end
    return value
end
enabled,wide=setting("enabled",true),setting("wide",true)
local chain=setting("chain",true)
lift,distance,mode=setting("lift",0,-16,16),setting("distance",28,15,40),setting("mode",2,0,2)
local saved={enabled=enabled,wide=wide,chain=chain,lift=lift,distance=distance,mode=mode}
local function keepSettings()
    for key,value in {enabled=enabled,wide=wide,chain=chain,lift=lift,distance=distance,mode=mode} do
        if saved[key]~=value then
            saved[key]=value
            pcall(vise.storage.set,"oe28_"..key,value)
        end
    end
end
local pack, previous, want, foot = nil, nil, false, false
local elapsed, camera, failed = 1, nil, false
local function log(s) vise.log("[OberEats] " .. tostring(s)) end
local function native(name, sig, ...)
    local ok,a,b,c = pcall(vise.native.call,name,sig,...)
    if ok then return a,b,c end
    return nil
end
text.refresh(native)
local function index(ped,name,tag)
    local id = native("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",ped,vise.joaat(name))
    if type(id)=="number" and id>0 then return id end
    if tag then
        id = native("PED::GET_PED_BONE_INDEX","h,i32->i32",ped,tag)
        if type(id)=="number" and id>0 then return id end
    end
    return nil
end
local function pos(ped,id)
    if not id then return nil end
    local x,y,z = native("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",ped,id)
    if type(x)=="number" and type(y)=="number" and type(z)=="number" and (x~=0 or y~=0 or z~=0) then return {x,y,z} end
    return nil
end
local function sub(a,b)
    return {a[1]-b[1],a[2]-b[2],a[3]-b[3]}
end
local function dot(a,b)
    return a[1]*b[1]+a[2]*b[2]+a[3]*b[3]
end
local function unit(a)
    local l=math.sqrt(dot(a,a))
    if l<.001 then return nil end
    return {a[1]/l,a[2]/l,a[3]/l}
end
local function cross(a,b)
    return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]}
end
local function torso(who,left,right,pelvis)
    local a,b,p=pos(who,left),pos(who,right),pos(who,pelvis)
    if not a or not b or not p then return nil end
    local center={(a[1]+b[1])/2,(a[2]+b[2])/2,(a[3]+b[3])/2}
    local width,axis=sub(b,a),sub(center,p)
    local w,h=math.sqrt(dot(width,width)),math.sqrt(dot(axis,axis))
    if w<.22 or w>.62 or h<.30 or h>.79 then return nil end
    local x=unit(width)
    local y=unit(cross(axis,x))
    if not y then return nil end
    local z=cross(x,y)
    return center,{{x[1],y[1],z[1]},{x[2],y[2],z[2]},{x[3],y[3],z[3]}}
end
local function create(ped,riding)
    local spine=index(ped,"SKEL_Spine3",24818) or index(ped,"SKEL_Spine2")
    local left=index(ped,"SKEL_L_UpperArm",45509)
    local right=index(ped,"SKEL_R_UpperArm",40269)
    local pelvis=index(ped,"SKEL_Pelvis",11816)
    local c,axes=torso(ped,left,right,pelvis)
    if not spine or (not riding and (not c or axes[3][3]<.92)) then return nil end
    log(string.format("Columna %s hombros %s/%s pelvis %s",spine,left,right,pelvis))
    local dy,dz=distance/100,lift/100-.125
    local function target(body,who)
        local center,m=torso(who,left,right,pelvis)
        if not center then return nil,nil end
        local facing=0
        for i=1,3 do facing+=m[i][2]*body.m[i][2] end
        if facing<0 then
            for i=1,3 do m[i][1]=-m[i][1];m[i][2]=-m[i][2] end
        end
        local t={}
        for i=1,3 do t[i]=center[i]-dy*m[i][2]+dz*m[i][3] end
        return t,m
    end
    return BodyProp.new({
        models={"ober_eats_pack"}, bone=spine, target_fn=target,
        side=0, forward=-dy, height=.38+lift/100, lift=0,
        storage_key="oe_v2_rotation", place_key="oe_v4_torso",
        start_wait=1, log=log, on_worn=function(name) log("Equipada "..name) end,
    })
end
local function view(active)
    if active and not failed then
        active = native("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")==true
            and native("CAMERA::IS_FIRST_PERSON_CAMERA_ACTIVE","->b")==false
            and native("CAMERA::IS_AIM_CAM_ACTIVE","->b")==false
            and native("CAMERA::IS_FIRST_PERSON_AIM_CAM_ACTIVE","->b")==false
    else active=false end
    if camera and (not active or mode~=camera) then
        local ok=pcall(vise.native.call,"CAMERA::_CLEAR_FOLLOW_PED_CAM_VIEW_MODE","->")
        if not ok then return end
        camera=nil
        log("Camara liberada")
    end
    if active and not camera then
        if native("CAMERA::_IS_IN_GAMEPLAY_CAM_VIEW_MODE","i32->b",mode)==true then return end
        local ok=pcall(vise.native.call,"CAMERA::SET_FOLLOW_PED_CAM_VIEW_MODE","i32->",mode)
        if ok then camera=mode; log("Camara de seguimiento "..mode) else failed=true; log("Camara no disponible") end
    end
end

-- Local prototype. Carry scenario and boot placement adapted from Fish Basket
-- Copyright (c) 2026 Patasnijak, MIT. See OberEats-LICENSE.txt.
local ui=require("game_ui")
local styles={}
local function greenBlip(opts,kind)
    -- The bag's pin has the ranges of a safehouse, for the big map and not held at the edge of the minimap.
    -- The order's keep those of the waypoint, always in sight.
    local bag=kind=="bag"
    local parent=if bag then vise.joaat("BLIP_STYLE_SAFEHOUSE") else 0x85C4987B
    local name="ober_eats_"..kind..(if bag then "_map" else "")
    local rgb=if kind=="pickup" then 0x47E78B elseif kind=="bag" then 0x19BC75 else 0x12AB61
    if styles[name]==nil then
        local ok,id=pcall(ui.map.style,name,{parent=parent,sprite=0xDDFBA6AB,sprite_color=rgb,frame_color=rgb})
        styles[name]=if ok and type(id)=="number" then id else false
        if not styles[name] then log("Estilo de pin verde no disponible: "..kind) end
    end
    if styles[name] then
        opts.style=styles[name]
        local id=ui.blip(opts)
        if id then return id end
        opts.style=nil
    end
    if bag then opts.style=parent end
    opts.color=vise.joaat("COLOR_GREEN")
    return ui.blip(opts)
end
local input=vise.input
local state,held,car,site="back",nil,nil,nil
local marker,spawn,gen,loaded=nil,nil,nil,false
local timer,pending,clock,saveAt=0,nil,0,0
local panel,pad,armed,release,overlay=0,false,false,0,0
local resumePanel, autoTrunk, menuBoot, nextMenuBoot = false,false,nil,0
local message,untilTime,help="",0,""
local function notify(s)
    message,untilTime=s,clock+3
    log(s)
end
local function valid(e)
    return type(e)=="string" and vise.native.handle_valid(e) and native("ENTITY::DOES_ENTITY_EXIST","h->b",e)==true
end
local function xyz(e,x,y,z)
    if not valid(e) then return nil end
    local a,b,c
    if x then a,b,c=native("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",e,x,y,z)
    else a,b,c=native("ENTITY::GET_ENTITY_COORDS","h,b->v3",e,true) end
    if type(c)=="number" then return {x=a,y=b,z=c} end
end
local function near(a,b,r)
    return a and b and (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2<r*r
end
local function nearTrunkAccess(at,trunk)
    return at and trunk and trunk.at and math.abs(at.z-trunk.at.z)<=2
        and (at.x-trunk.at.x)^2+(at.y-trunk.at.y)^2<=3.2^2
end
local function unmark()
    if marker then pcall(ui.remove_blip,marker);marker=nil end
end
local function save()
    local data="back"
    if site and (state=="ground" or state=="car") then
        data=string.format("%s|%.3f|%.3f|%.3f|%s|%d",state,site.x,site.y,site.z,site.model or "",site.slot or 0)
    end
    if gen then
        local ok,res=pcall(vise.gameui.save_set,"OberEatsBag",gen,data)
        if not ok or not res then log("No se pudo guardar la mochila") end
    else vise.storage.set("oe05_location",data) end
    saveAt=clock+3
end
local pickupPrompt,solid,solidRequest
local trunkTarget, trunkVehicle, trunkPosition, trunkAction
local fishCoolerModel="0x8D6C48D6F5825D37"
local colliderModel
local nextModelCheck=0
local function selectCollider()
    if colliderModel or clock<nextModelCheck then return colliderModel end
    nextModelCheck=clock+4
    for _,name in {"prop_am_coolbox_01a","prop_am_coolbox_02a","prop_am_coolbox_04a","prop_am_crate_01a"} do
        local model=vise.mm3_64(name)
        if string.lower(model)~=string.lower(fishCoolerModel) and native("STREAMING::IS_MODEL_VALID","u64->b",model)==true then
            local mn,mx=buffer.create(24),buffer.create(24)
            native("MISC::GET_MODEL_DIMENSIONS","u64,buf,buf->",model,mn,mx)
            local width=buffer.readf32(mx,0)-buffer.readf32(mn,0)
            local depth=buffer.readf32(mx,4)-buffer.readf32(mn,4)
            local height=buffer.readf32(mx,8)-buffer.readf32(mn,8)
            if width>=.22 and width<=.65 and depth>=.20 and depth<=.60 and height>=.16 and height<=.55 then
                colliderModel=model
                log("Colisión independiente: "..name)
                break
            end
        end
    end
    return colliderModel
end
local function clearPrompt()
    trunkTarget,trunkVehicle,trunkPosition,trunkAction=nil,nil,nil,nil
    if pickupPrompt then pcall(pickupPrompt.remove,pickupPrompt);pickupPrompt=nil end
end
local function clearSolid()
    if valid(solid) then
        native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",solid,true,true)
        native("OBJECT::DELETE_OBJECT","buf->",buffer.fromstring(solid))
    end
    solid,solidRequest=nil,nil
end
local releaseQueue={}
local function clearHands(onReset)
    if valid(held) then
        local carried=held
        native("PED::DETACH_CARRIABLE_ENTITY","h,b,b->",carried,false,false)
        if onReset then
            native("ENTITY::SET_ENTITY_VISIBLE","h,b->",carried,true)
        else
            table.insert(releaseQueue,{obj=carried,after=clock+.45,deadline=clock+4})
        end
    end
    held=nil
end
local function finishRelease(ped)
    for i=#releaseQueue,1,-1 do
        local item=releaseQueue[i]
        if clock>=item.after then
            if not valid(item.obj) then
                table.remove(releaseQueue,i)
            else
                local stillHeld=native("PED::_GET_FIRST_ENTITY_PED_IS_CARRYING","h->h",ped)==item.obj or
                    native("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND","h->h",ped)==item.obj
                if not stillHeld then
                    native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",item.obj,true,true)
                    native("OBJECT::DELETE_OBJECT","buf->",buffer.fromstring(item.obj))
                    table.remove(releaseQueue,i)
                elseif clock>item.deadline then
                    native("ENTITY::SET_ENTITY_VISIBLE","h,b->",item.obj,true)
                    table.remove(releaseQueue,i)
                end
            end
        end
    end
end
local function reset(reason)
    clearPrompt()
    clearSolid()
    view(false)
    unmark()
    if pack then pack:remove(reason) end
    clearHands(true)
    pack,car,pending,spawn,panel,armed=nil,nil,nil,nil,0,false
    resumePanel,autoTrunk,menuBoot,nextMenuBoot=false,false,nil,0
    if state=="hand" then state="back" end
end
local owned=false
-- After a load the car may stand somewhere else: until then it is looked for around the player too.
local wideUntil,carWait,seekAt=0,0,0
local function sync()
    local ok,g,data=pcall(vise.gameui.save_get,"OberEatsBag")
    if not ok or type(g)~="number" then
        if loaded then return end
        g,data=nil,vise.storage.get("oe05_location")
    end
    if loaded and gen==g then return end
    reset("partida")
    loaded,gen,state,site=true,g,"back",nil
    wideUntil,carWait,seekAt=clock+60,0,0
    owned=type(data)=="string" and (data=="back" or data:match("^car|")~=nil or data:match("^ground|")~=nil)
    if not owned and g then
        local found,id,job=pcall(vise.gameui.save_get,"OberEatsDelivery01")
        owned=found and id==g and type(job)=="string" and #job>0
    end
    if type(data)=="string" then
        local kind,x,y,z,tail=data:match("^(%a+)|([^|]+)|([^|]+)|([^|]+)|(.*)$")
        local m,slot=(tail or ""):match("^([^|]*)|(%d+)$")
        m=m or tail
        if (kind=="ground" or kind=="car") and tonumber(x) and tonumber(y) and tonumber(z) then
            if kind=="ground" and m=="floor2" then
                -- Up to v0.32 a bag whose car had moved was left on the ground at the old place.
                log("Mochila de una versión anterior en el suelo: vuelve a la espalda")
            else state,site=kind,{x=tonumber(x),y=tonumber(y),z=tonumber(z),model=m,slot=tonumber(slot)} end
        end
    end
end
local function boot(v)
    if not valid(v) then return nil end
    local id=index(v,"boot")
    local q=pos(v,id)
    if not q then return nil end
    local _,y,z=native("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",v,q[1],q[2],q[3])
    if not z then return nil end
    local model=native("ENTITY::GET_ENTITY_MODEL","h->u64",v)
    local mn,mx=buffer.create(24),buffer.create(24)
    native("MISC::GET_MODEL_DIMENSIONS","u64,buf,buf->",model,mn,mx)
    local rear=buffer.readf32(mn,4)
    if rear>=-.5 then rear=y-.95 end
    local class=native("VEHICLE::GET_VEHICLE_CLASS","h->i32",v)
    local granger=model==vise.mm3_64("granger") or model==vise.mm3_64("granger3600lx")
    local tall=granger or class==2 or class==12
    local bed=not granger and class~=2 and y-rear<.6
    local centerY=if bed then y+.8 elseif tall then rear+.87 else (y+rear+.45)/2
    local centerZ=if bed then z+.24 else z-.29
    if tall and not bed then
        local wheel=pos(v,index(v,"wheel_lr")) or pos(v,index(v,"wheel_rr"))
        if wheel then
            local _,_,wheelZ=native("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",v,wheel[1],wheel[2],wheel[3])
            if type(wheelZ)=="number" then centerZ=wheelZ+.49 else return nil end
        else
            if not granger then return nil end
            centerZ=buffer.readf32(mn,8)+.85
        end
        local top=buffer.readf32(mx,8)
        if top>0 then centerZ=math.min(centerZ,top-.57) end
    end
    local at=xyz(v,0,rear+.15,z)
    local open=(native("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO","h,i32->f32",v,5) or 0)>.5
    return {v=v,at=at,model=model,open=open,bed=bed,rear=rear,class=class,tall=tall,roof=granger and buffer.readf32(mx,8)+.25 or nil,width=buffer.readf32(mx,0)-buffer.readf32(mn,0),y=centerY,z=centerZ}
end
local function findCar(p,model,radius)
    if not p then return nil end
    for _,flags in {70,127,12294} do
        local v=native("VEHICLE::GET_CLOSEST_VEHICLE","v3,f32,u64,i32->h",p.x,p.y,p.z,6,"0x0000000000000000",flags)
        local b=boot(v)
        if b and (not model or b.model==model) and near(b.at,p,radius or 2.5) then return b end
    end
end
local function detach(o)
    native("ENTITY::DETACH_ENTITY","h,b,b->",o,false,false)
    native("ENTITY::FREEZE_ENTITY_POSITION","h,b->",o,false)
    native("ENTITY::SET_ENTITY_VISIBLE","h,b->",o,true)
end
local function attach(o,to,y,z,turn,x)
    detach(o)
    native("ENTITY::SET_ENTITY_COLLISION","h,b,b->",o,false,false)
    local ok=pcall(vise.native.call,"ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",o,to,-1,x or 0,y,z,0,0,turn,false,false,false,false,2)
    return ok
end
local function point(o,p,yaw)
    native("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",o,p.x,p.y,p.z,false,false,false,0)
    native("ENTITY::SET_ENTITY_ROTATION","h,v3,i32,b->",o,0,0,0,2,true)
    native("ENTITY::SET_ENTITY_HEADING","h,f32->",o,yaw)
end
local hit,hitPoint,normal,hitEntity=buffer.create(8),buffer.create(24),buffer.create(24),buffer.create(16)
local function surface(ped,x,y,z)
    local id=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
        "v3,v3,i32,h,i32->i32",x,y,z+.55,x,y,z-.42,17,ped,7)
    if type(id)=="number" and id~=0 then
        buffer.writei32(hit,0,0)
        local status=native("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",id,hit,hitPoint,normal,hitEntity,false)
        if status==2 and buffer.readi32(hit,0)~=0 and buffer.readf32(normal,8)>.45 then
            return buffer.readf32(hitPoint,8)
        end
    end
end
local function place(o,p)
    detach(o)
    point(o,p,0)
    native("ENTITY::SET_ENTITY_COLLISION","h,b,b->",o,true,true)
    native("ENTITY::FREEZE_ENTITY_POSITION","h,b->",o,true)
end
local function ground(ped,p)
    local spot=p or xyz(ped,0,.83,-.85) or xyz(ped)
    if not spot then return end
    if pack and valid(pack.obj) then
        native("ENTITY::SET_ENTITY_COLLISION","h,b,b->",pack.obj,false,false)
    end
    -- Resolve the actual surface first, then offset by the mesh's centre-to-base distance.
    local z=surface(ped,spot.x,spot.y,spot.z)
    if not p and not z then
        local left=pos(ped,index(ped,"SKEL_L_Foot",14201))
        local right=pos(ped,index(ped,"SKEL_R_Foot",52301))
        if left and right then z=math.min(left[3],right[3])-.08 end
    end
    spot={x=spot.x,y=spot.y,z=(z or spot.z)+.223,model="floor3"}
    if pack and valid(pack.obj) then place(pack.obj,spot) end
    clearHands()
    unmark()
    site,car,state,pending=spot,nil,"ground",nil
    save()
    notify(tr"Mochila en el suelo")
end
local function locations(b)
    local side=math.clamp((b.width or 0)/2-.39,0,.56)
    if b.bed then
        return {{0,b.y},{0,b.y+.73},{-side,b.y+.67},{side,b.y+.67},{-side,b.y},{side,b.y}}
    end
    if side<.46 then return {{0,b.y}} end
    if b.tall then
        return {{0,b.y},{-side,b.y},{side,b.y},{0,b.y+.68},{-side,b.y+.60},{side,b.y+.60}}
    end
    return {{0,b.y},{-side,b.y},{side,b.y}}
end
local function fishCargo(b)
    local center=xyz(b.v,0,b.y,b.z)
    if not center then return nil end
    for _,mission in {true,false} do
        local obj=native("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE","v3,f32,u64,u64,b->h",
            center.x,center.y,center.z,2.4,fishCoolerModel,0,mission)
        local p=xyz(obj)
        if p then
            local x,y,z=native("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",b.v,p.x,p.y,p.z)
            if type(x)=="number" and type(y)=="number" and type(z)=="number" then
                local attached=native("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",obj,b.v)==true
                if attached or (math.abs(x)<.83 and y>(b.rear or b.y-.9)+.26 and math.abs(y-b.y)<.98 and math.abs(z-b.z)<.58) then
                    return {x=x,y=y,z=z}
                end
            end
        end
    end
end
local function conflicts(spot,cargo)
    return cargo~=nil and math.abs(cargo.x-spot[1])<.48 and math.abs(cargo.y-spot[2])<.67
end
local function freeSlot(b,bag,preferred,cargo)
    local list=locations(b)
    cargo=cargo or fishCargo(b)
    local function vacant(i)
        local spot=list[i]
        if not spot or conflicts(spot,cargo) then return false end
        -- Probe the centre and both sides of the footprint within the trunk.
        for _,dx in {0,-.16,.16} do
            local at=xyz(b.v,spot[1]+dx,spot[2],b.z)
            if not at then return false end
            local hitId=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
                "v3,v3,i32,h,i32->i32",at.x,at.y,at.z+.27,at.x,at.y,at.z-.09,16,b.v,7)
            if type(hitId)=="number" and hitId>0 then
                buffer.writei32(hit,0,0)
                local status=native("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",hitId,hit,hitPoint,normal,hitEntity,false)
                if status==2 and buffer.readi32(hit,0)~=0 then
                    local entity=buffer.readstring(hitEntity,0,16)
                    if entity~=bag and entity~=held then return false end
                end
            end
        end
        return true
    end
    if preferred and vacant(preferred) then return preferred end
    -- Fish Basket normally puts its cooler in the centre. Leave that space clear
    -- when the boot has room for both objects.
    if not b.bed and #list>=3 then
        for _,i in {3,2} do if i~=preferred and vacant(i) then return i end end
    end
    for i in list do if i~=preferred and vacant(i) then return i end end
end
local function mountInCar(o,b,slot)
    if slot==99 then return b.roof~=nil and attach(o,b.v,-.25,b.roof,0,0) end
    local loc=locations(b)[slot or 1]
    if not loc then return false end
    return attach(o,b.v,loc[2],b.z,0,loc[1])
end
local storing
local function store(ped)
    local b=findCar(xyz(ped))
    if not b or not b.open then notify(tr"Acércate al maletero abierto");return end
    log("Buscando espacio en el maletero")
    local slot=freeSlot(b,pack.obj)
    if not slot and b.roof then slot=99 end
    if not slot then notify(tr"No hay espacio libre para la mochila");return end
    log("Colocando mochila en posición "..slot)
    if not mountInCar(pack.obj,b,slot) then notify(tr"No se pudo colocar la mochila");return end
    storing={boot=b,slot=slot,obj=pack.obj,ready=clock+.16,expires=clock+.7}
end
local function finishStore()
    local job=storing
    if not job or clock<job.ready then return end
    if state~="hand" or not pack or pack.obj~=job.obj then storing=nil;return end
    local b,slot=job.boot,job.slot
    if not valid(b.v) or native("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",job.obj,b.v)~=true then
        if clock<job.expires then return end
        storing=nil
        if valid(job.obj) then detach(job.obj);native("ENTITY::FREEZE_ENTITY_POSITION","h,b->",job.obj,true) end
        notify(tr"No se fijó la mochila. Sigue en tus manos")
        return
    end
    storing=nil
    clearHands()
    state,car,site="car",b.v,b.at
    site.model,site.slot=b.model,slot
    save()
    notify(if slot==99 then tr"Maletero lleno. Mochila en el techo" else tr"Mochila en el maletero")
end
local function carried(ped)
    return native("PED::_GET_FIRST_ENTITY_PED_IS_CARRYING","h->h",ped)
end
local function take(ped)
    if valid(carried(ped)) or valid(native("WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX","h,i32->h",ped,0)) or native("PED::IS_PED_USING_ANY_SCENARIO","h,b->b",ped,false) then
        notify(tr"Deja las manos libres y termina la actividad");return
    end
    local ok=pcall(vise.native.call,"TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",ped,0x3B0545B0,-1,true,0,native("ENTITY::GET_ENTITY_HEADING","h->f32",ped) or 0,false)
    if ok then pending,timer=ped,clock+4 else notify(tr"No se pudo iniciar la recogida") end
end
local handLeft,handRight
local function showInHands(ped)
    local o=pack and pack.obj
    if not valid(o) then return end
    local a,b=pos(ped,handLeft),pos(ped,handRight)
    local base=xyz(ped)
    local forward=xyz(ped,0,1,0)
    if not base or not forward then return end
    local target=xyz(ped,0,.60,.03)
    if a and b and math.abs(a[3]-b[3])<.40 then
        local x,y=(a[1]+b[1])/2,(a[2]+b[2])/2
        local fx,fy=forward.x-base.x,forward.y-base.y
        local distance=(x-base.x)*fx+(y-base.y)*fy
        if distance>.14 and distance<.95 then
            target={x=x+.15*fx,y=y+.15*fy,z=(a[3]+b[3])/2+.025}
        end
    end
    if target then point(o,target,native("ENTITY::GET_ENTITY_HEADING","h->f32",ped) or 0) end
end
local function transfer(ped)
    if not pending then return end
    if pending~=ped or not pack or not valid(pack.obj) then pending=nil;return end
    local h=carried(ped)
    if valid(h) and h~=pack.obj then
        native("TASK::CLEAR_PED_TASKS","h,b,b->",ped,false,false)
        pending=nil
        detach(pack.obj)
        native("ENTITY::SET_ENTITY_COLLISION","h,b,b->",pack.obj,false,false)
        native("ENTITY::FREEZE_ENTITY_POSITION","h,b->",pack.obj,true)
        handLeft=index(ped,"SKEL_L_Hand",18905)
        handRight=index(ped,"SKEL_R_Hand",57005)
        showInHands(ped)
        native("ENTITY::SET_ENTITY_VISIBLE","h,b->",h,false)
        clearPrompt();clearSolid()
        state,held,site,car="hand",h,nil,nil
        panel,armed,resumePanel=clock+5,false,true
        unmark();save();notify(tr"Mochila en las manos")
    elseif clock>timer then
        pending=nil
        notify(tr"No se pudo recoger. Inténtalo de nuevo")
    end
end
local function equip()
    local o=pack.obj
    detach(o)
    clearHands()
    state,car,site="back",nil,nil
    if not pack.ped or not pack.bone then
        pack:remove("volver a equipar");pack=nil;unmark();save();notify(tr"Permanece quieto para equipar");return
    end
    pack:forget()
    pack:take(o)
    unmark();save();notify(tr"Mochila en la espalda")
end
local timerLost,nextCargoCheck=nil,0
local layoutCar,layoutObject,spawnAt
-- A bag that went to the trunk by itself always gets a place: it never stays behind on the road.
local function slotIn(b,bag,preferred)
    return freeSlot(b,bag,preferred) or (if b.roof then 99 elseif site and site.auto then 1 else nil)
end
local entry,noTrunk=nil,nil
-- With an order the bag travels in the trunk of whatever car the player drives.
local function moveToTrunk(v)
    if state=="car" and car==v then return true end
    if v==noTrunk then return false end
    local b=boot(v)
    if not b or not b.at then
        noTrunk=v
        log("Vehículo sin maletero utilizable, la mochila viaja contigo")
        return false
    end
    local bag=if pack and valid(pack.obj) then pack.obj else nil
    pending,storing,timerLost,spawn=nil,nil,nil,nil
    clearPrompt();clearSolid();unmark()
    if state=="hand" then clearHands() end
    state,car,site="car",v,b.at
    site.model,site.auto=b.model,true
    site.slot=slotIn(b,bag)
    if bag and mountInCar(bag,b,site.slot) then
        layoutCar,layoutObject=v,bag
        native("ENTITY::SET_ENTITY_VISIBLE","h,b->",bag,site.slot==99 or b.bed or b.open)
    end
    save()
    notify(tr"Mochila en el maletero")
    return true
end
local function besideCar(ped,b)
    local point=xyz(b.v,.88,(b.rear or b.y-.8)-.67,b.z-.66)
    if point then ground(ped,point);notify(tr"Maletero lleno. Mochila junto al coche")
    else ground(ped) end
end
-- The car the bag was stored in: the last one driven, the one at the saved place or, after a load, the closest
-- empty one of the same model.
local function findStored(p)
    for _,name in {"PLAYER::GET_PLAYERS_LAST_VEHICLE","VEHICLE::GET_LAST_DRIVEN_VEHICLE"} do
        local v=native(name,"->h")
        if valid(v) and native("ENTITY::GET_ENTITY_MODEL","h->u64",v)==site.model then
            local b=boot(v)
            if b and b.at then return b,"el último conducido" end
        end
    end
    if near(p,site,35) then
        local b=findCar(site,site.model)
        if b then return b,"donde quedó" end
    end
    if clock>=wideUntil then return nil end
    local count=native("VISE::_POOL_SNAPSHOT","i32->i32",1)
    local best,range=nil,60^2
    for i=0,(if type(count)=="number" then count else 0)-1 do
        local v=native("VISE::_POOL_SNAPSHOT_AT","i32,i32->h",1,i)
        if valid(v) and native("ENTITY::GET_ENTITY_MODEL","h->u64",v)==site.model then
            local at=xyz(v)
            local d=if at then (at.x-p.x)^2+(at.y-p.y)^2+(at.z-p.z)^2 else math.huge
            if d<range and not valid(native("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",v,-1)) then best,range=v,d end
        end
    end
    local b=if best then boot(best) else nil
    if b and b.at then return b,"mismo modelo cerca de ti" end
    b=findCar(p,site.model,25)
    if b and not valid(native("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",b.v,-1)) then return b,"mismo modelo cerca de ti" end
end
-- No car to be found: the bag is never left behind.
local function bagBack(why)
    clearPrompt();clearSolid();unmark()
    if pack then pack:remove(why or "carro no encontrado");pack=nil end
    state,car,site,spawn,spawnAt,timerLost="back",nil,nil,nil,nil,nil
    save()
    notify(if why then tr"Mochila de vuelta contigo" else tr"Mochila de vuelta contigo · No apareció el carro")
end
local function parked(ped)
    local p=xyz(ped)
    if not site or not p then return end
    local b=nil
    if state=="car" then
        if valid(car) then b=boot(car)
        else
            -- The game may delete and recreate the car: forget the old handle and look again.
            if car then car=nil;log("Vehículo recreado o retirado, buscándolo de nuevo") end
            if clock>=seekAt then
                seekAt=clock+.5
                local how
                b,how=findStored(p)
                if b then log("Carro de la mochila encontrado: "..how) end
            end
        end
        if b and b.at then
            if car~=b.v then unmark() end
            carWait=-1
            local slot,auto=site.slot,site.auto
            car,site=b.v,b.at
            site.model,site.slot,site.auto=b.model,slot,auto
            if clock>saveAt then save() end
        else
            -- Only time in play counts, not a loading screen.
            if (carWait>=0 or near(p,site,20)) and native("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")==true then
                timerLost=(timerLost or 0)+.2
                if timerLost>15 then bagBack() end
            end
            return
        end
    end
    timerLost=nil
    if not marker then
        local opts=if b then {entity=b.v,text="Ober Eats"} else {coords=site,text="Ober Eats"}
        local ok,id=pcall(greenBlip,opts,"bag")
        if ok and type(id)=="number" then marker=id end
    end
    if not pack or not near(p,site,40) then return end
    if not valid(pack.obj) then
        local model=vise.mm3_64("ober_eats_pack")
        local o=pack:find({site.x,site.y,site.z},1.3,model) or (if spawnAt then pack:find(spawnAt,2,model) else nil)
        if o then
            pack:hold(o);spawn,spawnAt=nil,nil
            if b then
                site.slot=slotIn(b,o,site.slot);save()
                if not site.slot or not mountInCar(o,b,site.slot) then besideCar(ped,b);return end
            else
                if site.model~="floor3" then
                    local z=surface(ped,site.x,site.y,site.z)
                    site.z=(z or site.z)+.223
                    site.model="floor3"
                    save()
                end
                place(o,site)
            end
        elseif b and (native("ENTITY::GET_ENTITY_SPEED","h->f32",b.v) or 0)>.5 then
            return -- Made at the next stop: a moving car would leave it on the road.
        elseif not spawn or clock>spawn then
            spawnAt={site.x,site.y,site.z}
            native("VISE::_CREATE_OBJECT","u64,v3,b->i32",model,site.x,site.y,site.z,false)
            spawn=clock+6
        end
    elseif b then
        if layoutCar~=b.v or layoutObject~=pack.obj or not native("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",pack.obj,b.v) then
            layoutCar,layoutObject=b.v,pack.obj
            site.slot=slotIn(b,pack.obj,site.slot);save()
            if not site.slot or not mountInCar(pack.obj,b,site.slot) then besideCar(ped,b);return end
        end
        if (b.open or b.bed) and near(p,b.at,8) and clock>=nextCargoCheck then
            nextCargoCheck=clock+1
            local cargo=fishCargo(b)
            local current=locations(b)[site.slot or 1]
            if site.slot==99 or (cargo and (not current or conflicts(current,cargo))) then
                local nextSlot=freeSlot(b,pack.obj,nil,cargo)
                nextSlot=nextSlot or (if b.roof then 99 elseif site.auto then site.slot else nil)
                if not nextSlot then besideCar(ped,b);return end
                if nextSlot~=site.slot then
                    if not mountInCar(pack.obj,b,nextSlot) then besideCar(ped,b);return end
                    site.slot=nextSlot
                    save()
                    log("Mochila recolocada por carga nueva en posición "..nextSlot)
                end
            end
        end
        native("ENTITY::SET_ENTITY_VISIBLE","h,b->",pack.obj,site.slot==99 or b.bed or b.open)
    end
end


local function lookScore(point)
    local x,y,z=native("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3")
    local pitch,_,yaw=native("CAMERA::GET_FINAL_RENDERED_CAM_ROT","i32->v3",2)
    if type(z)~="number" or type(pitch)~="number" or type(yaw)~="number" then return nil end
    local dx,dy,dz=point.x-x,point.y-y,point.z-z
    local ahead=dx*(-math.sin(yaw)*math.cos(pitch))+dy*math.cos(yaw)*math.cos(pitch)+dz*math.sin(pitch)
    if ahead<.4 or ahead>8 then return nil end
    local off=math.sqrt(math.max(0,dx*dx+dy*dy+dz*dz-ahead*ahead))
    if off>.20 then return nil end
    return off, {x=x,y=y,z=z}
end
local function unobstructed(ped,obj,point,cam)
    local id=native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",
        "v3,v3,i32,h,i32->i32",cam.x,cam.y,cam.z,point.x,point.y,point.z,16,ped,7)
    if type(id)~="number" or id<=0 then return true end
    buffer.writei32(hit,0,0)
    local status=native("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",id,hit,hitPoint,normal,hitEntity,false)
    if status~=2 or buffer.readi32(hit,0)==0 then return true end
    return buffer.readstring(hitEntity,0,16)==obj
end
local function trunkInteraction(ped)
    local roof=state=="car" and site and site.slot==99
    local b=if state=="car" then boot(car) else findCar(xyz(ped))
    if not b or not (b.open or roof) or not enabled or not foot or not want or pending or storing
        or overlay>clock or ui.is_menu_open() or (vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open())
        or native("CAMERA::IS_AIM_CAM_ACTIVE","->b") or not near(xyz(ped),b.at,3) then
        clearPrompt()
        return
    end
    local target,point,score,cam
    local function consider(obj,z)
        local at=xyz(obj,0,0,z)
        if not at then return end
        local d,camera=lookScore(at)
        if d and (not score or d<score) then
            target,point,score,cam=obj,at,d,camera
        end
    end
    if state=="car" and pack and valid(pack.obj) then consider(pack.obj,.05) end
    if not roof then
        -- Fish Basket keeps its own interaction when its cooler is under the reticle.
        local cargo=fishCargo(b)
        if cargo then
            local at=xyz(b.v,cargo.x,cargo.y,cargo.z+.13)
            local d=at and lookScore(at)
            if d and (not score or d<=score+.035) then clearPrompt();return end
        end
    end
    if not target or not unobstructed(ped,target,point,cam) then clearPrompt();return end
    if trunkTarget~=target or trunkVehicle~=b.v or not near(point,trunkPosition,.15)
        or (pickupPrompt and not pickupPrompt:exists()) then
        clearPrompt()
    end
    if not trunkAction then
        trunkTarget,trunkVehicle,trunkPosition=target,b.v,point
        trunkAction=function()
            if trunkTarget~=target or pending or storing or not foot or ui.is_menu_open() or not valid(target)
                or (vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open()) then return end
            local current=boot(b.v)
            local at=xyz(target,0,0,.05)
            local d,camera
            if at then d,camera=lookScore(at) end
            if not current or not (current.open or (state=="car" and site and site.slot==99))
                or not near(xyz(ped),current.at,3) or not d or not unobstructed(ped,target,at,camera) then return end
            if state~="car" or car~=b.v or not pack or pack.obj~=target then return end
            log("Recogida de mochila enfocada")
            take(ped)
            clearPrompt()
        end
        pickupPrompt=ui.prompt_at(point.x,point.y,point.z,tr"Sacar mochila",trunkAction)
    end
end
local function groundInteraction(ped)
    local obj=pack and pack.obj
    if state=="car" or state=="back" then trunkInteraction(ped);return end
    if state~="ground" or not valid(obj) or not site then
        clearPrompt()
        return
    end
    local playerAt=xyz(ped)
    if not near(playerAt,site,25) then
        clearPrompt();clearSolid()
        return
    end
    local model=selectCollider()
    if model and not valid(solid) then
        local min,max=buffer.create(24),buffer.create(24)
        native("MISC::GET_MODEL_DIMENSIONS","u64,buf,buf->",model,min,max)
        local at={site.x,site.y,site.z-.223-buffer.readf32(min,8)+.008}
        local old=pack:find(at,.17,model)
        if solidRequest and old and old~=solidRequest.before then
            solid,solidRequest=old,nil
            native("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",solid,true,true)
            native("ENTITY::SET_ENTITY_VISIBLE","h,b->",solid,false)
            native("ENTITY::SET_ENTITY_COLLISION","h,b,b->",solid,true,true)
            native("ENTITY::FREEZE_ENTITY_POSITION","h,b->",solid,true)
        elseif not solidRequest or clock>solidRequest.deadline then
            local queued=native("VISE::_CREATE_OBJECT","u64,v3,b->i32",model,at[1],at[2],at[3],false)
            if queued and queued~=0 then solidRequest={before=old,deadline=clock+8} end
        end
    end
    if not enabled or not foot or not want or pending or overlay>clock or not near(playerAt,site,2.2) or ui.is_menu_open() then
        clearPrompt()
        return
    end
    if pickupPrompt and not pickupPrompt:exists() then clearPrompt() end
    if not pickupPrompt then
        local function pick()
            if state~="ground" or pending or not foot or not enabled or not near(xyz(ped),site,2.2) then return end
            if vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open() then return end
            if ui.is_menu_open() or native("CAMERA::IS_AIM_CAM_ACTIVE","->b") then return end
            log("Interacción de recogida de Ober Eats")
            take(ped)
        end
        pickupPrompt=ui.prompt_at(site.x,site.y,site.z+.32,tr"Recoger mochila",pick)
    end
end

local function pickupFallback(ped)
    if trunkAction and (input.just_pressed("F") or input.pad_just_pressed("Y")) then
        trunkAction()
        return
    end
    if state~="ground" or pending or not enabled or not foot or not want or overlay>clock then return end
    if not pack or not valid(pack.obj) or not site or not near(xyz(ped),site,1.45) then return end
    if not input.just_pressed("F") and not input.pad_just_pressed("Y") then return end
    if ui.is_menu_open() or native("CAMERA::IS_AIM_CAM_ACTIVE","->b") or native("PED::IS_PED_RAGDOLL","h->b",ped) then return end
    if vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open() then return end
    local x,y=native("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS","h,v3->v3",ped,site.x,site.y,site.z)
    if type(y)~="number" or y<.12 or math.abs(x)>.65 then return end
    -- When the Fish Basket cooler is nearby, let the game's selected prompt win.
    for _,mission in {true,false} do
        local cooler=native("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE","v3,f32,u64,u64,b->h",site.x,site.y,site.z,3,fishCoolerModel,0,mission)
        if valid(cooler) then return end
    end
    log("Recogida directa de Ober Eats")
    take(ped)
end

local block={}
for _,name in {"QUICK_THROW","THROW_GRENADE","THROW_PROJECTILE","CONTEXT","CONTEXT_A","CONTEXT_B","CONTEXT_X","CONTEXT_Y","RELOAD","MELEE_ATTACK","MELEE_ATTACK_LIGHT","MELEE_ATTACK_HEAVY","ENTER","JUMP","SPRINT","DUCK","COVER","PICKUP","DROP","CARRIABLE_DROP","CARRIABLE_PUT_DOWN"} do
    table.insert(block,vise.joaat("INPUT_"..name))
end
local function suppress()
    for _,id in block do native("PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,true) end
end
local delivery
local function perform(ped,button)
    if pending or storing or not pack or not valid(pack.obj) then return end
    if button==3 and (state=="back" or state=="hand") then
        notify(delivery.contents())
        return
    end
    if state=="back" then
        if button==1 and pack:is_worn() then take(ped) end
    elseif state=="hand" then
        if button==1 then ground(ped)
        elseif button==2 then equip()
        elseif button==4 then store(ped) end
    elseif state=="ground" or state=="car" then
        if state=="ground" and not near(xyz(ped),site,2.5) then notify(tr"Acércate a la mochila");return end
        if state=="car" then
            local b=boot(car)
            if not b or (not b.open and site.slot~=99) then notify(tr"Abre primero el maletero");return end
            if not nearTrunkAccess(xyz(ped),b) then notify(tr"Acércate al maletero");return end
        end
        if (state=="ground" and button==2) or (state=="car" and button==4) then take(ped)
        elseif button==3 then notify(delivery.contents()) end
    end
end
local padHold,padLatch,hint=0,false,0
local WALK,STILL=2.6,.65
local zAt=0
local usingController=false
local function buttons(ped,dt)
    local rb=input.pad_is_down("RB")
    local chord=rb and input.pad_is_down("DPAD_DOWN") and not input.pad_is_down("LB")
    local z=input.just_pressed(0x5A)
    local keys={input.is_down(0x47) or input.is_down(0x55),input.is_down(0x45) or input.is_down(0x4F),input.is_down(0x52)}
    local pads={input.pad_is_down("X"),input.pad_is_down("A"),input.pad_is_down("Y")}
    local cancel=input.is_down("ESC") or input.pad_is_down("B") or input.pad_is_down("START")
    local free=state~="ground" and foot and want and enabled and not pending and not storing and (state=="car" or pack and valid(pack.obj)) and (state~="back" or pack:is_worn())
    if not chord then padLatch=false;padHold=0 end
    if release>clock and state~="car" and not menuBoot then suppress() end
    if z then zAt=clock end
    if z and state=="ground" and foot and want and enabled and not pending and overlay<=clock and not ui.is_menu_open()
        and not (vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open()) then
        notify(tr"La mochila está en el suelo. Recógela primero")
    end
    if not free or cancel or overlay>clock or (pad and panel>clock and not input.pad_connected()) then
        panel,help,padHold,autoTrunk=0,"",0,false
        if chord then padLatch=true end
        return
    end
    if clock>=nextMenuBoot then
        nextMenuBoot=clock+.22
        local at=xyz(ped)
        menuBoot=if state=="car" then boot(car) elseif state=="hand" then findCar(at,nil,5) else nil
        if menuBoot and not near(at,menuBoot.at,5) then menuBoot=nil end
    end
    local nearTrunk=(state=="hand" or state=="car") and menuBoot~=nil
        and (state~="car" or menuBoot.v==car)
    if not nearTrunk then autoTrunk=false end
    if nearTrunk then
        if not autoTrunk then armed=false end
        autoTrunk=true
        panel=0
    elseif resumePanel then
        panel,armed,resumePanel=clock+5,false,false
    end
    if not chord and not z and panel<=clock and not autoTrunk then help="";return end
    local phone=vise.gameui and vise.gameui.phone
    if ui.is_menu_open() or (phone and phone.is_open and phone.is_open()) or
        native("CAMERA::IS_AIM_CAM_ACTIVE","->b") or native("PED::IS_PED_RAGDOLL","h->b",ped) or
        native("PED::IS_PED_SWIMMING","h->b",ped) or native("PED::IS_PED_SHOOTING","h->b",ped) or
        input.pad_is_down("LT") or input.pad_is_down("RT") or input.is_down(2) or input.is_down(1) then
        panel,help,padHold,autoTrunk=0,"",0,false;padLatch=chord;return
    end
    local speed=if nearTrunk then 0 else native("ENTITY::GET_ENTITY_SPEED","h->f32",ped) or 99
    -- Walking keeps the menu open. On an AZERTY keyboard Z walks: held down while moving, it is no request.
    if speed>WALK or (speed>STILL and input.is_down(0x5A) and clock-zAt>.35) then
        if speed>WALK and (z or (chord and not padLatch)) then notify(tr"Deja de correr para abrir la mochila") end
        panel,help,padHold,autoTrunk=0,"",0,false;padLatch=chord;return
    end
    if chord and not padLatch then padHold+=math.min(dt,.1) end
    local trunk = nearTrunk
    local repeatedChord=padHold>=.4 and not padLatch
    
    if trunk then
        help=""
        local at=xyz(ped)
        local close=nearTrunkAccess(at,menuBoot)
        if close and armed and (repeatedChord or input.just_pressed(0x50)) then
            armed,padLatch,resumePanel=false,chord,false
            perform(ped,4)
        elseif not chord then
            armed=not input.is_down(0x50) and not input.is_down(0x5A)
        end
        return
    end
    if z or repeatedChord then
        panel,pad,armed,padLatch=clock+6,not z,false,chord
    end
    if panel<=clock then help="";return end
    suppress()
    local family=input.pad_type()
    local ps=family=="dualsense" or family=="dualshock"
    local names=if not usingController then {"G","E","R"} elseif ps then {tr"Cuadrado",tr"Cruz",tr"Triángulo"} elseif family=="nintendo" then {"Y","B","X"} else {"X","A","Y"}
    local g,e,r="["..names[1].."] ","["..names[2].."] ","["..names[3].."] "
    local stop=if (state=="back" or state=="car") and delivery.receiving() then e..tr"Dejar de recibir pedidos" else nil
    if state=="back" then help=g..tr"Quitar mochila   "..(if stop then stop.."   " else "")..r..tr"Contenido"
    elseif state=="car" then help=stop or ""
    elseif state=="hand" then help=g..tr"Dejar   "..e..tr"Equipar   "..r..tr"Contenido"
    elseif state=="ground" then help=e..tr"Recoger   "..r..tr"Ver contenido"
    end
    local choice,count=nil,0
    for i=1,3 do
        if keys[i] or pads[i] then
            count+=1
            choice=i
        end
    end
    if count==0 and not chord and not rb and not input.is_down(0x5A) then armed=true;return end
    if count>1 or rb or chord then armed=false;return end
    if armed and choice then
        -- Taking it off, putting it down and wearing it need both feet still.
        if speed>STILL and choice~=3 and state~="car" and not (choice==2 and state=="back") then
            armed=false
            notify(tr"Quédate quieto un momento")
            return
        end
        panel,armed,help,release=0,false,"",clock+.25
        if choice==2 and (state=="back" or state=="car") then
            if stop then delivery.stopOrders() end
        elseif state~="car" then
            if state=="back" and choice==1 then resumePanel=true end
            perform(ped,choice)
        end
    end
end
local lastTravel,wearUntil,nextReattach=nil,0,0
local function travel(ped)
    local onFoot=native("PED::IS_PED_ON_FOOT","h->b",ped)==true
    local inVehicle=native("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)==true
    if onFoot and not inVehicle then return "a pie",true end
    local vehicle=native("PED::GET_VEHICLE_PED_IS_USING","h,b->h",ped,false)
    if not valid(vehicle) and not inVehicle then
        vehicle=native("PED::GET_VEHICLE_PED_IS_ENTERING","h->h",ped)
    end
    if valid(vehicle) then
        local model=native("ENTITY::GET_ENTITY_MODEL","h->u64",vehicle)
        if type(model)=="string" then
            if native("VEHICLE::IS_THIS_MODEL_A_BICYCLE","u64->b",model)==true then return "bicicleta",false end
            if native("VEHICLE::IS_THIS_MODEL_A_BIKE","u64->b",model)==true then return "moto",false end
        end
        local class=native("VEHICLE::GET_VEHICLE_CLASS","h->i32",vehicle)
        if class==13 then return "bicicleta",false end
        if class==8 then return "moto",false end
        if inVehicle then return "otro vehículo",false end
    end
    if native("PED::IS_PED_ON_ANY_BIKE","h->b",ped)==true then return "dos ruedas",false end
    if inVehicle then return "otro vehículo",false end
    return "transición",false
end
-- Only interrupt an actual entry task. Leave trunk and door controls untouched.
local warnAt=0
local function onMission()
    local flag=vise.gameui and vise.gameui.mission_flag
    if not flag then return false end
    local ok,on=pcall(flag)
    return ok and on==true
end
local function twoWheels(v,class)
    if class==8 or class==13 then return true end
    local model=native("ENTITY::GET_ENTITY_MODEL","h->u64",v)
    return type(model)=="string" and (native("VEHICLE::IS_THIS_MODEL_A_BICYCLE","u64->b",model)==true
        or native("VEHICLE::IS_THIS_MODEL_A_BIKE","u64->b",model)==true)
end
local function hasTrunk(v)
    local class=native("VEHICLE::GET_VEHICLE_CLASS","h->i32",v)
    return type(class)=="number" and class>=0 and not (class>=14 and class<=16) and class~=21 and not twoWheels(v,class)
end
local function guardEntry(ped)
    if not enabled or not owned or not delivery then return end
    local loose,active=delivery.loose(),delivery.active()
    -- On the back it only rides on two wheels, with an order or without.
    local worn=state=="back" and pack and pack:is_worn()
    if not active and state~="hand" and not worn then return end
    local v=native("PED::GET_VEHICLE_PED_IS_ENTERING","h->h",ped)
    if not valid(v) or onMission() then return end
    if native("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)==true then return end
    local why
    if loose then why=tr"Guarda el pedido en la mochila antes de subir"
    elseif twoWheels(v,native("VEHICLE::GET_VEHICLE_CLASS","h->i32",v)) then
        if not active or worn then return end
        why=tr"Ponte la mochila antes de subir"
    elseif worn then why=tr"Con la mochila puesta, solo moto o bicicleta. Guárdala en el maletero para subir"
    else
        local seat=native("PED::GET_SEAT_PED_IS_TRYING_TO_ENTER","h->i32",ped)
        if type(seat)=="number" and seat>=0 then return end -- someone else drives
        if (state=="car" and car==v) or not hasTrunk(v) then return end
        local from=state
        if moveToTrunk(v) then entry={v=v,from=from,at=clock};return end
        if from~="hand" then return end
        why=tr"Este vehículo no tiene maletero. Deja la mochila en el suelo para subir"
    end
    -- Interrupt only the verified entry animation. Never eject a seated player.
    native("TASK::CLEAR_PED_TASKS_IMMEDIATELY","h,b,b->",ped,false,false)
    if clock>=warnAt then
        warnAt=clock+3
        notify(why)
    end
end
-- Orders accepted at the wheel, and entries the animation check missed.
local function followCar(ped,movement)
    if movement=="otro vehículo" then
        entry=nil
        if not enabled or not owned or not delivery.active() or onMission() then return end
        local v=native("PED::GET_VEHICLE_PED_IS_USING","h,b->h",ped,false)
        if not valid(v) or (state=="car" and car==v) or v==noTrunk or not hasTrunk(v)
            or native("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",v,-1)~=ped then return end
        moveToTrunk(v)
    elseif entry and foot and clock>entry.at+1 and not valid(native("PED::GET_VEHICLE_PED_IS_ENTERING","h->h",ped)) then
        -- The player did not get in: give the bag back.
        local back=state=="car" and car==entry.v and (entry.from=="back" or entry.from=="hand")
        entry=nil
        if back and pack and valid(pack.obj) then equip() end
    end
end
-- Observe held inputs without consuming the action handlers' just_pressed events.
local keyboardControls={1,2,4,5,6,8,9,13,16,17,18,20,27}
for key=0x20,0x28 do table.insert(keyboardControls,key) end
for key=0x30,0x39 do table.insert(keyboardControls,key) end
for key=0x41,0x5A do table.insert(keyboardControls,key) end
local padControls={"A","B","X","Y","LB","RB","LT","RT","LS","RS","START","BACK","DPAD_UP","DPAD_DOWN","DPAD_LEFT","DPAD_RIGHT"}
local padWas,keyboardUntil={},0
-- Keyboard and mouse can reach the game as pad signals, and a resting stick drifts. So only a fresh press of a pad
-- button, away from any key, counts as using the pad; the sticks never do.
local function updateInputDevice()
    local typing=false
    for _,key in keyboardControls do
        if input.is_down(key) then typing=true;break end
    end
    if typing then
        if usingController then log("Teclas en pantalla: teclado") end
        usingController,keyboardUntil=false,clock+1.5
    end
    if not input.pad_connected() then usingController=false;padWas={};return end
    local fresh=false
    for _,button in padControls do
        local down=input.pad_is_down(button)==true
        if down and not padWas[button] then fresh=true end
        padWas[button]=down
    end
    if fresh and not typing and clock>=keyboardUntil and not usingController then
        usingController=true
        log("Teclas en pantalla: mando")
    end
end

local paper=require("OberEats_Bag").new({call=native,log=log,valid=valid,coords=xyz,bone=pos,index=index})
delivery=require("OberEats_Delivery").start({
    handover=function(customer)
        local ped=previous
        if customer then paper.give(customer)
        elseif ped then
            local at=xyz(ped,0,.62,-.85)
            local z=at and surface(ped,at.x,at.y,at.z)
            if at and not z then
                local foot=pos(ped,index(ped,"SKEL_L_Foot",14201))
                z=if foot then foot[3]-.08 else at.z-.1
            end
            if at then paper.leave({x=at.x,y=at.y,z=z},native("ENTITY::GET_ENTITY_HEADING","h->f32",ped)) end
        end
    end,
    mission=onMission,usingPad=function()return usingController end,
    greenBlip=greenBlip,call=native,log=log,notify=notify,coords=xyz,
    panelOpen=function()return panel>clock or overlay>clock or pending or storing end,
    busy=function()return panel>clock or overlay>clock or pending or storing or trunkAction~=nil or pickupPrompt~=nil end,
    onFoot=function()return foot and want end,
    autoNext=function()return chain end,
    shown=function()return enabled and overlay<=clock end,
    carrying=function()
        return enabled and not pending and not storing and pack~=nil and valid(pack.obj)
            and ((state=="back" and pack:is_worn()) or (state=="hand" and valid(held)))
    end,
    transport=function()
        if not previous then return nil end
        local vehicle=native("PED::GET_VEHICLE_PED_IS_USING","h,b->h",previous,false)
        if not valid(vehicle) or not (state=="car" and car==vehicle or state=="back" and not foot) then return nil end
        -- Bone -1 is the vehicle as a whole.
        local x,y,z=native("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",vehicle,-1)
        return vehicle,native("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",vehicle),if type(x)=="number" and type(y)=="number" and type(z)=="number" then {x,y,z} else nil
    end,
    fallen=function()
        return state=="back" and previous~=nil and native("PED::IS_PED_RAGDOLL","h->b",previous)==true
    end,
    owns=function()return owned end,
    register=function()
        if owned or not gen then return owned end
        local ok,result=pcall(vise.gameui.save_set,"OberEatsBag",gen,"back")
        if ok and result==true then owned=true;enabled=true;keepSettings() end
        return owned
    end,
    access=function()
        if not previous or pending or storing or overlay>clock then return false end
        if state=="ground" then return site and near(xyz(previous),site,2.3) end
        if state=="car" and valid(car) then
            local trunk=boot(car)
            return trunk and trunk.open and nearTrunkAccess(xyz(previous),trunk)
        end
        return false
    end,
    inTrunk=function()return state=="car" end,
    -- Why the bag is not at hand, and how far it is. Nothing when it is.
    bag=function()
        if not enabled then return "off",0 end
        if state~="ground" and state~="car" then return nil end
        local at,p=if state=="car" and valid(car) then xyz(car) else site,xyz(previous)
        local away=if at and p then math.sqrt((at.x-p.x)^2+(at.y-p.y)^2) else 0
        if state=="ground" then return "ground",away end
        if valid(car) and away<=60 then return nil end
        return "far",away
    end,
    recover=function()
        if pending or storing or (state~="ground" and state~="car") then return false end
        bagBack("recuperada desde la app")
        return true
    end,
})
local function trunkShortcuts()
    if not usingController or not input.pad_connected() then return "P","K" end
    local family=input.pad_type()
    if family=="dualsense" or family=="dualshock" then return tr"R1 + Abajo",tr"R1 + Cuadrado" end
    if family=="nintendo" then return tr"R + Abajo","R + Y" end
    return tr"RB + Abajo","RB + X"
end

local tickedAt=vise.time.clock()
local languageAt=0
-- Nothing is drawn until the player is really playing: scripts already run behind the loading screen, where nobody moves.
local playing,moves,playedGen,distrust=false,0,nil,false
local function watchPlay(ped)
    local loading=not distrust and (native("DLC::GET_IS_LOADING_SCREEN_ACTIVE","->b")==true
        or native("DLC::GET_IS_INITIAL_LOADING_SCREEN_ACTIVE","->b")==true or native("CAMERA::IS_SCREEN_FADED_OUT","->b")==true)
    if playedGen~=gen or (loading and playing) then playedGen,playing,moves=gen,false,0 end
    if playing then return end
    local speed=native("ENTITY::GET_ENTITY_SPEED","h->f32",ped)
    moves=if type(speed)=="number" and speed>.4 and speed<90 then moves+1 else 0
    -- Moving for this long is no loading screen, whatever the game answers.
    if loading and moves>=40 then distrust=true;log("La señal de carga no es fiable");loading=false end
    if not loading and moves>=3 then
        playing=true
        if pack and state=="back" then hint=clock+6 end
        log("Partida en marcha: avisos en pantalla")
    end
end
local function tick(dt)
    clock+=dt
    tickedAt=vise.time.clock()
    updateInputDevice()
    if clock>=languageAt then languageAt=clock+2;text.refresh(native) end
    overlay=math.min(overlay,clock+.3)
    local ped=native("PLAYER::PLAYER_PED_ID","->h")
    if type(ped)~="string" or not vise.native.handle_valid(ped) then ped=nil end
    if renew or previous~=ped then
        storing,entry,noTrunk=nil,nil,nil
        lastTravel,wearUntil,nextReattach=nil,0,0
        reset("cambio de ajuste o personaje")
        previous,want,foot,renew,elapsed=ped,false,false,false,1
    end
    if not ped then help="";paper.update(dt,nil,false,false);delivery.tick(dt,nil);return end
    guardEntry(ped)
    elapsed+=dt
    local poll=elapsed>=.2
    if poll then
        elapsed=0
        sync()
        watchPlay(ped)
        local movement
        movement,foot=travel(ped)
        local riding=movement=="bicicleta" or movement=="moto" or movement=="dos ruedas"
        if enabled and state=="back" and movement~=lastTravel then log("Transporte: "..movement) end
        lastTravel=movement
        followCar(ped,movement)
        if foot or riding then wearUntil=clock+1.6 end
        if movement=="otro vehículo" then wearUntil=0 end
        local keepDuringMount=movement=="transición" and clock<wearUntil and pack and pack:is_worn()
        want=(foot or riding or keepDuringMount==true)
        if owned and enabled and want and not pack and (foot or (riding and state=="back")) then
            local speed=native("ENTITY::GET_ENTITY_SPEED","h->f32",ped)
            if riding or (speed and speed<.12) then
                pack=create(ped,riding)
                if not pack then elapsed=-2 elseif playing then hint=clock+6 end
            end
        end
        if clock>=nextReattach and state=="back" and enabled and riding and want and pack and pack:is_worn() and valid(pack.obj) then
            if native("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",pack.obj,ped)==false then
                local obj=pack.obj
                pack:forget()
                pack:take(obj)
                nextReattach=clock+1.5
                log("Reintentando anclaje en dos ruedas")
            end
        end
        if state=="ground" or state=="car" then parked(ped) end
        groundInteraction(ped)
    end
    if state=="back" and pack then pack:update(dt,enabled and want,ped) end
    finishRelease(ped)
    finishStore()
    pickupFallback(ped)
    transfer(ped)
    if state=="hand" and (not foot or not enabled or not valid(held) or (carried(ped)~=held and native("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND","h->h",ped)~=held)) then
        ground(ped)
    end
    if state=="hand" and not storing then showInHands(ped) end
    local active=state=="back" and enabled and wide and want and pack and pack:is_worn()
    if poll or (camera and not active) then view(active) end
    delivery.tick(dt,ped)
    -- The backpack in both hands leaves none for the bag.
    paper.update(dt,ped,owned and enabled and foot and want and delivery.loose() and state~="hand" and not pending and not storing,
        native("CAMERA::IS_AIM_CAM_ACTIVE","->b")==true)
    ui.update()
    if not delivery.isOpen() then buttons(ped,dt) end
end
vise.on_tick(tick)
vise.on_unload(function(reason)
    paper.unload(reason)
    delivery.unload()
    if state=="car" and site then save() end
    reset(reason)
    for name,id in styles do if id then pcall(ui.map.remove_style,name) end end
end)
local hud=require("OberEats_Hud")
local function trunkMenu()
    local close=nearTrunkAccess(xyz(previous),menuBoot)
    local stowed=state=="car"
    local canTake=stowed and close and (menuBoot.open or site.slot==99)
    local canStore=state=="hand" and close and menuBoot.open
    local canTransfer=delivery.transferHint()~=nil and (not stowed or (close and menuBoot.open))
    local bagKey,orderKey=trunkShortcuts()
    local rows={{if stowed then tr"Sacar mochila" else tr"Guardar mochila",bagKey,canStore or canTake}}
    local parcelAction=delivery.parcelAction()
    if parcelAction then table.insert(rows,{parcelAction,orderKey,canTransfer}) end
    local status=if not close then tr"Acércate a la parte trasera del vehículo"
        elseif not menuBoot.open then tr"Abre el maletero para acceder al pedido"
        elseif not stowed then tr"Mochila en mano"
        elseif canTransfer then (if delivery.loose() then tr"Pedido en mano" else tr"Pedido en la mochila")
        else tr"Mochila guardada"
    return hud.menu(tr"Mochila y maletero",rows,status)
end

vise.ui.on_hud(function()
    -- No tick comes in the pause menu or the map: what was on screen would stay over them.
    if vise.time.clock()-tickedAt>.3 or not playing then return end
    if delivery.isOpen() then return end
    if not enabled or overlay>clock then return end
    local caption=delivery.caption()
    if caption then hud.speech(caption) end
    local bad=delivery.notice()
    if bad then hud.alert(bad) end
    local note=if untilTime>clock then message else ""
    local offer=delivery.offer()
    if offer then
        local below=if foot and autoTrunk and menuBoot then trunkMenu() else nil
        below=hud.offer(offer,below)
        if note~="" then hud.toast(note,below) end
        return
    end
    if not foot then
        if note:find("^Pedidos? ") or note:find("^Orders? ") then hud.toast(note) end
        return
    end
    if autoTrunk and menuBoot then
        local below=trunkMenu()
        if note~="" then hud.toast(note,below) end
        return
    end
    local transfer=delivery.transferHint()
    if not transfer and help~="" then
        hud.menu(if state=="car" then tr"Pedidos" else tr"Mochila",hud.rows(help))
        return
    end
    local line=transfer or note
    if line=="" then line=delivery.hint() end
    if line=="" and hint>clock then
        line="["..(if usingController then (trunkShortcuts()) else "Z")..tr"] Abrir mochila"
    end
    if line~="" then hud.toast(line) end
end)


vise.ui.on_menu(function()
    overlay=clock+.2
    vise.ui.window("Ober Eats",function()
        enabled=vise.ui.checkbox(tr"Equipar mochila",enabled)
        vise.ui.text(if not enabled then tr"Desactivada" elseif state~="back" then tr"En manos, suelo o maletero" elseif pack and pack:is_worn() then tr"Equipada" else tr"Permanece quieto a pie para ajustar")
        chain=vise.ui.checkbox(tr"Ofrecer otro pedido al terminar una entrega",chain)
        wide=vise.ui.checkbox(tr"Cámara amplia",wide)
        if wide then mode=vise.ui.slider_int(tr"Vista de seguimiento",mode,0,2) end
        lift=vise.ui.slider_int(tr"Subir o bajar (cm)",lift,-16,16)
        distance=vise.ui.slider_int(tr"Distancia al torso (cm)",distance,15,40)
        if vise.ui.button(tr"Aplicar y volver a equipar") then renew=true end
    end)
    keepSettings()
end)
log("v0.6.1 cargada")
