// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#ifndef FS_SERVER_BOT_TIMING_H
#define FS_SERVER_BOT_TIMING_H

#include <chrono>
#include <cstdint>

namespace ServerBotTiming {
inline int64_t now(std::chrono::steady_clock::time_point time = std::chrono::steady_clock::now())
{
	return std::chrono::duration_cast<std::chrono::milliseconds>(time.time_since_epoch()).count();
}

// A stalled dispatcher can release many overdue jobs in the same wake. Spread
// their next checks without changing the cadence of jobs that ran on time.
constexpr int64_t rearmDelay(int64_t deadline, int64_t finishedAt, uint32_t playerId)
{
	return finishedAt - deadline >= 50 ? (static_cast<uint64_t>(playerId) * 1543) % 41 : 0;
}
} // namespace ServerBotTiming

#endif
