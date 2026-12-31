-- Ober Eats | everything drawn over the game: notices, menus and speech. Same look as the phone app.
local ink={.055,.095,.15}
local white={1,1,1}
local green={0,.46,.28}
local mint={.89,.97,.93}
local muted={.30,.36,.40}
local pale={.92,.95,.95}
local orange={.86,.33,.03}
local red={.80,.12,.12}
local WIDTH=446
local text_=require("OberEats_Text")
local tr=text_.tr
local M={}
local function scale()
    local w,h=vise.ui.viewport_size()
    return math.clamp(math.min(w/1920,h/1080),.68,1.2),w,h
end
local function rect(x,y,w,h,c,radius,a)
    vise.ui.draw_rect(x,y,w,h,c[1],c[2],c[3],a or 1,radius or 0)
end
local function width(s,size,weight)
    local ok,n=pcall(function()return vise.ui.measure_text_px(s,size,weight)end)
    if ok and type(n)=="number" and n>0 then return n end
    local plain=s:gsub("[\128-\191]","")
    return #plain*size*.56
end
-- One line, made smaller when it would not fit.
local function text(x,y,s,size,c,weight,align,room)
    local w=width(s,size,weight)
    local fit=if room and w>room then size*room/w else size
    vise.ui.draw_text_px(x,y+(size-fit)/2,s,fit,c[1],c[2],c[3],1,weight,align or 0)
end
local function card(x,y,w,h,k)
    rect(x-2*k,y+3*k,w+4*k,h+2*k,ink,18*k,.22)
    rect(x,y,w,h,white,16*k)
end
local function badge(x,y,k)
    rect(x,y,40*k,40*k,green,11*k)
    rect(x+14*k,y+8*k,12*k,9*k,white,4*k)
    rect(x+16*k,y+10*k,8*k,7*k,green,2*k)
    rect(x+9*k,y+14*k,22*k,18*k,white,4*k)
    rect(x+9*k,y+20*k,22*k,2*k,green)
end
-- The key as a chip that ends at `right`. Returns its width.
local function chip(right,y,key,k,on)
    local w=math.max(30*k,width(key,15*k,1)+20*k)
    rect(right-w,y,w,26*k,if on then green else pale,8*k)
    text(right-w/2,y+4*k,key,15*k,if on then white else muted,1,1)
    return w
end
local function parts(line)
    line=line:gsub("^Ober Eats · ","")
    line=line:gsub(" · Ober Eats$","")
    local key,rest=line:match("^%[(.-)%]%s*(.+)$")
    line=rest or line
    local title,detail=line:match("^(.-) · (.+)$")
    if not title then title,detail=line:match("^(.-)%. (.+)$") end
    return title or line,detail,key
end
function M.origin()
    local k,_,h=scale()
    return 28*k,h*.17,k
end
-- A notice. "[key] text" shows the key, "title · detail" two lines. Returns the y below it.
function M.toast(line,top)
    local x,y,k=M.origin()
    y=top or y
    local title,detail,key=parts(line)
    local h=if detail then 66 else 58
    card(x,y,WIDTH*k,h*k,k)
    badge(x+12*k,y+(h-40)/2*k,k)
    local room=WIDTH-66-16
    if key then room-=chip(x+(WIDTH-14)*k,y+(h-26)/2*k,key,k,true)/k+10 end
    text(x+66*k,y+(if detail then 12 else 19)*k,title,18*k,ink,2,0,room*k)
    if detail then text(x+66*k,y+37*k,detail,15*k,muted,0,0,room*k) end
    return y+(h+10)*k
end
-- rows: {label, key, usable}. All of them read the same; what is missing for one is said in the status, in orange.
-- Returns the y below it.
function M.menu(subtitle,rows,status)
    local x,y,k=M.origin()
    local h=(if status then 116 else 88)+#rows*44
    card(x,y,WIDTH*k,h*k,k)
    badge(x+16*k,y+16*k,k)
    text(x+68*k,y+14*k,"Ober",22*k,ink,2)
    text(x+68*k+width("Ober ",22*k,2),y+14*k,"Eats",22*k,green,2)
    text(x+68*k,y+40*k,subtitle,15*k,muted,0)
    local ready=false
    for i,row in rows do
        local at=y+(72+(i-1)*44)*k
        ready=ready or row[3]==true
        rect(x+14*k,at,(WIDTH-28)*k,38*k,mint,11*k)
        local w=chip(x+(WIDTH-20)*k,at+6*k,row[2],k,true)
        text(x+30*k,at+9*k,row[1],17*k,ink,2,0,(WIDTH-60)*k-w)
    end
    if status then text(x+30*k,y+(78+#rows*44)*k,status,15*k,if ready then ink else orange,1,0,(WIDTH-60)*k) end
    return y+(h+10)*k
end
-- "[A] One   [B] Two" as menu rows.
function M.rows(line)
    local rows={}
    for key,label in line:gmatch("%[(.-)%]%s*([^%[]+)") do
        table.insert(rows,{(label:gsub("%s+$","")),key,true})
    end
    return rows
end
local function far(m)
    return if m<1000 then math.floor(m+.5).." m" else string.format("%.1f km",m/1000)
end
-- An order waiting for an answer. Returns the y below it.
function M.offer(o,top)
    local x,y,k=M.origin()
    y=top or y
    local h=222
    card(x,y,WIDTH*k,h*k,k)
    badge(x+16*k,y+16*k,k)
    local price="$"..o.price
    local taken=width(price,32*k,2)
    text(x+(WIDTH-20)*k,y+16*k,price,32*k,green,2,2)
    text(x+68*k,y+14*k,o.title or tr"Pedido nuevo",22*k,ink,2,0,(WIDTH-100)*k-taken)
    text(x+68*k,y+40*k,o.meal,15*k,muted,0,0,(WIDTH-100)*k-taken)
    for i,stop in {{"1",o.name,(if text_.english() then "" else "a ")..far(o.near)},{"2",o.to,"+ "..far(o.trip)}} do
        local at=y+(72+(i-1)*44)*k
        rect(x+14*k,at,(WIDTH-28)*k,38*k,mint,11*k)
        rect(x+22*k,at+7*k,24*k,24*k,if i==1 then orange else green,12*k)
        text(x+34*k,at+10*k,stop[1],14*k,white,2,1)
        local w=width(stop[3],15*k,1)
        text(x+(WIDTH-26)*k,at+10*k,stop[3],15*k,muted,1,2)
        text(x+56*k,at+9*k,stop[2],17*k,ink,2,0,(WIDTH-92)*k-w)
    end
    local status=if o.state=="run" then tr"Deja de correr para responder" elseif o.state=="phone" then tr"Abre la app para responder"
        else tr"Mantén Rechazar para dejar de recibir pedidos"
    text(x+20*k,y+166*k,status,15*k,if o.state=="run" then orange else ink,1,0,(WIDTH-40)*k)
    rect(x+20*k,y+198*k,(WIDTH-40)*k,6*k,pale,3*k)
    if o.left>.02 then rect(x+20*k,y+198*k,(WIDTH-40)*k*o.left,6*k,if o.left<.3 then orange else green,3*k) end
    return y+(h+10)*k
end
-- Bad news of an order, at the top in the middle: what happened, how the food is left and the fine.
function M.alert(o)
    local k,w=scale()
    local wide=520
    local height=112+(if o.food then 46 else 0)+(if o.debt then 26 else 0)
    local x,y=(w-wide*k)/2,54*k
    local tone=if o.lost then red else orange
    card(x,y,wide*k,height*k,k)
    rect(x+16*k,y+18*k,44*k,44*k,tone,22*k)
    text(x+38*k,y+24*k,"!",26*k,white,2,1)
    text(x+76*k,y+15*k,o.title,24*k,tone,2,0,(wide-96)*k)
    text(x+76*k,y+45*k,o.detail,16*k,ink,0,0,(wide-96)*k)
    local at=78
    if o.food then
        text(x+20*k,y+at*k,tr"Estado de la comida",15*k,muted,1)
        text(x+(wide-20)*k,y+at*k,o.food.." %",15*k,ink,2,2)
        rect(x+20*k,y+(at+24)*k,(wide-40)*k,8*k,pale,4*k)
        if o.food>2 then rect(x+20*k,y+(at+24)*k,(wide-40)*k*o.food/100,8*k,if o.food<88 then red elseif o.food<95 then orange else green,4*k) end
        at+=46
    end
    text(x+20*k,y+at*k,(if o.pending then tr"Multa al entregar: " else tr"Multa: ")..o.why,17*k,ink,2,0,(wide-130)*k)
    text(x+(wide-20)*k,y+(at-3)*k,"-$"..o.amount,23*k,red,2,2)
    if o.debt then text(x+20*k,y+(at+26)*k,o.debt,15*k,muted,0,0,(wide-40)*k) end
end
-- What someone says, low in the middle: "name · words".
function M.speech(line)
    local k,w,h=scale()
    local name,words=line:match("^(.-) · (.+)$")
    name,words=name or "Ober Eats",words or line
    local wide=math.clamp(math.max(width(words,17*k,1),width(name,14*k,2))+88*k,260*k,math.min(w*.9,720*k))
    local x,y=(w-wide)/2,h*.8
    card(x,y,wide,64*k,k)
    badge(x+12*k,y+12*k,k)
    text(x+66*k,y+11*k,name,14*k,green,2,0,wide-82*k)
    text(x+66*k,y+32*k,words,17*k,ink,1,0,wide-82*k)
end
return M
