-- Local dialogue catalogue. No online translation or source changes at runtime.
BaiakNpcLocale = BaiakNpcLocale or {}
local Locale = BaiakNpcLocale
local targets = {aurico=true, frosty=true, ["imbuiment seller"]=true, eruaran=true,
    quentin=true, ["nu bank"]=true, ["dark rodo"]=true, seller=true, florentine=true,
    nelliem=true, yasir=true, rashid=true, silas=true, promotion=true}
local spanish = {ar=true,bo=true,cl=true,co=true,cr=true,cu=true,["do"]=true,
    ec=true,es=true,gq=true,gt=true,hn=true,mx=true,ni=true,pa=true,pe=true,
    pr=true,py=true,sv=true,uy=true,ve=true}
local accounts, accountCount = {}, 0

function Locale.enabled(name)
    return type(name)=="string" and targets[name:lower()] == true
end

function Locale.countryLanguage(country)
    country=tostring(country or ""):lower():match("^%s*(%a%a)%s*$")
    if not country or country=="br" or country=="pt" or country=="ao" or country=="mz" then return "pt" end
    if country=="pl" then return "pl" end
    if spanish[country] then return "es" end
    return "en"
end

function Locale.language(player)
    if not player then return "pt" end
    local accountId, now=player:getAccountId(),os.time()
    local cached=accounts[accountId]
    if cached and now < cached.expires then return cached.language end
    local language="pt"
    local row=db.storeQuery("SELECT `country` FROM `accounts` WHERE `id` = " .. accountId)
    if row then
        language=Locale.countryLanguage(result.getString(row,"country"))
        result.free(row)
    end
    if accountCount>=1024 then accounts,accountCount={},0 end
    if not accounts[accountId] then accountCount=accountCount+1 end
    accounts[accountId]={language=language,expires=now+60}
    return language
end

local function playerObject(value)
    if type(value)=="number" then return Player(value) end
    if (type(value)=="userdata" or type(value)=="table") and value.isPlayer and value:isPlayer() then return value end
end

local function npcName(npc)
    if npc and npc.getName then return npc:getName() end
    local current=Npc()
    return current and current:getName() or ""
end

local function escapePattern(text)
    return (text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])","%%%1"))
end

function Locale.compile(catalogue)
    Locale.exact,Locale.patterns={},{}
    for _,entry in ipairs(catalogue) do
        if entry.source:find("__BB%d+__") then
            local parts,last,slots={},1,{}
            for start,slot,finish in entry.source:gmatch("()__BB(%d+)__()") do
                parts[#parts+1]=escapePattern(entry.source:sub(last,start-1))
                parts[#parts+1]="(.-)"
                slots[#slots+1]=tonumber(slot)
                last=finish
            end
            parts[#parts+1]=escapePattern(entry.source:sub(last))
            entry.pattern="^" .. table.concat(parts) .. "$"
            entry.slots=slots
            local word=entry.source:match("^(%S+)%s")
            if not word or word:find("__BB",1,true) then word="*" end
            Locale.patterns[word]=Locale.patterns[word] or {}
            table.insert(Locale.patterns[word],entry)
        else
            Locale.exact[entry.source]=entry
        end
    end
end

local function render(entry,language,captures,depth)
    local translated=entry[language] or entry.pt or entry.source
    return (translated:gsub("__BB(%d+)__",function(slot)
        local value=captures[tonumber(slot)] or ""
        -- Promotion advantages and Eruaran jokes can themselves be dialogue.
        if depth==0 and Locale.exact[value] then
            return Locale.exact[value][language] or Locale.exact[value].pt or value
        end
        return value
    end))
end

function Locale.translate(text,language,depth)
    if type(text)=="table" then
        local translated={}
        for key,value in pairs(text) do translated[key]=Locale.translate(value,language,depth) end
        return translated
    end
    if type(text)~="string" then return text end
    language=language or "pt"
    local exact=Locale.exact[text]
    if exact then return exact[language] or exact.pt or text end
    local word=text:match("^(%S+)%s") or "*"
    local function search(entries)
        for _,entry in ipairs(entries or {}) do
            local found={text:match(entry.pattern)}
            if found[1]~=nil then
                local captures={}
                for i,slot in ipairs(entry.slots) do captures[slot]=found[i] end
                return render(entry,language,captures,depth or 0)
            end
        end
    end
    return search(Locale.patterns[word]) or (word~="*" and search(Locale.patterns["*"])) or text
end

function Locale.forPlayer(text,player,npc)
    if not Locale.enabled(npcName(npc)) then return text end
    return Locale.translate(text,Locale.language(playerObject(player)))
end

-- Normalize whole commands only. Never alter player names or transfer recipients.
local commands={sim="yes",["sí"]="yes",si="yes",tak="yes",nao="no",["não"]="no",nie="no",
    ola="hi",["olá"]="hi",hola="hi",["cześć"]="hi",czesc="hi",witaj="hi",
    adeus="bye",adios="bye",["adiós"]="bye",zegnaj="bye",["żegnaj"]="bye"}
function Locale.command(message,name)
    if not Locale.enabled(name) or type(message)~="string" then return message end
    local command=message:lower():match("^%s*(.-)%s*$")
    return commands[command] or message
end

if not Locale.catalogueLoaded then
    Locale.compile(dofile("data/npc/lib/npc_locale_catalogue.lua"))
    Locale.catalogueLoaded=true
end

function Locale.install()
    if Locale.installed then return end
    Locale.installed=true
    local originalSay=NpcHandler.say
    function NpcHandler:say(message,focus,publicize,...)
        local player=playerObject(publicize) or playerObject(focus)
        local npc=(type(focus)=="userdata" or type(focus)=="table") and not playerObject(focus) and focus or nil
        return originalSay(self,Locale.forPlayer(message,player,npc),focus,publicize,...)
    end
    local originalSelfSay=selfSay
    if originalSelfSay then
        function selfSay(message,cid,...)
            return originalSelfSay(Locale.forPlayer(message,cid),cid,...)
        end
    end
    local originalOnSay=NpcHandler.onCreatureSay
    function NpcHandler:onCreatureSay(creature,messageType,message)
        return originalOnSay(self,creature,messageType,Locale.command(message,npcName()))
    end
    local originalModernOnSay=NpcHandler.onSay
    if originalModernOnSay then
        function NpcHandler:onSay(npc,creature,messageType,message)
            return originalModernOnSay(self,npc,creature,messageType,Locale.command(message,npcName(npc)))
        end
    end
end

Locale.install()
