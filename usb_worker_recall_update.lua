-- Manually update one stopped Turtle when it cannot finish an older assignment. Safely replace the worker for immediate recall.
-- Run only after terminating the old worker program. All saved jobs and inventory state stay untouched.
local oldLen,oldHash=18715,835382876
local newLen,newHash=19846,644869550
local path,backup,tmp="usb_worker.lua","usb_worker.lua.redirect_backup","usb_worker.lua.redirect_install"
assert(turtle,"Run on the stopped Turtle, not the host")
assert(fs.exists("usb_common.lua"),"Universal Schematic Builder is not installed")
local C=dofile("usb_common.lua")
local state=assert(C.load("usb_worker_state"),"Worker setup missing")
assert(not fs.exists("usb_update_pending"),"Interrupted central update; reboot first")
local function bytes(n)local f=assert(fs.open(n,"rb"));local s=f.readAll();f.close();return s end
local function matches(n,len,hash)return fs.exists(n)and not fs.isDir(n)and fs.getSize(n)==len and C.hash(bytes(n))==hash end
local function previous(n)return matches(n,oldLen,oldHash)end
if matches(path,newLen,newHash)then print("Recall worker update already installed");return end
if fs.exists(path)then assert(previous(path),"Unexpected worker version; no files changed");assert(not fs.exists(backup),"Previous recall worker backup exists; inspect before replacing")
else assert(previous(backup),"Missing worker or verified backup")end
if fs.exists(tmp)then assert(matches(tmp,newLen,newHash),"Incomplete recall installer file; inspect before retrying")
else
 local free=fs.getFreeSpace("/");assert(free=="unlimited"or free>=newLen+1024,"Not enough free space for a reversible update")
 local h,e=http.get("https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/2425acd65c4d4fd0f0754d11b2eb65ed2fb6fe66/usb_worker.lua",nil,true);assert(h,"Download failed: "..tostring(e))
 local data=h.readAll();h.close()
 assert(#data==newLen and C.hash(data)==newHash and load(data,"@usb_worker.lua","t",_ENV),"Downloaded worker version does not match this release")
 local f=assert(fs.open(tmp,"wb"));for i=1,#data,8192 do f.write(data:sub(i,i+8191));sleep(0)end;f.close()
 assert(matches(tmp,newLen,newHash),"Update verification failed")
end
if fs.exists(path)then fs.move(path,backup)end
fs.move(tmp,path)
assert(matches(path,newLen,newHash),"Worker verification failed; original backup retained")
print("Recall worker update installed. Existing project and checkpoints preserved.")
print("Run usb_worker auto (or reboot into the existing startup).")
