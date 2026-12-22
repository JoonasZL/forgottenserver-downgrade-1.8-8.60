local event = GlobalEvent("CastleSchedule")

function event.onThink(interval)
    if CASTLE_SYSTEM and CASTLE_SYSTEM.CHECK_SCHEDULE then
        CASTLE_SYSTEM.CHECK_SCHEDULE()
    end
    return true
end

event:interval(60000)
event:register() 