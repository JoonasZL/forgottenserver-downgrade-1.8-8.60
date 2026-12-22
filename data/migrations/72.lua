function onUpdateDatabase()
	logMigration("Updating database to version 73 (Battle Pass Deluxe entitlements)")
	return db.query([=[
CREATE TABLE IF NOT EXISTS `battlepass_deluxe` (
  `player_id` INT NOT NULL,
  `season` VARCHAR(96) NOT NULL,
  `paid_coins` BIGINT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (`player_id`, `season`),
  FOREIGN KEY (`player_id`) REFERENCES `players`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4;
]=])
end
