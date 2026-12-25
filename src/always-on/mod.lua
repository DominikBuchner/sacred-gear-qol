---@type GearModManifest
return {
    id = 'always-on',
    name = 'Always on',
    version = '0.1.1',
    author = 'DominikBuchner',
    description = 'Keeps the buffs you tick on the hero you play: each is cast again once it has run out. F4.',
    config = {
        enabled = true,
        when = 'idle',
    },
    settings = {
        {id = 'enabled', type = 'bool', label = 'Always on', default = true},
        {id = 'when', type = 'choice', label = 'Cast', default = 'idle',
            choices = {{value = 'idle', label = 'When the hero stands'}, {value = 'ready', label = 'At once, breaking off the current action'}}},
    },
    keys = {
        {id = 'panel', label = 'Choose the buffs', default = 'f4'},
    },
}
