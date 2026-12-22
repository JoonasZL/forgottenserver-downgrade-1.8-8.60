-- Only creates tables. Nothing that already exists is changed, and running it twice is harmless.
function onUpdateDatabase()
	logMigration("Updating database to version 75 (Ascension)")
	local tables = {
[[
CREATE TABLE IF NOT EXISTS `ascension_seasons` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(64) NOT NULL,
  `starts_at` bigint NOT NULL,
  `ends_at` bigint NOT NULL,
  `closed_at` bigint NOT NULL DEFAULT '0',
  PRIMARY KEY (`id`),
  KEY `ascension_open_seasons` (`closed_at`,`ends_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
[[
CREATE TABLE IF NOT EXISTS `ascension_profiles` (
  `season_id` int unsigned NOT NULL,
  `player_id` int NOT NULL,
  `mode` tinyint unsigned NOT NULL COMMENT '1 = solo | 2 = guild',
  `guild_id` int unsigned NOT NULL DEFAULT '0',
  `guild_since` bigint NOT NULL DEFAULT '0',
  `changed_at` bigint NOT NULL,
  `revision` int unsigned NOT NULL,
  PRIMARY KEY (`season_id`,`player_id`),
  KEY `player_id` (`player_id`),
  CONSTRAINT `ascension_profiles_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
[[
CREATE TABLE IF NOT EXISTS `ascension_slots` (
  `season_id` int unsigned NOT NULL,
  `owner_type` tinyint unsigned NOT NULL COMMENT '1 = player | 2 = guild',
  `owner_id` int unsigned NOT NULL,
  `slot` tinyint unsigned NOT NULL,
  `bonus` tinyint unsigned NOT NULL,
  `unlocked` tinyint unsigned NOT NULL DEFAULT '0',
  `rerolls` int unsigned NOT NULL DEFAULT '0',
  `rerolled_at` bigint NOT NULL DEFAULT '0',
  `revision` int unsigned NOT NULL,
  `gold1` bigint unsigned NOT NULL DEFAULT '0',
  `gold2` bigint unsigned NOT NULL DEFAULT '0',
  `gold3` bigint unsigned NOT NULL DEFAULT '0',
  `gold4` bigint unsigned NOT NULL DEFAULT '0',
  `gold5` bigint unsigned NOT NULL DEFAULT '0',
  `items1` bigint unsigned NOT NULL DEFAULT '0',
  `items2` bigint unsigned NOT NULL DEFAULT '0',
  `items3` bigint unsigned NOT NULL DEFAULT '0',
  `items4` bigint unsigned NOT NULL DEFAULT '0',
  `items5` bigint unsigned NOT NULL DEFAULT '0',
  PRIMARY KEY (`season_id`,`owner_type`,`owner_id`,`slot`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
[[
CREATE TABLE IF NOT EXISTS `ascension_guilds` (
  `season_id` int unsigned NOT NULL,
  `guild_id` int unsigned NOT NULL,
  `members` int unsigned NOT NULL COMMENT 'highest eligible count of the season',
  PRIMARY KEY (`season_id`,`guild_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
[[
CREATE TABLE IF NOT EXISTS `ascension_contributors` (
  `season_id` int unsigned NOT NULL,
  `owner_type` tinyint unsigned NOT NULL,
  `owner_id` int unsigned NOT NULL,
  `player_id` int unsigned NOT NULL,
  `gold` bigint unsigned NOT NULL DEFAULT '0',
  `items` bigint unsigned NOT NULL DEFAULT '0',
  PRIMARY KEY (`season_id`,`owner_type`,`owner_id`,`player_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
[[
CREATE TABLE IF NOT EXISTS `ascension_history` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `season_id` int unsigned NOT NULL,
  `owner_type` tinyint unsigned NOT NULL,
  `owner_id` int unsigned NOT NULL,
  `player_id` int unsigned NOT NULL,
  `action` tinyint unsigned NOT NULL COMMENT '1 = contribution | 2 = reroll | 3 = mode switch',
  `slot` tinyint unsigned NOT NULL,
  `perk` tinyint unsigned NOT NULL,
  `bonus` tinyint unsigned NOT NULL,
  `gold` bigint unsigned NOT NULL,
  `items` bigint unsigned NOT NULL,
  `created_at` bigint NOT NULL,
  PRIMARY KEY (`id`),
  KEY `ascension_history_owner` (`season_id`,`owner_type`,`owner_id`,`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
[[
CREATE TABLE IF NOT EXISTS `ascension_stash` (
  `player_id` int NOT NULL,
  `item_id` smallint unsigned NOT NULL,
  `amount` bigint unsigned NOT NULL DEFAULT '0',
  PRIMARY KEY (`player_id`,`item_id`),
  CONSTRAINT `ascension_stash_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]],
	}
	for _, query in ipairs(tables) do
		if not db.query(query) then
			return false
		end
	end
	return true
end
