-- Optional scene art. Look up files only when entering a scene or selecting an entry.
-- The caller owns the returned image. Do not retain a cache of all 43 full-size textures.
local Art = {}
local ROOT = "assets/story/"
local endings = { relocation = "F01", monopoly = "F02", true_dawn = "F03", new_gatekeeper = "F04", abyss = "F05" }
local formats = { png = 1, jpg = 2, jpeg = 3 }

function Art.endingId(id)
    return endings[id]
end

-- Accept D010.png and D010_식은 찻잔.png. Prefer exact names, then PNG, then alphabetical order.
local function candidates(id)
    local matches = {}
    if not love.filesystem.getInfo(ROOT, "directory") then return matches end
    for _, filename in ipairs(love.filesystem.getDirectoryItems(ROOT)) do
        local stem, ext = filename:lower():match("^(.+)%.(%a+)$")
        if formats[ext] then
            local exact = stem:upper() == id
            if exact or stem:upper():sub(1, #id + 1) == id .. "_" then
                matches[#matches + 1] = { name = filename, rank = formats[ext] + (exact and 0 or 3) }
            end
        end
    end
    table.sort(matches, function(a, b)
        if a.rank == b.rank then return a.name < b.name end
        return a.rank < b.rank
    end)
    return matches
end

function Art.load(id)
    if not id then return nil end
    for _, candidate in ipairs(candidates(id)) do
        local path = ROOT .. candidate.name
        local ok, image = pcall(love.graphics.newImage, path)
        if ok and image then
            image:setFilter("linear", "linear")
            return image
        end
        print("[StoryArt] Cannot open " .. path .. " (" .. tostring(image) .. ")")
    end
    return nil
end

function Art.draw(image, x, y, w, h)
    local iw, ih = image:getDimensions()
    local scale = math.min(w / iw, h / ih)
    local g = love.graphics
    g.push("all")
    g.setColor(0.045, 0.032, 0.03, 1)
    g.rectangle("fill", x, y, w, h)
    g.setColor(1, 1, 1, 1)
    g.draw(image, x + (w - iw * scale) / 2, y + (h - ih * scale) / 2, 0, scale, scale)
    g.pop()
end

return Art
