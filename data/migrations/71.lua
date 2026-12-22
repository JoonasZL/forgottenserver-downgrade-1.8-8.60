function onUpdateDatabase()
	logMigration("Updating database to version 72 (weekly Task Hunt summary)")
	local column = db.storeQuery([[SELECT 1 FROM information_schema.COLUMNS
		WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'player_weekly_tasks'
		AND COLUMN_NAME = 'previous_week_summary']])
	if column then
		result.free(column)
		return true
	end
	return db.query("ALTER TABLE `player_weekly_tasks` ADD COLUMN `previous_week_summary` TEXT DEFAULT NULL")
end
