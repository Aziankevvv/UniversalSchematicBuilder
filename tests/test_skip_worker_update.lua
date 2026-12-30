local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
local function hash(s)local h=0;for i=1,#s do h=(h*131+s:byte(i))%2147483647 end;return h end
local function previous(name)
 local f=io.open("before/"..name,"rb");if not f then f=assert(io.popen("git show 7a2c6fc86d7aaf163f7cca79150e5e6a34004d64:"..name,"r"))end
 local b=f:read("*a");f:close();return b
end
local oldW,oldC=previous("usb_worker.lua"),previous("usb_common.lua")
local newW,newC=read("usb_worker.lua"),read("usb_common.lua")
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
local function run()return assert(loadfile("usb_skip_worker_update.lua","t",E))()end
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
-- Exact v0.1 repair-capable release was still installed on a parked STAGE worker.
local f=io.open("before/legacy_worker.lua","rb")
if not f then f=assert(io.popen("git show 6b074c898f90edbe39d3856e844acccae2a8001c:usb_worker.lua","r"))end
local v01=f:read("*a");f:close()
v01=v01:gsub("\r\n","\n")
assert(#v01==16691 and hash(v01)==872912332)
files["usb_worker.lua"],files["usb_common.lua"]=v01,oldC
run()
assert(files["usb_worker.lua"]==newW and files["usb_common.lua"]==newC and state.phase=="STAGE"and state.job.task==8 and state.cursor==0)
assert(files["usb_worker_state.a"]=="state a"and files["usb_worker_state.b"]=="state b"and not files["usb_update_pending"])
run()
print("PASS: parked idle/recall/stage guards, zero cursor and empty STAGE cargo, preserved task and checkpoint, corrupt download rollback, idempotent")
