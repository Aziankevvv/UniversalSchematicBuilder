local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
local old
local filename=arg and arg[1] or "before/usb_host.lua"
local f=io.open(filename,"rb")
if f then old=f:read("*a");f:close()
else
 local git=assert(io.popen("git show 118426755817378487fb5163f0b37c9c786905a3:usb_host.lua","r"));old=git:read("*a");git:close()
end
assert(#old==78967,"Provide the previous host release as the first test argument")
local function release(name)
 local f=io.open("../USB-Regroup/"..name,"rb")or assert(io.popen("git show 9c3d4ed3f4e51516f91f305eff5b76d4bb60a76b:"..name,"r"))
 local b=f:read("*a");f:close();return b
end
local new=release("usb_host.lua")
local files={["usb_host.lua"]=old,["usb_common.lua"]="present",["usb_host_state.a"]="state a",["usb_host_state.b"]="state b",["usb_project_TEST.usb"]="project"}
local E=setmetatable({},{__index=_G});E._G=E;local active=true
E.fs={exists=function(n)return files[n]~=nil end,isDir=function()return false end,getSize=function(n)return #files[n]end,getFreeSpace=function()return 100000 end,
move=function(a,b)assert(files[a]and not files[b]);files[b]=files[a];files[a]=nil end,
open=function(n,m)if m:sub(1,1)=="r"and not files[n]then return nil end;local s=m:sub(1,1)=="r"and files[n]or"";return{readAll=function()return s end,write=function(v)s=s..v end,close=function()if m:sub(1,1)=="w"then files[n]=s end end}end}
E.dofile=function(n)return {load=function()return{active=active}end,hash=function(s)local h=0;for i=1,#s do h=(h*131+s:byte(i))%2147483647 end;return h end}end
E.http={get=function()return{readAll=function()return new end,close=function()end}end};E.sleep=function()end;E.print=function()end
local function run()return assert(loadfile("usb_luna_resume_update.lua","t",E))()end
assert(not pcall(run) and files["usb_host.lua"]==old)
active=false;run();assert(files["usb_host.lua"]==new and files["usb_host.lua.regroup_backup"]==old)
assert(files["usb_host_state.a"]=="state a"and files["usb_host_state.b"]=="state b"and files["usb_project_TEST.usb"]=="project")
run();assert(files["usb_host.lua"]==new)
print("PASS: safe host update refuses active host, preserves program backup, project and state, repeat safe")
