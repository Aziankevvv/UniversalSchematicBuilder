-- Optional manual upgrade for one idle, pre-loading or safely recalled parked Turtle.
-- Never clears a task, inventory, repair journal, GPS, or startup checkpoint.
-- Central rollout is preferred for idle workers.
assert(turtle,"Run on one parked Turtle, not the host")
assert(fs.exists("usb_common.lua"),"Builder not installed")
local C=dofile("usb_common.lua")
local state=assert(C.load("usb_worker_state"),"Worker setup missing")
local staging=state.phase=="STAGE"and type(state.job)=="table"and state.cursor==0
local picking=state.phase=="PICKUP"and type(state.job)=="table"and state.cursor==0 and state.job.dockPos
assert(state.phase=="IDLE"and not state.job or state.phase=="RECALLED"and state.job or staging or picking,"Wait for exact assigned park and saved task before updating")
assert(not state.travel and not state.probe and not state.localProbe and not state.groupProbe and not next(state.openings or {}),"Flight or repair journal still active")
assert(C.eq(C.gps(),picking and state.job.dockPos or state.park),"Not at assigned park or pickup dock; no files changed")
if staging then
 for slot=1,16 do assert(turtle.getItemCount(slot)==0,"STAGE cargo must be empty; no files changed")end
end
assert(fs.exists("startup.lua")and fs.exists("usb_startup.lua")and C.bytes("startup.lua")==C.bytes("usb_startup.lua"),"USB startup recovery is not active; no files changed")
assert(not fs.exists("usb_update_pending"),"Interrupted central update; reboot first")
local versions={{39377,1399632556},{37429,132627830},{37161,1141337211},{35475,514455846},{25902,1845322052},{19870,1043434982},{19846,644869550},{18715,835382876},{16691,872912332}}
local commonOldLen,commonOldHash=10728,1995838780
local newWorkerLen,newWorkerHash=40082,1683181766
local newCommonLen,newCommonHash=12898,1107353697
local function matches(n,len,hash)return fs.exists(n)and not fs.isDir(n)and fs.getSize(n)==len and C.hash(C.bytes(n))==hash end
if matches("usb_worker.lua",newWorkerLen,newWorkerHash)and matches("usb_common.lua",newCommonLen,newCommonHash)then print("Regroup-capable worker already installed");return end
local valid=false
for _,v in ipairs(versions)do if matches("usb_worker.lua",v[1],v[2])then valid=true;break end end
assert(valid and (matches("usb_common.lua",commonOldLen,commonOldHash)or matches("usb_common.lua",newCommonLen,newCommonHash)),"Unexpected release; no files changed")
for _,p in ipairs({"usb_worker.lua","usb_common.lua"})do assert(not fs.exists(p..".new")and not fs.exists(p..".bak"),"Existing update staging/backup; reboot first")end
local free=fs.getFreeSpace("/");assert(free=="unlimited"or free>=newWorkerLen+newCommonLen+1024,"Insufficient disk space")
local release="https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/9c3d4ed3f4e51516f91f305eff5b76d4bb60a76b/"
local w=C.fetch(release.."usb_worker.lua");local c=C.fetch(release.."usb_common.lua")
assert(#w==newWorkerLen and C.hash(w)==newWorkerHash and load(w,"@usb_worker.lua","t",_ENV),"Worker download mismatch")
assert(#c==newCommonLen and C.hash(c)==newCommonHash and load(c,"@usb_common.lua","t",_ENV),"Common download mismatch")
C.writeBytes("usb_worker.lua.new",w);C.writeBytes("usb_common.lua.new",c)
C.writeBytes("usb_update_pending","1")
for _,p in ipairs({"usb_common.lua","usb_worker.lua"})do fs.move(p,p..".bak");fs.move(p..".new",p)end
assert(matches("usb_worker.lua",newWorkerLen,newWorkerHash)and matches("usb_common.lua",newCommonLen,newCommonHash),"Update check failed; reboot restores both previous files")
fs.delete("usb_update_pending");fs.delete("usb_worker.lua.bak");fs.delete("usb_common.lua.bak")
print("Regroup-capable worker installed; job, progress and cargo unchanged.")
print("Run usb_worker auto (or reboot).")
