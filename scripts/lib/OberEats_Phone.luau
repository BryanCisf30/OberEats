-- Adapter to the phone renderer of Ober Driver by armaku, which comes with this mod (OberEats_OD_*). Call on the script thread.
local found,phone=pcall(require,"OberEats_OD_phone")
if not found then
    local reason=phone
    return {available=false,reason=reason,render=function()return false end,release=function()end,launch=function()return nil end}
end
local faces={[0]="regular","semibold","bold"}
local align={[0]="left","center","right"}
local canvas={}
local function color(r,g,b)
    -- Entity surfaces use linear RGB.
    return {math.max(1,math.round(225*r^2.2)),math.max(1,math.round(225*g^2.2)),math.max(1,math.round(225*b^2.2))}
end
function canvas.draw_rect(x,y,w,h,r,g,b,a,radius)
    local c=color(r,g,b)
    if radius and radius>=w/2-.01 and math.abs(w-h)<.01 then
        phone.circle(x+w/2,y+h/2,w/2,c,a)
    else
        phone.round_rect(x,y,w,h,radius or 0,c,a)
    end
end
function canvas.measure_text_px(t,size,weight)
    return phone.width(t,faces[weight or 0],size)
end
function canvas.draw_text_px(x,y,t,size,r,g,b,a,weight,anchor)
    -- The renderer has no right alignment.
    if anchor==2 then x-=phone.width(t,faces[weight or 0],size);anchor=0 end
    phone.line(x,y+.59*size,t,faces[weight or 0],size,color(r,g,b),a,align[anchor or 0])
end
local pixel,picture
-- Ober Driver's own street drawing with its route, cropped to a window of the panel. Four sprites and two corners.
function canvas.trip(x,y,w,h,radius,streets,route)
    local cw=360
    local left,top=330,280-h/2
    local function draw(row,c)
        vise.native.call("GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV",
            "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->",
            picture,vise.joaat("oe_od_ui"),(x+w-cw/2)/phone.W,(y+h/2)/phone.H,cw/phone.W,h/phone.H,0,c[1],c[2],c[3],255,
            left/1024,(top+row)/1024,(left+cw)/1024,(top+row+h)/1024)
    end
    if picture then
        draw(0,color(streets[1],streets[2],streets[3]))
        draw(450,color(route[1],route[2],route[3]))
        phone.round_right(x,y,w,h,radius,color(1,1,1))
    end
    -- Where the drawn route starts and ends, and a point on its way.
    local function at(px,py)return x+w-cw+px-left,y+py-top end
    return {at(510,336)},{at(564,290)},{at(628,224)}
end
function canvas.car(x,y,size,r,g,b)
    phone.drawing("car",x-size/2,y-size/2,size,size,color(r,g,b))
end
local held=false
local controls={}
for _,prefix in {"INPUT_CELLPHONE_","INPUT_GAME_MENU_","INPUT_FRONTEND_","INPUT_FRONTEND_NAV_"} do
    for _,suffix in {"LEFT","RIGHT","UP","DOWN","ACCEPT"} do
        table.insert(controls,vise.joaat(prefix..suffix))
    end
end
local cancels={vise.joaat("INPUT_CELLPHONE_CANCEL"),vise.joaat("INPUT_GAME_MENU_CANCEL"),vise.joaat("INPUT_FRONTEND_CANCEL")}
local M={available=true,deep=false}
local function release()
    if not held then return end
    phone.detach()
    pcall(vise.gameui.phone.overlay_set,0x4F454154,false,"Ober Eats")
    held=false
end
local function render(ped,paint)
    if not ped then release();return false end
    if not pixel then
        phone.load()
        pixel=vise.gameui.picture_load("media/oe_od_px.png","oe_od_px")
        picture=vise.gameui.picture_load("media/oe_od_ui.png","oe_od_ui")
    end
    if not pixel or not phone.ready() then return false end
    if not held then
        held=true
        pcall(vise.gameui.phone.overlay_set,0x4F454154,true,"Ober Eats")
    end
    local ok=phone.frame(ped,function()paint(canvas,phone.W,phone.H)end)
    -- The phone keeps its keys unless our screen is really on it.
    if not ok then release();return false end
    for _,id in controls do
        pcall(vise.native.call,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,true)
    end
    -- Back leaves an inner page of ours, not the phone.
    if M.deep then
        for _,id in cancels do
            pcall(vise.native.call,"PAD::DISABLE_CONTROL_ACTION","i32,u32,b->",0,id,true)
        end
    end
    return true
end
-- Tequila Native: VISE may not see the launch of our tile (see OberEats_Tile). Shortcut: O, or LB + Y.
local tile,clock,chordHeld=nil,0,false
local function launch(dt,id,open,showing,log)
    clock+=dt
    -- is_open stays true with the phone put away: the phone in the hand tells.
    if open then
        local ped=require("vise_helpers").player_ped()
        open=ped~=nil and phone.in_hand(ped)
    end
    tile=tile or require("OberEats_Tile").new(log)
    local asked=tile.tick(clock,id,open,showing,0x4F)
    local both=open and vise.input.pad_is_down("LB") and vise.input.pad_is_down("Y")
    local chord=both and not chordHeld
    chordHeld=both
    if chord and not showing then return "atajo" end
    return asked
end
-- VISE sees the launches on this port: no need to guess them.
function M.reported()if tile then tile.reported=true end end
-- W, A, S, D and the left stick, for the ports where the phone moves with them. One step per press.
local KEYS={{"W","up"},{"S","down"},{"A","left"},{"D","right"}}
local pushed=false
function M.direction()
    local input=vise.input
    local way
    for _,k in KEYS do
        if input.just_pressed(k[1]) then way=way or k[2] end
    end
    local x,y=0,0
    if input.pad_axis then x,y=input.pad_axis("LX") or 0,input.pad_axis("LY") or 0 end
    local far=math.max(math.abs(x),math.abs(y))
    if far<.35 then pushed=false
    elseif far>.6 and not pushed then
        pushed=true
        way=way or (if math.abs(x)>math.abs(y) then (if x>0 then "right" else "left") else (if y>0 then "up" else "down"))
    end
    return way
end
M.render,M.release,M.launch=render,release,launch
return M
