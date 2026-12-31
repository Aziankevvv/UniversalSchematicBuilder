local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
local old
local filename=arg and arg[1] or "../USB-Regroup/usb_host.lua"
local f=io.open(filename,"rb")
if f then old=f:read("*a");f:close()
else
 local git=assert(io.popen("git show 9c3d4ed3f4e51516f91f305eff5b76d4bb60a76b:usb_host.lua","r"));old=git:read("*a");git:close()
end
assert(#old==82915,"Provide the previous host release as the first test argument")
local new=read("usb_host.lua")
local files={["usb_host.lua"]=old,["usb_common.lua"]="present",["usb_host_state.a"]="state a",["usb_host_state.b"]="state b",["usb_project_TEST.usb"]="project"}
local E=setmetatable({},{__index=_G});E._G=E;local active=true;local parked=false
E.fs={exists=function(n)return files[n]~=nil end,isDir=function()return false end,getSize=function(n)return #files[n]end,getFreeSpace=function()return 100000 end,
move=function(a,b)assert(files[a]and not files[b]);files[b]=files[a];files[a]=nil end,
open=function(n,m)if m:sub(1,1)=="r"and not files[n]then return nil end;local s=m:sub(1,1)=="r"and files[n]or"";return{readAll=function()return s end,write=function(v)s=s..v end,close=function()if m:sub(1,1)=="w"then files[n]=s end end}end}
E.dofile=function(n)return {load=function()return{active=active,jobs={[43]={recalled=parked}},reports={[43]={pos={x=1,y=2,z=3}}},parks={[43]={x=1,y=2,z=3}},wave={cancelled=parked}}end,eq=function(a,b)return a.x==b.x and a.y==b.y and a.z==b.z end,hash=function(s)local h=0;for i=1,#s do h=(h*131+s:byte(i))%2147483647 end;return h end}end
E.http={get=function()return{readAll=function()return new end,close=function()end}end};E.sleep=function()end;E.print=function()end
local function run()return assert(loadfile("usb_tier_update.lua","t",E))()end
assert(not pcall(run) and files["usb_host.lua"]==old)
active=false;assert(not pcall(run) and files["usb_host.lua"]==old);parked=true;run();assert(files["usb_host.lua"]==new and files["usb_host.lua.tier_backup"]==old)
assert(files["usb_host_state.a"]=="state a"and files["usb_host_state.b"]=="state b"and files["usb_project_TEST.usb"]=="project")
run();assert(files["usb_host.lua"]==new)
print("PASS: safe host update refuses active host, preserves program backup, project and state, repeat safe")
