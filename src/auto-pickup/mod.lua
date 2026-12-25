---@type GearModManifest
return {
    id = 'auto-pickup',
    name = 'Auto pickup',
    version = '0.1.0',
    author = 'DominikBuchner',
    recommended = {'lootfilter'},    -- its rules decide what is left lying
    description = 'Items near the hero go into the backpack by themselves. With the Loot filter, only the items it keeps.',
    config = {
        enabled = true,
        range = 10,         -- tiles around the hero
    },
    settings = {
        {id = 'enabled', type = 'bool', label = 'Auto pickup on', default = true},
        {id = 'range', type = 'number', label = 'Range (tiles)', min = 1, max = 40, step = 1, default = 10},
    },
}
