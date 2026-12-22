-- Corrige o mapa legado da Godbreaker depois que promotioncomplete.lua for carregado.
if Godbreaker and Godbreaker.cfg and Godbreaker.cfg.promover then
	Godbreaker.cfg.promover.mapa = { [5] = 11, [6] = 12, [7] = 13, [8] = 14, [10] = 15 }
end
