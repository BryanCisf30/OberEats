-- Ober Eats · Opening the app where VISE does not see it, as in Tequila Native: the phone can open another screen for a VISE tile, and VISE counts no launch.
-- What is left to see: the focus goes from our tile to nothing, with no move and no back press.
-- new(say).tick(now, id, open, showing, letter) returns "atajo", "casilla" or nil.
local M={}
local MOVE={0x25,0x26,0x27,0x28,0x57,0x41,0x53,0x44,0x45}
local BACK={0x08,0x52,0x1B,0x02}
local ACCEPT={0x0D,0x10,0x01,0x20}
local function controls(names)
    local out={}
    for _,prefix in {"INPUT_GAME_MENU_","INPUT_CELLPHONE_","INPUT_FRONTEND_"} do
        for _,name in names do table.insert(out,vise.joaat(prefix..name)) end
    end
    return out
end
local GROUPS={
    {keys=MOVE,pads={"DPAD_UP","DPAD_DOWN","DPAD_LEFT","DPAD_RIGHT"},controls=controls({"UP","DOWN","LEFT","RIGHT"})},
    {keys=BACK,pads={"B"},controls=controls({"CANCEL"})},
    {keys=ACCEPT,pads={"A"},controls=controls({"ACCEPT"})},
}
function M.new(say)
    local self={accepted=false,cancelled=false,kind="none"}
    local down={}
    local at={-1,-1,-1}
    local pressed={}
    local lines,seen,was,lost,due,cleared=0,"",false,nil,nil,nil
    local function note(text)
        if lines>=80 then return end
        lines+=1
        say("Teléfono: "..text)
    end
    local function edge(name,held)
        local new=held==true and not down[name]
        down[name]=held==true
        return new
    end
    local function names(now)
        local out={}
        for vk,when in pressed do
            if now-when<=.6 then table.insert(out,string.format("%02X",vk)) end
        end
        return if #out>0 then table.concat(out," ") else "ninguna"
    end
    function self.tick(now,id,open,showing,letter)
        self.accepted,self.cancelled=false,false
        if not open or not id then
            seen,was,lost,due="",false,nil,nil
            self.kind="none"
            return nil
        end
        local input=vise.input
        for vk=1,254 do
            if edge(vk,input.is_down(vk)) then pressed[vk]=now end
        end
        for i,group in GROUPS do
            local raw=false
            for _,vk in group.keys do
                if pressed[vk]==now then raw=true end
            end
            for _,pad in group.pads do
                if edge(pad,input.pad_is_down(pad)) then raw=true end
            end
            local hit=raw
            for _,control in group.controls do
                local ok,held=pcall(vise.native.call,"PAD::IS_CONTROL_PRESSED","i32,u32->b",0,control)
                if edge("c"..control,ok and held==true) then hit=true end
            end
            if hit then at[i]=now end
            if i==2 then self.cancelled=raw elseif i==3 then self.accepted=raw end
        end
        local ok,s=pcall(vise.gameui.phone.screen_state)
        if not ok or type(s)~="table" then return nil end
        local kind=s.focused_app_kind
        self.kind=kind
        local text=string.format("foco %s %s, casilla %s, limpiezas %s",tostring(kind),tostring(s.focused_app_id),
            tostring(s.focused_slot),tostring(s.home_clear_generation))
        if text~=seen then
            seen=text
            note(string.format("[%.2f] %s, teclas %s",now,text,names(now)))
        end
        local ours=kind=="vise_app" and s.focused_app_id==id
        local before=was
        was=ours
        if showing then lost,due=nil,nil;return nil end
        if kind~="native_overlay" and pressed[letter]==now then
            lost,due=nil,nil
            note("abierta con el atajo")
            return "atajo"
        end
        if ours then
            lost,cleared=nil,s.home_clear_generation
            if at[3]==now then due=now+.35 end
            if due and now>=due then
                due=nil
                note("aceptar sin aviso de VISE; se abre la app")
                return "casilla"
            end
            return nil
        end
        due=nil
        if kind~="none" or s.home_active==false or s.home_clear_generation~=cleared then lost=nil;return nil end
        if before then lost=now end
        if lost and now-lost>=.12 then
            local since=lost
            lost=nil
            local away=math.max(at[1],at[2])
            if away>=since-.35 and away>at[3] then
                note("se salió de la casilla, no se abre")
                return nil
            end
            note("la casilla se abrió sin aviso de VISE; se abre la app")
            return "casilla"
        end
        return nil
    end
    return self
end
return M
