-- Pickup from Fish Basket (MIT); destination from VISE v1.1.0 world_poi_catalog.hpp.
local M={}
local legacyPick={x=-2826.9,y=741.3,z=3.7,name="Flea Market BBQ"}
local legacyDrop={x=-3560,y=834.5,z=7.1,name="Xero Food Mart"}
local KEY="OberEatsDelivery01"

function M.start(h)
    local words_=require("OberEats_Text")
    local tr=words_.tr
    local ui=require("game_ui")
    local phoneUI=require("phone_app")
    local surface=require("OberEats_Phone")
    local dispatch=require("OberEats_Dispatch")
    local station,base,nextTry,missing,debounce=nil,nil,0,0,0
    local routes=require("OberEats_Routes")
    local places=require("OberEats_Places").new(h.call,h.log,routes,dispatch.separate)
    local screen=require("OberEats_Screen")
    local PICK,DROP,meal,fare,key=legacyPick,legacyDrop,"Costillas a la parrilla",14,"legacy"
    local pharmacy,errand=false,nil
    local market=require("OberEats_Demand")
    local demand=market.new(h.call,h.log)
    local offers,declined,index,origin={}, {},1,nil
    -- seeking: the player asked for orders. fresh: one came in and waits for an answer.
    local seeking,fresh,findAt,expireAt=false,false,0,0
    local onMission=false
    local rows
    local function mission()return h.mission~=nil and h.mission() end
    -- The phone's keys differ between ports: Enter and Backspace, or Space and R. Both work; the ones used are the ones shown.
    local okKeys,appKeys=pcall(vise.storage.get,"oe49_keys")
    if not okKeys then appKeys=nil end
    local function learn(kind)
        if appKeys==kind then return end
        appKeys=kind
        pcall(vise.storage.set,"oe49_keys",kind)
    end
    -- Button names for the device in use.
    local function keys()
        local space=appKeys=="space"
        if not (h.usingPad and h.usingPad()) then return {take="F",parcel="K",pad=false,ok=if space then tr"Espacio" else "Enter",back=if space then "R" else tr"Retroceso"} end
        local family=vise.input.pad_type()
        if family=="dualsense" or family=="dualshock" then return {take=tr"Triángulo",parcel=tr"R1 + Cuadrado",pad=true,ok=tr"Cruz",back=tr"Círculo"} end
        if family=="nintendo" then return {take="X",parcel="R + Y",pad=true,ok="B",back="A"} end
        return {take="Y",parcel="RB + X",pad=true,ok="A",back="B"}
    end
    local function distance(a,b)
        return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
    end
    -- Offers answered on screen, without the phone.
    local asks=require("OberEats_Prompt").new(h.call)
    local nextAt,shown,misses,askAt,running,frameAt,card=nil,0,0,0,false,0,nil
    local refused=0
    local function selectRoute(id,price)
        local route=routes[id]
        pharmacy=route~=nil and route.pharmacy==true
        errand=if route then route.errand or (if pharmacy then "pharmacy" else nil) else nil
        if route then PICK,DROP,meal=route.pick,route.drop,route.meal
        else PICK,DROP,meal=legacyPick,legacyDrop,"Costillas a la parrilla" end
        key,fare=id,price
    end
    local order,age,paid,tip="idle",0,0,0
    local ledger={count=0,total=0,tips=0,recent={}}
    local parcel="packed"
    local transferText,transferLatch=nil,false
    local walkTarget,walking,walkUntil=nil,false,0
    local function loose()return order=="cargo" and parcel~="packed" end
    local function parcelAction()
        if order~="cargo" then return nil end
        return if loose() then tr"Guardar pedido" else tr"Sacar pedido"
    end
    local function mayDeliver()return parcel=="last" or (parcel=="packed" and h.carrying()) end
    local function owned()return not h.owns or h.owns() end
    local page,offset="home",0
    local damage=0
    -- One table: a function has room for 200 locals and this one is near it.
    -- Food spoiled beyond RUINED is lost, little by little or at once. PATIENCE: how long a customer waits after the time.
    local duty={crash=require("OberEats_Crash").new(),label=require("OberEats_Fines").LABEL,tier=require("OberEats_Fines").tier,SLIGHT=require("OberEats_Fines").SLIGHT,fines=require("OberEats_Fines").new(h),
        RUINED=require("OberEats_Fines").LIMIT,PATIENCE=300,age=0,limit=600,acceptedAt=nil,lateAt=nil,loseAt=0,fined=0}
    local goodbye,reply,speaker=0,"",""
    local manners=require("OberEats_Voice")
    local voice=manners.new(h.call,h.log,h.coords)
    local line=require("OberEats_Line").new(h)
    local playerAt,kind,quietAt
    local greeted,replyAt,spoken,spokenUntil,grateful=false,nil,nil,0,true
    -- What the player says back once the customer is done, and until when it makes sense.
    -- Something for the player to say as soon as nobody else speaks.
    local retort,retortUntil=nil,0
    local own,later
    local function allowance()
        -- From the pickup: time to stow the order and to find the door, and the way at a normal pace.
        return 120+math.ceil(distance(PICK,DROP)*.16/15)*15
    end
    local function deduction()
        local late=math.clamp((age-allowance())/300,0,1)
        return math.min(math.floor(fare*.7),math.floor(fare*(late*.30+damage*.005)+.5))
    end
    local function record()
        ledger.count+=1
        ledger.total+=paid
        ledger.tips+=tip
        table.insert(ledger.recent,1,{id=key,amount=paid,extra=tip,elapsed=math.floor(age),loss=fare+tip-paid})
        if #ledger.recent>12 then table.remove(ledger.recent) end
    end
    local function storeLedger()
        local line=string.format("%d,%d,%d",ledger.count,ledger.total,ledger.tips)
        for _,r in ledger.recent do
            line..=string.format(";%s,%d,%d,%d,%d",r.id,r.amount,r.extra,r.elapsed,r.loss or 0)
        end
        return line
    end
    local function loadLedger(line)
        local n,t,e=line:match("^(%d+),(%d+),(%d+)")
        if not n then return false end
        ledger.count,ledger.total,ledger.tips=tonumber(n),tonumber(t),tonumber(e)
        for id,amount,extra,elapsed,loss in line:gmatch(";([%w_%-]+),(%d+),(%d+),(%d+),?(%d*)") do
            if #ledger.recent>=12 then break end
            table.insert(ledger.recent,{id=id,amount=tonumber(amount),extra=tonumber(extra),elapsed=tonumber(elapsed),loss=tonumber(loss) or 0})
        end
        return true
    end
    local gen,prompt,marker,marked,appId,player
    local contact,contactPoint,contactRequest,contactAt
    local seconds,check,tileAt,lastSave,guard=0,0,0,0,0
    -- A private house goes by its street, as the game names it, and its area.
    local streets={}
    local first,second,words=buffer.create(16),buffer.create(16),buffer.create(256)
    local function address(p)
        if not p.zone and not (p.home and p.area) then return tr(p.name) end
        local zone=if p.area then places.zone(p) else p.zone
        local id=p.x.."/"..p.y
        local known=streets[id]
        if not known or (not known.name and seconds>=known.at) then
            local fresh={at=seconds+10}
            buffer.fill(first,0,0);buffer.fill(second,0,0)
            h.call("PATH::GET_STREET_NAME_AT_COORD","v3,buf,buf->",p.x,p.y,p.z,first,second)
            local label=buffer.readu32(first,0)
            local n=if label~=0 then h.call("VISE::_GET_TEXT_LABEL","u32,buf,i32->i32",label,words,256) else 0
            if type(n)=="number" and n>0 and n<=64 then fresh.name=buffer.readstring(words,0,n) end
            if not known or fresh.name then h.log("Dirección de la casa en "..zone..": "..(fresh.name or string.format("sin calle (datos %08X %08X, texto %s)",label,buffer.readu32(second,0),tostring(n)))) end
            streets[id],known=fresh,fresh
        end
        return if known.name then known.name..", "..zone else tr"Casa en "..zone
    end
    local app=phoneUI.create_app({id="ober_eats_delivery",title="Ober Eats",subtitle="",
        theme={bg={.04,.045,.05,1},header_bg={.04,.045,.05,1},accent={.20,.81,.24,1}}})
    local function original()
        if order=="pickup" then return PICK end
        if order=="cargo" and parcel~="first" then return DROP end
    end
    local function target()
        local p=original()
        if p and base==p and station then return station end
        return p
    end
    local function clearPrompt()
        if prompt then pcall(prompt.remove,prompt);prompt=nil end
    end
    local function valid(entity)
        return type(entity)=="string" and vise.native.handle_valid(entity)
            and h.call("ENTITY::DOES_ENTITY_EXIST","h->b",entity)==true
    end
    local handedOff=false
    local function clearContact()
        voice.leave()
        playerAt,quietAt=nil,nil
        if walking and contact then pcall(function() require("OberEats_OD_walk").forget(contact) end) end
        walking,walkTarget=false,nil
        contactPoint=nil
        greeted=false
        if valid(contact) then
            if handedOff then voice.free(contact) end
            h.call(if handedOff then "ENTITY::SET_PED_AS_NO_LONGER_NEEDED" else "PED::DELETE_PED","buf->",buffer.fromstring(contact))
        end
        handedOff=false
        contact=nil
        if contactRequest then h.call("VISE::_CREATE_RELEASE","u32->",contactRequest);contactRequest=nil end
    end
    local waitingSince
    local sameCustomer,customerModel
    -- The place of the station is checked against the world before anybody appears there.
    local settling
    local function settleSpot(ped,c)
        if order~="cargo" or not station or station.settled or station.mode=="exterior" or not c then settling=nil;return end
        local away=distance(c,station)
        if away>60 then return end
        if not settling or settling.station~=station then
            settling={station=station,at=0,job=dispatch.settle(h,station,base or station,DROP.stop or {x=c.x,y=c.y,z=c.z-.9},ped)}
        end
        if seconds<settling.at then return end
        local state,spot,tried,why=settling.job()
        if state=="busy" then return end
        if state=="wait" and away>22 then settling.at=seconds+.5;return end
        station.settled=true
        if not spot then
            h.log("Cliente en el punto sin comprobar: "..(if state=="wait" then "el suelo no ha cargado" else "ningún sitio libre de "..tostring(tried).." ("..tostring(why)..")"))
            return
        end
        local moved=distance(station,spot)
        station.x,station.y,station.z,station.floor=spot.x,spot.y,spot.z,spot.z
        h.log(string.format("Sitio del cliente: %.1f, %.1f, %.1f · a %.1f m del punto · coste %.1f · %d sitios (descartes: %s)",
            spot.x,spot.y,spot.z,moved,spot.cost,tried,why))
        return moved
    end
    local function contactNearby(ped)
        if valid(contact) then
            local customer=h.coords(contact)
            local here=h.coords(ped)
            if customer and here and distance(customer,here)<=7 and math.abs(customer.z-here.z)<=3 then return true end
        end
        return false
    end
    local function receivingReady(ped,p)
        return contactNearby(ped) or p.mode=="exterior"
            or (waitingSince~=nil and seconds-waitingSince>=10)
    end
    -- Somewhere to stand by the door, tried from the door outwards.
    local function doorSpot(door,from)
        local far=distance(door,from)
        for _,step in {0,1.5,3,4.5} do
            if step>0 and step>=far then break end
            local k=if far>0 then step/far else 0
            local out=buffer.create(16)
            local found=h.call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",door.x+(from.x-door.x)*k,door.y+(from.y-door.y)*k,door.z,true,out,12)
            local p={x=buffer.readf32(out,0),y=buffer.readf32(out,4),z=buffer.readf32(out,8)}
            if found==true and distance(p,door)<=6 and math.abs(p.z-door.z)<=2 then return p,"" end
        end
        return nil,"nada cerca"
    end
    local function updateContact(p)
        if seconds<goodbye or (handedOff and (replyAt or voice.busy())) then return end
        if handedOff and valid(contact) and seconds<goodbye+4 and voice.speaking(contact) then return end
        if handedOff and walkTarget and valid(contact) then
            local ok,progress=pcall(function()
                local walk=require("OberEats_OD_walk")
                if not walking then
                    local origin=h.coords(contact)
                    if not origin then return false end
                    local to,why=doorSpot(walkTarget,origin)
                    if not to then
                        -- No walkable spot by the door: head for the door itself.
                        h.log("Sin punto peatonal en la puerta ("..tostring(why).."), el cliente va directo")
                        to={x=walkTarget.x,y=walkTarget.y,z=walkTarget.z}
                    end
                    local far=distance(origin,to)
                    if far<1 or far>22 or math.abs(origin.z-to.z)>4 then
                        h.log(string.format("El cliente se queda en su sitio: puerta a %.1f m, altura %.1f m",far,to.z-origin.z))
                        return false
                    end
                    walking=walk.start(contact,to,.9,false,2,1)
                    walkUntil=seconds+13
                    h.log(if walking then "Cliente caminando hacia la vivienda" else "El cliente no pudo iniciar la marcha hacia la vivienda")
                    return walking
                end
                local status=walk.tick(contact,.25)
                if status=="walking" and seconds<walkUntil then return true end
                walk.forget(contact)
                h.log("Fin del trayecto del cliente: "..(if status=="walking" then "límite de tiempo" else status))
                return false
            end)
            if not ok then h.log("Error en la marcha del cliente: "..tostring(progress)) end
            if ok and progress then return end
        end
        if handedOff then clearContact() end
        local where=p and player and h.coords(player)
        -- Appears at 42 m and stays until 90: at a single limit, driving past made another person of them.
        local reach=if (valid(contact) or contactRequest) and contactPoint==p then 90 else 42
        if not where or (where.x-p.x)^2+(where.y-p.y)^2>reach^2 then
            clearContact()
            return
        end
        if contactPoint~=p then clearContact();contactPoint=p;contactAt=seconds end
        if contactRequest then
            local status,ped=h.call("VISE::_CREATE_RESULT","u32->i32,h",contactRequest)
            if status==2 and valid(ped) then
                contact=ped
                h.log("Encargado o cliente creado en "..p.name)
                h.call("ENTITY::SET_ENTITY_VISIBLE","h,b->",ped,true)
                h.call("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",ped,255,false)
                h.call("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY","h,b->b",ped,false)
                -- The game may still have put them on something next to the spot.
                local body=h.coords(ped)
                local under=if body and p.floor then dispatch.under(h,ped,body.x,body.y,body.z) else nil
                if under and (math.abs(under-p.floor)>.3 or distance(body,p)>1) then
                    h.log(string.format("Cliente fuera de su sitio (%.1f m, altura %+.1f): recolocado",distance(body,p),under-p.floor))
                    h.call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET","h,v3,b,b,b,f32->",ped,p.x,p.y,p.floor+(body.z-under),false,false,false,0)
                end
                h.call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",ped,true,true)
                h.call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",ped,true)
                greeted=false
                voice.calm(ped,player)
                voice.assign(ped,sameCustomer==key)
                local today=demand.now(seconds)
                voice.avoid(market.unfit(today.period,errand))
                voice.occasion(market.occasion(today,errand))
                sameCustomer=key
            end
            if status~=1 or seconds>contactAt+8 then
                h.call("VISE::_CREATE_RELEASE","u32->",contactRequest)
                contactRequest=nil
                contactAt=seconds+5
            end
        elseif valid(contact) then
            local at=h.coords(contact)
            if not greeted and not voice.busy() and at and distance(at,where)<=5.5 and math.abs(at.z-where.z)<=3 and h.onFoot() and not onMission then
                greeted=true
                if not voice.customer(contact,"hello") then
                    voice.say(contact,manners.GREET,player,"cliente")
                end
            end
        elseif seconds>=contactAt and p.settled then
            contactAt=seconds
            -- The customer of an order is the same person if the player leaves and comes back.
            local model=if sameCustomer==key then customerModel else nil
            if not model then
                sameCustomer=nil
                model=vise.mm3_64("a_m_y_beach_01")
                local ok,source=pcall(function()return require("OberEats_OD_peds").passer_by(p.x,p.y,p.z,110)end)
                if ok and valid(source) then model=h.call("ENTITY::GET_ENTITY_MODEL","h->u64",source) or model end
                customerModel=model
            end
            local id=h.call("VISE::_CREATE_PED_TRACKED","u64,v3,f32->u32",
                model,p.x,p.y,p.z,math.atan2(p.x-where.x,where.y-p.y))
            if type(id)=="number" and id>0 then contactRequest=id else contactAt=seconds+5 end
        end
    end
    local function map()
        local at=target()
        if at==marked then return end
        if marker then pcall(ui.remove_blip,marker) end
        marker,marked=nil,at
        if at then
            local opts={coords=at,text="Ober Eats · "..(if order=="cargo" then address(DROP) else at.name)}
            marker=if h.greenBlip then h.greenBlip(opts,order) else ui.blip(opts)
            if not marker then marked=nil end
        end
    end
    -- The route in our own green. Slot 1 is the missions' slot: the player's waypoint in slot 0 stays theirs, and a
    -- route started there by the game itself would always be blue.
    local ROUTE_SLOT=1
    local routeTo,routeAt,routeWaits=nil,0,false
    local function stopRoute()
        if routeTo then h.call("PATH::_STOP_ROUTE_IN_GPS_SLOT","i32->",ROUTE_SLOT) end
        routeTo=nil
    end
    local function dropWaypoint(at)
        local dest=ui.map.destination
        local current=dest.get()
        if current and distance(current,at)<8 then dest.clear() end
    end
    local function gps()
        local at=target()
        if not at then return end
        map()
        if onMission then routeWaits=true;return end
        stopRoute()
        local status=h.call("VISE::_START_GPS_ROUTE","i32,u32,u32,v3,h->i32",ROUTE_SLOT,vise.joaat("COLOR_GREEN"),0,at.x,at.y,at.z,string.rep("\0",16))
        if status==1 then
            routeTo,routeAt,routeWaits=at,seconds,false
            dropWaypoint(at)
            h.log("Ruta verde al destino")
            return
        end
        h.log("Ruta verde no disponible, se usa la del juego")
        local destination=ui.map.destination
        if not (marker and destination.set_blip and destination.set_blip(marker)) then destination.set_coords(at) end
    end
    local function clearGps(at)
        stopRoute()
        routeWaits=false
        dropWaypoint(at)
    end
    -- A mission takes the slot over: its route is left alone and ours comes back afterwards.
    local function watchRoute(ped)
        if onMission then
            if routeTo then routeTo,routeWaits=nil,true end
            return
        end
        if routeWaits and ped then
            routeWaits=false
            if target() then gps() end
            return
        end
        if not routeTo or not ped or seconds<routeAt+8 then return end
        routeAt=seconds
        local here=h.coords(ped)
        if here and distance(here,routeTo)>60 and h.call("PATH::_HAS_ROUTE_IN_GPS_SLOT","i32->b",ROUTE_SLOT)==false
            and h.call("PATH::_IS_PENDING_ROUTE_IN_GPS_SLOT","i32->b",ROUTE_SLOT)~=true then gps() end
    end
    local function save()
        if not gen then return false end
        local data="5|"..parcel.."|"..string.format("4|%d|%s|%.2f|%d|%d|0|%s|%d|%s",damage,order,age,paid,tip,key,fare,storeLedger())
        local ok,result=pcall(vise.gameui.save_set,KEY,gen,data)
        if ok and result==true then lastSave=seconds;return true end
        h.log("No se pudo guardar el pedido")
        return false
    end
    local hunt,missingBag,missingSince,bagWarned=nil,nil,nil,false
    local told=2
    local goals
    local won,wonAt=nil,0
    local function restore()
        local ok,id,data=pcall(vise.gameui.save_get,KEY)
        if not ok or type(id)~="number" or id==gen then return end
        clearPrompt()
        clearContact()
        app.visible=false
        offers,declined,index={}, {},1
        base,station,nextTry=nil,nil,0
        gen=id
        stopRoute()
        -- An order under way gets its route back.
        routeWaits=true
        asks.forget()
        nextAt,shown,misses,askAt,card=nil,0,0,0,nil
        selectRoute("legacy",14)
        order,age,paid,tip="idle",0,0,0
        debounce,page,offset=0,"home",0
        seeking,fresh=false,false
        damage,goodbye=0,0
        duty.crash.reset()
        duty.age,duty.limit,duty.acceptedAt,duty.lateAt,duty.loseAt,duty.fined,duty.notice=0,600,nil,nil,0,0,nil
        duty.fines.load(id)
        hunt,missingBag,missingSince,bagWarned,sameCustomer=nil,nil,nil,false,nil
        told=2
        demand.reset()
        goals.load(id)
        won=nil
        replyAt,spoken,spokenUntil=nil,nil,0
        ledger={count=0,total=0,tips=0,recent={}}
        parcel,transferText="packed",nil
        if type(data)=="string" then
            local mode,saved=data:match("^5|(%a+)|(4|.+)$")
            if saved then
                -- The paper bag is for the pickup and the handover. A story loaded in between finds the order stowed.
                if mode=="first" or mode=="last" then h.log("Pedido en mano al guardar: queda en la mochila") end
                data=saved
            end
            local wear,payload=data:match("^4|(%d+)|(.+)$")
            if wear then damage=math.clamp(tonumber(wear),0,100);data="3|"..payload end
            local header,details=data:match("^3|([^|]+|[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|[^|]+)|(.+)$")
            if header and loadLedger(details) then data="2|"..header end
            local state,elapsed,total,extra,car=data:match("^1|(%a+)|([%d.]+)|(%d+)|(%d+)|([01])$")
            if not state then
                local route,price
                state,elapsed,total,extra,car,route,price=data:match("^2|(%a+)|([%d.]+)|(%d+)|(%d+)|([01])|([%w_%-]+)|(%d+)$")
                if route and (routes[route] or route=="legacy") then selectRoute(route,tonumber(price))
                elseif route then
                    -- The catalogue no longer has this route. Nothing was paid: free the player.
                    h.log("Ruta retirada del catálogo: "..route.." ("..tostring(state)..")")
                    if state~="sealed" then
                        state="idle"
                        h.notify(tr"Tu pedido guardado ya no está disponible")
                    end
                elseif data~="" then state="sealed" end
            end
            if state=="idle" then parcel,damage="packed",0
            elseif state=="pickup" or state=="cargo" or state=="sealed" or state=="done" then
                order,age,paid,tip=state,tonumber(elapsed) or 0,tonumber(total) or 0,tonumber(extra) or 0
                if not header and state=="done" then record() end
                if car=="1" and state=="cargo" then h.log("Pedido recuperado sin penalización de transporte") end
            end
        end
        lastSave=seconds
        h.log("Pedido restaurado: "..order)
    end
    -- Still hot for the first half of the time, as long as the tip is whole.
    local function heat() return math.clamp(math.floor(100-60*age/allowance()+.5),0,100) end
    -- Up to half the fare: whole in the first half of the time, none when late, less for a damaged order.
    local function tipFor()
        local quick=math.clamp((1-age/allowance())/.5,0,1)
        return math.floor(fare*.5*quick*(1-damage/100)*(.8+.2*math.random())+.5)
    end
    local function contents()
        if order~="cargo" or loose() then return tr"Mochila vacía · Sin pedido guardado" end
        if errand then return string.format(tr"%s · Envase %d%% · %s",tr(meal),100-damage,address(DROP)) end
        return string.format(tr"%s · Calor %d%% · Estado %d%% · %s",tr(meal),heat(),100-damage,address(DROP))
    end
    local function credit(amount)
        for _,account in {0x545AA73A,0x96F2DE61} do
            local ok,balance=pcall(vise.native.call,"VISE::_ADD_CASH","u32,i64->i64",account,amount)
            if not ok or type(balance)~="number" then return "unknown" end
            if balance>=0 then return "paid",if account==0x545AA73A then "Banco" else "Efectivo" end
        end
        return "refused"
    end
    local function chime()
        local ok,played=pcall(vise.native.call,"VISE::_PHONE_PLAY_SOUND","u32->b",0x175D347A)
        if ok and played then return true end
        if vise.audio then
            local okFallback,result=pcall(vise.audio.play,"media/oe_paid.wav")
            h.log("Sonido de respaldo: "..tostring(okFallback and result))
        end
        return false
    end
    goals=require("OberEats_Goals").new(h,credit)
    -- What the day's goals make of the delivery just paid.
    local function countGoals()
        local today=demand.now(seconds)
        goals.watch(today)
        local list=goals.delivered({hour=today.hour or 12,rush=today.known and today.level==3,errand=errand~=nil and errand~="cold",
            damage=damage,quick=age<=allowance()/2,tip=tip,paid=paid})
        if #list==0 then return end
        for _,g in list do ledger.total+=g.bonus end
        won,wonAt=list,seconds+4
        save()
    end
    local function tellGoals()
        if not won or seconds<wonAt then return end
        local g=table.remove(won,1)
        line.alert(line.green(tr"Meta cumplida · "..g.title).." · +$"..g.bonus,6)
        chime()
        wonAt=seconds+6.5
        if #won==0 then won=nil end
    end
    local function announce(text)
        local ok,id,err=pcall(vise.gameui.hud,11,"Ober Eats",text,0,6)
        if ok and id then return true end
        h.log("Aviso nativo no disponible: "..tostring(if ok then err else id))
        h.notify(text)
        return false
    end
    local TITLE={food="Pedido nuevo",pharmacy="Pedido de farmacia",market="Pedido del súper",cold="Pedido nuevo"}
    local lately={}
    -- The local and the customer both lie within this many metres of the player. The next one is tried only where the
    -- one before has no order: nearly every inhabited place is served by the first, and all of them by the fourth.
    local RINGS={1200,2000,3000,4500,6500}
    -- Lists the locals nearby. Their destinations are drawn one per tick, well within VISE's budget.
    local function search(step)
        local reach=RINGS[step]
        origin=player and h.coords(player)
        offers,index={},1
        if not origin then hunt={turns={},at=0,step=#RINGS} return end
        local today=demand.now(seconds)
        local food,few,shops={}, {}, {}
        for _,known in places.picks do
            local approach=distance(origin,known.pick)
            if approach<=reach and (declined[known.pick.x.."/"..known.pick.y] or 0)<=seconds then
                local n={known=known,near=approach}
                if known.store or known.pharmacy then table.insert(shops,n)
                else
                    n.weight=market.appetite(known,today.period)/(1+approach/700)
                    table.insert(if market.appetite(known,today.period)>=.5 then food else few,n)
                end
            end
        end
        -- What is not usual at this hour only when there is nothing else nearby.
        if #food==0 then food=few end
        local turns={}
        -- An errand now and then, mostly in the slack hours.
        if #shops>0 and (#food==0 or math.random()<({.5,.12,.04})[today.level]) then
            table.sort(shops,function(a,b)return a.near<b.near end)
            table.insert(turns,shops[math.random(math.min(3,#shops))])
        end
        local room=({2,4,6})[today.level]
        while #turns<room and #food>0 do
            local sum=0
            for _,n in food do sum+=n.weight end
            local at,i=math.random()*sum,0
            repeat i+=1;at-=food[i].weight until at<=0 or i==#food
            table.insert(turns,table.remove(food,i))
        end
        -- The last destinations, in this session or the saved ones, come up again only if there is no other.
        local taken={}
        for _,spot in lately do taken[spot]=true end
        for _,past in ledger.recent do
            local spot=past.id:match("^h_%-?%d+_%-?%d+_(%-?%d+_%-?%d+)")
            if spot then taken[spot]=true end
        end
        local function used(spot)return taken[spot]==true end
        local function add(n)
            local id,route=places.route(n.known,used,market.pick(n.known,today.period),origin,reach)
            if not id then return end
            if route.drop.spot then taken[route.drop.spot]=true end
            local trip=distance(route.pick,route.drop)
            -- Like a fare of Ober Driver: a base and the way, longer by road than as the crow flies.
            local price=12+trip*.019+n.near*.003+(if route.errand and route.errand~="cold" then market.ERRAND else 0)
            if today.level==3 then price*=market.SURGE end
            offers[#offers+1]={id=id,reach=reach,near=n.near,total=n.near+trip,price=math.floor(price+.5),errand=route.errand,rush=today.why}
        end
        hunt={turns=turns,at=0,add=add,step=step}
    end
    -- Orders need the bag: on the back, in the hand, or in the trunk of a car close by.
    local NO_BAG={off="Pedidos en pausa · Activa la mochila en el menú de VISE",
        ground="Pedidos en pausa · Recoge tu mochila",far="Pedidos en pausa · Tu mochila está en otro carro"}
    local function bagGone()
        if not h.bag then return nil end
        return h.bag()
    end
    local function watchBag(ped)
        if not ped or not gen or not owned() then return end
        local why,away=bagGone()
        local before=missingBag
        if not why then missingBag,missingSince,bagWarned=nil,nil,false
        else
            -- A moment of grace: the car may still be appearing, or the bag changing hands.
            missingSince=missingSince or seconds
            if seconds-missingSince>=4 then missingBag=why end
        end
        if missingBag and not bagWarned and not onMission then
            if order=="idle" and (seeking or fresh) then
                bagWarned=true
                h.log("Búsqueda en pausa: mochila "..missingBag)
                h.notify(tr(NO_BAG[missingBag]))
            elseif (order=="pickup" or order=="cargo") and away>40 then
                bagWarned=true
                h.log("Pedido en curso sin la mochila: "..missingBag)
            end
        end
        if before~=missingBag and app.visible and page=="home" then guard=seconds+.2;rows() end
    end
    local function seek(delay)
        seeking,fresh,offers,index=true,false,{},1
        hunt=nil
        -- Orders come sooner or later with the demand.
        findAt=seconds+delay*({2.2,1,.7})[demand.now(seconds).level]
    end
    local function stopSeeking()
        seeking,fresh,offers,index=false,false,{},1
        hunt=nil
    end
    local closeOrder,phoneOpen
    -- After a delivery the receipt closes by itself and the search goes on.
    local function nextOrder()
        if not nextAt then return end
        if order~="done" then nextAt=nil;return end
        if seconds<nextAt or onMission or app.visible or phoneOpen() then return end
        -- Let the customer reach the door first.
        if valid(contact) and seconds<nextAt+14 then return end
        if closeOrder() then
            nextAt=nil
            h.log("Buscando el siguiente pedido")
            seek(math.random(2,5))
        else nextAt=seconds+15 end
    end
    -- One step of the search. Works with the phone put away.
    local function lookForOrders()
        if order~="idle" or not gen or not owned() then
            seeking,fresh=false,false
            return
        end
        if onMission or missingBag then
            if hunt then hunt,offers=nil,{} end
            -- Time does not run against an offer during a mission, nor without the bag.
            findAt,expireAt=math.max(findAt,seconds+3),math.max(expireAt,seconds+30)
            return
        end
        if fresh then
            if app.visible then expireAt=math.max(expireAt,seconds+25);shown,misses=0,0 end
            if seconds<expireAt then return end
            local o=offers[index]
            if o then local p=routes[o.id].pick;declined[p.x.."/"..p.y]=seconds+60 end
            h.log("La oferta venció sin respuesta")
            seek(math.random(6,12))
            if app.visible then page="home";rows() end
            return
        end
        if not seeking then return end
        local today=demand.now(seconds)
        if today.level~=told then
            told=today.level
            if told==3 then h.notify(tr"Pedidos · "..tr(today.why)..tr": pagan 25 % más")
            elseif told==1 then h.notify(tr"Pedidos · Demanda baja, puede tardar un poco") end
            h.log("Demanda para la búsqueda: "..market.LABEL[told])
        end
        if seconds<findAt then return end
        if not hunt then search(1);return end
        hunt.at+=1
        if hunt.turns[hunt.at] then
            hunt.add(hunt.turns[hunt.at])
            return
        end
        local step=hunt.step
        hunt=nil
        if #offers==0 then
            if step<#RINGS then search(step+1) else findAt=seconds+8 end
            return
        end
        h.log(string.format("Perímetro del pedido: %d m",RINGS[step]))
        -- Not always the same kind of place first, but an errand is the news.
        if not offers[1].errand then
            local first=math.random(#offers)
            offers[1],offers[first]=offers[first],offers[1]
        end
        index,fresh,expireAt=1,true,seconds+90
        shown,askAt=0,seconds+.4
        local o=offers[1]
        local pick=routes[o.id].pick
        -- With the app on screen the order shows there, and the notice would lie over the phone.
        if not app.visible then
            announce(string.format(tr"%s · %s · $%d · a %d m",tr(TITLE[o.errand or "food"]),pick.name,o.price,math.floor(o.near+.5)))
        end
        chime()
        h.log(TITLE[o.errand or "food"]..": "..pick.name.." · "..#offers.." disponibles")
        if app.visible and page=="home" then
            guard=seconds+.35
            rows()
        end
    end
    local function accept()
        if not gen or order~="idle" or not offers[index] then return end
        if onMission then h.notify(tr"No disponible durante una misión");app.visible=false;return end
        local offer=offers[index]
        local here=player and h.coords(player)
        -- Accepted from where it was offered, give or take what one drives meanwhile.
        local route=routes[offer.id]
        local most=offer.reach+600
        if not here or not route or distance(here,route.pick)>most or distance(here,route.drop)>most then
            h.notify(tr"Te alejaste del local. Buscando otro pedido")
            seek(4);page="home";rows();return
        end
        if not owned() then return end
        local gone=bagGone()
        if gone then
            h.log("Aceptación sin mochila: "..gone)
            h.notify(tr(NO_BAG[gone]))
            app.visible=false
            return
        end
        selectRoute(offer.id,offer.price)
        if DROP.spot then
            table.insert(lately,1,DROP.spot)
            if #lately>20 then table.remove(lately) end
        end
        damage=0
        duty.crash.reset()
        duty.age,duty.limit,duty.acceptedAt,duty.lateAt,duty.fined=0,300+math.ceil(offer.near*.25),seconds,nil,0
        parcel="packed"
        order,age,paid,tip="pickup",0,0,0
        later("go",6)
        sameCustomer=nil
        if not save() then order="idle";h.notify(tr"No se guardó el pedido");return end
        seeking,fresh=false,false
        misses,refused=0,0
        map();gps();rows()
        guard=seconds+.35
        h.log("Pedido aceptado: "..PICK.name)
    end
    local waitingClear
    -- Leaves any order state behind without paying: receipt read, cancelled, or payment unconfirmed.
    closeOrder=function()
        if order~="pickup" and order~="cargo" and order~="done" and order~="sealed" then return false end
        local old,oldParcel,oldDamage=order,parcel,damage
        local goal=station or (if old=="pickup" then PICK else DROP)
        order,parcel,damage="idle","packed",0
        if not save() then
            order,parcel,damage=old,oldParcel,oldDamage
            h.notify(tr"No se pudo cerrar el pedido")
            return false
        end
        h.log("Pedido cerrado desde el estado "..old)
        if old=="pickup" or old=="cargo" then clearGps(goal) end
        base,station,nextTry=nil,nil,0
        if old~="sealed" then declined[PICK.x.."/"..PICK.y]=seconds+90 end
        if valid(contact) and not handedOff then
            h.call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",contact,false)
            handedOff=true
        end
        waitingClear()
        clearPrompt();clearContact();map()
        return true
    end
    -- Charges the fine and shows it on the mod's own card. food: what is left of the food, in percent.
    function duty.penalize(why,worth,title,detail,food)
        local amount,owed=duty.fines.charge(why,worth)
        duty.fined+=amount
        duty.notice={title=title,detail=detail,food=food,amount=amount,why=tr(duty.label[why]),
            debt=if owed>0 then tr"Se descontará de tus próximos pagos" else nil,lost=why~="slight" and why~="medium" and why~="grave",left=8}
        h.log("Tarjeta: "..title.." · "..detail.." · -$"..amount)
        return amount
    end
    -- What giving the order up now is fined as. Nothing in the first minute, while the food is still at the local.
    function duty.cancelFault()
        if order=="cargo" then return "cancel" end
        return if duty.acceptedAt and seconds-duty.acceptedAt<60 then nil else "early"
    end
    -- The order is over without a delivery, through the courier's own fault.
    function duty.lose(why,detail,level)
        if seconds<duty.loseAt then return end
        duty.loseAt=seconds+5
        local worth,food=fare,if order~="cargo" then nil elseif why=="ruined" and level=="severe" then 0 else 100-damage
        if not closeOrder() then return end
        h.log("Pedido perdido: "..why)
        duty.penalize(why,worth,tr"Entrega perdida",detail,food)
        if h.autoNext() then seek(math.random(10,16)) end
        if app.visible then page="home";offset=0;rows() end
    end
    phoneOpen=function()
        local phone=vise.gameui.phone
        return phone.is_open() or (player and h.call("MOBILE::_IS_PED_MOBILE_PHONE_ACTIVE","h->b",player)==true)
    end
    local hint,lastZone,retryPrompt="",nil,0
    waitingClear=function()waitingSince,hint,transferText=nil,"",nil end
    local function resolveStation(ped)
        local p=original()
        if base~=p then
            clearPrompt()
            base,station,nextTry=p,nil,0
            lastZone,retryPrompt=nil,0
        end
        if not p or not ped then return nil end
        if station then return station end
        local c=h.coords(ped)
        if not c or distance(c,p)>85 or seconds<nextTry then return nil end
        nextTry=seconds+2
        station=dispatch.resolve(h,p,true,c)
        if station then
            h.log(string.format("Punto %s %s (%.1f, %.1f, %.1f), desplazamiento %.1f m",order,p.name,
                station.x,station.y,station.z,distance(p,station)))
            h.log("Despacho: "..(station.mode or "punto peatonal"))
            map()
            gps()
        else
            h.log("Esperando punto peatonal en "..p.name)
        end
        return station
    end
    local function inZone(c,p)
        if not c or not p or not dispatch.separate(c.x,c.y) then return false end
        if p.mode=="exterior" then
            return distance(c,base)<=42 and math.abs(c.z-base.z)<=6
        end
        if order=="pickup" then
            return math.abs(c.z-p.z)<=6 and (distance(c,p)<=9 or distance(c,base)<=9)
        end
        if base.street then
            return math.abs(c.z-p.z)<=3 and (distance(c,p)<=7 or distance(c,base)<=9)
        end
        return distance(c,p)<=(if DROP.home then 4 else 3) and math.abs(c.z-p.z)<=3
    end
    local function near(ped,p)
        return inZone(h.coords(ped),p)
    end
    local function guide(ped,p)
        hint=""
        if not ped or not p or not h.onFoot() or app.visible or phoneOpen() or ui.is_menu_open() then return end
        local c=h.coords(ped)
        if not c then return end
        local meters=distance(c,p)
        local ready=inZone(c,p)
        -- What the line of objectives already says is not said twice.
        local told=line.text()~=nil
        local zone=if ready then "activo" elseif meters<=55 then "cerca" else "lejos"
        if zone~=lastZone then
            h.log(string.format("%s %s: %s, distancia %.1f m, altura %.1f m",order,p.name,zone,meters,c.z-p.z))
            lastZone=zone
        end
        if ready and not h.busy() then
            if told and order=="cargo" and (parcel=="first" or (parcel=="packed" and h.inTrunk()) or not mayDeliver()
                or (parcel~="packed" and (DROP.home or DROP.business) and not receivingReady(ped,p))) then hint=""
            elseif order=="cargo" and parcel=="first" then hint=tr"Primero guarda el pedido en la mochila"
            elseif order=="cargo" and parcel=="packed" and h.inTrunk() then hint=tr"Ober Eats · Abre el maletero y saca el pedido"
            elseif order=="cargo" and not mayDeliver() then hint=tr"Ober Eats · Equipa la mochila para continuar"
            elseif order=="cargo" and parcel=="packed" then hint="["..keys().take..tr"] Sacar pedido de la mochila"
            elseif order=="cargo" and (DROP.home or DROP.business) and not receivingReady(ped,p) then hint=tr"Ober Eats · Espera al destinatario"
            else
                local button="["..keys().take.."]"
                hint=button..(if order=="pickup" then tr" Recoger pedido" elseif contactNearby(ped) then tr" Entregar pedido" else tr" Dejar en la entrada").." · Ober Eats"
            end
        elseif not ready and meters<=55 then
            hint=string.format(tr"Ober Eats · %s a %d m",if order=="pickup" then tr"Despacho" else tr"Entrega",math.ceil(meters))
            if meters<=9 and math.abs(c.z-p.z)>6 then hint=tr"Ober Eats · Busca el acceso a nivel de calle" end
        end
    end
    local function interact(p,source)
        if not gen or not p or p~=station or target()~=p or not player or not h.onFoot() or not near(player,p)
            or app.visible or phoneOpen() or ui.is_menu_open() then return end
        if seconds<debounce or h.busy() or h.call("CAMERA::IS_AIM_CAM_ACTIVE","->b")==true
            or h.call("PED::IS_PED_RAGDOLL","h->b",player)==true then return end
        h.log("Interacción "..order.." por "..source.." en "..p.name)
        if order=="cargo" and not mayDeliver() then h.notify(tr"Guarda el pedido o sácalo de la mochila en destino");return end
        if order=="pickup" then
            -- Always handed over in its paper bag: stowing it is up to the player.
            parcel="first"
            order,age="cargo",0
            if not save() then order="pickup";h.notify(tr"Intenta recoger de nuevo");return end
            hint=""
            debounce=seconds+.4
            clearPrompt();clearContact();map()
            local here=h.coords(player)
            if here then voice.clerk(market.counter(demand.now(seconds),errand),PICK,here) end
            later("pick")
            clearGps(p)
            h.log("Pedido en mano")
            return
        end
        if parcel=="packed" then
            parcel="last"
            if not save() then parcel="packed";h.notify(tr"No se pudo guardar el cambio");return end
            h.log("Pedido fuera de la mochila para entregarlo")
            -- Some have a word for the bag itself, if it got here in one piece.
            if damage<=duty.SLIGHT and greeted and contactNearby(player) and not voice.busy() then voice.customer(contact,"bag") end
            hint=""
            debounce=seconds+.4
            clearPrompt()
            return
        end
        if (DROP.home or DROP.business) and not receivingReady(player,p) then return end
        -- Transport is checked when entering a vehicle. Delivery depends on current possession.
        debounce=seconds+.45
        tip=tipFor()
        paid=fare-deduction()+tip
        -- Seal this one-time payment in the story save before calling the native.
        order="sealed"
        if not save() then order,paid,tip="cargo",0,0;h.notify(tr"No se pudo guardar el cobro");return end
        hint=""
        clearPrompt();map()
        local result,account=credit(paid)
        if result=="paid" then
            order="done"
            nextAt=if h.autoNext() then seconds+8 else nil
            record()
            if not save() then h.log("Cobro acreditado con sello previo, recibo pendiente de guardar") end
            if damage<=duty.SLIGHT and age<=allowance() then duty.fines.good() end
            duty.fines.collect()
            countGoals()
            -- Damaged food can be handed over, but it is fined by how bad it is.
            local fault=duty.tier(damage)
            if fault then
                duty.penalize(fault,fare,tr"Entrega con daños",if errand then tr"El pedido llegó dañado" else tr"La comida llegó dañada",100-damage)
            end
            handedOff=contactNearby(player)
            if h.handover then h.handover(if handedOff then contact else nil) end
            walkTarget=if DROP.home or DROP.business then DROP else nil
            if handedOff then
                h.call("ENTITY::FREEZE_ENTITY_POSITION","h,b->",contact,false)
                h.call("TASK::TASK_TURN_PED_TO_FACE_ENTITY","h,h,i32,f32,f32,f32->",contact,player,4300,-1,-1,-1)
            end
            speaker=if h.call("PED::IS_PED_MALE","h->b",player)==false then "Lucía" else "Jason"
            if not handedOff then
                reply=voice.ui("picked")
                h.log("Entrega sin contacto, respuesta por mensaje")
            end
            goodbye=seconds+5
            grateful=damage<=duty.SLIGHT and age<=allowance()
            kind=if damage>duty.SLIGHT then "damage" elseif not grateful then "late" elseif pharmacy then "pharmacy" elseif tip>=fare*.3 then "tip" else "thanks"
            if handedOff then reply=voice.words(kind) end
            spoken,quietAt=nil,nil
            if handedOff then
                playerAt=seconds
                replyAt=seconds+2.4
            else
                if speaker=="Jason" and own("left",true)=="voice" then replyAt=seconds+3.8
                else
                    spoken=speaker.." · "..voice.ui("left")
                    spokenUntil=seconds+2.4
                    replyAt=spokenUntil
                end
            end
            clearGps(p)
            local receipt=string.format(tr"Pedido entregado · Tarifa $%d · Propina $%d · Total +$%d",paid-tip,tip,paid)
            h.log(receipt.." · "..account)
            if announce(receipt) then h.log("Aviso nativo de entrega aceptado por VISE") end
            if chime() then h.log("Sonido nativo de entrega aceptado por VISE") end
        elseif result=="refused" then
            order,paid,tip="cargo",0,0
            save()
            h.notify(tr"Pago rechazado. Puedes volver a entregar")
        else
            h.notify(tr"Pago sin confirmar. Abre la app para cerrar el pedido")
        end
    end
    rows=function()
        local list={}
        local function action(label,fn,tone)
            table.insert(list,{kind="action",label=label,on_select=fn,tone=tone})
        end
        local function go(nextPage)
            page=nextPage
            offset=0
            guard=seconds+.15
            rows()
        end
        if not owned() then
            if page=="confirm" then
                action(tr"Confirmar y pagar $35",function()
                    if owned() or not gen or page~="confirm" then return end
                    local function cash(amount)
                        local ok,result=pcall(vise.native.call,"VISE::_ADD_CASH","u32,i64->i64",0x96F2DE61,amount)
                        if ok and type(result)=="number" then return result end
                    end
                    local before=cash(0)
                    if not before or before<35 then app.visible=false;h.notify(tr"Necesitas $35 en efectivo");return end
                    local after=cash(-35)
                    if not after or after<0 or before-after~=35 or not h.register() then
                        if after and after>=0 and before>after then cash(math.min(35,before-after)) end
                        app.visible=false;h.notify(tr"No se pudo confirmar la compra");return
                    end
                    go("home")
                    h.notify(tr"Mochila térmica adquirida")
                end)
                action(tr"Cancelar",function()go("home")end)
            else
                action(tr"Comprar mochila",function()go("confirm")end)
                action(tr"Cerrar",function()app.visible=false end)
            end
        else
            if page=="order" and order=="idle" and not (fresh and offers[index]) then page="home" end
            if page=="cancel" and order~="pickup" and order~="cargo" then page=if order=="idle" then "home" else "order" end
            if page=="home" then
                local function recover()
                    action(tr"Recuperar mochila",function()
                        if h.recover and h.recover() then
                            missingBag,missingSince,bagWarned=nil,nil,false
                            h.log("Mochila recuperada desde la app")
                        end
                        guard=seconds+.15;rows()
                    end,"alert")
                end
                local idle=order=="idle"
                if missingBag and idle then recover() end
                if order=="done" then action(tr"Ver recibo",function()go("order")end)
                elseif order=="sealed" then action(tr"Resolver pago",function()go("order")end,"alert")
                elseif order~="idle" then action(tr"Ver pedido en curso",function()go("order")end)
                elseif fresh and not missingBag then action(tr"Ver pedido nuevo",function()go("order")end,"alert")
                elseif seeking or fresh then action(tr"Dejar de buscar",function()stopSeeking();guard=seconds+.15;rows()end,"quiet")
                elseif not missingBag then action(tr"Buscar pedidos",function()seek(math.random(3,7));guard=seconds+.15;rows()end) end
                if missingBag and not idle then recover() end
                action(tr"Mis ganancias",function()go("earnings")end)
                action(tr"Metas del día",function()go("goals")end)
                if #list<4 then action(tr"Cómo repartir",function()go("guide")end) end
            elseif page=="earnings" then
                action(tr"Volver",function()go("home")end)
                action(tr"Ver multas",function()go("fines")end,"quiet")
            elseif page=="fines" then
                action(tr"Volver",function()go("earnings")end)
            elseif page=="guide" or page=="goals" then
                action(tr"Volver",function()go("home")end)
            elseif page=="cancel" then
                action(tr"No, seguir con el pedido",function()go("order")end)
                action(tr"Sí, cancelar pedido",function()
                    local fault,worth=duty.cancelFault(),fare
                    if closeOrder() then
                        if fault then duty.penalize(fault,worth,tr"Pedido cancelado",tr"No cumpliste con la entrega") else h.notify(tr"Pedido cancelado, sin cobro") end
                    end
                    go("home")
                end,"danger")
            elseif order=="idle" then
                local o=offers[index]
                selectRoute(o.id,o.price)
                action(tr"Aceptar pedido",accept)
                action(tr"Rechazar",function()
                    declined[PICK.x.."/"..PICK.y]=seconds+90
                    table.remove(offers,index)
                    if #offers==0 then seek(math.random(4,9));go("home")
                    else index=math.min(index,#offers);guard=seconds+.15;rows() end
                end,"quiet")
            elseif order=="done" then
                action(tr"Buscar otro pedido",function()
                    if closeOrder() then seek(math.random(3,7)) end
                    go("home")
                end)
                action(tr"Volver al inicio",function()
                    closeOrder()
                    go("home")
                end,"quiet")
            elseif order=="sealed" then
                action(tr"Cerrar este pedido",function()
                    if closeOrder() then h.notify(tr"Pedido cerrado") end
                    go("home")
                end)
                action(tr"Volver",function()go("home")end,"quiet")
            else
                if parcel=="first" and order=="cargo" then
                    action(tr"Entendido",function()app.visible=false;h.notify(tr"Acércate a la mochila y pulsa "..keys().parcel)end)
                else action(tr"Marcar ruta en el GPS",function()gps();app.visible=false end) end
                action(tr"Cancelar pedido",function()go("cancel")end,"quiet")
            end
        end
        app.selected=1
        app:set_rows(list)
    end
    local location
    local function dropView()
        local at=if order=="cargo" then target() or DROP else DROP
        return {x=at.x,y=at.y,name=address(DROP)}
    end
    local function draw(canvas,w,height)
        local view={page=page,order=order,owned=owned(),parcel=parcel,rows=app.rows,selected=app.selected,keys=keys(),now=seconds,
            seeking=seeking,fresh=fresh,mission=onMission,nobag=missingBag,index=index,offers=#offers,meal=meal,fare=fare,paid=paid,tip=tip,
            count=ledger.count,total=ledger.total,tips=ledger.tips,limit=allowance(),age=age,damage=damage,heat=heat(),
            loss=if order=="done" then fare+tip-paid else deduction(),pharmacy=errand~=nil,errand=errand,today=demand.now(seconds),home=DROP.home,business=DROP.business,
            inTrunk=h.inTrunk(),here=location or origin,pick=if order=="pickup" then target() else PICK,
            drop=dropView(),recent={},goals=if page=="home" or page=="goals" then goals.view() else nil}
        local fault=if page=="cancel" then duty.cancelFault() else nil
        if order=="cargo" and not fault then fault=duty.tier(damage) end
        view.fine=if fault then duty.fines.amount(fault,fare) elseif order=="done" then duty.fined else 0
        if page=="earnings" or page=="fines" then view.fines=duty.fines.view();view.faults=duty.label end
        if fresh and page=="home" and offers[index] then
            local o=offers[index]
            view.pick,view.fare=routes[o.id].pick,o.price
            view.errand=o.errand
        end
        if fresh and order=="idle" and offers[index] then view.rush=offers[index].rush end
        if page=="guide" then view.sheet=offset+1 end
        if page=="earnings" then
            view.sheet,view.sheets=offset+1,math.max(1,math.ceil(#ledger.recent/2))
            for i=offset*2+1,math.min(offset*2+2,#ledger.recent) do
                local r=ledger.recent[i]
                local route=routes[r.id]
                table.insert(view.recent,{name=if route then route.pick.name else legacyPick.name,
                    dest=if route then address(route.drop) else legacyDrop.name,amount=r.amount,extra=r.extra,elapsed=r.elapsed,loss=r.loss})
            end
        end
        screen(canvas,w,height,view)
    end
    local nextAccess=0
    local function transfer(ped)
        local chord=vise.input.pad_is_down and vise.input.pad_is_down("RB") and vise.input.pad_is_down("X")
        local press=(chord and not transferLatch) or vise.input.just_pressed("K")
        transferLatch=chord
        if order~="cargo" or not ped or not h.onFoot() or app.visible or phoneOpen() or ui.is_menu_open() or (h.panelOpen and h.panelOpen()) then transferText=nil;nextAccess=0;return end
        if not press and seconds<nextAccess then return end
        nextAccess=seconds+.16
        transferText=nil
        -- A press that can do nothing says why.
        if not h.carrying() and not (h.access and h.access()) then
            if press then h.notify(tr"Acércate a la mochila para guardar o sacar el pedido") end
            return
        end
        if not loose() and (h.carrying() or distance(h.coords(ped) or PICK,DROP)>90) then
            if press then h.notify(if h.carrying() then tr"El pedido va en la mochila. Entrégalo en la puerta del cliente" else tr"Podrás sacar el pedido cerca del cliente") end
            return
        end
        local button="["..keys().parcel.."]"
        local action=if loose() then tr"Guardar pedido en la mochila" else tr"Sacar pedido de la mochila"
        local storage=if h.inTrunk() then tr" · Maletero abierto" else ""
        transferText=button.." "..action..storage
        -- At the door the delivery itself is what to do next.
        if station and h.carrying() and target()==station and near(ped,station) then transferText=nil end
        if not press or seconds<debounce then return end
        duty.crash.reset()
        local old=parcel
        parcel=if loose() then "packed" else "last"
        if not save() then parcel=old;h.notify(tr"No se pudo guardar el cambio");return end
        debounce=seconds+.5
        transferText=nil
        clearPrompt();map();gps()
        h.log(if loose() then "Pedido en mano" else "Pedido guardado")
    end
    if not surface.available then h.log("App sin pantalla: "..tostring(surface.reason)) end
    local function pauseOrders()
        misses,refused,nextAt=0,0,nil
        stopSeeking()
        h.log("El jugador dejó de recibir pedidos")
        h.notify(tr"Pedidos detenidos · Vuelve a buscarlos desde la app")
    end
    -- The bag menu only stops orders. They are started from the phone app.
    local function receiving()
        return gen~=nil and owned() and not onMission and (order=="idle" or order=="done") and (seeking or fresh or nextAt~=nil)
    end
    local function stopOrders()
        if receiving() then pauseOrders() end
    end
    local OFFER_TIME=30
    -- The offer on screen: card, buttons and answer. Its time runs only while it can be answered.
    local function offerOnScreen(dt,ped)
        local now=vise.time.clock()
        -- No tick comes in the pause menu; a press made there is no answer.
        if now-frameAt>.5 then asks.clear();askAt=math.max(askAt,seconds+.3) end
        frameAt=now
        local o=if fresh and order=="idle" then offers[index] else nil
        if not o or not ped or onMission or missingBag or not h.shown() or app.visible or h.busy() or phoneOpen() or ui.is_menu_open()
            or h.call("CAMERA::IS_AIM_CAM_ACTIVE","->b")==true then
            if asks.up() then asks.clear() end
            card=nil
            return
        end
        local route=routes[o.id]
        if not card or card.id~=o.id or seconds>=card.again then
            local here=h.coords(ped)
            card={id=o.id,again=seconds+.5,name=route.pick.name,to=address(route.drop),meal=tr(route.meal)..(if o.rush then " · "..tr(o.rush) else ""),title=tr(TITLE[o.errand or "food"]),price=o.price,
                near=if here then distance(here,route.pick) else o.near,trip=distance(route.pick,route.drop)}
        end
        -- On foot the accept button is also the sprint button.
        local speed=if h.call("PED::IS_PED_ON_FOOT","h->b",ped)==true then h.call("ENTITY::GET_ENTITY_SPEED","h->f32",ped) or 0 else 0
        running=speed>(if running then 2.6 else 3.4)
        if running then
            if asks.up() then asks.clear() end
        elseif not asks.up() and seconds>=askAt and not asks.show() then
            askAt=seconds+5
            h.log("Botones de oferta no disponibles")
        end
        card.state=if running then "run" elseif asks.up() then "ask" elseif seconds<askAt and seconds>=askAt-.5 then "ask" else "phone"
        if asks.up() then shown+=dt end
        card.left=math.clamp(1-shown/OFFER_TIME,0,1)
        local answer=asks.answer(dt)
        local place=route.pick.x.."/"..route.pick.y
        if answer=="accept" then
            asks.clear();card=nil
            h.log("Oferta aceptada en pantalla")
            accept()
            askAt=seconds+1
        elseif answer=="decline" then
            asks.clear();card=nil
            h.log("Oferta rechazada en pantalla")
            declined[place]=seconds+90
            misses=0
            refused+=1
            if refused>=3 then pauseOrders()
            else
                -- A pause before the next one: shown at once it looked as if nothing had been declined.
                seek(math.random(12,20))
                h.notify(tr"Pedido rechazado · Buscamos otro en un momento")
            end
        elseif answer=="stop" then
            asks.clear();card=nil
            declined[place]=seconds+90
            pauseOrders()
        elseif shown>=OFFER_TIME then
            asks.clear();card=nil
            declined[place]=seconds+60
            misses+=1
            h.log("La oferta venció sin respuesta")
            if misses>=3 then
                misses=0
                stopSeeking()
                h.notify(tr"Pedido sin respuesta · Búsqueda detenida, retómala en la app")
            else seek(math.random(6,12)) end
        end
    end
    later=function(what,wait)retort,retortUntil=what,seconds+(wait or 9) end
    -- Jason out loud, Lucía in the subtitle. "voice", "text" or nil.
    own=function(what,always)
        speaker=if h.call("PED::IS_PED_MALE","h->b",player)==false then "Lucía" else "Jason"
        if speaker=="Jason" and voice.speak(player,what,{hot=not errand and heat()>=60,food=not errand,whole=damage<10},always) then return "voice" end
        local words=voice.mine(speaker,what,always)
        if not words then return nil end
        spoken,spokenUntil=speaker.." · "..words,seconds+2.8
        return "text"
    end
    local function answerPlayer()
        if retort then
            if onMission or not player or seconds>retortUntil then retort=nil
            elseif not replyAt and not voice.line() and seconds>=spokenUntil and not (valid(contact) and voice.speaking(contact)) then
                own(retort)
                retort=nil
            end
        end
        if not replyAt then return end
        if onMission or not player then
            voice.stop()
            playerAt,replyAt,spoken=nil,nil,nil
            return
        end
        if not handedOff or not valid(contact) then
            if seconds<replyAt then return end
            spoken,spokenUntil,replyAt=voice.ui("note").." · "..reply,seconds+3,nil
            return
        end
        if voice.busy() or voice.speaking(contact) or voice.speaking(player) then
            quietAt=nil
            if seconds>replyAt+6 then
                replyAt,playerAt=nil,nil
                spoken,spokenUntil=voice.ui("who").." · "..reply,seconds+3
            end
            return
        end
        quietAt=quietAt or seconds
        if seconds-quietAt<.26 then return end
        if playerAt then
            playerAt,quietAt=nil,nil
            if speaker=="Jason" and own("hand",true)=="voice" then
                replyAt=seconds+.3
            elseif voice.say(player,manners.PLAYER_GREET,contact,"jugador") then
                spoken,spokenUntil=nil,0
                replyAt=seconds+.75
            else
                spoken=speaker.." · "..(if not errand and heat()>=35 then voice.mine(speaker,"hand",true) else voice.ui("hand"))
                spokenUntil=seconds+2
                replyAt=spokenUntil
            end
            return
        end
        if seconds<replyAt then return end
        replyAt=nil
        goodbye=seconds+2.8
        nextAt=if nextAt then math.max(nextAt,goodbye+2) else nil
        spoken,spokenUntil=nil,seconds+.4
        later(if kind=="pharmacy" then "thanks" else kind,10)
        if not voice.customer(contact,kind) and not voice.say(contact,if grateful then manners.THANKS else manners.BYE,player,"cliente") then
            spoken,spokenUntil=voice.ui("who").." · "..reply,seconds+3
        end
    end
    local function tick(dt,ped)
        seconds+=dt
        player=ped
        voice.tick(dt)
        local phone=vise.gameui.phone
        if not appId and seconds>=tileAt then
            tileAt=seconds+5
            local ok,icon=pcall(vise.gameui.picture_load,"media/ober_eats_icon.png")
            if ok and type(icon)=="string" then
                local okAdd,id=pcall(phone.app_add,"ober_eats_delivery","Ober Eats",icon)
                if okAdd and type(id)=="number" and id>0 then appId=id;h.log("App Ober Eats registrada") end
            end
        end
        if appId then
            local ok,launch=pcall(phone.app_poll,appId)
            local asked=surface.launch(dt,appId,phoneOpen(),app.visible,h.log)
            -- The phone's home stays under our screen: a press there launches the tile again, and that is no new opening.
            if ok and not app.visible and (launch==true or (type(launch)=="number" and launch>0)) then
                h.log("Ober Eats abierta desde su casilla")
                if surface.reported then surface.reported() end
                asked=asked or "vise"
            end
            if asked then
                if vise.input.is_down(0x20) then learn("space") elseif vise.input.is_down(0x0D) then learn("enter") end
                restore()
                if not surface.available then
                    h.notify(tr"Faltan archivos de Ober Eats. Vuelve a instalarlo")
                else
                    location=ped and h.coords(ped)
                    page="home";offset=0;missing=0;rows();app.visible=true;guard=seconds+.30
                end
            end
            if app.visible and seconds>=guard then
                if not phoneOpen() then app.visible=false
                else
                    -- Tequila's own phone keys: Space or Shift accept, R goes back, E is right.
                    local from=page
                    local input=app:handle_input()
                    if vise.input.just_pressed("ENTER") or vise.input.just_pressed("BACKSPACE") then learn("enter")
                    elseif vise.input.just_pressed("SPACE") or vise.input.just_pressed("R") then learn("space") end
                    if not input then
                        local key=vise.input
                        local space,shift,back,right=key.just_pressed("SPACE"),key.just_pressed("SHIFT"),key.just_pressed("R"),key.just_pressed("E")
                        if back then input="back";app.visible=false
                        elseif space or shift then input="accept";app:activate_selected()
                        elseif right then input="right";app:adjust_selected(1) end
                    end
                    local way=if surface.direction then surface.direction() else nil
                    if not input and way then
                        input=way
                        if way=="up" or way=="down" then app:move_selection(if way=="up" then -1 else 1)
                        else app:adjust_selected(if way=="left" then -1 else 1) end
                    end
                    if input then h.log("App: "..input.." en "..from) end
                    if input=="back" and page~="home" and phoneOpen() then
                        page=if page=="cancel" then "order" else "home"
                        offset=0;app.visible=true;rows()
                    elseif page=="earnings" and (input=="left" or input=="right") then
                        local pages=math.max(1,math.ceil(#ledger.recent/2))
                        offset=(offset+(if input=="right" then 1 else -1))%pages
                    elseif page=="guide" and (input=="left" or input=="right") then
                        offset=1-offset
                    elseif page=="order" and order=="idle" and #offers>1 and (input=="left" or input=="right") then
                        index=(index-1+(if input=="left" then -1 else 1))%#offers+1
                        rows()
                    end
                end
            end
        end
        if app.visible then
            surface.deep=page~="home"
            if surface.render(ped,draw) then missing=0
            else
                missing+=dt
                if missing>1.5 then
                    app.visible=false
                    h.log("No se pudo vincular la pantalla al teléfono")
                end
            end
        else surface.release() end
        if seconds>=check then
            check=seconds+.25
            onMission=mission()
            restore();map();watchBag(ped)
            if goals.watch(demand.now(seconds)) and owned() and (order~="idle" or seeking) then h.notify(tr"Metas nuevas · Míralas en la app") end
            tellGoals();nextOrder();lookForOrders();watchRoute(ped)
            if app.visible then location=ped and h.coords(ped) end
            local p=resolveStation(ped)
            local here=if ped and p then h.coords(ped) else nil
            if order=="cargo" and here and distance(here,p)<=10 and math.abs(here.z-p.z)<=4 then
                waitingSince=waitingSince or seconds
            else
                waitingSince=nil
            end
            updateContact(if order=="cargo" and p and p.mode~="exterior" then p else nil)
            guide(ped,p)
            if not ped or not p or (order=="cargo" and (not mayDeliver() or (parcel~="packed" and (DROP.home or DROP.business) and not receivingReady(ped,p)))) or h.busy() or not h.onFoot() or not near(ped,p) or app.visible or phoneOpen() then clearPrompt()
            elseif seconds>=retryPrompt and (not prompt or not prompt:exists()) then
                clearPrompt()
                local err
                local anchor=if p.mode=="exterior" then h.coords(ped) or p else p
                prompt,err=ui.prompt_at(anchor.x,anchor.y,anchor.z+.65,if order=="pickup" then tr"Recoger pedido · Despacho Ober Eats"
                    elseif parcel=="packed" then tr"Sacar pedido de la mochila"
                    elseif contactNearby(ped) then tr"Entregar pedido de Ober Eats" else tr"Dejar pedido en la entrada",function() interact(p,"aviso") end)
                if not prompt then retryPrompt=seconds+5;h.log("Aviso no disponible: "..tostring(err)) end
            end
        end
        if ped then
            local moved=settleSpot(ped,h.coords(ped))
            if moved and moved>1 then
                marked=nil
                map()
                if moved>6 then gps() end
                clearPrompt()
            end
        end
        offerOnScreen(dt,ped)
        answerPlayer()
        transfer(ped)
        if station and ped and target()==station and not app.visible
            and (vise.input.just_pressed("F") or vise.input.pad_just_pressed("Y")) then
            interact(station,"tecla")
        end
        if order=="cargo" and ped then
            -- In a scene or behind a black screen the game stops vehicles by itself: that is no crash, and no time runs.
            local live=not onMission and h.call("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")==true
            if not live or h.call("CAMERA::IS_SCREEN_FADED_OUT","->b")==true then duty.crash.reset()
            elseif not loose() then
                local v,hp,velocity=h.transport()
                local spoiled,level=duty.crash.step(seconds,v,hp,velocity,not v and h.fallen and h.fallen())
                if spoiled>0 and damage<100 then
                    damage=math.min(100,damage+spoiled)
                    save()
                    h.log(string.format("Choque %s: %d %% de daño, estado al %d %%",level,spoiled,100-damage))
                    if level~="severe" and damage<=duty.RUINED then
                        -- Nothing is charged yet: the fine comes with the delivery, by the damage of all the hits together.
                        local fault=duty.tier(damage)
                        duty.notice={title=tr(duty.label[level]),detail=if errand then tr"El pedido se dañó un poco" elseif level=="light" then tr"La comida se dañó un poco" else tr"La comida se dañó bastante",
                            food=100-damage,amount=duty.fines.amount(fault,fare),why=tr(duty.label[fault]),pending=true,left=6}
                        later("hit",4)
                    end
                end
                if level=="severe" or damage>duty.RUINED then
                    duty.lose("ruined",if level=="severe" then tr"Golpe muy fuerte: el pedido quedó destruido" else tr"Demasiados golpes: el pedido quedó arruinado",level)
                end
            end
            local previousAge=age
            local before=heat()
            if live and order=="cargo" then age+=math.min(dt,.25) end
            local now=heat()
            if previousAge<allowance() and age>=allowance() then line.alert(tr"Vas "..line.red(tr"tarde")..tr": sin propina y la tarifa empieza a bajar",7)
            elseif previousAge<allowance()-60 and age>=allowance()-60 then line.alert(tr"Queda "..line.red(tr"1 minuto")..tr" para entregar el pedido",7);later("rush",5)
            elseif not errand and before>=70 and now<70 then line.alert(tr"El pedido está "..line.red(tr"templado")..tr": la propina empieza a bajar",6)
            elseif not errand and before>=35 and now<35 then line.alert(tr"El pedido está "..line.red(tr"frío")..tr", aún puedes entregarlo",6);later("cold",5) end
            -- The customer gives up in the end, unless the courier is already at the door.
            if order=="cargo" and age>=allowance()+duty.PATIENCE-60 then
                if not duty.lateAt then
                    duty.lateAt=age
                    line.alert(tr"El cliente "..line.red(tr"cancelará")..tr" en 1 minuto si no entregas",7)
                elseif age>=duty.lateAt+60 and not waitingSince and not onMission then
                    duty.lose("undelivered",tr"El cliente canceló: no llegaste a tiempo")
                end
            end
            if order=="cargo" and seconds-lastSave>=5 then lastSave=seconds;save() end
        elseif order=="pickup" and ped then
            local before=duty.age
            if not onMission and h.call("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b")==true then duty.age+=math.min(dt,.25) end
            if before<duty.limit-60 and duty.age>=duty.limit-60 then line.alert(tr"Te queda "..line.red(tr"1 minuto")..tr" para ir por el pedido",7)
            elseif duty.age>=duty.limit and not (station and near(ped,station)) then
                duty.lose("nopickup",tr"El local canceló: no llegaste a recogerlo")
            end
        end
    end
    -- What there is to do now, in the words of a mission.
    local function objective(ped)
        if not ped or (order~="pickup" and order~="cargo") or handedOff then return nil end
        local g=line.green
        local bag=missingBag
        if order=="pickup" then
            if bag then return tr"Vuelve por tu "..g(tr"mochila")..tr" para recoger el pedido" end
            if station and near(ped,station) then return if h.onFoot() then tr"Recoge el "..g(tr"pedido") else tr"Baja a recoger el "..g(tr"pedido") end
            return tr"Recoge el pedido en "..g(PICK.name),12
        end
        if parcel=="first" then
            if h.carrying() or (h.access and h.access()) then return tr"Guarda el pedido en la "..g(tr"mochila") end
            if bag then return tr"Vuelve por tu "..g(tr"mochila")..tr" y guarda el pedido" end
            if h.inTrunk() then return tr"Abre el maletero y guarda el pedido en la "..g(tr"mochila") end
            return tr"Ve a tu "..g(tr"mochila")..tr" y guarda el pedido"
        end
        if bag and parcel=="packed" then return tr"Vuelve por tu "..g(tr"mochila")..tr", el pedido está adentro" end
        local p=station
        if p and near(ped,p) then
            if not h.onFoot() then return tr"Baja a entregar el "..g(tr"pedido") end
            if parcel=="packed" then
                return if h.inTrunk() then tr"Abre el maletero y saca el "..g(tr"pedido")
                    elseif h.carrying() then tr"Saca el pedido de la "..g(tr"mochila") else tr"Ponte la "..g(tr"mochila")..tr" para entregar el pedido"
            end
            if contactNearby(ped) then return tr"Entrega el pedido al "..g(tr"cliente") end
            if (DROP.home or DROP.business) and not receivingReady(ped,p) then return tr"Espera al "..g(tr"cliente") end
            return tr"Deja el pedido en la "..g(tr"entrada")
        end
        local c=h.coords(ped)
        if p and p.mode~="exterior" and c and distance(c,p)<=55 then return tr"Busca al "..g(tr"cliente")..tr" en la entrada",10 end
        return (if parcel=="last" then tr"Lleva la bolsa a " else tr"Lleva el pedido a ")..g(address(DROP)),12
    end
    local lineAt=0
    local function guideLine(dt,ped)
        if seconds>=lineAt then
            lineAt=seconds+.25
            line.set(objective(ped))
        end
        line.tick(dt,not ped or onMission or app.visible or phoneOpen() or ui.is_menu_open() or (h.panelOpen and h.panelOpen()))
    end
    local function caption()
        return voice.line() or (if seconds<spokenUntil then spoken else nil)
    end
    -- What is said goes to the game's own subtitle line, for as long as it is said. Drawn by the mod only without it.
    local subtitled,subtitle,drawn=nil,nil,false
    local function clearSubtitle()
        if subtitle then pcall(vise.subtitle.clear,subtitle) end
        subtitled,subtitle=nil,nil
    end
    local function showSubtitle()
        local said=caption()
        if said==subtitled then return end
        clearSubtitle()
        subtitled=said
        if not said then return end
        local name,words=said:match("^(.-) · (.+)$")
        words=if name then voice.named(name,words) else said
        local ok,id,err=pcall(function()return vise.subtitle.show(words,9500)end)
        subtitle=if ok and type(id)=="number" and id~=0 then id else nil
        if not subtitle and not drawn then h.log("Subtítulo del juego no disponible: "..tostring(if ok then err or id else id)) end
        drawn=subtitle==nil
    end
    local function unload()
        clearSubtitle()
        voice.stop()
        line.stop()
        asks.clear()
        stopRoute()
        surface.release()
        if order=="cargo" or order=="done" then save() end
        clearContact()
        clearPrompt()
        if marker then pcall(ui.remove_blip,marker) end
        if appId then pcall(vise.gameui.phone.app_remove,appId) end
    end
    return {notice=function()return duty.notice end,tick=function(dt,ped)
        -- Its time runs only while it can be seen.
        local n=duty.notice
        if n and not app.visible then n.left-=dt;if n.left<=0 then duty.notice=nil end end
        tick(dt,ped);guideLine(dt,ped);showSubtitle()end,parcelAction=parcelAction,transferHint=function()return transferText end,loose=loose,active=function()return target()~=nil or loose() end,caption=function()return if drawn then caption() else nil end,offer=function()return card end,receiving=receiving,stopOrders=stopOrders,contents=contents,hint=function()return hint end,isOpen=function()return app.visible end,unload=unload}
end
return M
