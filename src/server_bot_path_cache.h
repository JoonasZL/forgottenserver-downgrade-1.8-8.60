// Dispatcher-owned, fixed-size value cache. Never retains a Creature pointer.
#ifndef FS_SERVER_BOT_PATH_CACHE_H
#define FS_SERVER_BOT_PATH_CACHE_H
#include "position.h"
#include <algorithm>
#include <array>
#include <cstdint>
#include <optional>

class ServerBotPathCache {
public:
 struct Key {
  uint32_t targetId;
  uint32_t originInstance;
  uint32_t targetInstance;
  Position origin;
  Position target;
  bool operator==(const Key&) const = default;
 };
 std::optional<bool> find(const Key& key, int64_t now) const {
  for (const auto& e : entries) {
   if (e.expiresAt > now && e.key == key) return e.reachable;
  }
  return std::nullopt;
 }
 void store(const Key& key, bool reachable, int64_t now) {
  auto slot = std::find_if(entries.begin(), entries.end(), [&](const Entry& e) { return e.key == key; });
  if (slot == entries.end()) slot = std::min_element(entries.begin(), entries.end(),
   [](const Entry& a, const Entry& b) { return a.expiresAt < b.expiresAt; });
  *slot = Entry{key, now + 1000, reachable};
 }
 void clear() { entries = {}; }
 static constexpr size_t capacity = 8;
private:
 struct Entry { Key key{}; int64_t expiresAt = 0; bool reachable = false; };
 std::array<Entry, capacity> entries{};
};
#endif
