-- Independent subids preserve stances and allow different boosters together.
StoreBoosters = {}
local parameters = {
    {CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, 115},
    {CONDITION_PARAM_STAT_MAXMANAPOINTSPERCENT, 115},
    {CONDITION_PARAM_BUFF_DAMAGEDEALT, 105},
    {CONDITION_PARAM_BUFF_HEALINGRECEIVED, 105},
    {CONDITION_PARAM_BUFF_DAMAGERECEIVED, 95},
}
function StoreBoosters.activate(player, kind)
    local parameter = parameters[kind]
    if not player or not parameter then return "Invalid booster." end
    local subId = 61000 + kind
    local previous = player:getCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, subId)
    if previous then
        return "This booster is already active. Wait until it expires before buying again."
    end
    local condition = Condition(CONDITION_ATTRIBUTES)
    condition:setParameter(CONDITION_PARAM_SUBID, subId)
    condition:setParameter(CONDITION_PARAM_TICKS, 3600000)
    condition:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
    condition:setParameter(parameter[1], parameter[2])
    if not player:addCondition(condition) then return "Could not activate booster." end
    return nil
end
