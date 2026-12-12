-- Standalone task storage and direct HTTPS weather. No PC API is used.
local json=require('json')
local lfs=require('libs/libkoreader-lfs')
local Data={}; Data.__index=Data
local defaults={city='New Delhi',latitude=28.6139,longitude=77.2090,
    timezone='Asia/Kolkata',temperature_unit='celsius',utc_offset_seconds=19800}
local function read(path)
    local f=io.open(path,'r'); if not f then return nil end
    local raw=f:read('*a'); f:close()
    local ok,value=pcall(json.decode,raw)
    if not ok or type(value)~='table' then return nil,'Invalid JSON: '..path end
    return value
end
local function save(path,value)
    local ok,raw=pcall(json.encode,value); if not ok then return nil,'Unable to encode data.' end
    local f=io.open(path..'.tmp','w'); if not f then return nil,'Unable to save data.' end
    local written=f:write(raw); local closed=f:close()
    if not written or not closed or not os.rename(path..'.tmp',path) then
        os.remove(path..'.tmp'); return nil,'Unable to save data.'
    end
    return true
end
local function valid(data)
    if type(data)~='table' or type(data.tasks)~='table' or type(data.note)~='string' then return false end
    local seen={}
    for key,t in pairs(data.tasks) do
        if type(key)~='number' or key<1 or key%1~=0 or key>#data.tasks then return false end
        if type(t)~='table' or type(t.id)~='string' or t.id=='' or seen[t.id]
            or type(t.text)~='string' or type(t.done)~='boolean' then return false end
        seen[t.id]=true
    end
    return true
end
local function quote(s) return "'"..s:gsub("'","'\\''").."'" end
local function encode(s) return tostring(s):gsub('[^%w%-_%.~]',function(c) return string.format('%%%02X',c:byte()) end) end
local function condition(code)
    if code==0 then return 'Clear sky' elseif code==1 then return 'Mainly clear'
    elseif code==2 then return 'Partly cloudy' elseif code==3 then return 'Overcast'
    elseif code==45 or code==48 then return 'Fog'
    elseif code>=51 and code<=57 then return 'Drizzle'
    elseif code>=61 and code<=67 then return 'Rain'
    elseif code>=71 and code<=77 then return 'Snow'
    elseif code>=80 and code<=82 then return 'Rain showers'
    elseif code==85 or code==86 then return 'Snow showers'
    elseif code>=95 then return 'Thunderstorm' end
    return 'Unknown conditions'
end
local function weatherValid(w)
    local c=type(w)=='table' and w.current
    return type(c)=='table' and type(c.time)=='string' and type(c.temperature_2m)=='number'
        and type(c.apparent_temperature)=='number' and type(c.relative_humidity_2m)=='number'
        and type(c.weather_code)=='number' and type(w.utc_offset_seconds)=='number'
end
function Data.open(base)
    lfs.mkdir(base)
    local self=setmetatable({base=base},Data)
    self.config={}; for k,v in pairs(defaults) do self.config[k]=v end
    local cfg,cfgerr=read(base..'config.json')
    if cfg then for k in pairs(defaults) do if cfg[k]~=nil then self.config[k]=cfg[k] end end end
    self.config_error=cfgerr
    cfg=self.config
    if type(cfg.city)~='string' or type(cfg.latitude)~='number' or math.abs(cfg.latitude)>90
        or type(cfg.longitude)~='number' or math.abs(cfg.longitude)>180 or type(cfg.timezone)~='string'
        or (cfg.temperature_unit~='celsius' and cfg.temperature_unit~='fahrenheit')
        or type(cfg.utc_offset_seconds)~='number' then self.config_error='Invalid weather configuration.' end
    self.data,self.error=read(base..'local-data.json')
    if not self.data and not self.error then
        local cached,err=read(base..'state-cache.json')
        self.error=err
        self.data={tasks=cached and cached.tasks or {},note=cached and cached.note or '',next_id=1}
        if not self.error and valid(self.data) then
            local ok,e=save(base..'local-data.json',self.data); if not ok then self.error=e end
        end
    end
    if not valid(self.data) then self.error=self.error or 'Invalid local tasks. Original file preserved.' end
    if self.error then self.data={tasks={},note='',next_id=1} end
    self.cache=read(base..'weather-direct.json')
    return self
end
function Data:mutate(action)
    if self.error then return nil,self.error end
    local candidate=json.decode(json.encode(self.data))
    local function text(value,allow_empty)
        if type(value)~='string' or #value>800 then return nil end
        value=value:match('^%s*(.-)%s*$')
        if not allow_empty and value=='' then return nil end
        return value
    end
    if action.action=='note' then
        candidate.note=text(action.text,true)
        if not candidate.note then return nil,'Note is too long.' end
    elseif action.action=='add' then
        local value=text(action.text); if not value then return nil,'Enter a nonempty task (up to 800 bytes).' end
        local ids={}; for _,t in ipairs(candidate.tasks) do ids[t.id]=true end
        local n=math.max(1,tonumber(candidate.next_id) or 1)
        while ids['kindle-'..n] do n=n+1 end
        table.insert(candidate.tasks,{id='kindle-'..n,text=value,done=false}); candidate.next_id=n+1
    else
        local task,index
        for i,t in ipairs(candidate.tasks) do if t.id==action.id then task=t; index=i; break end end
        if not task then return nil,'Task no longer exists.' end
        if action.action=='set_done' and type(action.done)=='boolean' then task.done=action.done
        elseif action.action=='edit' then
            local value=text(action.text); if not value then return nil,'Enter a nonempty task (up to 800 bytes).' end
            task.text=value
        elseif action.action=='delete' then table.remove(candidate.tasks,index)
        else return nil,'Invalid task change.' end
    end
    local ok,err=save(self.base..'local-data.json',candidate)
    if not ok then return nil,err end
    self.data=candidate; return true
end
function Data:weatherURL()
    if self.config_error then return nil,self.config_error end
    local c=self.config
    return 'https://api.open-meteo.com/v1/forecast?latitude='..encode(c.latitude)..'&longitude='..encode(c.longitude)
        ..'&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code'
        ..'&timezone='..encode(c.timezone)..'&temperature_unit='..encode(c.temperature_unit)
end
function Data:fetch(url)
    local path=self.base..'weather-response.json'; os.remove(path)
    local result=os.execute('curl -fsS --connect-timeout 3 --max-time 8 --max-filesize 65536 -o '
        ..quote(path)..' '..quote(url)..' 2>'..quote(self.base..'weather-error.log'))
    if result~=0 and result~=true then return nil,'Weather unavailable. Check Kindle Wi-Fi.' end
    local response=read(path); os.remove(path)
    if not weatherValid(response) then return nil,'Invalid weather response.' end
    return response
end
function Data:state(refresh)
    local url,err=self:weatherURL()
    local cache=self.cache
    if not cache or cache.url~=url or not weatherValid(cache.response) or type(cache.fetched)~='number' then cache=nil end
    local age=cache and os.time()-cache.fetched
    if refresh and url and (not age or age<0 or age>=900) then
        local response,e=self:fetch(url); err=e
        if response then
            cache={url=url,response=response,fetched=os.time()}; self.cache=cache
            local ok,saveerr=save(self.base..'weather-direct.json',cache)
            if not ok then err=saveerr end
        end
    end
    self.weather_error=err
    local cfg=self.config
    local offset=cache and cache.response.utc_offset_seconds or (type(cfg.utc_offset_seconds)=='number' and cfg.utc_offset_seconds or 19800)
    local state={tasks=self.data.tasks,note=self.data.note,city=type(cfg.city)=='string' and cfg.city or 'Weather',
        weather='Weather unavailable\nConnect Kindle Wi-Fi to update.',weather_time='',updated='--',
        weather_status=err or 'Not yet updated',utc_offset_seconds=offset}
    if cache then
        local c=cache.response.current
        state.weather=string.format('%.0f°%s · %s\nFeels %.0f° · Humidity %s%%',c.temperature_2m,
            cfg.temperature_unit=='fahrenheit' and 'F' or 'C',condition(c.weather_code),c.apparent_temperature,c.relative_humidity_2m)
        state.weather_time=c.time
        state.updated=os.date('!%H:%M',cache.fetched+offset)
        local stale=os.time()-cache.fetched>=900 or os.time()<cache.fetched
        state.weather_status=err and 'Cached weather / update failed' or (stale and 'Cached weather / update due' or '')
    end
    return state,err
end
return Data
