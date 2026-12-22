local function exists(query)
	local rows = db.storeQuery(query)
	if not rows then return false end
	result.free(rows)
	return true
end

function onUpdateDatabase()
	logMigration("Updating database to version 74 (Magic Roulette public history)")
	if not exists([[SELECT 1 FROM information_schema.COLUMNS
		WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'roulette_plays' AND COLUMN_NAME = 'award_received']])
		and not db.query("ALTER TABLE roulette_plays ADD COLUMN award_received TINYINT(1) NULL") then
		return false
	end
	if not exists([[SELECT 1 FROM information_schema.STATISTICS
		WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'roulette_plays' AND INDEX_NAME = 'roulette_global_delivery']])
		and not db.query("ALTER TABLE roulette_plays ADD INDEX roulette_global_delivery (status, updated_at, id)") then
		return false
	end
	return true
end
