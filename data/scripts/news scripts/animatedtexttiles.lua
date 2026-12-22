--[[
    Tile Effects Modernizado e baseado no script de Magnun Rocha
    Suporte a posicoes no formato: "Position: [X: 32365], [Y: 32203], [Z: 7]"
    Compativel com TFS 1.5 + revscripts
--]]

-- Fun��o para converter string "Position: [X: 32365], [Y: 32203], [Z: 7]" em objeto Position
local function parsePosition(str)
    local x = str:match("X:%s*(%d+)")
    local y = str:match("Y:%s*(%d+)")
    local z = str:match("Z:%s*(%d+)")
    if x and y and z then
        return Position(tonumber(x), tonumber(y), tonumber(z))
    end
    return nil
end

-- Configura��o dos tiles com posi��es em formato de string leg�vel
local effectsConfig = {
    -- Tps Entrada -
   
	{position = parsePosition("Position: [X: 263], [Y: 178], [Z: 6]"), text = "First Dragon", effect = 56},
	{position = parsePosition("Position: [X: 152], [Y: 161], [Z: 7]"), text = "Easy", effect = 57},
	{position = parsePosition("Position: [X: 154], [Y: 161], [Z: 7]"), text = "Medio", effect = 57},
	{position = parsePosition("Position: [X: 156], [Y: 161], [Z: 7]"), text = "Hard", effect = 57},
	{position = parsePosition("Position: [X: 158], [Y: 161], [Z: 7]"), text = "Wolrd", effect = 57},
	{position = parsePosition("Position: [X: 155], [Y: 168], [Z: 7]"), text = "Exit", effect = 206},
	



    -- baiakcity {x = 589, y = 483, z = 6}
    {position = parsePosition("Position: [X: 539], [Y: 489], [Z: 6]"), text = "Templo", effect = 195},
    {position = parsePosition("Position: [X: 1015], [Y: 531], [Z: 6]"), text = "Hunts", effect = 0},
    {position = parsePosition("Position: [X: 32360], [Y: 32213], [Z: 7]"), text = "580+", effect = 0},
    {position = parsePosition("Position: [X: 1020], [Y: 531], [Z: 6]"), text = "550+", effect = 0},
    {position = parsePosition("Position: [X: 535], [Y: 473], [Z: 6]"), text = "NPCs", effect = 195},
    {position = parsePosition("Position: [X: 589], [Y: 502], [Z: 5]"), text = "Templo", effect = 195},
    {position = parsePosition("Position: [X: 537], [Y: 473], [Z: 6]"), text = "DP", effect = 195},
    {position = parsePosition("Position: [X: 1018], [Y: 531], [Z: 6]"), text = "180+", effect = 0},
    {position = parsePosition("Position: [X: 1016], [Y: 531], [Z: 6]"), text = "150+", effect = 0},
    {position = parsePosition("Position: [X: 1007], [Y: 553], [Z: 3]"), text = "Templo", effect = 0},
    {position = parsePosition("Position: [X: 1017], [Y: 531], [Z: 6]"), text = "Warzones", effect = 0},
    -- dentro donate huntsPosition: [X: 542], [Y: 469], [Z: 6].
 
    {position = parsePosition("Position: [X: 591], [Y: 503], [Z: 6]"), text = "Templo", effect = 195},
    {position = parsePosition("Position: [X: 605], [Y: 503], [Z: 6]"), text = "Templo", effect = 195},
    {position = parsePosition("Position: [X: 619], [Y: 503], [Z: 6]"), text = "Templo", effect = 195},


}

-- Cria��o do evento global
local tileEffect = GlobalEvent("TileEffect")
tileEffect:interval(4000)

-- Verifica se a posi��o � v�lida
local function isValidPosition(pos)
    return pos and pos.x > 0 and pos.y > 0 and pos.z >= 0
end

-- Fun��o chamada a cada intervalo
function tileEffect.onThink(interval)
    for _, config in ipairs(effectsConfig) do
        local pos = config.position
        if isValidPosition(pos) then
            if config.text and config.text ~= "" then
                Game.sendAnimatedText(config.text, pos, TEXTCOLOR_WHITE)
            end
            if config.effect then
                pos:sendMagicEffect(config.effect)
            end
        end
    end
    return true
end

-- Registra o evento global
tileEffect:register()
