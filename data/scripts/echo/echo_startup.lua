-- Reconfigure at script load as well as first startup. This makes /reload scripts
-- replace the old runtime state instead of leaving stale raids or callbacks.
if not configManager.getBoolean(configKeys.ECHO_RAID_SYSTEM_ENABLED)
	or not configManager.getBoolean(configKeys.BESTIARY_SYSTEM_ENABLED) then
	return
end

-- A restored database can already be marked as migrated while missing the
-- Echo Warden reward table. Keep this idempotent schema guard at startup so
-- first-kill Charm rewards never spam SQL errors or silently fail.
if not db.query([[
	CREATE TABLE IF NOT EXISTS `player_echo_warden_rewards` (
		`player_id` INT NOT NULL,
		`raceid` SMALLINT UNSIGNED NOT NULL,
		PRIMARY KEY (`player_id`, `raceid`),
		CONSTRAINT `fk_player_echo_warden_rewards_player`
			FOREIGN KEY (`player_id`) REFERENCES `players` (`id`) ON DELETE CASCADE
	) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4
]]) then
	logError("[EchoRaid] Unable to create player_echo_warden_rewards; Echo Raid remains disabled.")
	return
end

if not Game.configureEchoRaid(EchoConfig) then
	logError("[EchoRaid] Configuration validation failed; subsystem remains disabled.")
end
