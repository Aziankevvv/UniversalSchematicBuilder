-- Safely update the Universal Schematic Builder host for stepped convoy rows after DEPOT.
-- Run after Q on the host. Existing state, project files and worker code stay untouched.
local oldLen,oldHash=82915,633186924
local newLen,newHash=84975,1608127118
local path,backup,tmp="usb_host.lua","usb_host.lua.tier_backup","usb_host.lua.tier_install"
assert(not turtle,"Run on the construction host, not a Turtle")
assert(fs.exists("usb_common.lua"),"Universal Schematic Builder is not installed")
local C=dofile("usb_common.lua")
local state=assert(C.load("usb_host_state"),"Host setup missing")
assert(not state.active and not state.drain,"DEPOT, wait for all parks, then Q to exit/pause")
assert(not state.flight and not next(state.airFlights or {})and not next(state.depotFlights or {})and not next(state.localProbes or {})and not(state.wave and (state.wave.probe or next(state.wave.spread or {}))),"Flight lease still active; finish DEPOT first")
for id,j in pairs(state.jobs or {})do
 assert(j.recalled and state.reports and state.reports[id]and C.eq(state.reports[id].pos,state.parks[id]),"DEPOT first, wait for worker "..id)
end
assert(not next(state.jobs or {})or not state.wave or state.wave.cancelled,"Finish DEPOT before changing a saved formation")
local function bytes(n)local f=assert(fs.open(n,"rb"));local s=f.readAll();f.close();return s end
local function matches(n,len,hash)return fs.exists(n)and not fs.isDir(n)and fs.getSize(n)==len and C.hash(bytes(n))==hash end
local function previous(n)return matches(n,oldLen,oldHash)or matches(n,78967,1343550432)or matches(n,75939,1214282974)or matches(n,75081,152602679)or matches(n,67775,1787432001)or matches(n,65025,6479623)or matches(n,53658,2100574776)or matches(n,48746,1217903677)or matches(n,47282,1734209419)or matches(n,46583,837124902)or matches(n,43868,982517883)end
if matches(path,newLen,newHash)then print("Tiered convoy update already installed");return end
if fs.exists(path)then assert(previous(path),"Unexpected host version; no files changed");assert(not fs.exists(backup),"Previous tier backup exists; inspect before replacing")
else assert(previous(backup),"Missing host or verified backup")end
if fs.exists(tmp)then assert(matches(tmp,newLen,newHash),"Incomplete tier installer file; inspect before retrying")
else
 local free=fs.getFreeSpace("/");assert(free=="unlimited"or free>=newLen+1024,"Not enough free space for a reversible update")
 local h,e=http.get("https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_host.lua",nil,true);assert(h,"Download failed: "..tostring(e))
 local data=h.readAll();h.close()
 assert(#data==newLen and C.hash(data)==newHash and load(data,"@usb_host.lua","t",_ENV),"Downloaded host version does not match this release")
 local f=assert(fs.open(tmp,"wb"));for i=1,#data,8192 do f.write(data:sub(i,i+8191));sleep(0)end;f.close()
 assert(matches(tmp,newLen,newHash),"Update verification failed")
end
if fs.exists(path)then fs.move(path,backup)end
fs.move(tmp,path)
assert(matches(path,newLen,newHash),"Host verification failed; original backup retained")
print("Tiered convoy update installed. Existing project and checkpoints preserved.")
print("Run usb_host rollout on, then usb_host run. Wait for all workers updated before START.")
