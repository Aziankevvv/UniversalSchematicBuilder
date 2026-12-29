local function run(files,isTurtle)
 local E=setmetatable({},{__index=_G})
 E.turtle=isTurtle and {}or nil;E.print=function()end
 E.fs={exists=function(n)return files[n]~=nil end,isDir=function(n)return type(files[n])=="table"end,
 getSize=function(n)return #files[n]end,delete=function(n)assert(type(files[n])=="string");files[n]=nil end,
 move=function(a,b)assert(files[a]and not files[b]);files[b]=files[a];files[a]=nil end,
 open=function(p,m)assert(m=="r");return {readAll=function()return files[p]end,close=function()end}end}
 return pcall(assert(loadfile("cleanup_legacy.lua","t",E)))
end
local f={["luna_fleet_worker.lua"]="code",["luna_group_worker.lua"]="code2",["luna_group_worker.lua.previous"]="backup",
 ["luna_group_worker.lua.update"]="temp",["luna_worker.lua"]="old",["startup.lua"]='shell.run("luna_group_worker","auto")',
 ["luna_group_worker_state.a"]="state",["luna_group_worker_state.b"]="state2",["usb_worker.lua"]="usb",["usb_worker_state.a"]="usbstate",
 ["usb_original_startup_backup.lua"]="keep",["other.lua"]="keep",["luna_worker"]={}}
local ok,err=run(f,true);assert(ok,err)
assert(not f["luna_fleet_worker.lua"] and not f["luna_group_worker.lua"] and not f["luna_group_worker.lua.previous"] and not f["luna_group_worker.lua.update"] and not f["luna_worker.lua"] and not f["startup.lua"])
assert(f["luna_cleanup_startup.lua.bak"]:find("luna_group_worker") and f["usb_original_startup_backup.lua"]=="keep")
assert(f["luna_group_worker_state.a"]=="state"and f["luna_group_worker_state.b"]=="state2"and f["usb_worker.lua"]=="usb"and f["usb_worker_state.a"]=="usbstate"and f["other.lua"]=="keep"and type(f["luna_worker"])=="table")
ok,err=run(f,true);assert(ok,err)
local usb={["startup.lua"]='shell.run("usb_worker","auto")',["luna_fleet_worker.lua"]="legacy"}
ok,err=run(usb,true);assert(ok,err);assert(usb["startup.lua"] and not usb["luna_fleet_worker.lua"])
local host={["luna_fleet_host.lua"]="host"}
ok,err=run(host,false);assert(not ok and host["luna_fleet_host.lua"]=="host")
print("PASS: known obsolete code only, old startup backed up, state and USB preserved, host refusal, idempotent.")
