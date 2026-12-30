-- Real host command entrypoint and real remote packet handler with persisted checkpoints.
local function serial(v)
 if type(v)=="table"then local t={"{"};for k,x in pairs(v)do t[#t+1]="["..serial(k).."]="..serial(x)..","end;t[#t+1]="}";return table.concat(t)
 elseif type(v)=="string"then return string.format("%q",v)else return tostring(v)end
end
local E=setmetatable({},{__index=_G});E._G=E;local files={};local replies={}
E.textutils={serialize=serial,unserialize=function(s)return assert(load("return "..s))()end}
E.fs={exists=function(n)return files[n]~=nil end,delete=function(n)files[n]=nil end,move=function(a,b)assert(files[a]);files[b]=files[a];files[a]=nil end,
 open=function(n,m)if m:sub(1,1)=="r"and not files[n]then return nil end;local v=m:sub(1,1)=="r"and files[n]or"";return {readAll=function()return v end,write=function(s)v=v..s end,close=function()if m:sub(1,1)=="w"then files[n]=v end end}end}
E.dofile=function(n)return assert(loadfile(n,"t",E))()end
E.os=setmetatable({getComputerID=function()return 42 end,clock=function()return 1 end},{__index=os})
E.peripheral={getType=function(n)return n=="left"and"modem"or nil end,wrap=function()return{isWireless=function()return true end}end,find=function()return nil end}
E.rednet={open=function()end,send=function(id,m,proto)replies[#replies+1]={id=id,m=m,proto=proto};return true end}
E.USB_TEST=true;E.print=function()end
local C=E.dofile("usb_common.lua")
local function pos(x,y,z)return {x=x,y=y,z=z}end
local data="USB1\n1 1 1 1 1\nminecraft:stone 0 minecraft:stone 0 64\n"..string.char(0,0,0,0,0,1,0,1)
local P=C.parse(data);files["usb_project_TEST.usb"]=data
local state={seq=0,ids={43},parks={[43]=pos(-4,8,-2)},docks={{name="dock1",pos=pos(-4,4,0)}},sources={},ready={[43]=true},reports={},jobs={},done={},leases={},active=false,confirmed=true,window=1,autoAlign=true,project="TEST",hash=P.hash,place={x=0,y=4,z=0,rot=0,mirror=false},preview=44}
C.save("usb_host_state",state);C.save("usb_host_state",state)
local function cli(...)return assert(loadfile("usb_host.lua","t",E))(...)end

local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
E.http={get=function(url)
 local name=url:match("([^/]+)$");local data=read(name)
 return{readAll=function()return data end,close=function()end}
end}
cli("rollout","on")
local host=cli("run")
local function req(id,m)local n=#replies;host.handle(id,m);if #replies>n then return replies[#replies].m end end
local m={kind="poll",req="old",pos=pos(-4,8,-2),status="READY",fuel=800,limit=20000}
local r=req(43,m);assert(r.status=="UPDATE"and r.workerHash==C.hash(read("usb_worker.lua"))and r.commonHash==C.hash(read("usb_common.lua")))
assert(req(43,{kind="updated",req="installed",pos=pos(-4,8,-2),status="INSTALLED"}).status=="OK")
m.req="new";m.capDepot=1;m.capRecall=1;m.capRedirect=1;m.capNav=1;assert(req(43,m).status=="PAUSE")
assert(not C.load("usb_host_state").rollout)
print("PASS: actual host rollout updates only idle parked worker and stops after capability acknowledgement")
