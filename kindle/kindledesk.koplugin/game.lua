-- Local collection state. Catching and companion changes do not require the PC.
local json = require('json')
local Game = {}
Game.__index = Game
function Game.open(path, companions, initial_index)
    local self = setmetatable({path=path, companions=companions, rng=math.max(1,os.time()%2147483647)}, Game)
    self.data = {version=1, index=initial_index or 1, caught={}}
    local f = io.open(path,'r')
    if f then
        local raw=f:read('*a'); f:close()
        local ok, data=pcall(json.decode,raw)
        if not ok or type(data)~='table' or type(data.caught)~='table' then
            self.error='Collection file cannot be read. It has been preserved.'
        else
            local valid, seen={},{}
            for _, p in ipairs(companions) do valid[p.id]=true end
            local caught={}
            for _, id in ipairs(data.caught) do
                if valid[id] and not seen[id] then caught[#caught+1]=id; seen[id]=true end
            end
            self.data={version=1,index=tonumber(data.index) or 1,caught=caught}
        end
    end
    self.data.index=math.max(1,math.min(#companions,math.floor(self.data.index)))
    return self
end
function Game:save(candidate)
    if self.error then return false,self.error end
    local temporary=self.path..'.tmp'
    local f=io.open(temporary,'w')
    if not f then return false,'Unable to save collection.' end
    local success=f:write(json.encode(candidate))
    local closed=f:close()
    if not success or not closed then os.remove(temporary); return false,'Unable to save collection.' end
    if not os.rename(temporary,self.path) then os.remove(temporary); return false,'Unable to save collection.' end
    self.data=candidate
    return true
end
function Game:has(id)
    for _, caught in ipairs(self.data.caught) do if caught==id then return true end end
    return false
end
function Game:select(index)
    if type(index)~='number' or index<1 or index>#self.companions or index%1~=0 then return false,'Unknown companion.' end
    return self:save{version=1,index=index,caught=self.data.caught}
end
function Game:next()
    if #self.companions < 2 then return true end
    local known, pool = {}, {}
    for _, id in ipairs(self.data.caught) do known[id]=true end
    for index, pokemon in ipairs(self.companions) do
        if index~=self.data.index and not known[pokemon.id] then pool[#pool+1]=index end
    end
    if #pool==0 then
        for index=1,#self.companions do if index~=self.data.index then pool[#pool+1]=index end end
    end
    -- Local RNG avoids changing KOReader's global random state.
    self.rng=(self.rng*48271)%2147483647
    return self:select(pool[self.rng % #pool + 1])
end
function Game:catch()
    local current=self.companions[self.data.index]
    if self:has(current.id) then return true,'Already caught' end
    local caught={}
    for _, id in ipairs(self.data.caught) do caught[#caught+1]=id end
    caught[#caught+1]=current.id
    return self:save{version=1,index=self.data.index,caught=caught}
end
return Game
