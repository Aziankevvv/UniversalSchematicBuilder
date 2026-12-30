-- Safely update only the Universal Schematic Builder host for Pocket remote.
-- Run after Q on the host. Existing state, project files and worker code stay untouched.
local oldLen,oldHash=33462,557433989
local newLen,newHash=36867,1800412075
local path,backup,tmp="usb_host.lua","usb_host.lua.remote_backup","usb_host.lua.remote_install"
assert(not turtle,"Run on the construction host, not a Turtle")
assert(fs.exists("usb_common.lua"),"Universal Schematic Builder is not installed")
local C=dofile("usb_common.lua")
local state=assert(C.load("usb_host_state"),"Host setup missing")
assert(not state.active,"Press Q to exit/pause the host dashboard first")
local function bytes(n)local f=assert(fs.open(n,"rb"));local s=f.readAll();f.close();return s end
local function matches(n,len,hash)return fs.exists(n)and not fs.isDir(n)and fs.getSize(n)==len and C.hash(bytes(n))==hash end
if matches(path,newLen,newHash)then print("Pocket remote host update already installed");return end
if fs.exists(path)then assert(matches(path,oldLen,oldHash),"Unexpected host version; no files changed");assert(not fs.exists(backup),"Previous remote backup exists; inspect before replacing")
else assert(matches(backup,oldLen,oldHash),"Missing host or verified backup")end
if fs.exists(tmp)then assert(matches(tmp,newLen,newHash),"Incomplete remote installer file; inspect before retrying")
else
 local free=fs.getFreeSpace("/");assert(free=="unlimited"or free>=newLen+1024,"Not enough free space for a reversible update")
 local h,e=http.get("https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/c0a24198d80dc54022e60d2478040154768ee686/usb_host.lua",nil,true);assert(h,"Download failed: "..tostring(e))
 local data=h.readAll();h.close()
 assert(#data==newLen and C.hash(data)==newHash and load(data,"@usb_host.lua","t",_ENV),"Downloaded host version does not match this release")
 local f=assert(fs.open(tmp,"wb"));for i=1,#data,8192 do f.write(data:sub(i,i+8191));sleep(0)end;f.close()
 assert(matches(tmp,newLen,newHash),"Update verification failed")
end
if fs.exists(path)then fs.move(path,backup)end
fs.move(tmp,path)
assert(matches(path,newLen,newHash),"Host verification failed; original backup retained")
print("Remote host update installed. Existing project and checkpoints preserved.")
print("Run usb_host remote POCKET_ID, then usb_host run.")
