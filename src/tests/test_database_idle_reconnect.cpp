// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

// Regression tests for idle MySQL connections closed by wait_timeout.
//
// The bug these cover (Baiak Black, 2026-12-13): a thread-pool connection stayed
// idle longer than wait_timeout. MySQL 8.0.24+ answers the next statement with
// ER_CLIENT_INTERACTION_TIMEOUT (4031) instead of 2006/2013, which the reconnect
// path did not recognise. The async player save failed at START TRANSACTION and
// SaveManager quarantined a healthy character (stage=async-flush).
//
// Skipped unless TFS_TEST_DB_* is set. The schema must be disposable and its name
// must start with "tfs_test_"; the tests create no tables:
//
//   TFS_TEST_DB_HOST=127.0.0.1 TFS_TEST_DB_USER=tfs TFS_TEST_DB_PASS=secret
//   TFS_TEST_DB_NAME=tfs_test_idle ./test_database_idle_reconnect

#include "../otpch.h"

#include "../configmanager.h"
#include "../database.h"

#include <chrono>
#include <cstdlib>
#include <iostream>
#include <thread>

#include "test_support.h"

namespace {

const char* envOrNull(const char* name)
{
	const char* value = std::getenv(name);
	return (value && *value) ? value : nullptr;
}

bool connectTestDatabase()
{
	static const bool connected = [] {
		const char* host = envOrNull("TFS_TEST_DB_HOST");
		const char* user = envOrNull("TFS_TEST_DB_USER");
		const char* name = envOrNull("TFS_TEST_DB_NAME");
		if (!host || !user || !name || !std::string_view{name}.starts_with("tfs_test_")) {
			return false;
		}
		const char* pass = std::getenv("TFS_TEST_DB_PASS");
		const char* port = envOrNull("TFS_TEST_DB_PORT");
		ConfigManager::setString(ConfigManager::MYSQL_HOST, host);
		ConfigManager::setString(ConfigManager::MYSQL_USER, user);
		ConfigManager::setString(ConfigManager::MYSQL_PASS, pass ? pass : "");
		ConfigManager::setString(ConfigManager::MYSQL_DB, name);
		ConfigManager::setString(ConfigManager::MYSQL_SOCK, "");
		ConfigManager::setInteger(ConfigManager::SQL_PORT, port ? std::atoi(port) : 3306);
		return Database::getInstance().connect();
	}();
	return connected;
}

// Makes the server close this thread's connection the same way the production
// wait_timeout did, without waiting eight hours.
void expireIdleConnection(Database& db)
{
	CHECK(db.executeQuery("SET SESSION wait_timeout = 1"));
	std::this_thread::sleep_for(std::chrono::seconds(3));
}

} // namespace

// The core regression: START TRANSACTION on an expired connection must reconnect.
TEST_CASE(test_begin_transaction_reconnects_after_idle_timeout)
{
	if (!connectTestDatabase()) {
		std::cout << "  skipped: TFS_TEST_DB_* not set\n";
		return;
	}
	Database& db = Database::getInstance();
	expireIdleConnection(db);

	CHECK(db.beginTransaction());
	CHECK(db.isInTransaction());
	auto result = db.storeQuery("SELECT 1 AS `value`");
	CHECK(result && result->getNumber<int>("value") == 1);
	CHECK(db.rollback());
	CHECK(!db.isInTransaction());
}

// DBTransaction is what the async player flush and the save WAL use.
TEST_CASE(test_db_transaction_begin_reconnects_after_idle_timeout)
{
	if (!connectTestDatabase()) {
		std::cout << "  skipped: TFS_TEST_DB_* not set\n";
		return;
	}
	Database& db = Database::getInstance();
	expireIdleConnection(db);

	DBTransaction transaction;
	CHECK(transaction.begin());
	CHECK(transaction.commit());
}

// Login and other reads used to fail once per idle connection.
TEST_CASE(test_store_query_reconnects_after_idle_timeout)
{
	if (!connectTestDatabase()) {
		std::cout << "  skipped: TFS_TEST_DB_* not set\n";
		return;
	}
	Database& db = Database::getInstance();
	expireIdleConnection(db);

	auto result = db.storeQuery("SELECT 2 AS `value`");
	CHECK(result && result->getNumber<int>("value") == 2);
}

// The save protections depend on this: a connection lost inside a transaction
// must fail instead of reconnecting and running the rest outside the transaction.
TEST_CASE(test_idle_timeout_inside_transaction_is_not_retried)
{
	if (!connectTestDatabase()) {
		std::cout << "  skipped: TFS_TEST_DB_* not set\n";
		return;
	}
	Database& db = Database::getInstance();
	CHECK(db.beginTransaction());
	expireIdleConnection(db);

	CHECK(!db.executeQuery("SELECT 1"));
	CHECK(!db.storeQuery("SELECT 1"));
	(void)db.rollback(); // the server already discarded the transaction
	CHECK(!db.isInTransaction());

	// Outside the transaction the connection recovers again.
	auto result = db.storeQuery("SELECT 3 AS `value`");
	CHECK(result && result->getNumber<int>("value") == 3);
}

TFS_TEST_MAIN()
