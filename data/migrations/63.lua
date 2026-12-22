-- Apply the two version-compatible migrations while preserving Baiak-specific schema.
local function migrate1()
function onUpdateDatabase()
	logMigration("Updating database to version 64 (permanent PvP kill scores)")

	local function ensureColumn(tableName)
		local queryResult = db.storeQuery(
			"SELECT COUNT(*) AS `count` FROM `information_schema`.`COLUMNS`" ..
			" WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = '" .. tableName .. "'" ..
			" AND `COLUMN_NAME` = 'pvp_kills'"
		)
		local exists = queryResult and result.getNumber(queryResult, "count") > 0
		if queryResult then
			result.free(queryResult)
		end
		return exists or db.query(
			"ALTER TABLE `" .. tableName .. "` ADD COLUMN `pvp_kills` BIGINT UNSIGNED NOT NULL DEFAULT 0"
		)
	end

	if not ensureColumn("players") or not ensureColumn("guilds") then
		return false
	end

	-- Best-effort initial value from the death history still retained by this base.
	-- New kills are never lost when the short history is pruned.
	if not db.query([[
		UPDATE `players` AS `p`
		LEFT JOIN (
			SELECT `killed_by`, COUNT(*) AS `kills`
			FROM `player_deaths`
			WHERE `is_player` = 1
			GROUP BY `killed_by`
		) AS `d` ON `d`.`killed_by` = `p`.`name`
		SET `p`.`pvp_kills` = COALESCE(`d`.`kills`, 0)
	]]) then
		return false
	end

	return db.query([[
		UPDATE `guilds` AS `g`
		LEFT JOIN (
			SELECT `gm`.`guild_id`, SUM(`p`.`pvp_kills`) AS `kills`
			FROM `guild_membership` AS `gm`
			JOIN `players` AS `p` ON `p`.`id` = `gm`.`player_id`
			GROUP BY `gm`.`guild_id`
		) AS `s` ON `s`.`guild_id` = `g`.`id`
		SET `g`.`pvp_kills` = COALESCE(`s`.`kills`, 0)
	]])
end

	return onUpdateDatabase()
end
local function migrate2()
function onUpdateDatabase()
	logMigration("Updating database to version 64 (boss difficulty progression)")
	return db.query([[
		CREATE TABLE IF NOT EXISTS `player_boss_difficulty` (
			`player_id` INT NOT NULL,
			`boss_race_id` SMALLINT UNSIGNED NOT NULL,
			`unlocked_difficulty` INT UNSIGNED NOT NULL DEFAULT 1,
			`highest_defeated` INT UNSIGNED NOT NULL DEFAULT 0,
			`selected_difficulty` INT UNSIGNED NOT NULL DEFAULT 1,
			`bad_luck` INT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`player_id`, `boss_race_id`),
			CONSTRAINT `player_boss_difficulty_player_fk`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci
	]])
end

	return onUpdateDatabase()
end
function onUpdateDatabase()
	return migrate1() and migrate2()
end
