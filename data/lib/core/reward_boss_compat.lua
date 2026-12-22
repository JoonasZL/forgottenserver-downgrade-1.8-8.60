-- Compatibilidade com scripts de distribuições mais recentes.
-- Nesta source, o estado de reward boss pertence ao MonsterType e o fluxo de
-- recompensa é tratado no C++; não há estado por instância para alterar.
function Monster.setReward(self, enable)
	if enable and not self:getType():isRewardBoss() then
		return false
	end

	return true
end
