-- The game's own Accept and Decline buttons, the ones Ober Driver shows for a ride. The game draws the key or the pad
-- button in use. One set per script: Ober Driver keeps its own.
local ACCEPT,DECLINE=0x44C423F6,0x1DC4BA7F
local M={}
function M.new(call)
    local ids,down,armed={}, {}, {}
    local held=nil
    local self={}
    local function make(action,label)
        local id=call("HUD::_UI_PROMPT_REGISTER_BEGIN","->i32")
        if type(id)~="number" then return nil end
        call("HUD::_UI_PROMPT_SET_CONTROL_ACTION","i32,u32->i32",id,vise.joaat(action))
        call("HUD::UI_PROMPT_SET_TEXT","i32,i32->",id,label)
        call("HUD::_UI_PROMPT_SET_STANDARD_MODE","i32,i32->",id,0)
        call("HUD::_UI_PROMPT_END_REGISTRATION","i32->",id)
        call("HUD::_UI_PROMPT_SET_ENABLED","i32,b->",id,true)
        call("HUD::_UI_PROMPT_SET_VISIBLE","i32,b->",id,true)
        return id
    end
    -- After a save is loaded the old ids may belong to something else.
    function self.forget() ids,down,armed,held={}, {}, {},nil end
    function self.clear()
        for _,id in ids do
            if call("HUD::_UI_PROMPT_IS_VALID","i32->b",id)==true then call("HUD::_UI_PROMPT_DELETE","i32->",id) end
        end
        self.forget()
    end
    function self.up() return ids.accept~=nil end
    function self.show()
        self.clear()
        ids.accept,ids.decline=make("INPUT_CONTEXT_A",ACCEPT),make("INPUT_CONTEXT_B",DECLINE)
        if ids.accept and ids.decline then return true end
        self.clear()
        return false
    end
    -- A press counts only after its button was seen up: one still held from something else is no answer.
    -- Decline answers when it is let go; kept down it means "stop".
    function self.answer(dt)
        local result
        for name,id in ids do
            local now=call("HUD::_UI_PROMPT_IS_PRESSED","i32->b",id)==true
            if armed[name] and now and not down[name] then result=if result then "both" else name end
            if not now then armed[name]=true end
            down[name]=now
        end
        if result=="both" then return nil end
        if result=="decline" then held=0;return nil end
        if held then
            if result=="accept" or not ids.decline then held=nil
            elseif not down.decline then held=nil;return "decline"
            else
                held+=dt
                if held>=.8 then held=nil;return "stop" end
            end
        end
        return result
    end
    return self
end
return M
