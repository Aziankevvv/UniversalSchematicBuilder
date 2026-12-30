local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
local old
local filename=arg and arg[1] or "before/usb_worker.lua"
local f=io.open(filename,"rb")
if f then old=f:read("*a");f:close()
else
 local git=assert(io.popen("git show c07435175922b901bbd31cbdfd037b0b3168e115:usb_host.lua","r"));old=git:read("*a");git:close()
end
assert(#old==18715,"Provide the previous host release as the first test argument")
local new=read("usb_worker.lua")
local files={["usb_update_pending"]="1",["usb_worker.lua"]=old,["usb_common.lua"]="present",["usb_worker_state.a"]="state a",["usb_worker_state.b"]="state b",["usb_project_TEST.usb"]="project"}
local E=setmetatable({},{__index=_G});E._G=E;local active=true; E.turtle={}
E.fs={exists=function(n)return files[n]~=nil end,isDir=function()return false end,getSize=function(n)return #files[n]end,getFreeSpace=function()return 100000 end,
move=function(a,b)assert(files[a]and not files[b]);files[b]=files[a];files[a]=nil end,
open=function(n,m)if m:sub(1,1)=="r"and not files[n]then return nil end;local s=m:sub(1,1)=="r"and files[n]or"";return{readAll=function()return s end,write=function(v)s=s..v end,close=function()if m:sub(1,1)=="w"then files[n]=s end end}end}
E.dofile=function(n)return {load=function()return{active=active}end,hash=function(s)local h=0;for i=1,#s do h=(h*131+s:byte(i))%2147483647 end;return h end}end
E.http={get=function()return{readAll=function()return new end,close=function()end}end};E.sleep=function()end;E.print=function()end
local function run()return assert(loadfile("usb_worker_recall_update.lua","t",E))()end
assert(not pcall(run) and files["usb_worker.lua"]==old)
files["usb_update_pending"]=nil;active=false;run();assert(files["usb_worker.lua"]==new and files["usb_worker.lua.redirect_backup"]==old)
assert(files["usb_worker_state.a"]=="state a"and files["usb_worker_state.b"]=="state b"and files["usb_project_TEST.usb"]=="project")
run();assert(files["usb_worker.lua"]==new)
print("PASS: safe worker update refuses interrupted rollback, preserves program backup, project and state, repeat safe")
