local Slot = require('data/scripts/magic-roulette-master/lib/classes/slot')
return {slots = {
  -- Kept in this file for module compatibility; all options now share one horizontal reel.
  [17324] = Slot {kind='items', needItem={id=2972,count=1}, tilesPerSlot=12,
    startOffset=-6, centerPosition=Position(46,127,5)},
}}
