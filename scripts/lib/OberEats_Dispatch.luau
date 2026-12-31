-- Fish Basket 1.7.1 registers prompts within 25 m of its fixed buyers/grills.
local fish={
    {-5401.9,-3121.7},{-5293.9,-3069.4},{-5332.8,-2939.6},{-5157,-3166.4},
    {-3474,-4553},{-2143.3,-5533},{-2812.4,-6320.6},
    {-4091.5,-3088.1},{-2826.9,741.3},{-3244.5,4361},
}
local function separate(x,y)
    for _,f in fish do
        if (x-f[1])^2+(y-f[2])^2<30^2 then return false end
    end
    return true
end
local function resolve(h,p,pickup,here)
    local shared=not separate(p.x,p.y)
    if not pickup and not shared then return p end
    local radius=if shared then 33 else 5
    local out=buffer.create(16)
    local start=math.atan2(here.y-p.y,here.x-p.x)
    for _,flags in {13,12} do
        for i=0,7 do
            local angle=start+i*math.pi/4
            local x,y=p.x+radius*math.cos(angle),p.y+radius*math.sin(angle)
            if separate(x,y) and h.call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,p.z,flags==13,out,flags)==true then
                local a,b,c=buffer.readf32(out,0),buffer.readf32(out,4),buffer.readf32(out,8)
                if (a-x)^2+(b-y)^2<8^2 and math.abs(c-p.z)<4 and separate(a,b)
                    and h.call("PATH::IS_POINT_ON_ROAD","v3->b",a,b,c)~=true then
                    return {x=a,y=b,z=c,name=p.name}
                end
            end
        end
    end
    -- Prefer level ground on the approach side if the pedestrian query has no answer.
    local gz,normal=buffer.create(4),buffer.create(16)
    for _,i in {0,1,-1,2,-2,3,-3,4} do
        local angle=start+i*math.pi/4
        local x,y=p.x+radius*math.cos(angle),p.y+radius*math.sin(angle)
        if separate(x,y) and h.call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",
            x,y,p.z+3,gz,normal)==true then
            local z=buffer.readf32(gz,0)
            if buffer.readf32(normal,8)>.82 and math.abs(z-p.z)<4
                and h.call("PATH::IS_POINT_ON_ROAD","v3->b",x,y,z)~=true then
                return {x=x,y=y,z=z,name=p.name,mode="suelo"}
            end
        end
    end
    if not shared then return {x=p.x,y=p.y,z=p.z,name=p.name,mode="entrada"} end
    -- The projected point guides the GPS only. Accept on foot anywhere in the
    -- exterior collection zone, outside every registered Fish Basket radius.
    local x,y=p.x+radius*math.cos(start),p.y+radius*math.sin(start)
    return {x=x,y=y,z=p.z,name=p.name,mode="exterior"}
end
-- Where a customer can stand: on the ground itself, clear of fences and bushes, and with nothing between them and the
-- street. Asked of the game's collision, one place at a time, so it takes about a second.
local MAP,SOLID,LEAVES=1,1+2+16,256
local STEPS={1.2,2.5,4,6,9,13,18,24}
local function settle(h,p,door,stop,ped)
    local hit,at,normal,entity=buffer.create(16),buffer.create(16),buffer.create(16),buffer.create(16)
    local function probe(x,y,z,x2,y2,z2,what)
        local id=h.call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",x,y,z,x2,y2,z2,what,ped,4)
        if type(id)~="number" or id==0 then return nil end
        buffer.writei32(hit,0,0)
        local state=h.call("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->i32",id,hit,at,normal,entity,false)
        if state~=2 then return nil end
        return buffer.readi32(hit,0)~=0,buffer.readf32(at,8),buffer.readf32(normal,8)
    end
    -- The floor under a place somebody fits in, or nil and why not.
    local function stand(x,y,z)
        local found,floor,up=probe(x,y,z+1.2,x,y,z-2.5,SOLID)
        if not found then return nil,"sin suelo" end
        if up<.8 then return nil,"inclinado" end
        local ground,low=probe(x,y,floor+.4,x,y,floor-2.5,MAP)
        if not ground or floor-low>.2 then return nil,"sobre un objeto" end
        -- The top of a wall or a fence has nothing round it.
        for i=0,5 do
            local a=i*math.pi/3
            local px,py=x+.4*math.cos(a),y+.4*math.sin(a)
            local under,level=probe(px,py,floor+.9,px,py,floor-.7,SOLID)
            if not under or math.abs(level-floor)>.3 then return nil,"borde" end
        end
        for _,rise in {.45,1.1,1.6} do
            for _,k in if rise<1.5 then {0,-.25,.25} else {0} do
                if probe(x-.45,y+k,floor+rise,x+.45,y+k,floor+rise,SOLID) or probe(x+k,y-.45,floor+rise,x+k,y+.45,floor+rise,SOLID) then
                    return nil,"dentro de algo"
                end
            end
        end
        return floor
    end
    local function cost(x,y,floor)
        local n=math.sqrt((x-door.x)^2+(y-door.y)^2)*.25
        if math.abs(floor-door.z)>2.5 then n+=6 end
        if h.call("PATH::IS_POINT_ON_ROAD","v3->b",x,y,floor)==true then n+=12 end
        for _,rise in {.5,1.1} do
            -- Parked cars don't count: one of them is the player's.
            if probe(x,y,floor+rise,stop.x,stop.y,stop.z+rise,MAP+16) then n+=8;break end
        end
        if probe(x-.5,y,floor+1,x+.5,y,floor+1,LEAVES) or probe(x,y-.5,floor+1,x,y+.5,floor+1,LEAVES) then n+=3 end
        return n
    end
    local list={{x=p.x,y=p.y,z=p.z},{x=door.x,y=door.y,z=door.z}}
    local dx,dy=stop.x-door.x,stop.y-door.y
    local far=math.sqrt(dx*dx+dy*dy)
    if far>.5 then
        dx,dy=dx/far,dy/far
        local function add(step,side)
            local k=math.min(step/far,1)
            table.insert(list,{x=door.x+dx*step-dy*side,y=door.y+dy*step+dx*side,z=door.z+(stop.z-door.z)*k})
        end
        for i,step in STEPS do
            if step>=far then break end
            add(step,0)
            if i%2==0 then add(step,2.5);add(step,-2.5) end
        end
        if far>4 then for _,back in {4,2.5} do add(far-back,0);add(far-back,3);add(far-back,-3) end end
    end
    -- And all round the door, for a stop too near to say which way the street is.
    for _,ring in {2.5,5,8} do
        for i=0,7 do
            local a=i*math.pi/4
            table.insert(list,{x=door.x+ring*math.cos(a),y=door.y+ring*math.sin(a),z=door.z})
        end
    end
    local out=buffer.create(16)
    for i=1,#list,3 do
        local c=list[i]
        if h.call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",c.x,c.y,c.z,false,out,12)==true then
            local x,y,z=buffer.readf32(out,0),buffer.readf32(out,4),buffer.readf32(out,8)
            if (x-door.x)^2+(y-door.y)^2<25^2 and math.abs(z-door.z)<4 then table.insert(list,{x=x,y=y,z=z}) end
        end
    end
    local i,best,low,why=0,nil,math.huge,{}
    -- "wait" while the ground is not loaded, "busy" until every place has been tried, then "done" and the best one.
    return function()
        if i==0 then
            local ground=probe(door.x,door.y,door.z+3,door.x,door.y,door.z-6,MAP)
            if not ground then return "wait" end
        end
        i+=1
        local c=list[i]
        if not c then
            local text={}
            for name,n in why do table.insert(text,name.." "..n) end
            return "done",best,#list,table.concat(text,", ")
        end
        local floor,reason=stand(c.x,c.y,c.z)
        if floor then
            local n=cost(c.x,c.y,floor)
            if n<low then best,low={x=c.x,y=c.y,z=floor,cost=n},n end
        else why[reason]=(why[reason] or 0)+1 end
        return "busy"
    end
end
-- The floor under somebody, themselves left out.
local function under(h,ped,x,y,z)
    local b={}
    for i=1,4 do b[i]=buffer.create(16) end
    local id=h.call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",x,y,z+.2,x,y,z-4,SOLID,ped,4)
    if type(id)~="number" or id==0 then return nil end
    if h.call("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->i32",id,b[1],b[2],b[3],b[4],false)~=2 or buffer.readi32(b[1],0)==0 then return nil end
    return buffer.readf32(b[2],8)
end
return {resolve=resolve,separate=separate,settle=settle,under=under}
