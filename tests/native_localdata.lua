-- Runs with KOReader LuaJIT. Uses an isolated directory, never real user data.
require('setupkoenv')
local json=require('json')
local lfs=require('libs/libkoreader-lfs')
local Data=dofile('plugins/kindledesk.koplugin/localdata.lua')
local base='/mnt/us/kindle-desk/localdata-test/'
lfs.mkdir(base)
local files={'local-data.json','local-data.json.tmp','config.json','state-cache.json',
    'weather-direct.json','weather-response.json','weather-error.log'}
local function cleanup() for _,file in ipairs(files) do os.remove(base..file) end end
local function write(name,value)
    local f=assert(io.open(base..name,'w')); f:write(value); f:close()
end
cleanup()
local ok,err=xpcall(function()
    write('state-cache.json',json.encode{tasks={{id='existing',text='Keep my task',done=true}},note='Keep my note'})
    local store=Data.open(base)
    assert(not store.error and store.data.tasks[1].id=='existing' and store.data.note=='Keep my note')
    assert(store:mutate{action='add',text='Offline quest'})
    local id=store.data.tasks[2].id
    assert(store:mutate{action='set_done',id=id,done=true})
    assert(store:mutate{action='edit',id=id,text='Edited offline'})
    assert(store:mutate{action='note',text='Offline note'})
    store=Data.open(base)
    assert(store.data.tasks[2].id==id and store.data.tasks[2].done and store.data.tasks[2].text=='Edited offline')
    assert(store.data.note=='Offline note')
    assert(not store:mutate{action='set_done',id=id,done='yes'})
    assert(not store:mutate{action='edit',id=id,text=' '})
    assert(not store:mutate{action='delete',id='missing'})
    local oldbase=store.base; store.base=base..'missing-directory/'
    assert(not store:mutate{action='delete',id=id})
    assert(#store.data.tasks==2,'Failed save changed in-memory tasks')
    store.base=oldbase
    assert(store:mutate{action='delete',id=id})
    assert(store:mutate{action='add',text='Another quest'})
    assert(store.data.tasks[2].id~=id,'Deleted IDs reused')
    local actual_fetch=store.fetch
    local calls=0
    store.fetch=function()
        calls=calls+1
        return {utc_offset_seconds=19800,current={time='2026-12-13T00:30',temperature_2m=14,
            apparent_temperature=13,relative_humidity_2m=90,weather_code=0}}
    end
    local state=store:state(true)
    assert(state.weather:find('Clear sky') and state.utc_offset_seconds==19800 and calls==1)
    store:state(true); assert(calls==1,'Fresh cache refetched')
    store.cache.fetched=os.time()-901
    store.fetch=function() return nil,'Simulated offline' end
    local cached,e=store:state(true)
    assert(e and cached.weather:find('Clear sky') and cached.weather_status:find('Cached'))
    assert(store:mutate{action='set_done',id='existing',done=false},'Offline task edit failed')
    store.config.latitude=40
    local changed=store:state(true)
    assert(changed.weather:find('Weather unavailable'),'Weather from another city leaked')
    store.config.latitude=28.6139
    if arg[1]=='live' then
        store.fetch=actual_fetch; store.cache=nil
        local live,live_err=store:state(true)
        assert(not live_err,live_err)
        assert(live.weather_time~='' and live.weather_status=='')
        print('PASS: Kindle directly fetched HTTPS weather: '..live.weather:gsub('\n',' / '))
    end
    write('local-data.json','broken-json')
    local broken=Data.open(base)
    assert(broken.error and not broken:mutate{action='add',text='Do not overwrite'})
    local f=assert(io.open(base..'local-data.json')); assert(f:read('*a')=='broken-json'); f:close()
    write('config.json','broken-json')
    broken=Data.open(base); assert(not broken:weatherURL())
end,debug.traceback)
cleanup(); lfs.rmdir(base)
assert(ok,err)
print('PASS: migration, offline task lifecycle, persistence, IDs, validation, failed writes, weather caching, stale data, changed location, corruption preservation.')
