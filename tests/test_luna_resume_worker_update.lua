local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
local function hash(s)local h=0;for i=1,#s do h=(h*131+s:byte(i))%2147483647 end;return h end
local function previous(name)
 local f=io.open("before/"..name,"rb");if not f then f=assert(io.popen("git show 118426755817378487fb5163f0b37c9c786905a3:"..name,"r"))end
 local b=f:read("*a");f:close();return b
end
local oldW,oldC=previous("usb_worker.lua"),previous("usb_common.lua")
local function release(name)
 local f=io.open("../USB-Regroup/"..name,"rb")or assert(io.popen("git show 9c3d4ed3f4e51516f91f305eff5b76d4bb60a76b:"..name,"r"))
 local b=f:read("*a");f:close();return b
end
local newW,newC=release("usb_worker.lua"),release("usb_common.lua")
local files={["usb_worker.lua"]=oldW,["usb_common.lua"]=oldC,["startup.lua"]="startup",["usb_startup.lua"]="startup",["usb_worker_state.a"]="state a",["usb_worker_state.b"]="state b"}
local state={phase="BUILD",park={x=10,y=20,z=30},job={task=8},cursor=17}
local pos={x=10,y=20,z=30};local bad=false;local cargo=0
local E=setmetatable({},{__index=_G});E._G=E;E.turtle={getItemCount=function(i)return i==1 and cargo or 0 end};E.print=function()end
E.fs={exists=function(n)return files[n]~=nil end,isDir=function()return false end,getSize=function(n)return #files[n]end,getFreeSpace=function()return 1000000 end,
move=function(a,b)assert(files[a]and not files[b]);files[b]=files[a];files[a]=nil end,delete=function(n)files[n]=nil end}
E.dofile=function(n)
 return {
  hash=hash,load=function()return state end,bytes=function(p)return assert(files[p])end,
  gps=function()return pos end,eq=function(a,b)return a.x==b.x and a.y==b.y and a.z==b.z end,
  URL="mock/",fetch=function(url)if bad then return "corrupt"end;return url:find("worker",1,true)and newW or newC end,
  writeBytes=function(p,s)files[p]=s end
 }
end
local function run()return assert(loadfile("usb_luna_resume_worker_update.lua","t",E))()end
assert(not pcall(run)and files["usb_worker.lua"]==oldW,"Active job should not update")
state.phase="RECALLED";pos.y=21;assert(not pcall(run),"Incorrect park accepted")
pos.y=20;state.openings={["22"]=true};assert(not pcall(run),"Open repair accepted")
state.openings=nil;bad=true;assert(not pcall(run)and files["usb_worker.lua"]==oldW and files["usb_common.lua"]==oldC,"Corrupt download changed programs")
bad=false;run();assert(files["usb_worker.lua"]==newW and files["usb_common.lua"]==newC)
assert(files["usb_worker_state.a"]=="state a"and files["usb_worker_state.b"]=="state b"and state.cursor==17 and state.job.task==8 and not files["usb_update_pending"],"Worker checkpoint changed")
run()
-- Old worker stuck waiting for ignored blocks before loading.
files["usb_worker.lua"],files["usb_common.lua"]=oldW,oldC
state.phase="STAGE";state.cursor=17
assert(not pcall(run),"STAGE with nonzero cursor accepted")
state.cursor=0;pos.y=21;assert(not pcall(run),"STAGE away from park accepted")
pos.y=20;cargo=1;assert(not pcall(run),"STAGE with cargo accepted")
cargo=0;state.travel={};assert(not pcall(run),"STAGE with active travel accepted")
state.travel=nil;state.job=nil;assert(not pcall(run),"STAGE without saved job accepted")
state.job={task=8};run()
assert(files["usb_worker.lua"]==newW and files["usb_common.lua"]==newC)
assert(state.phase=="STAGE"and state.cursor==0 and state.job.task==8 and files["usb_worker_state.a"]=="state a"and files["usb_worker_state.b"]=="state b"and not files["usb_update_pending"],"STAGE checkpoint changed")
run()
-- A stationary PICKUP worker can also upgrade without losing its cargo or task.
files["usb_worker.lua"],files["usb_common.lua"]=oldW,oldC
state.phase="PICKUP";state.job.dockPos={x=12,y=16,z=30};cargo=3
assert(not pcall(run),"Away from leased pickup position accepted")
pos={x=12,y=16,z=30};state.travel={}
assert(not pcall(run),"Moving pickup accepted")
state.travel=nil;run()
assert(files["usb_worker.lua"]==newW and files["usb_common.lua"]==newC and state.phase=="PICKUP"and state.job.task==8 and cargo==3)
assert(files["usb_worker_state.a"]=="state a"and files["usb_worker_state.b"]=="state b")
print("PASS: updater preserves active parked or stationary pickup job and cargo, rejects wrong position and active flight")
