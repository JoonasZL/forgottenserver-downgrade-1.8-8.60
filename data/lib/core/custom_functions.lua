-- Constante para storage de experiência bruta
RAW_EXPERIENCE_STORAGE = 45100

-- Função para adicionar experiência sem modificadores, exceto bônus de castelo
function Player.addRawExperience(self, amount)
    self:setStorageValue(RAW_EXPERIENCE_STORAGE, 1)
    local success, errorMsg = pcall(function()
        self:addExperience(amount, true)
    end)
    self:setStorageValue(RAW_EXPERIENCE_STORAGE, -1)
    if not success then
        print("Erro em Player.addRawExperience: " .. errorMsg)
        return false
    end
    return true
end