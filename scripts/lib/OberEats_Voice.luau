-- The customer's manners: calm and friendly towards the player, and real lines from the game's own voices.
-- The speech request and the relationship group follow Ober Driver (ober_voice, ober_person).
local lines=require("OberEats_Lines")
local text=require("OberEats_Text")
local M={}
-- Speech contexts by the game's unfinished joaat of their names.
M.GREET={0x9C023ECA} -- generic_greet
M.THANKS={0x82D7C4BE,0x697B520F,0x5D3AF41E,0x9AE2B3FC} -- generic_thanks, thanks_friendly, thanks_compliment, goodbye_response
M.BYE={0x9AE2B3FC} -- goodbye_response
M.PLAYER_GREET={0x9123729A,0x891C6839} -- greet_friendly, greet_response
function M.new(call,log,coords)
    local self={}
    -- Personalities as Ober Driver (ober_mind) names them.
    local manner={
        [0xF03CD918]={"grandma","redneck"}, -- redneck
        [0xE6DADC41]={"beach","surfer"}, -- surfer
        [0x6E69C84C]={"beach","miami"}, -- influencer
        [0x69C96A9E]={"yoga","nerd"}, -- hipster
        [0x9A99322B]={"goth","nerd"}, -- nerd
        [0x82BBA511]={"goth","miami"}, -- criminal
    }
    -- What was heard and when, kept between sessions: the voices take turns, and each says what it said longest ago.
    local HEARD="oe39_heard"
    local heard,turns,count={}, {},0
    do
        local ok,text=pcall(vise.storage.get,HEARD)
        if ok and type(text)=="string" then
            for key,n in text:gmatch("([%w_]+)=(%d+)") do
                n=tonumber(n)
                if lines.cast[key] then turns[key]=n else heard[key]=n;count=math.max(count,n) end
            end
        end
    end
    local actor,head,clip,owner
    -- Where the voice comes from when nobody is there to be seen: the counter of the shop.
    local counter
    local line,lingers=nil,0
    local known
    local audio=vise.audio
    local function remember(path,hello)
        count+=1
        heard[path]=count
        if hello then turns[actor]=(turns[actor] or 0)+1 end
        local all={}
        for key,n in heard do table.insert(all,key.."="..n) end
        for key,n in turns do table.insert(all,key.."="..n) end
        pcall(vise.storage.set,HEARD,table.concat(all,","))
    end
    -- The one with the lowest score; by chance among equals.
    local function least(list,score)
        local best,low,ties=nil,math.huge,0
        for _,item in list do
            local n=score(item)
            if n<low then best,low,ties=item,n,1
            elseif n==low then
                ties+=1
                if math.random(ties)==1 then best=item end
            end
        end
        return best
    end
    function self.language()
        local id=call("LOCALIZATION::GET_CURRENT_LANGUAGE","->i32")
        local name=lines.language(id)
        if known~=name then
            known=name
            log("Subtítulos en "..name.." · idioma del juego "..tostring(id))
        end
        return name
    end
    function self.ui(key)return lines.ui[self.language()][key] end
    -- The subtitle of the line being said, and a moment longer.
    function self.line()
        if not line then return nil end
        return (if counter and counter.ped then "Jason" else self.ui(counter and counter.who or "who")).." · "..line
    end
    -- The name in the colour of who speaks, written as the game writes its own speakers.
    function self.named(name,words)
        local color="COLOR_GREEN"
        if name=="Jason" then color="COLOR_BLUE"
        elseif name=="Lucía" then color="COLOR_PURPLE";if text.english() then name="Lucia" end
        elseif name==self.ui("note") then color="COLOR_YELLOW"
        elseif name==self.ui("staff_f") or name==self.ui("staff_m") then color="COLOR_ORANGE" end
        return string.format("~HC_0x%08x~%s:~s~ %s",bit32.band(vise.joaat(color),0xFFFFFFFF),name,words)
    end
    -- What is said at the counter goes on while the customers come and go.
    function self.leave()
        if not counter then self.stop() end
    end
    function self.stop()
        line,counter=nil,nil
        if clip then pcall(audio.stop,clip) end
        actor,head,clip,owner=nil,nil,nil,nil
    end
    function self.assign(ped,same)
        self.leave()
        if not audio or not audio.play_at or not audio.move or not audio.listener then return end
        local male=call("PED::IS_PED_MALE","h->b",ped)
        local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",ped)
        if type(male)~="boolean" or not model then return end
        local cast=if male then lines.men else lines.women
        same=same and actor and table.find(cast,actor)~=nil
        local temper=call("PED::_GET_PED_PERSONALITY","h->u32",ped)
        local pair=manner[temper]
        local fits=if pair then pair[if male then 2 else 1] else nil
        if not same then actor=least(cast,function(name)return (turns[name] or 0)-(if name==fits then .5 else 0) end) end
        head=call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",ped,vise.joaat("SKEL_Head"))
        owner=ped
        log(string.format("Voz de reparto %s · modelo %s · carácter %08X",actor,tostring(model),if type(temper)=="number" then temper else 0))
    end
    local function spatial()
        local p=if counter then (if counter.ped then coords(counter.ped) else counter) else coords(owner)
        if not p then return end
        local x,y,z=call("CAMERA::GET_FINAL_RENDERED_CAM_COORD","->v3")
        local _,_,yaw=call("CAMERA::GET_FINAL_RENDERED_CAM_ROT","i32->v3",2)
        if not z or not yaw then return end
        audio.listener(x,y,z,yaw)
        if not counter and head and head>0 then
            local a,b,c=call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE","h,i32->v3",owner,head)
            if c and math.abs(c-p.z)<2.5 and math.abs(a-p.x)<1 and math.abs(b-p.y)<1 then return a,b,c end
        end
        return p.x,p.y,p.z+1.55
    end
    local elapsed=0
    local function follow()
        local x,y,z=spatial()
        if not z then audio.stop(clip);return false end
        return audio.move(clip,x,y,z)
    end
    function self.tick(dt)
        if not clip then
            if line then
                lingers-=dt or 0
                if lingers<=0 then line,counter=nil,nil end
            end
            return
        end
        elapsed+=dt or 0
        if elapsed>9 then self.stop();return end
        local ok,playing=pcall(follow)
        if not ok then self.stop() elseif not playing then clip=nil end
    end
    -- Lines with these words are left out while there are others.
    local unfit={}
    function self.avoid(words)unfit=words end
    -- A greeting of its own for this order: "market", "breakfast", "night" or nil.
    local occasion
    function self.occasion(name)occasion=name end
    -- Nothing with few words is said again until this many others have been heard.
    local function fresh(path,gap)return not heard[path] or count-heard[path]>=gap end
    local function render(ped,kind)
        if ped~=owner or not actor or clip then return false end
        local choices,rest={}, {}
        for n=1,lines.slots[kind] do
            local words=" "..lines.cast[actor][kind..n].en:lower()
            local fits=true
            for _,word in unfit do fits=fits and not words:find("%f[%a]"..word) end
            table.insert(if fits then choices else rest,actor.."_"..kind..n)
        end
        if #choices==0 then choices=rest end
        local special=if kind=="hello" and occasion then actor.."_"..occasion.."1" else nil
        if special then table.insert(choices,special) end
        local path=least(choices,function(name)return (heard[name] or 0)-(if name==special then .5 else 0) end)
        if kind=="bag" and not fresh(path,150) then return false end
        -- Whoever spoke before is done: from here on it is the customer.
        line,counter=nil,nil
        local x,y,z=spatial()
        if not z then return false end
        clip=audio.play_at("media/oe_cast/"..path..".wav",x,y,z,{near=4,far=17,volume=.86})
        if not clip then return false end
        elapsed=0
        local said=lines.cast[actor][path:sub(#actor+2)]
        line,lingers=said[self.language()],.8
        remember(path,kind=="hello")
        log("Voz 3D · "..path)
        return true
    end
    function self.customer(ped,kind)
        local ok,result=pcall(render,ped,kind)
        if not ok then log("Voz espacial no disponible: "..tostring(result)) end
        return ok and result==true
    end
    -- The one at the counter, heard from the shop's side of the player. Seen by nobody, so named in the subtitle.
    local function serve(moment,shop,from)
        if not audio or not audio.play_at or not audio.move or not audio.listener then return false end
        local who=least({"staff_f","staff_m"},function(name)return heard[name.."_"..moment.."1"] or 0 end)
        local path=who.."_"..moment.."1"
        if not fresh(path,10) then return false end
        self.stop()
        local dx,dy=shop.x-from.x,shop.y-from.y
        local far=math.sqrt(dx*dx+dy*dy)
        local k=if far>3.5 then 3.5/far else 1
        counter={x=from.x+dx*k,y=from.y+dy*k,z=from.z,who=who}
        local x,y,z=spatial()
        clip=if z then audio.play_at("media/oe_cast/"..path..".wav",x,y,z,{near=4,far=17,volume=.86}) else nil
        if not clip then counter=nil;return false end
        elapsed=0
        line,lingers=lines.staff[who][moment.."1"][self.language()],.8
        remember(path,false)
        log("Voz del local · "..path)
        return true
    end
    function self.clerk(moment,shop,from)
        local ok,result=pcall(serve,moment,shop,from)
        if not ok then counter=nil;log("Voz del local no disponible: "..tostring(result)) end
        return ok and result==true
    end
    -- Jason out loud. `fits` has what is true of the order: hot, food, whole.
    local function own(ped,kind,fits,always)
        local rows=lines.jason[kind]
        if not rows or clip or not audio or not audio.play_at or not audio.move or not audio.listener then return false end
        local list={}
        for n,row in rows do
            if (not row.hot or fits.hot) and (not row.food or fits.food) and (not row.whole or fits.whole) then table.insert(list,n) end
        end
        local n=least(list,function(n)return heard["jason_"..kind..n] or 0 end)
        if not n then return false end
        local path="jason_"..kind..n
        if not always and not fresh(path,12) then return false end
        local before=counter
        counter={ped=ped}
        local x,y,z=spatial()
        clip=if z then audio.play_at("media/oe_cast/"..path..".wav",x,y,z,{near=5,far=22,volume=.86}) else nil
        if not clip then counter=before;return false end
        elapsed=0
        line,lingers=rows[n][self.language()],.6
        remember(path,false)
        log("Voz de Jason · "..path)
        return true
    end
    function self.speak(ped,kind,fits,always)
        local ok,result=pcall(own,ped,kind,fits,always)
        if not ok then counter=nil;log("Voz de Jason no disponible: "..tostring(result)) end
        return ok and result==true
    end
    -- The player's own words, as text. Now and then, unless it is always wanted.
    function self.mine(speaker,kind,always)
        local row=lines.player[speaker] and lines.player[speaker][kind]
        if not row then return nil end
        local id=(if speaker=="Jason" then "jason_" else "lucia_")..kind
        if not always then
            if not fresh(id,12) then return nil end
            heard[id]=count
        end
        return row[self.language()]
    end
    -- The same words as text, for when the sound can't be played.
    function self.words(kind)
        local said=lines.cast[actor or "miami"]
        return said[kind.."1"][self.language()]
    end
    function self.busy()return clip~=nil end
    function self.calm(ped,player)
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",ped,true)
        call("PED::SET_PED_CAN_PLAY_GESTURE_ANIMS","h,b,i32->",ped,true,2)
        local group=call("PED::GET_PED_RELATIONSHIP_GROUP_HASH","h->u32",player)
        if type(group)~="number" then log("Cliente sin grupo amistoso");return end
        call("PED::SET_PED_RELATIONSHIP_GROUP_DEFAULT_HASH","h,u32->",ped,group)
        call("PED::SET_PED_RELATIONSHIP_GROUP_HASH","h,u32->",ped,group)
        log("Cliente en modo amistoso")
    end
    -- Let go they react to the world again, but stay in the player's group: strangers would turn on them.
    function self.free(ped) call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",ped,false) end
    function self.speaking(ped) return call("AUDIO::IS_ANY_SPEECH_PLAYING","h->b",ped)==true end
    -- The first line of the list that this voice has. False when it has none.
    function self.say(ped,contexts,to,who)
        for _,context in contexts do
            local b=buffer.create(0x80)
            buffer.writeu32(b,0x10,context)
            buffer.writeu32(b,0x18,0xFFFFFFFF)
            buffer.writeu32(b,0x1C,0xA7D938A5)
            buffer.writeu32(b,0x24,4)
            buffer.writeu32(b,0x28,2)
            if to then buffer.writestring(b,0x2C,to) end
            buffer.writeu32(b,0x3C,2)
            buffer.writeu32(b,0x40,2)
            buffer.writeu8(b,0x44,1);buffer.writeu8(b,0x45,1);buffer.writeu8(b,0x46,1)
            if call("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE","h,sbuf->b",ped,b)==true then
                log(string.format("Voz de %s: %08X",who,context))
                return true
            end
        end
        log("Sin voz para "..who..", se muestra texto")
        return false
    end
    return self
end
return M
