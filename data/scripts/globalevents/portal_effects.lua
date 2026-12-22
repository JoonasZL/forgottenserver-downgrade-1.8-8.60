local portalEffects = GlobalEvent("PortalEffects")
function portalEffects.onThink(interval)
    local effects = {
        {position = Position(146, 51, 7), text = "Upgrade", effect = 260, color = TEXTCOLOR_WHITE},
        {position = Position(160, 55, 7),  text = "Adventure",        effect = 354, color = TEXTCOLOR_WHITE, configKey = configKeys.FORGE_SYSTEM_ENABLED},
        {position = Position(144, 58, 7), text = "BossRom", effect = 311, color = TEXTCOLOR_GREEN},
		{position = Position(149, 58, 7),  text = "Roleta",     effect = 29, color = TEXTCOLOR_YELLOW},
		
		{position = Position(149, 51, 7),  text = "SuperUP",      effect = 354, color = TEXTCOLOR_WHITE},
        {position = Position(150, 51, 7),  text = "Quests",      effect = 354, color = TEXTCOLOR_WHITE},
		{position = Position(151, 51, 7),  text = "Hunts",     effect = 354, color = TEXTCOLOR_WHITE},
		{position = Position(152, 51, 7),  text = "Treiner",      effect = 354, color = TEXTCOLOR_WHITE},
        {position = Position(32370, 32126, 9),  text = "Exit",      effect = 352, color = TEXTCOLOR_WHITE}, 
		{position = Position(380, 138, 6),  text = "Exit",      effect = 352, color = TEXTCOLOR_WHITE}, 
		{position = Position(263, 172, 6),  text = "Exit",      effect = 352, color = TEXTCOLOR_WHITE}, 
		{position = Position(323, 161, 6),  text = "Exit",      effect = 352, color = TEXTCOLOR_WHITE}, 
		{position = Position(155, 44, 7),  text = "Donate",      effect = 57, color = TEXTCOLOR_WHITE},
        {position = Position(150, 47, 7), text = "Revive", effect = 260, color = TEXTCOLOR_WHITE},
		{position = Position(161, 57, 7),  text = "Castle24h",     effect = 37, color = TEXTCOLOR_YELLOW},
		{position = Position(161, 59, 7),  text = "CastleWar",      effect = 37, color = TEXTCOLOR_ORANGE},
        {position = Position(646, 90, 7), text = "Warzone456", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(646, 93, 7), text = "Warzone123", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(624, 97, 7), text = "Gnomoprona", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(631, 99, 7), text = "Azzilon", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(632, 99, 7), text = "Castle", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(636, 99, 7), text = "Livraria", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(645, 98, 7), text = "Rottenblood", effect = 57, color = TEXTCOLOR_WHITE, dailyRotten = true},
		{position = Position(167, 50, 7), text = "Rottenblood", effect = 57, color = TEXTCOLOR_WHITE, dailyRotten = true},
		{position = Position(624, 91, 7), text = "Templo", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(139, 58, 7), text = "Soul Pit", effect = 57, color = TEXTCOLOR_WHITE},
		{position = Position(342, 652, 2), text = "Book World", effect = 296, color = TEXTCOLOR_WHITE},
		{position = Position(303, 652, 2), text = "Roshamuul", effect = 291, color = TEXTCOLOR_WHITE},
		{position = Position(322, 658, 2), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(309, 676, 2), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(309, 617, 2), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(322, 617, 2), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(335, 632, 2), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(335, 672, 2), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(321, 642, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(323, 642, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(315, 626, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(328, 626, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(349, 652, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(329, 676, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(316, 676, 3), text = "Exit", effect = 295, color = TEXTCOLOR_WHITE},
		{position = Position(328, 649, 2), text = "Donate", effect = 56, color = TEXTCOLOR_WHITE},
		{position = Position(315, 649, 2), text = "Donate", effect = 56, color = TEXTCOLOR_WHITE},
		
		{position = Position(139, 50, 7),  text = "Mineração",      effect = 305, color = TEXTCOLOR_WHITE},

    }

    for i = 1, #effects do
        local settings = effects[i]
		if (not settings.configKey or configManager.getBoolean(settings.configKey)) and
			(not settings.dailyRotten or (RottenBloodDaily and RottenBloodDaily.isEntryOpen())) then
            local spectators = Game.getSpectators(settings.position, false, true, 7, 7, 5, 5)

            if #spectators > 0 then
                if settings.effect then
                    settings.position:sendMagicEffect(settings.effect)
                end
                Game.sendAnimatedText(settings.text, settings.position, settings.color)
            end
        end
    end
    return true
end
portalEffects:interval(2000)
portalEffects:register()
