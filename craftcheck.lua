--[[
CraftCheck v1.3.3
Recipe-list based inventory checker for FFXI crafting (Windower 4).

Commands:
  //cc list                     list recipes
  //cc <recipe> [count]         check one recipe (default count 1)
  //cc add <name> = item xN, item xN   add/replace a recipe
  //cc del <name>               delete a recipe
  //cc update                   check GitHub for an update now
  //cc update auto on|off       daily auto-update on/off
  //cc help

Recipes live in data/recipes.lua and can be edited by hand.
Scans inventory and all accessible bags (safe, storage, locker,
satchel, sack, case, wardrobes). Matches on res.items enl (full name),
falling back to en (short name).
]]

_addon.name = 'CraftCheck'
_addon.author = 'Bruno'
_addon.version = '1.3.3'
_addon.commands = {'craftcheck', 'cc'}

-- GitHub auto-update (updater.lua, shared module). Stub fallback so a
-- missing/broken updater never stops CraftCheck loading.
local updater_ok, updater = pcall(dofile, windower.addon_path .. 'updater.lua')
if not updater_ok or type(updater) ~= 'table' then
    updater = {
        init = function() end,
        command = function()
            windower.add_to_chat(167, 'CraftCheck: updater.lua missing, auto-update unavailable.')
        end,
    }
end

local res = require('resources')
local texts = require('texts')

local recipes = {}
local custom = {}
local recipes_path = windower.addon_path .. 'data/recipes.lua'

local function load_recipes()
    local f = loadfile(recipes_path)
    if f then
        local ok, t = pcall(f)
        if ok and type(t) == 'table' then custom = t recipes = t return end
    end
    recipes = {}
end

local function save_recipes()
    local out = {'-- CraftCheck recipes. Edit by hand or use //cc add.', 'return {'}
    local names = {}
    for n in pairs(custom) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do
        out[#out + 1] = string.format('    [%q] = {', n)
        for _, ing in ipairs(custom[n]) do
            out[#out + 1] = string.format('        {name = %q, qty = %d},', ing.name, ing.qty)
        end
        out[#out + 1] = '    },'
    end
    out[#out + 1] = '}'
    local fh = io.open(recipes_path, 'w')
    if fh then fh:write(table.concat(out, '\n') .. '\n') fh:close() end
end

-- Build name -> total count across all bags.
local function scan_inventory()
    local counts = {}
    local items = windower.ffxi.get_items()
    if not items then return counts end
    for bag_id, bag in pairs(items) do
        if type(bag) == 'table' and bag_id ~= 'enabled' then
            for _, slot in ipairs(bag) do
                if type(slot) == 'table' and slot.id and slot.id > 0 and slot.count then
                    local it = res.items[slot.id]
                    if it then
                        local seen = {}
                        for _, key in ipairs({it.enl, it.en}) do
                            if key then
                                local k = key:lower()
                                if not seen[k] then
                                    seen[k] = true
                                    counts[k] = (counts[k] or 0) + slot.count
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return counts
end

local function find_recipe(query)
    query = query:lower()
    if recipes[query] then return query end
    local hits = {}
    for n in pairs(recipes) do
        if n:lower():find(query, 1, true) then hits[#hits + 1] = n end
    end
    if #hits == 1 then return hits[1] end
    return nil, hits
end

local function check(name, count)
    local counts = scan_inventory()
    windower.add_to_chat(207, string.format('CraftCheck: %s x%d', name, count))
    local can_make = math.huge
    local missing_any = false
    for _, ing in ipairs(recipes[name]) do
        local have = counts[ing.name:lower()] or 0
        local need = ing.qty * count
        local short = need - have
        can_make = math.min(can_make, math.floor(have / ing.qty))
        if short > 0 then
            missing_any = true
            windower.add_to_chat(167, string.format('  %s: have %d / need %d - MISSING %d', ing.name, have, need, short))
        else
            windower.add_to_chat(158, string.format('  %s: have %d / need %d - ok', ing.name, have, need))
        end
    end
    if can_make == math.huge then can_make = 0 end
    windower.add_to_chat(207, string.format('  You can make %d right now.%s', can_make,
        missing_any and '' or ' All set!'))
end


-- Real-time tracking panel: //cc track <recipe> [count], //cc skin <name>
local track_name, track_count = nil, 1
local skin = {font='Consolas', bg={r=10,g=14,b=30,alpha=200}, palette={header={255,215,0}, green={120,255,120}, red={255,110,110}}}
local function load_skin(name)
    local f = loadfile(windower.addon_path .. 'skins/' .. name .. '.lua')
    if not f then return false end
    local ok, t = pcall(f)
    if not ok or type(t) ~= 'table' then return false end
    skin = t
    return true
end
load_skin('ffxi')
local panel = texts.new('${body}', {
    pos = {x = 100, y = 200},
    bg = {alpha = 200, red = 10, green = 14, blue = 30},
    text = {font = 'Consolas', size = 11, red = 230, green = 230, blue = 230, stroke = {width = 1, alpha = 200}},
    padding = 6,
    flags = {draggable = true},
})
panel:hide()
local function apply_skin()
    local bg = skin.bg or {}
    panel:bg_color(bg.r or 10, bg.g or 14, bg.b or 30)
    panel:bg_alpha(bg.alpha or 200)
    panel:font(skin.font or 'Consolas')
    panel:size(skin.val_size and math.max(skin.val_size + 2, 10) or 11)
end
apply_skin()
local function cs(c) return string.format('\\cs(%d,%d,%d)', c[1], c[2], c[3]) end
local last_update = 0
local function refresh_panel()
    if not track_name or not recipes[track_name] then panel:hide() return end
    local counts = scan_inventory()
    local pal = skin.palette or {}
    local hdr = pal.header or pal.amber or {255,215,0}
    local okc = pal.green or {120,255,120}
    local badc = pal.red or {255,110,110}
    local lines = {cs(hdr) .. string.format('%s x%d', track_name, track_count) .. '\\cr'}
    local can_make = math.huge
    for _, ing in ipairs(recipes[track_name]) do
        local have = counts[ing.name:lower()] or 0
        local need = ing.qty * track_count
        can_make = math.min(can_make, math.floor(have / ing.qty))
        lines[#lines + 1] = cs(have >= need and okc or badc) .. string.format('%s: %d/%d', ing.name, have, need) .. '\\cr'
    end
    if can_make == math.huge then can_make = 0 end
    lines[#lines + 1] = cs(hdr) .. string.format('Can make: %d', can_make) .. '\\cr'
    panel.body = table.concat(lines, '\n')
    panel:show()
end
windower.register_event('prerender', function()
    if not track_name then return end
    local now = os.clock()
    if now - last_update >= 1 then
        last_update = now
        refresh_panel()
    end
end)

windower.register_event('addon command', function(cmd, ...)
    local args = {...}
    cmd = (cmd or 'help'):lower()

    if cmd == 'list' then
        local names = {}
        for n in pairs(recipes) do names[#names + 1] = n end
        table.sort(names)
        windower.add_to_chat(207, string.format('CraftCheck: %d recipes loaded. Use //cc <item name> [count], partial names ok.', #names))
    elseif cmd == 'add' then
        -- //cc add <name> = item xN, item xN
        local text = table.concat(args, ' ')
        local name, rest = text:match('^%s*(.-)%s*=%s*(.+)$')
        if not name or name == '' then
            windower.add_to_chat(167, 'Usage: //cc add <name> = item xN, item xN')
            return
        end
        local ings = {}
        for part in rest:gmatch('[^,]+') do
            part = part:match('^%s*(.-)%s*$')
            local iname, qty = part:match('^(.-)%s*x%s*(%d+)$')
            if not iname then iname, qty = part, 1 end
            iname = iname:match('^%s*(.-)%s*$')
            if iname ~= '' then ings[#ings + 1] = {name = iname, qty = tonumber(qty)} end
        end
        if #ings == 0 then
            windower.add_to_chat(167, 'No ingredients parsed.')
            return
        end
        recipes[name:lower()] = ings
        custom[name:lower()] = ings
        save_recipes()
        windower.add_to_chat(158, string.format('Saved recipe "%s" with %d ingredients.', name:lower(), #ings))
    elseif cmd == 'del' or cmd == 'delete' then
        local name = table.concat(args, ' '):lower()
        if recipes[name] then
            recipes[name] = nil
            custom[name] = nil
            save_recipes()
            windower.add_to_chat(158, 'Deleted recipe "' .. name .. '".')
        else
            windower.add_to_chat(167, 'No recipe named "' .. name .. '".')
        end
    elseif cmd == 'track' then
        local parts = {}
        for _, a in ipairs(args) do parts[#parts + 1] = a end
        local count = 1
        local last = tonumber(parts[#parts])
        if last and #parts > 1 then count = last parts[#parts] = nil end
        local query = table.concat(parts, ' ')
        local name, hits = find_recipe(query)
        if name then
            track_name, track_count = name, count
            refresh_panel()
            windower.add_to_chat(158, 'Tracking ' .. name .. ' x' .. count .. '. //cc untrack to hide.')
        elseif hits and #hits > 1 then
            windower.add_to_chat(167, 'Ambiguous: ' .. table.concat(hits, ', '))
        else
            windower.add_to_chat(167, 'No recipe matching "' .. query .. '".')
        end
    elseif cmd == 'skin' then
        local name = (args[1] or ''):lower()
        if load_skin(name) then
            apply_skin()
            refresh_panel()
            windower.add_to_chat(158, 'CraftCheck skin: ' .. name)
        else
            windower.add_to_chat(167, 'Skins: default, xiv, ffxi, ff1')
        end
    elseif cmd == 'untrack' or cmd == 'hide' then
        track_name = nil
        panel:hide()
    elseif cmd == 'update' then
        updater.command(args)
    elseif cmd == 'help' then
        windower.add_to_chat(207, 'CraftCheck: //cc list | //cc <recipe> [count] | //cc track <recipe> [count] | //cc untrack | //cc add <name> = item xN, ... | //cc del <name> | //cc update')
    else
        -- recipe name, optional trailing count
        local parts = {cmd}
        for _, a in ipairs(args) do parts[#parts + 1] = a end
        local count = 1
        local last = tonumber(parts[#parts])
        if last and #parts > 1 then
            count = last
            parts[#parts] = nil
        end
        local query = table.concat(parts, ' ')
        local name, hits = find_recipe(query)
        if name then
            check(name, count)
        elseif hits and #hits > 1 then
            windower.add_to_chat(167, 'Ambiguous: ' .. table.concat(hits, ', '))
        else
            windower.add_to_chat(167, 'No recipe matching "' .. query .. '". Try //cc list')
        end
    end
end)

-- Bundled full recipe database (all crafts, from Windower Craft addon data).
-- Custom recipes in data/recipes.lua override same-named entries.
local function load_all()
    local f = loadfile(windower.addon_path .. 'data/allrecipes.lua')
    if not f then return 0 end
    local ok, t = pcall(f)
    if not ok or type(t) ~= 'table' then return 0 end
    local n = 0
    for name, r in pairs(t) do
        local key = name:lower()
        if not recipes[key] then
            local agg, order = {}, {}
            local function add(ing)
                if not agg[ing] then agg[ing] = 0 order[#order + 1] = ing end
                agg[ing] = agg[ing] + 1
            end
            if r.crystal then add(r.crystal) end
            for _, ing in ipairs(r.ingredients or {}) do add(ing) end
            local ings = {}
            for _, ing in ipairs(order) do ings[#ings + 1] = {name = ing, qty = agg[ing]} end
            recipes[key] = ings
            n = n + 1
        end
    end
    return n
end

load_recipes()
local bundled = load_all()
windower.add_to_chat(207, string.format('CraftCheck v%s loaded, %d recipes. //cc help', _addon.version, bundled))
updater.init{repo='craftcheck',version=_addon.version,reload_name='craftcheck',prefix='CraftCheck'}
