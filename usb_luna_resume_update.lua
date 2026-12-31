-- Safely update the Universal Schematic Builder host for Luna-style regroup after DEPOT.
-- Run after Q on the host. Existing state, project files and worker code stay untouched.
local oldLen,oldHash=78967,1343550432
local newLen,newHash=82915,633186924
local path,backup,tmp="usb_host.lua","usb_host.lua.regroup_backup","usb_host.lua.regroup_install"
assert(not turtle,"Run on the construction host, not a Turtle")
assert(fs.exists("usb_common.lua"),"Universal Schematic Builder is not installed")
local C=dofile("usb_common.lua")
local state=assert(C.load("usb_host_state"),"Host setup missing")
assert(not state.active,"Press Q to exit/pause the host dashboard first")
local function bytes(n)local f=assert(fs.open(n,"rb"));local s=f.readAll();f.close();return s end
local function matches(n,len,hash)return fs.exists(n)and not fs.isDir(n)and fs.getSize(n)==len and C.hash(bytes(n))==hash end
local function previous(n)return matches(n,oldLen,oldHash)or matches(n,75939,1214282974)or matches(n,75081,152602679)or matches(n,67775,1787432001)or matches(n,65025,6479623)or matches(n,53658,2100574776)or matches(n,48746,1217903677)or matches(n,47282,1734209419)or matches(n,46583,837124902)or matches(n,43868,982517883)end
if matches(path,newLen,newHash)then print("Regroup host update already installed");return end
if fs.exists(path)then assert(previous(path),"Unexpected host version; no files changed");assert(not fs.exists(backup),"Previous regroup backup exists; inspect before replacing")
else assert(previous(backup),"Missing host or verified backup")end
if fs.exists(tmp)then assert(matches(tmp,newLen,newHash),"Incomplete regroup installer file; inspect before retrying")
else
 local free=fs.getFreeSpace("/");assert(free=="unlimited"or free>=newLen+1024,"Not enough free space for a reversible update")
 local h,e=http.get("https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/9c3d4ed3f4e51516f91f305eff5b76d4bb60a76b/usb_host.lua",nil,true);assert(h,"Download failed: "..tostring(e))
 local data=h.readAll();h.close()
 assert(#data==newLen and C.hash(data)==newHash and load(data,"@usb_host.lua","t",_ENV),"Downloaded host version does not match this release")
 local f=assert(fs.open(tmp,"wb"));for i=1,#data,8192 do f.write(data:sub(i,i+8191));sleep(0)end;f.close()
 assert(matches(tmp,newLen,newHash),"Update verification failed")
end
if fs.exists(path)then fs.move(path,backup)end
fs.move(tmp,path)
assert(matches(path,newLen,newHash),"Host verification failed; original backup retained")
print("Regroup host update installed. Existing project and checkpoints preserved.")
print("Run usb_host rollout on, then usb_host run. Wait for all workers updated before START.")
