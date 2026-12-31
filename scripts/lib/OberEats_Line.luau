-- Ober Eats · The line of a mission's objectives, at the bottom of the screen, written by the game itself.
--
-- What to do now stays for as long as it is true, or for a few seconds when it is only news. An alert goes over it.
-- The game allows one line: when a mission or another mod has it, this one waits its turn.
local M={}
function M.new(h)
    local self={}
    local seconds=0
    local goal,alert=nil,nil   -- {text,till}
    local shown=nil            -- {text,id}
    local retry,waited,works=0,nil,false
    -- The words to notice, in green, and the bad news in red.
    function self.green(s)return "~COLOR_GREEN~"..s.."~s~" end
    function self.red(s)return "~COLOR_RED~"..s.."~s~" end
    local function plain(s)return (s:gsub("~[%w_]+~","")) end
    local function off()
        if shown then h.call("VISE::_CLEAR_OBJECTIVE","u32->b",shown.id);shown=nil end
    end
    local function put(text)
        local id=h.call("VISE::_SHOW_OBJECTIVE","str,i32->u32",text,0)
        return if type(id)=="number" and id~=0 then id else nil
    end
    -- `hold` seconds, or until something else is set. The same words again change nothing, not even their time.
    function self.set(text,hold)
        if not text then goal=nil;return end
        if goal and goal.text==text then return end
        goal={text=text,till=if hold then seconds+hold else math.huge}
        h.log("Objetivo: "..plain(text))
    end
    function self.alert(text,hold)
        alert={text=text,till=seconds+(hold or 6)}
        h.log("Aviso: "..plain(text))
    end
    function self.tick(dt,quiet)
        seconds+=dt
        if alert and seconds>=alert.till then alert=nil end
        local now=alert or (if goal and seconds<goal.till then goal else nil)
        if not now or quiet then off();waited=nil;return end
        if shown and shown.text==now.text then return end
        if seconds<retry then return end
        off()
        local id=put(now.text)
        if not id and h.call("UILOG::UILOG_HAS_DISPLAYED_CACHED_OBJECTIVE","->b")==false then
            -- Only left in the game's memory, not on the screen.
            h.call("UILOG::_CLEAR_CACHED_OBJECTIVE","->")
            id=put(now.text)
        end
        if id then shown,waited,works={text=now.text,id=id},nil,true;return end
        retry=seconds+.5
        waited=waited or {text=now.text,at=seconds}
        -- Without the game's line at all, the mod's own notice.
        if not works and waited.text~=now.text then waited={text=now.text,at=seconds} end
        if not works and not waited.told and seconds-waited.at>=1.5 then
            waited.told=true
            h.log("Línea de objetivos no disponible")
            h.notify(plain(now.text))
        end
    end
    function self.text()return shown and shown.text end
    function self.stop()goal,alert=nil,nil;off() end
    return self
end
return M
