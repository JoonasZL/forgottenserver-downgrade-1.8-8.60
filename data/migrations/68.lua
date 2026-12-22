-- Apply the two version-compatible migrations while preserving Baiak-specific schema.
local function migrate1()
function onUpdateDatabase()
    logMigration("Updating database to version 69 (50 guild levels and persistent PvP cooldown)")

    local column = db.storeQuery([[SELECT COUNT(*) AS `count` FROM `information_schema`.`COLUMNS`
        WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` = 'guilds'
        AND `COLUMN_NAME` = 'hunt_xp_remainder']])
    local hasColumn = column and result.getNumber(column, "count") > 0
    if column then result.free(column) end
    if not hasColumn and not db.query([[ALTER TABLE `guilds`
        ADD COLUMN `hunt_xp_remainder` BIGINT UNSIGNED NOT NULL DEFAULT 0]]) then
        return false
    end

    if not db.query([[CREATE TABLE IF NOT EXISTS `guild_level_pvp_cooldowns` (
        `victim_guid` INT UNSIGNED NOT NULL,
        `cooldown_until` BIGINT UNSIGNED NOT NULL,
        PRIMARY KEY (`victim_guid`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]]) then
        return false
    end

    -- The standalone SQL may have prepared an older database whose numbered
    -- migration chain has gaps. In that case the old curve was mapped already.
    if hasColumn then
        return true
    end

    -- Preserve each guild's level and its approximate progress within that
    -- level when moving from the old ten-level curve to the fifty-level curve.
    local oldFloor = {0, 50, 230, 350, 480, 650, 780, 840, 940, 999}
    local oldCeiling = {50, 230, 350, 480, 650, 780, 840, 940, 999, 1000}
    local guilds = db.storeQuery("SELECT `id`, `level`, `experience` FROM `guilds`")
    if not guilds then
        return true
    end
    local rows = {}
    repeat
        rows[#rows + 1] = {
            id = result.getNumber(guilds, "id"),
            level = result.getNumber(guilds, "level"),
            experience = result.getNumber(guilds, "experience")
        }
    until not result.next(guilds)
    result.free(guilds)
    for _, row in ipairs(rows) do
        local id = row.id
        local level = math.max(1, math.min(50, row.level))
        local experience = row.experience
        local minimum = 50 * (level - 1) * (level - 1)
        local mapped = math.max(minimum, experience)
        if level == 10 then
            mapped = minimum
        elseif level < 10 then
            local range = oldCeiling[level] - oldFloor[level]
            local fraction = math.max(0, math.min(1,
                (experience - oldFloor[level]) / range))
            local nextThreshold = 50 * level * level
            mapped = math.floor(minimum + fraction * (nextThreshold - minimum))
            if level < 50 then mapped = math.min(mapped, nextThreshold - 1) end
        end
        if not db.query(string.format(
            "UPDATE `guilds` SET `level` = %d, `experience` = %d WHERE `id` = %d",
            level, mapped, id)) then
            return false
        end
    end
    return true
end

	return onUpdateDatabase()
end
local function migrate2()
function onUpdateDatabase()
	logMigration("Updating database to version 69 (durable Market deliveries)")
	if not db.query([[
		CREATE TABLE IF NOT EXISTS `market_delivery_pending` (
			`id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
			`event_key` VARCHAR(128) NOT NULL,
			`offer_id` INT UNSIGNED NOT NULL,
			`player_id` INT NOT NULL,
			`depot_id` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`itemtype` SMALLINT UNSIGNED NOT NULL DEFAULT 0,
			`amount` INT UNSIGNED NOT NULL DEFAULT 0,
			`attributes` LONGBLOB NOT NULL,
			`bank_credit` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			`state` ENUM('pending', 'applied') NOT NULL DEFAULT 'pending',
			`created_at` BIGINT UNSIGNED NOT NULL,
			`applied_at` BIGINT UNSIGNED NULL,
			PRIMARY KEY (`id`),
			UNIQUE KEY `uq_market_delivery_event` (`event_key`),
			KEY `idx_market_delivery_player_state` (`player_id`, `state`, `id`),
			CONSTRAINT `fk_market_delivery_player`
				FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_bin
	]]) then
		logMigration("Failed to create market_delivery_pending")
		return false
	end
	return true
end

	return onUpdateDatabase()
end
function onUpdateDatabase()
	return migrate1() and migrate2()
end
