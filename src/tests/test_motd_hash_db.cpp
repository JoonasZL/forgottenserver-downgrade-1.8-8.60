// Regression test for the selective upstream fix to Game::saveMotdNum (forgottenserver-downgrade #90):
// the raw SHA-1 digest of the MOTD is escaped before it goes into the query.
// Needs a disposable MySQL database (TFS_TEST_DB_NAME=tfs_market_test_*); skipped (77) without one.

#include "../otpch.h"

#include "../configmanager.h"
#include "../database.h"
#include "../game.h"
#include "../tools.h"

#include "disposable_database.h"
#include "test_support.h"

#include <algorithm>
#include <cctype>

extern Game g_game;

namespace {

void ensureServerConfigTable()
{
	Database& db = Database::getInstance();
	CHECK(db.executeQuery("CREATE TABLE IF NOT EXISTS `server_config` (`config` VARCHAR(50) NOT NULL, "
	                      "`value` VARCHAR(256) NOT NULL DEFAULT '', UNIQUE(`config`)) ENGINE = InnoDB"));
}

std::string storedHash()
{
	DBResult_ptr result =
	    Database::getInstance().storeQuery("SELECT `value` FROM `server_config` WHERE `config` = 'motd_hash'");
	CHECK(result != nullptr);
	return std::string(result->getString("value"));
}

std::string upperHex(std::string_view motd)
{
	std::string hex = transformToSHA1Hex(motd);
	std::transform(hex.begin(), hex.end(), hex.begin(), [](unsigned char c) { return std::toupper(c); });
	return hex;
}

// A MOTD whose raw digest holds the given byte, found by trying numbered MOTDs.
std::string motdWithDigestByte(char byte)
{
	for (int i = 0; i < 1'000'000; ++i) {
		std::string motd = "Baiak Black MOTD " + std::to_string(i);
		if (transformToSHA1(motd).find(byte) != std::string::npos) {
			return motd;
		}
	}
	CHECK(false);
	return {};
}

void saveAndReload(const std::string& motd)
{
	ConfigManager::setString(ConfigManager::MOTD, motd);
	g_game.loadMotdNum();
	const uint32_t number = g_game.getMotdNum();
	g_game.saveMotdNum();

	// The digest is stored as the same uppercase hex text HEX() always produced.
	CHECK(storedHash() == upperHex(motd));

	// At the next boot the same MOTD keeps its number.
	g_game.loadMotdNum();
	CHECK(g_game.getMotdNum() == number);
	CHECK(g_game.getMotdHash() == transformToSHA1(motd));
}

} // namespace

TEST_CASE(motd_hash_is_saved_whatever_bytes_its_digest_holds)
{
	connectDisposableDatabase();
	ensureServerConfigTable();

	saveAndReload("Welcome to Baiak Black!");
	saveAndReload("");
	saveAndReload("Bem-vindo ao Baiak Black: ação, poções e 'aspas' \\ barras");
	saveAndReload(motdWithDigestByte('\''));
	saveAndReload(motdWithDigestByte('\\'));
	saveAndReload(motdWithDigestByte('\0'));
	saveAndReload(motdWithDigestByte('"'));
}

TEST_CASE(a_changed_motd_gets_a_new_number)
{
	connectDisposableDatabase();
	ensureServerConfigTable();

	saveAndReload("first MOTD");
	const uint32_t number = g_game.getMotdNum();
	ConfigManager::setString(ConfigManager::MOTD, "second MOTD");
	g_game.loadMotdNum();
	CHECK(g_game.getMotdNum() == number + 1);
}

int main()
{
	if (!std::getenv("TFS_TEST_DB_NAME")) {
		std::cout << "[SKIP] TFS_TEST_DB_NAME is required for real MySQL integration tests\n";
		return 77;
	}
	return tfs::tests::run();
}
