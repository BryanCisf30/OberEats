-- The working day of a courier: what is ordered at each hour of the game's clock, and how much of it.
local M={}
local PERIODS={
    breakfast={label="Desayuno"},lunch={label="Almuerzo"},afternoon={label="Tarde"},
    dinner={label="Cena"},night={label="Noche"},dawn={label="Madrugada"},
}
local function periodAt(hour)
    if hour>=5 and hour<11 then return "breakfast" end
    if hour>=11 and hour<15 then return "lunch" end
    if hour>=15 and hour<18 then return "afternoon" end
    if hour>=18 and hour<22 then return "dinner" end
    return if hour>=22 or hour<2 then "night" else "dawn"
end
-- 1 low, 2 normal, 3 rush hour; from midnight.
local LEVEL={2,2,1,1,1,1,2,3,3,2,1,2,3,3,2,1,1,1,2,3,3,3,2,2}
M.SURGE,M.ERRAND=1.25,6
M.LABEL={"Demanda baja","Demanda normal","Demanda alta"}
-- What each kind of local sells through the day: breakfast, lunch, afternoon, dinner, night, dawn.
local ORDER={breakfast=1,lunch=2,afternoon=3,dinner=4,night=5,dawn=6}
local APPETITE={
    cafe={4,1.5,4,.6,.15,.1},bakery={4,1.2,3,.3,.1,.1},menu={1.5,4,1.5,4,1,.2},
    burger={.15,3,2,3,4,3},hotdog={.15,2,2,2,4,3},taco={.6,3,1.5,3.5,3.5,2},
    seafood={.05,3,1,4,1.5,.1},asian={.05,3,1.2,4,2.5,.6},italian={.05,3,1,4,1.5,.1},
    juice={3,2.5,3.5,1.2,.4,.1},icecream={.1,1.5,4,2.5,1.2,.1},produce={2.5,2,2,.8,.1,.05},drinks={.05,.4,1,2.5,3.5,2},
    pizza={.1,2.5,1.5,4,4,2.5},bbq={.05,3,1,4,1.5,.2},chicken={.1,3,1,3.5,2,.5},
}
local KIND={
    ["Café y sándwich"]="cafe",["Menú del día"]="menu",["Desayuno para llevar"]="bakery",
    ["Costillas a la parrilla"]="bbq",["Hamburguesa y papas"]="burger",["Perros calientes"]="hotdog",
    ["Mariscos"]="seafood",["Comida asiática"]="asian",["Pasta italiana"]="italian",["Jugos y batidos"]="juice",
    ["Helados"]="icecream",["Frutas frescas"]="produce",["Bebidas y hielo"]="drinks",
    ["Tacos mixtos"]="taco",["Pizza familiar"]="pizza",["Pollo asado"]="chicken",
}
-- Saved orders keep the number of their dish: add new ones only at the end.
local DISHES={
    {"cafe","breakfast","Café y cruasán"},{"cafe","breakfast","Café con tostadas"},
    {"cafe","any","Café y sándwich"},{"cafe","lunch","Sándwich cubano"},
    {"cafe","afternoon","Café y pastel"},{"cafe","afternoon","Café helado y galletas"},
    {"bakery","breakfast","Desayuno para llevar"},{"bakery","breakfast","Pan recién horneado"},
    {"bakery","any","Sándwich en pan fresco"},{"bakery","afternoon","Caja de donas"},
    {"menu","breakfast","Huevos con tocino"},{"menu","breakfast","Panqueques con miel"},
    {"menu","lunch","Menú del día"},{"menu","lunch","Almuerzo completo"},
    {"menu","any","Sopa y ensalada"},{"menu","dinner","Cena para dos"},{"menu","dinner","Plato fuerte y postre"},
    {"menu","night","Cena tardía"},
    {"burger","any","Hamburguesa y papas"},{"burger","any","Combo doble con queso"},{"burger","dinner","Combo familiar"},
    {"hotdog","any","Perros calientes"},{"hotdog","any","Perros con chili"},
    {"taco","breakfast","Burritos de desayuno"},{"taco","any","Tacos mixtos"},{"taco","any","Quesadillas y nachos"},
    {"pizza","any","Pizza familiar"},{"pizza","any","Dos pizzas medianas"},{"pizza","lunch","Pizza personal"},
    {"bbq","any","Costillas a la parrilla"},{"bbq","any","Carne asada"},
    {"chicken","any","Pollo asado"},{"chicken","any","Alitas con papas"},
    {"pharmacy","any","Medicamentos","pharmacy"},{"pharmacy","any","Botiquín y curación","pharmacy"},
    {"pharmacy","any","Jarabe para la gripe","pharmacy"},
    {"store","any","Analgésicos y suero","pharmacy"},{"store","any","Vendas y alcohol","pharmacy"},
    {"store","any","Pastillas para la gripe","pharmacy"},
    {"store","any","Pañales y toallitas","market"},{"store","breakfast","Leche, pan y huevos","market"},
    {"store","any","Compra del súper","market"},{"store","afternoon","Frutas y verduras","market"},
    {"store","dinner","Hielo y bebidas","market"},{"store","night","Hielo y bebidas","market"},
    {"store","any","Comida para mascotas","market"},
    {"seafood","any","Mariscos"},{"seafood","any","Camarones al ajillo"},{"seafood","lunch","Ceviche y arroz"},
    {"seafood","dinner","Langosta con mantequilla"},{"seafood","any","Pescado frito y papas"},
    {"asian","any","Comida asiática"},{"asian","any","Arroz frito con pollo"},{"asian","any","Fideos salteados"},
    {"asian","dinner","Combo de sushi"},{"asian","lunch","Sopa de fideos"},
    {"italian","any","Pasta italiana"},{"italian","dinner","Lasaña y ensalada"},{"italian","lunch","Espagueti a la boloñesa"},
    {"juice","any","Jugos y batidos","cold"},{"juice","breakfast","Batido verde","cold"},{"juice","afternoon","Agua de coco y frutas","cold"},
    {"icecream","any","Helados","cold"},{"icecream","any","Malteadas","cold"},{"icecream","afternoon","Copa de helado familiar","cold"},
    {"icecream","any","Caja de postres","cold"},
    {"produce","any","Frutas frescas","market"},{"produce","any","Frutas y verduras","market"},{"produce","afternoon","Maní y frutas","market"},
    {"drinks","any","Bebidas y hielo","market"},{"drinks","dinner","Vino para la cena","market"},{"drinks","night","Cervezas y hielo","market"},
    {"burger","any","Hamburguesa con tocino"},{"burger","any","Hamburguesa vegana y papas"},
    {"hotdog","any","Perro caliente con todo"},{"taco","any","Tacos de pescado"},{"taco","dinner","Fajitas para compartir"},
    {"pizza","any","Pizza de pepperoni"},{"pizza","dinner","Pizza y alitas"},
    {"bbq","any","Costillas y macarrones"},{"chicken","any","Pollo frito y ensalada"},{"chicken","lunch","Wrap de pollo"},
    {"menu","lunch","Ropa vieja con arroz"},{"menu","dinner","Filete con puré"},
    {"cafe","breakfast","Capuchino y muffin"},{"bakery","any","Empanadas surtidas"},
}
-- Dish number n: its name, and "pharmacy" or "market" when it is an errand.
function M.dish(n)
    local d=DISHES[n]
    if d then return d[3],d[4] end
    return nil
end
function M.kind(known)
    if known.store then return "store" end
    return if known.pharmacy then "pharmacy" else KIND[known.meal] or "menu"
end
function M.pick(known,period)
    local kind,own,rest=M.kind(known),{}, {}
    for n,d in DISHES do
        if d[1]==kind then
            if d[2]==period then table.insert(own,n) elseif d[2]=="any" then table.insert(rest,n) end
        end
    end
    -- Mostly what belongs to the hour. A shop has the same errands all day.
    local list=if #own>0 and (#rest==0 or (kind~="store" and math.random()<.75)) then own else rest
    if kind=="store" then for _,n in own do table.insert(list,n) end end
    return list[math.random(#list)]
end
function M.appetite(known,period)
    local row=APPETITE[M.kind(known)]
    return if row then row[ORDER[period]] else 0
end
-- Words a customer would not say of this order at this hour.
function M.unfit(period,errand)
    if errand=="cold" then return {"hot","warm","cook","lunch","dinner"} end
    if errand=="pharmacy" then return {"food","hungry","starv","eat","lunch","dinner","hot","cold","cook","leftover","meal"} end
    if errand=="market" then return {"lunch","dinner","hot","cold","leftover"} end
    local words={}
    if period~="lunch" then table.insert(words,"lunch") end
    if period~="dinner" and period~="night" then table.insert(words,"dinner");table.insert(words,"tonight") end
    return words
end
-- The greeting that belongs to this order at this hour, if any.
function M.occasion(today,errand)
    if errand=="market" then return "market" end
    if errand or not today.known then return nil end
    if today.period=="breakfast" then return "breakfast" end
    return if today.period=="night" or today.period=="dawn" then "night" else nil
end
-- And what they say at the counter.
function M.counter(today,errand)
    if errand and errand~="cold" then return errand end
    if not today.known then return "normal" end
    if today.level==3 then return "rush" end
    return if today.period=="night" or today.period=="dawn" then "night" else "normal"
end
function M.new(call,log)
    local self={}
    local state={period="lunch",level=2,known=false}
    local at,last=nil,nil
    local function number(name)
        local n=call(name,"->i32")
        return if type(n)=="number" then n else nil
    end
    -- Without the game's clock every hour is a normal one.
    function self.now(seconds)
        if at and seconds>=at and seconds<at+3 then return state end
        at=seconds
        local hour=number("CLOCK::GET_CLOCK_HOURS")
        if not hour or hour<0 or hour>23 then state={period="lunch",level=2,known=false};return state end
        local day,week=number("CLOCK::GET_CLOCK_DAY_OF_MONTH") or 1,number("CLOCK::GET_CLOCK_DAY_OF_WEEK")
        local level,why=LEVEL[hour+1],nil
        -- Friday and Saturday nights.
        if ((week==5 or week==6) and hour>=22) or ((week==6 or week==0) and hour==0) then level,why=3,"Noche de fin de semana" end
        -- One hour in eight brings more orders than usual; the same one while it lasts.
        local luck=math.sin((day*24+hour)*12.9898)*43758.5453
        if level<3 and luck-math.floor(luck)<.125 then
            level+=1
            if level==3 then why="Subió la demanda" end
        end
        local period=periodAt(hour)
        state={period=period,label=PERIODS[period].label,level=level,hour=hour,known=true,
            why=if level==3 then why or "Hora pico" else nil}
        local mark=hour.."/"..day
        if mark~=last then
            last=mark
            log(string.format("Son las %d h · %s · %s",hour,state.label,M.LABEL[level]))
        end
        return state
    end
    function self.reset()at=nil end
    return self
end
return M
