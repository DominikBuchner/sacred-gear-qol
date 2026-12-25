-- Always on: the self buffs ticked in the panel (F4) are cast again on the hero you play as soon as what they gave has
-- run out and the game's cooldown is over; with several to cast, the one highest in the panel goes first. Single player
-- only.
--
-- The rules (which arts can be kept up, the Dwarf's Entrench, the Daemon's flight and forms, casts the game drops) are
-- those of the companions' "Always on" (kirides/sacred-gear-mods, src/companions/ai.lua).
local W, ui = gear.world, gear.ui

local EVERY = 0.1
local BETWEEN = 2           -- seconds between two orders
local CAST_SECONDS = 8      -- the longest a cast may take to arrive
local IDLE_SECONDS = 1      -- not casting this long after an order: the game dropped it
local MOVING_IDLE_SECONDS = 0.45   -- the same out of a walk or a fight: order again while the hero still stands
local STAND_SECONDS = 0.5   -- "when the hero stands": standing this long
local MAX_RELEASE = 4       -- the longest the held button is kept from the game, whatever still waits to be cast
local PRESS_CHECK = 0.3     -- after giving the button back: still standing then, press once more
local LBUTTON = 1           -- the left mouse button's virtual key code
local RESUME_SECONDS = 0.15  -- the soonest the held button is given back to the game after a cast

local NEVER = {[1] = true, [4] = true, [10] = true, [36] = true, [46] = true, [1021] = true, [1023] = true,
    [1028] = true, [1029] = true, [1034] = true}        -- shape changes, teleports, time stops ...
local HEALING = {[7] = true, [42] = true}
local VAMPIRE_FORM = 1022
local ENTRENCH, ENTRENCH_RANGE = 57, 3 * (W.TILE or 64)   -- roots the Dwarf: only with an enemy near
local SOAR, DESCENT, SOAR_MIN = 1094, 1091, 15
local FORM_GROUP = {[SOAR] = true, [1097] = true, [1098] = true, [1099] = true, [1100] = true}    -- one replaces another
local NEEDS_FORM = {[DESCENT] = SOAR, [1101] = 1099, [1102] = 1098, [1103] = 1100}
local MARK_EFFECT, SUN_EFFECT = 34, 22     -- every cast's entry; the Vampiress's daylight timer (belongs to no art)

local store = gear.store.game('buffs.json', {on = {}, order = {}})

local ordered_at, busy_at, idle_since, flying_since, pending
local pressed_at            -- the button was given back, not yet seen to move the hero
local released_at           -- the game was told the held button is up, since then
local cast_at, tries = {}, {}

local function log(text)
    if gear.log then gear.log('always on: ' .. text) end
end

local function reset()
    ordered_at, busy_at, idle_since, flying_since, pending, released_at, pressed_at = nil, nil, nil, nil, nil, nil, nil
    cast_at, tries = {}, {}
end

local function setting(id, default)
    local v = gear.settings.get(id)
    if v == nil then return default end
    return v
end

local function record(id) return gear.data.abilities[id] end

local function name_of(id)
    local rec = record(id)
    return rec and rec.name_text and gear.text.get(rec.name_text) or ('#' .. id)
end

-- The companions' filter: only what a hero casts on themself.
local function self_buff(id)
    if NEVER[id] or HEALING[id] or id == VAMPIRE_FORM then return false end
    local rec = record(id)
    local mode = rec and rec.target_mode
    return mode == 2 or mode == 5
end

-- The ticked arts of this hero's class (a new table is made on the first tick of one).
local function ticked(hero)
    local class = hero:class() or '?'
    store.data.on[class] = store.data.on[class] or {}
    return store.data.on[class]
end

local function toggle(hero, id)
    local on, key = ticked(hero), tostring(id)
    if on[key] then
        on[key] = nil
    else
        if FORM_GROUP[id] then
            for other in pairs(FORM_GROUP) do on[tostring(other)] = nil end
        end
        on[key] = true
    end
    store:changed()
end

-- The hero's self buffs in the order of the panel: the ones moved with the arrows first, new ones behind them.
local function buffs_of(hero, abilities)
    local rank = {}
    for i, id in ipairs(store.data.order[hero:class() or '?'] or {}) do rank[id] = i end
    local list = {}
    for _, a in ipairs(abilities) do
        if self_buff(a.id) then list[#list + 1] = a end
    end
    table.sort(list, function(a, b)
        local ra, rb = rank[a.id] or 1000, rank[b.id] or 1000
        if ra ~= rb then return ra < rb end
        return a.id < b.id
    end)
    return list
end

local function move(hero, list, i, step)
    if not list[i + step] then return end
    list[i], list[i + step] = list[i + step], list[i]
    local order = {}
    for k, a in ipairs(list) do order[k] = a.id end
    store.data.order[hero:class() or '?'] = order
    store:changed()
end

-- Seconds left of what an art has put on the hero, and of that without the mark every cast leaves.
local function left_of(effects, id)
    local left, real = 0, 0
    for _, e in ipairs(effects) do
        if e.source == id and e.effect ~= SUN_EFFECT then
            left = math.max(left, e.scale)
            if e.effect ~= MARK_EFFECT then real = math.max(real, e.scale) end
        end
    end
    return left, real
end

local function enemy_near(hero, radius)
    local x, y, layer = hero:position()
    for _, e in ipairs(W.creatures_near(x, y, radius, {layer = layer, limit = 24})) do
        if not e:is_hero() and not e:is_dead() and hero:is_enemy(e) then return true end
    end
    return false
end

-- True while the last order is still on its way. A cast that never arrived is tried again (twice at most).
local function waiting(hero, effects, now)
    local p = pending
    if not p then return false end
    local _, real = left_of(effects, p.id)
    local a = hero:ability(p.id)
    if real > p.left + 0.5 or (a and (a.regen or 0) > 0.05) then
        log(('cast %d arrived'):format(p.id))
        pending, tries[p.id] = nil, nil
        return false
    end
    local idle = p.moving and MOVING_IDLE_SECONDS or IDLE_SECONDS
    if now - p.at < CAST_SECONDS and now - math.max(busy_at or p.at, p.at) < idle then return true end
    pending = nil
    log(('cast %d did not arrive (hero: %s)'):format(p.id, tostring(hero:action())))
    -- broken off by the player's own orders: try again, as often as it takes
    if p.moving then cast_at[p.id], ordered_at = nil, nil return false end
    tries[p.id] = (tries[p.id] or 0) + 1
    if tries[p.id] <= 2 then cast_at[p.id] = nil else tries[p.id] = nil end
    return false
end

local function may_cast(hero, a, effects, now)
    if not a.ready or (a.regen or 0) > 0.05 then return false end
    if now - (cast_at[a.id] or -1000) < (a.regen_max or 0) then return false end   -- spells look ready while they regenerate
    if left_of(effects, a.id) > 0 then return false end   -- not before the old one is gone: the game drops such a cast
    if a.id == ENTRENCH and not enemy_near(hero, ENTRENCH_RANGE) then return false end
    if FORM_GROUP[a.id] and flying_since then return false end   -- a form cast in flight grounds the Daemon
    local form = NEEDS_FORM[a.id]
    if form and left_of(effects, form) <= 0 then return false end
    if a.id == DESCENT and not (flying_since and now - flying_since >= SOAR_MIN) then return false end
    return true
end

-- A held left button keeps giving walk and attack orders, which break off a cast: the game is told the button is up,
-- and down again once the cast is through (if the player still holds it).
local function resume(action, now)
    if not released_at or pending or action == 'ability' or action == 'busy' or now - released_at < RESUME_SECONDS then return end
    released_at = nil
    if ui.key_down(LBUTTON) then
        if gear.game.left_held then
            gear.game.left_held(true)
            pressed_at = now
        else
            gear.game.cursor_click(true)
        end
        log('held button given back')
    end
end

-- The game sometimes lets a press go by right after a cast: if the hero still stands with the button held, press again.
local function check_press(action, now)
    if not pressed_at or now - pressed_at < PRESS_CHECK then return end
    pressed_at = nil
    if action == 'idle' and ui.key_down(LBUTTON) then
        gear.game.left_held(false)
        gear.game.left_held(true)
        log('held button pressed again')
    end
end

local function cast(hero, id, effects, action, moving)
    local _, real = left_of(effects, id)
    -- a walk or a swing in progress would swallow the cast (as the companions do: stop first)
    if moving then hero:order_stop() end
    local ok, err = hero:order_ability(id, hero)
    log(('order %d (hero: %s): %s'):format(id, tostring(action), ok and 'taken' or tostring(err)))
    if not ok then return end
    local now = gear.time()
    ordered_at, busy_at = now, nil
    cast_at[id] = now
    -- with the button released the player still wants to walk on: the second order counts as one out of a walk too
    pending = {id = id, at = now, left = real, moving = moving or released_at ~= nil}
end

local function tick()
    local hero = W.hero()
    if not hero then return end
    local now = gear.time()
    local action = hero:action()
    if action == 'ability' or action == 'busy' then busy_at = now end
    if action == 'idle' then idle_since = idle_since or now else idle_since = nil end
    check_press(action, now)
    if released_at and now - released_at > MAX_RELEASE then pending = nil resume(action, now) end
    -- can_save: a living hero, single player, and the game itself shown (no menu, window drawn alone or cinematic)
    if not setting('enabled', true) or not gear.game.can_save() then resume(action, now) return end
    local effects = hero:effects() or {}
    if left_of(effects, SOAR) > 0 then flying_since = flying_since or now else flying_since = nil end
    local abilities = hero:abilities() or {}
    for _, a in ipairs(abilities) do
        if (a.regen or 0) > 0.05 then cast_at[a.id] = nil end   -- the game keeps this cooldown itself
    end
    if waiting(hero, effects, now) then return end
    -- with the button released, several buffs go one after the other: it is given back once nothing is left to cast
    if ordered_at and not released_at and now - ordered_at < BETWEEN then return end
    if setting('when', 'idle') == 'idle' then
        if not (idle_since and now - idle_since >= STAND_SECONDS) then return end
    elseif action == 'ability' or action == 'busy' then
        return
    end
    local on, best = ticked(hero), nil
    for _, a in ipairs(buffs_of(hero, abilities)) do
        if on[tostring(a.id)] and may_cast(hero, a, effects, now) then
            best = a
            break
        end
    end
    if not best then resume(action, now) return end
    local moving = action == 'walking' or action == 'attacking'
    if moving and ui.key_down(LBUTTON) then
        -- Sacred Gear from 0.33 can end the walk itself; before, the click event is all there is, and the game often
        -- walks on and breaks the cast off
        if gear.game.left_held then gear.game.left_held(false) else gear.game.cursor_click(false) end
        released_at, ordered_at, pressed_at = now, now, nil
        log('held button released for a cast')
        gear.after(0.06, function() cast(hero, best.id, effects, action, moving) end)
    else
        cast(hero, best.id, effects, action, moving)
    end
end

gear.every(EVERY, tick)
gear.on('session.start', reset)

---------------------------------------------------------------------------------------------------------------
-- The panel: the hero's self buffs with a box each.
---------------------------------------------------------------------------------------------------------------
local ROW, WIDTH = 24, 320

-- Whether the panel is open is the layout's to keep (its X closes it there too); closed until F4 is pressed.
ui.show_panel('buffs', false)
gear.keys.on('panel', function() ui.toggle_panel('buffs') end)

gear.on('draw', gear.guard('draw', function(state)
    if not state or state.mode ~= 'game' or state.exclusive or not ui.panel_open('buffs') then return end
    local hero = W.hero()
    if not hero then return end
    local list = buffs_of(hero, hero:abilities() or {})
    local p = ui.panel('buffs', 'Always on', 40, 160, WIDTH, 50 + ROW * math.max(1, #list), {layer = 'top'})
    if not p.open then return end
    local x, y = p.content_x + 4, p.content_y + 4
    if #list == 0 then
        ui.text('This hero knows no buffs.', x, y, {layer = 'top'})
        return
    end
    local on = ticked(hero)
    for i, a in ipairs(list) do
        local changed = ui.checkbox('buff' .. a.id, x, y + (i - 1) * ROW,
            ('%s (level %d)'):format(name_of(a.id), a.level + a.bonus), on[tostring(a.id)] == true, {layer = 'top'})
        if changed then toggle(hero, a.id) end
        local right, top = p.content_x + p.content_w - 4, y + (i - 1) * ROW
        if ui.button('up' .. a.id, right - 44, top, 20, 20, '▲', {layer = 'top', enabled = i > 1}) then move(hero, list, i, -1) end
        if ui.button('down' .. a.id, right - 22, top, 20, 20, '▼', {layer = 'top', enabled = i < #list}) then move(hero, list, i, 1) end
    end
end))
