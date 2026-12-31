local demand=require("OberEats_Demand")
local words=require("OberEats_Text")
local tr=words.tr
-- Ober Eats | phone presentation only. Laid out on a 690 x 1206 surface.
-- One main action per page; the selected button is always the solid one.
local ink={.055,.095,.15}
local white={1,1,1}
local green={0,.46,.28}
local mint={.89,.97,.93}
local muted={.30,.36,.40}
local pale={.92,.95,.95}
local edge={.80,.86,.84}
local orange={.93,.42,.05}
local cream={1,.94,.86}
local red={.76,.16,.12}
local lime={.70,.96,.80}
local night={.045,.075,.115}
local streets={.30,.36,.42}
local haze={.68,.75,.79}

local function dist(a,b)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end
local function km(d)
    return if d<1000 then math.floor(d+.5).." m" else string.format("%.1f km",d/1000)
end
local function clock(s)
    s=math.max(0,math.floor(s))
    return string.format("%d:%02d",math.floor(s/60),s%60)
end

return function(ui,w,h,v)
    local kx,ky=w/690,h/1206
    local k=math.min(kx,ky)
    local function box(x,y,bw,bh,c,r,a)
        -- Whole pixels: the corners are separate sprites and would show seams.
        local left,top=math.round(x*kx),math.round(y*ky)
        local right,bottom=math.round((x+bw)*kx),math.round((y+bh)*ky)
        ui.draw_rect(left,top,right-left,bottom-top,c[1],c[2],c[3],a or 1,math.floor((r or 0)*k))
    end
    local function dot(x,y,r,c,a)
        ui.draw_rect(x*kx-r*k,y*ky-r*k,2*r*k,2*r*k,c[1],c[2],c[3],a or 1,r*k)
    end
    -- Straight rules are boxes and slanted strokes are dots: the game skews a turned sprite on the phone, and it
    -- shares 400 sprites a frame among all scripts, so every page stays well below that.
    local function rule(x,y,u,z,c,t)
        box(math.min(x,u)-(if x==u then t/2 else 0),math.min(y,z)-(if y==z then t/2 else 0),
            math.max(t,math.abs(u-x)),math.max(t,math.abs(z-y)),c)
    end
    local function stroke(x,y,u,z,c,t)
        local n=math.max(1,math.ceil(math.sqrt((u-x)^2+(z-y)^2)/(t*.38)))
        for i=0,n do dot(x+(u-x)*i/n,y+(z-y)*i/n,t/2,c) end
    end
    local function width(s,size,weight) return ui.measure_text_px(s,size*k,weight or 0)/kx end
    -- One line centred on y. Shrinks a little to fit, then cuts at a word.
    local function text(x,y,s,size,c,weight,align,room)
        weight,align,room=weight or 0,align or 0,room or 610
        local tw=width(s,size,weight)
        if tw>room then
            size=math.max(size*.8,size*room/tw)
            while width(s,size,weight)>room do
                local cut=s:gsub("…$",""):match("^(.*%S)%s+%S+$")
                if not cut then size=size*room/width(s,size,weight);break end
                s=cut.."…"
            end
        end
        ui.draw_text_px(x*kx,y*ky-.59*size*k,s,size*k,c[1],c[2],c[3],1,weight,align)
    end
    -- Wrapped at words. Returns the y after the last line.
    local function wrap(x,y,s,size,c,weight,align,room,step)
        local current=""
        for word in s:gmatch("%S+") do
            local try=if current=="" then word else current.." "..word
            if current~="" and width(try,size,weight)>room then
                text(x,y,current,size,c,weight,align,room)
                y+=step or size*1.32
                current=word
            else current=try end
        end
        if current~="" then text(x,y,current,size,c,weight,align,room);y+=step or size*1.32 end
        return y
    end
    -- Round ends with three sprites instead of the seven of a box.
    local function pill(x,y,bw,bh,c)
        dot(x+bh/2,y+bh/2,bh/2,c)
        dot(x+bw-bh/2,y+bh/2,bh/2,c)
        if bw>bh then box(x+bh/2,y,bw-bh,bh,c) end
    end
    local function bar(x,y,bw,share,c)
        pill(x,y,bw,16,pale)
        if share>.02 then pill(x,y,math.max(16,bw*math.min(1,share)),16,c) end
    end
    local function tick(x,y,r,back,front)
        dot(x,y,r,back)
        stroke(x-r*.42,y+r*.02,x-r*.10,y+r*.34,front,r*.18)
        stroke(x-r*.10,y+r*.34,x+r*.45,y-r*.32,front,r*.18)
    end
    local function bag(x,y,s)
        box(x-46*s,y-74*s,92*s,60*s,ink,24*s)
        box(x-32*s,y-60*s,64*s,50*s,mint,16*s)
        box(x-78*s,y-40*s,156*s,130*s,green,20*s)
        box(x-78*s,y-4*s,156*s,9*s,white)
        box(x-34*s,y+28*s,68*s,34*s,lime,8*s)
    end

    local keys=v.keys
    local function header(title)
        text(40,58,"Ober",44,ink,2)
        text(40+width("Ober",44,2)+10,58,"Eats",44,green,2)
        if title then
            local tw=math.min(330,width(title,29,1))
            pill(650-tw-44,32,tw+44,52,mint)
            text(650-22,58,title,29,green,1,2,330)
        end
    end
    -- Buttons sit at the bottom. Returns the top of the first one.
    local function buttons()
        local n=#v.rows
        local top=1112-n*92-(n-1)*14
        for i,row in v.rows do
            local y=top+(i-1)*106
            local on=i==v.selected
            local solid=if row.tone=="alert" then orange elseif row.tone=="danger" then red elseif row.tone=="quiet" then ink else green
            if on then
                if row.tone=="alert" then
                    local beat=.5+.5*math.sin(v.now*5)
                    box(34-5*beat,y-6-5*beat,622+10*beat,104+10*beat,orange,32,.28)
                end
                box(40,y,610,92,solid,26)
                text(345,y+46,row.label,37,white,2,1,470)
                text(616,y+46,">",37,white,2,2)
            else
                box(40,y,610,92,if row.tone=="alert" then cream else pale,26)
                text(345,y+46,row.label,35,if row.tone=="alert" then orange elseif row.tone=="danger" then red else ink,1,1,540)
            end
        end
        return top
    end
    local function footer(extra)
        rule(40,1134,650,1134,pale,2)
        local s=keys.ok..tr"  Elegir".."      "..keys.back..tr"  Volver"
        text(345,1167,if extra then extra.."      "..s else s,27,muted,0,1,625)
    end
    -- The trip panel, as Ober Driver shows a ride. The drawing stands for the trip: the GPS has the real way.
    local function trip(y,ph,caption,value,detail,color,number,middle)
        box(40,y,610,ph,night,26)
        local car,way,goal=ui.trip(40*kx,y*ky,610*kx,ph*ky,26*k,streets,lime)
        local function pin(at,c,n,radius)
            dot(at[1]/kx,at[2]/ky,radius,white)
            dot(at[1]/kx,at[2]/ky,radius-4,c)
            text(at[1]/kx,at[2]/ky,n,radius,white,2,1)
        end
        dot(car[1]/kx,car[2]/ky,30,green)
        ui.car(car[1],car[2]-2*k,42*k,1,1,1)
        if middle then pin(way,orange,"1",24) end
        pin(goal,color,number,28)
        local cy=y+ph/2
        if not detail then cy+=28 end
        text(70,cy-62,caption,30,haze,1,0,290)
        text(70,cy,value,62,white,2,0,250)
        if detail then text(70,cy+60,detail,30,lime,1,0,290) end
    end
    local function stop(y,n,color,title,name,extra)
        dot(74,y+34,26,color)
        text(74,y+34,n,28,white,2,1)
        text(122,y+14,title,27,muted,0,0,if extra then 330 else 520)
        if extra then text(650,y+14,extra,28,color,1,2,190) end
        text(122,y+54,name,35,ink,2,0,528)
    end

    box(0,0,690,1206,white)
    local here=v.here or v.pick

    if not v.owned then
        header(tr"Tu equipo")
        box(40,112,610,330,mint,30)
        bag(345,282,1.35)
        text(345,496,tr"Mochila térmica",46,ink,2,1)
        text(345,558,tr"$35 en efectivo · compra única",32,green,1,1)
        local y=wrap(345,628,if v.page=="confirm" then tr"Vas a pagar $35 en efectivo. Con ella puedes empezar a repartir." else tr"La necesitas para repartir y ganar dinero.",32,muted,0,1,560,44)
        if v.page~="confirm" then wrap(345,y+16,tr"En moto la llevas puesta. En carro, guárdala en el maletero.",32,muted,0,1,560,44) end
        buttons();footer()
        return
    end

    if v.page=="guide" then
        header(tr"Cómo repartir")
        local steps={
            {tr"Busca un pedido",tr"Pulsa Buscar pedidos, guarda el teléfono y responde en pantalla."},
            {tr"Recógelo en el local",tr"Sigue el GPS y pulsa "..keys.take..tr" en la puerta."},
            {tr"Guárdalo en la mochila",tr"Pulsa "..keys.parcel..tr". En carro, abre el maletero."},
            {tr"Entrégalo a tiempo",tr"Sácalo con "..keys.parcel..tr" y entrégalo con "..keys.take..tr". Rápido, más propina."},
        }
        for i=v.sheet*2-1,v.sheet*2 do
            local step=steps[i]
            local y=112+((i-1)%2)*250
            box(40,y,610,232,pale,26)
            dot(98,y+116,34,green)
            text(98,y+116,tostring(i),36,white,2,1)
            text(156,y+58,step[1],37,ink,2,0,470)
            wrap(156,y+112,step[2],31,muted,0,0,470,42)
        end
        wrap(345,660,if v.sheet==1 then tr"Pagan más de 7 a 9, de 12 a 14 y de 19 a 22 h." else tr"Choques, retrasos y cancelaciones te cuestan dinero y multas.",31,ink,1,1,560,42)
        text(345,780,v.sheet..tr" de 2",31,green,2,1)
        buttons();footer(tr"< >  Página")
        return
    end

    if v.page=="earnings" then
        header(tr"Mis ganancias")
        box(40,112,610,196,green,30)
        text(76,156,tr"Total ganado",30,white,1)
        text(76,228,"$"..v.total,72,white,2,0,330)
        if v.fines and v.fines.total>0 then text(614,156,tr"Multas $"..v.fines.total,31,cream,1,2,250) end
        text(614,204,v.count..(if v.count==1 then tr" entrega" else tr" entregas"),31,white,1,2,250)
        text(614,252,tr"Propinas $"..v.tips,31,lime,1,2,250)
        text(40,356,tr"Últimas entregas",36,ink,2)
        if v.sheets>1 then text(650,356,"<  "..v.sheet..tr" de "..v.sheets.."  >",30,green,1,2) end
        if #v.recent==0 then
            text(345,560,tr"Todavía no hay entregas",36,ink,1,1)
            text(345,612,tr"Aquí verás lo que ganas en cada una.",30,muted,0,1)
        end
        for i,r in v.recent do
            local y=400+(i-1)*200
            box(40,y,610,180,pale,26)
            text(70,y+42,r.name,34,ink,2,0,400)
            text(620,y+42,"+$"..r.amount,40,green,2,2,150)
            text(70,y+92,r.dest,30,muted,0,0,550)
            local parts=clock(r.elapsed)..tr" · Propina $"..r.extra
            if r.loss>0 then parts..=tr" · Descuento $"..r.loss end
            text(70,y+138,parts,29,ink,1,0,550)
        end
        buttons();footer(if v.sheets>1 then tr"< >  Página" else nil)
        return
    end

    if v.page=="fines" then
        header(tr"Multas")
        local f=v.fines
        box(40,112,610,196,if f.count==0 then green else red,30)
        text(76,156,tr"Total en multas",30,white,1)
        text(76,228,"$"..f.total,72,white,2,0,330)
        text(614,204,f.count..(if f.count==1 then tr" multa" else tr" multas"),31,white,1,2,250)
        text(614,252,if f.debt>0 then tr"Debes $"..f.debt else tr"Al día",31,cream,1,2,250)
        if #f.recent==0 then
            text(345,470,tr"No tienes multas",36,ink,1,1)
            text(345,522,tr"Sigue entregando completo y a tiempo.",30,muted,0,1)
        end
        for i,r in f.recent do
            local y=332+(i-1)*98
            box(40,y,610,84,pale,22)
            text(70,y+42,tr(v.faults[r.why]),30,ink,1,0,430)
            text(620,y+42,"-$"..r.amount,34,red,2,2,120)
        end
        if f.more>0 then text(345,752,tr"Por faltas seguidas: +"..f.more..tr" % en la próxima",29,orange,1,1,600) end
        wrap(345,808,tr"Con más de 20 % de daño se pierde el pedido. Cada entrega buena borra una falta.",29,muted,0,1,580,40)
        buttons();footer()
        return
    end

    if v.page=="goals" then
        header(tr"Metas del día")
        if not v.goals then
            text(345,480,tr"Sin reloj del juego no hay metas.",36,ink,1,1)
            text(345,540,tr"No se pudo leer la hora del juego.",30,muted,0,1)
        end
        for i,g in ipairs(v.goals or {}) do
            local y=112+(i-1)*276
            box(40,y,610,256,if g.done then mint else pale,28)
            local below=wrap(70,y+48,g.title,36,ink,2,0,410,42)
            text(620,y+48,"+$"..g.bonus,40,if g.late then muted else green,2,2,130)
            text(70,below+4,g.detail,29,muted,0,0,550)
            pill(70,y+178,360,16,white)
            if g.share>.02 then pill(70,y+178,math.max(16,360*math.min(1,g.share)),16,if g.late then red else green) end
            text(620,y+186,if g.done then tr"Cumplida" elseif g.late then tr"Se venció" else g.count,31,if g.late then red elseif g.done then green else ink,2,2,180)
        end
        if v.goals then text(345,966,tr"Metas nuevas a las 5 h",29,muted,0,1) end
        buttons();footer()
        return
    end

    if v.page=="cancel" then
        header(tr"Cancelar")
        dot(345,300,92,cream)
        text(345,300,"?",110,orange,2,1)
        text(345,470,tr"¿Cancelar este pedido?",45,ink,2,1)
        text(345,534,tr(v.meal).." · $"..v.fare,33,muted,1,1)
        local below=wrap(345,610,tr"Perderás el pedido y no cobrarás nada.",32,muted,0,1,540,44)
        text(345,below+34,if v.fine>0 then tr"Multa por cancelar: $"..v.fine else tr"Aún puedes cancelar sin multa.",36,if v.fine>0 then red else green,2,1,560)
        buttons();footer()
        return
    end

    local level=if v.today and v.today.known then v.today.level else nil
    if v.page=="home" then
        header(if v.today and v.today.known then tr(v.today.label) else tr"Inicio")
        local back=if v.order=="sealed" or (v.order=="idle" and (v.fresh or v.nobag)) then cream
            elseif v.order=="pickup" or v.order=="cargo" then green else mint
        box(40,112,610,478,back,34)
        if v.order=="idle" and v.nobag then
            bag(345,250,1.05)
            text(345,420,tr"Te falta la mochila",45,ink,2,1,560)
            wrap(345,484,if v.nobag=="off" then tr"Actívala en el menú de VISE para recibir pedidos." elseif v.nobag=="far" then tr"Está en otro carro. Ve por ella o recupérala aquí." else tr"Recógela del suelo o recupérala aquí para recibir pedidos.",32,muted,0,1,540,42)
        elseif v.order=="idle" and v.fresh then
            local beat=.5+.5*math.sin(v.now*5)
            dot(345,226,66+10*beat,orange,.22)
            dot(345,226,60,orange)
            text(345,226,"!",80,white,2,1)
            text(345,336,if v.errand=="pharmacy" then tr"¡Pedido de farmacia!" elseif v.errand=="market" then tr"¡Pedido del súper!" else tr"¡Pedido nuevo!",48,orange,2,1)
            text(345,402,v.pick.name,38,ink,2,1,550)
            text(345,468,"$"..v.fare..(if words.english() then " · " else " · a ")..km(dist(here,v.pick)),42,green,2,1,550)
            text(345,535,if v.rush then tr(v.rush)..tr": 25 % más incluido" elseif v.offers>1 then tr"Hay "..v.offers..tr" pedidos para elegir" else tr"Responde antes de que venza",30,muted,0,1,550)
        elseif v.order=="idle" and v.seeking then
            for i=0,2 do
                local wave=(v.now*.45+i/3)%1
                dot(345,276,34+66*wave,green,.34*(1-wave))
            end
            dot(345,276,36,green)
            dot(345,276,14,white)
            text(345,424,if v.mission then tr"Búsqueda en pausa" else tr"Buscando pedidos"..string.rep(".",1+math.floor(v.now*2)%3),44,ink,2,1,560)
            wrap(345,488,if v.mission then tr"Seguimos cuando termine la misión." else tr"Guarda el teléfono. Podrás aceptar el pedido en pantalla.",32,muted,0,1,520,42)
        elseif v.order=="idle" then
            bag(345,268,.95)
            text(345,420,tr"¿Listo para repartir?",45,ink,2,1,560)
            wrap(345,484,if level==3 then tr"Más pedidos y 25 % más de paga." elseif level==1 then tr"Pocos pedidos. A veces sale algo de farmacia o del súper." else tr"Busca y te avisamos cuando salga un pedido cerca.",32,muted,0,1,520,42)
        elseif v.order=="done" then
            tick(345,242,72,green,white)
            text(345,372,tr"¡Entrega completada!",44,ink,2,1,560)
            text(345,456,"+$"..v.paid,72,green,2,1)
            text(345,534,if v.tip>0 then tr"Incluye $"..v.tip..tr" de propina" else tr"Sin propina esta vez",32,muted,0,1)
        elseif v.order=="sealed" then
            dot(345,242,66,orange)
            text(345,242,"!",84,white,2,1)
            text(345,372,tr"Pago sin confirmar",45,ink,2,1,560)
            wrap(345,440,tr"Ciérralo para volver a recibir pedidos.",32,muted,0,1,500,42)
        else
            local pickup=v.order=="pickup"
            local first=v.order=="cargo" and v.parcel=="first"
            local goal=if pickup then v.pick else v.drop
            pill(76,146,250,52,white)
            text(201,172,tr"Paso "..(if pickup then 1 elseif first then 2 else 3)..tr" de 3",30,green,2,1,220)
            text(76,254,if pickup then tr"Ve a recoger el pedido" elseif first then tr"Guarda el pedido" else tr"Ve a entregar el pedido",42,white,2,0,538)
            text(76,330,if first then tr"en tu mochila" else goal.name,38,lime,1,0,538)
            if not first then text(76,398,(if words.english() then "" else "A ")..km(dist(here,goal)),38,white,2) end
            text(76,466,tr(v.meal).." · $"..v.fare,32,white,0,0,538)
            if not pickup then
                local left=v.limit-v.age
                text(76,534,if left>=0 then tr"Quedan "..clock(left) else tr"Retraso de "..clock(-left),36,if left>=0 then white else {1,.80,.62},2,0,538)
            end
        end
        if v.order=="idle" and level and not v.fresh and not v.nobag then
            local label=if level==3 then tr(v.today.why) else tr(demand.LABEL[level])
            local pw=width(label,28,1)+44
            pill(345-pw/2,128,pw,46,if level==3 then orange else white)
            text(345,152,label,28,if level==3 then white elseif level==1 then muted else green,1,1)
        end
        -- The day's goals at a glance. Without them, the totals.
        if not v.goals then
            text(76,646,tr"Entregas",28,muted,0,0,160)
            text(250,646,tostring(v.count),36,ink,2)
            text(614,646,"$"..v.total,36,green,2,2)
        else
            box(40,606,610,80,pale,24)
            text(70,646,tr"Metas del día",31,ink,1,0,320)
            text(614,646,v.goals.done..tr" de "..#v.goals,31,green,2,2,130)
            for i,g in ipairs(v.goals) do pill(388+(i-1)*36,637,18,18,if g.done then green elseif g.late then red else edge) end
        end
        buttons();footer()
        return
    end

    -- Order pages
    if v.order=="idle" then
        header(if v.offers>1 then "<  "..v.index..tr" de "..v.offers.."  >" else tr"Pedido nuevo")
        local near,far=dist(here,v.pick),dist(v.pick,v.drop)
        trip(112,250,tr"Recorrido",km(near+far),tr"Plazo "..math.ceil(v.limit/60).." min",green,"2",true)
        text(40,430,"$"..v.fare,84,green,2,0,250)
        text(650,if v.rush then 412 else 430,tr(v.meal),33,ink,1,2,380)
        if v.rush then text(650,458,tr(v.rush).." +25 %",28,orange,1,2,380) end
        rule(40,500,650,500,pale,3)
        rule(74,560,74,690,edge,5)
        stop(530,"1",orange,tr"Recoge en",v.pick.name,(if words.english() then "" else "a ")..km(near))
        stop(656,"2",green,if v.home then tr"Entrega a domicilio" elseif v.business then tr"Entrega en un negocio" else tr"Entrega en",v.drop.name,"+ "..km(far))
        text(345,800,tr"El plazo empieza al recoger el pedido.",29,muted,0,1)
        buttons();footer(if v.offers>1 then tr"< >  Otros" else nil)
        return
    end
    if v.order=="done" then
        header(tr"Recibo")
        tick(345,204,72,green,white)
        text(345,320,tr"¡Entrega completada!",43,ink,2,1)
        text(345,418,"+$"..v.paid,96,green,2,1)
        local rows={{tr"Tarifa","$"..v.fare},{tr"Propina","$"..v.tip},{tr"Descuento",if v.loss>0 then "-$"..v.loss else "$0"},{tr"Tiempo",clock(v.age).." min"}}
        for i,row in rows do
            local y=528+(i-1)*76
            text(60,y,row[1],34,muted,0)
            text(630,y,row[2],36,if i==3 and v.loss>0 then red else ink,2,2)
            if i<4 then rule(60,y+38,630,y+38,pale,3) end
        end
        text(345,848,if v.fine>0 then tr"Multa por daños: -$"..v.fine elseif v.damage>5 then tr"La bolsa llegó golpeada." elseif v.age>v.limit then tr"Llegaste con retraso." elseif v.tip>0 then tr"¡Buen trabajo! El cliente dejó propina." else tr"Más rápido y caliente, más propinas.",29,muted,0,1)
        buttons();footer()
        return
    end
    if v.order=="sealed" then
        header(tr"Pago")
        dot(345,276,84,orange)
        text(345,276,"!",106,white,2,1)
        text(345,440,tr"Pago sin confirmar",45,ink,2,1)
        local y=wrap(345,516,tr"No pudimos comprobar si el dinero llegó a tu cuenta. Para no pagarte dos veces, no se repetirá.",32,muted,0,1,560,44)
        wrap(345,y+24,tr"Cierra este pedido para volver a trabajar.",33,ink,1,1,560,44)
        buttons();footer()
        return
    end

    local pickup=v.order=="pickup"
    local first=not pickup and v.parcel=="first"
    local step=if pickup then 1 elseif first then 2 else 3
    header(tr"Paso "..step..tr" de 3")
    for i=1,3 do pill(40+(i-1)*208,108,194,12,if i<=step then green else pale) end
    local goal=if pickup then v.pick else v.drop
    text(40,168,if pickup then tr"Recoge el pedido" elseif first then tr"Guarda el pedido" else tr"Entrega el pedido",44,ink,2,0,610)
    if first then
        box(40,210,610,220,mint,28)
        bag(345,322,.85)
    else
        trip(210,220,if pickup then tr"Recogida a" else tr"Entrega a",km(dist(here,goal)),nil,
            if pickup then orange else green,if pickup then "1" else "2")
    end
    text(40,476,if first then tr"Llévalo a tu mochila" else goal.name,39,ink,2,0,610)
    local todo=if pickup then tr"En la puerta, pulsa "..keys.take.."."
        elseif first then tr"Pulsa "..keys.parcel..tr" junto a ella. En carro, abre el maletero."
        elseif v.parcel=="last" then tr"Junto al cliente, pulsa "..keys.take.."."
        elseif v.inTrunk then tr"Al llegar, abre el maletero y pulsa "..keys.parcel.."."
        else tr"Junto al cliente, pulsa "..keys.take.."."
    box(40,516,610,112,mint,22)
    wrap(66,if width(todo,31,1)>560 then 552 else 572,todo,31,green,1,0,560,40)
    if pickup then
        text(40,684,tr(v.meal),33,ink,1,0,440)
        text(650,684,"$"..v.fare,42,green,2,2)
        text(40,738,tr"Después: "..v.drop.name,31,muted,0,0,610)
        text(40,790,tr"El plazo empieza al recoger el pedido.",29,muted,0)
    else
        local left=v.limit-v.age
        local late=left<0
        text(40,672,if late then tr"Retraso" else tr"Tiempo",31,muted,0)
        text(650,672,if late then "+"..clock(-left) else clock(left),36,if late then red else ink,2,2)
        bar(180,664,330,if late then 1 else left/v.limit,if late then red elseif left<v.limit*.25 then orange else green)
        local rows={}
        if not v.pharmacy then table.insert(rows,{tr"Calor",v.heat}) end
        table.insert(rows,{if v.pharmacy then tr"Envase" else tr"Comida",100-v.damage})
        for i,row in rows do
            local y=672+i*54
            -- Food is lost below 80, so it turns red long before it would for the heat.
            local food=row[2]==100-v.damage and i==#rows
            local c=if food then (if v.damage<=5 then green elseif v.damage<=12 then orange else red) elseif row[2]>=70 then green elseif row[2]>=35 then orange else red
            text(40,y,row[1],31,muted,0)
            text(650,y,row[2].."%",34,if (if food then v.damage<=12 else row[2]>=35) then ink else red,2,2)
            bar(180,y-8,330,row[2]/100,c)
        end
        text(40,844,tr"Cobras $"..(v.fare-v.loss)..(if v.fine>0 then tr" · Multa por daños: -$"..v.fine elseif v.loss>0 then tr"  (descuento $"..v.loss..")" else tr" más propina"),32,if v.loss>0 or v.fine>0 then red else ink,1,0,610)
    end
    buttons();footer()
end
