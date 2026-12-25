-- Auto pickup: items lying near the hero move into the backpack (creature:pickup, no walking). Single player only.
--
-- What to leave lying is not decided here: the game's pickup turns down the items other mods block
-- (gear.world.pickup_rules, the Loot filter). An item is only tried once it has lain there for DELAY seconds, so the
-- filter has seen it first.
--
-- What the player put down stays down: every item seen on the hero (backpack, worn, weapon slots) or in the chest is
-- remembered and left alone when it lies in the world afterwards.
local EVERY = 0.25
local DELAY = 0.75      -- seconds an item lies before the first try
local RETRY = 5         -- seconds before an item that did not move is tried again

-- Only these are taken. Objects the game counts as items without being something to carry (the chest a new hero starts
-- next to) are of no known category and stay where they are.
local TAKE = {gold = true, weapon = true, armor = true, shield = true, jewelry = true, potion = true, rune = true,
    scroll = true, special = true}

local W, inv = gear.world, gear.inv

local owned = {}        -- item id -> type: items the player has had
local seen = {}         -- item id -> {type, at}: since when it lies in range
local tried = {}        -- item id -> time of the last try

local function setting(id, default)
    local v = gear.settings.get(id)
    if v == nil then return default end
    return v
end

local function own(it)
    if it and it.id then owned[it.id] = it.type end
end

local function track(hero)
    -- ids are used again once an item is gone
    for id in pairs(owned) do
        if not W.item(id) then owned[id] = nil end
    end
    for _, which in ipairs({'backpack', 'chest'}) do
        local c = inv.container(which)
        if c then
            for _, it in ipairs(c:items()) do own(it) end
        end
    end
    for _, worn in ipairs(hero:equipment() or {}) do own(worn.item) end
    local weapons = hero:weapon_slots()
    for _, slot in pairs(weapons and weapons.slots or {}) do
        own(slot.main)
        own(slot.off)
    end
end

local noted = {}        -- item type -> true: written to the log once

local function note(it, taken)
    if noted[it.type] then return end
    noted[it.type] = true
    gear.log(string.format('%s: item %d, type %d %s, kind %d, category %s', taken and 'takes' or 'leaves', it.id,
        it.type, tostring(it.type_name), it.kind or -1, tostring(it.category)))
end

local function has_room(backpack, it)
    if it.gold then return true end
    local w, h = inv.size(it.id)
    return w ~= nil and backpack:free_spot(w, h) ~= nil
end

local function tick()
    local hero = W.hero()
    if not hero then return end
    track(hero)             -- also while off: what the player has had must be known later
    if not setting('enabled', true) or gear.mp.mode() ~= 'single' or (hero:hp() or 0) <= 0 then
        seen = {}
        return
    end
    local backpack = inv.container('backpack')
    if not backpack then return end
    local x, y, layer = hero:position()
    local now = gear.time()
    local near = {}
    for _, it in ipairs(W.items_near(x, y, setting('range', 10) * W.TILE, {layer = layer, limit = 512})) do
        local s = seen[it.id]
        if not s or s.type ~= it.type then s = {type = it.type, at = now} end
        near[it.id] = s
        if now - s.at >= DELAY and owned[it.id] ~= it.type and now - (tried[it.id] or -RETRY) >= RETRY then
            if not TAKE[it.category] then
                note(it, false)
            elseif has_room(backpack, it) then
                note(it, true)
                tried[it.id] = now
                hero:pickup(it.id)
            end
        end
    end
    seen = near
end

gear.every(EVERY, tick)
gear.on('session.start', function() owned, seen, tried = {}, {}, {} end)
