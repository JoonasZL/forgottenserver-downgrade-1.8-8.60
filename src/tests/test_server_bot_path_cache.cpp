#include "server_bot_path_cache.h"
#include <cassert>
#include <iostream>
int main() {
 ServerBotPathCache cache;
 ServerBotPathCache::Key key{1,0,0,Position(100,100,7),Position(105,105,7)};
 assert(!cache.find(key,100));
 cache.store(key,true,100); assert(cache.find(key,100)==true);
 auto changed=key; changed.origin.x++; assert(!cache.find(changed,100));
 changed=key; changed.target.y++; assert(!cache.find(changed,100));
 changed=key; changed.originInstance++; assert(!cache.find(changed,100));
 changed=key; changed.targetInstance++; assert(!cache.find(changed,100));
 assert(cache.find(key,1099)==true); assert(!cache.find(key,1100));
 cache.store(key,false,1100); assert(cache.find(key,1101).has_value() && !*cache.find(key,1101));
 cache.clear(); assert(!cache.find(key,1101));
 for (uint32_t id=1; id<=8; ++id) { auto k=key; k.targetId=id; cache.store(k,true,2000+id); }
 auto newest=key; newest.targetId=9; cache.store(newest,false,2010);
 assert(!cache.find(key,2011)); assert(cache.find(newest,2011)==false);
 for (uint32_t id=10; id<100000; ++id) { auto k=key; k.targetId=id; cache.store(k,true,id+3000); }
 cache.clear(); assert(!cache.find(newest,103000));
 std::cout << "PATH_CACHE_OK: expiry, positions, instances, negative hits, bounded eviction and reset\n";
}
