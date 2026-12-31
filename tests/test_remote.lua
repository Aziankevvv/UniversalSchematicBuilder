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
cli("remote","45");assert(C.load("usb_host_state").remoteID==45 and C.load("usb_host_state").preview==44)
assert(not pcall(cli,"remote","44"));assert(not pcall(cli,"remote","43"));assert(not pcall(cli,"remote","42"))
local host=cli("run")
local function req(id,m)local n=#replies;host.handle(id,m);if #replies>n then assert(replies[#replies].id==id);return replies[#replies].m end end
assert(not req(99,{kind="remote_cmd",req="unauthorized",command="START"}))
assert(not req(44,{kind="remote_cmd",req="preview cannot control",command="START"}))
local r=req(45,{kind="remote_cmd",req="start0",command="START"});assert(r.ok==false and r.mode=="PAUSED")
assert(req(44,{kind="view",req="preview",pos=pos(0,4,0)}).status=="VIEW")
req(43,{kind="poll",req="worker",pos=pos(-4,8,-2),status="READY",fuel=800,limit=20000,capLoad=1,capRejoin=1,capTier=1})
r=req(45,{kind="remote_cmd",req="start1",command="START"});assert(r.ok and r.mode=="RUNNING" and r.online==1 and r.preview==44 and r.total==1)
r=req(43,{kind="poll",req="worker2",pos=pos(-4,8,-2),status="READY",fuel=800,limit=20000,capLoad=1,capRejoin=1,capTier=1});assert(r.status=="JOB")
r=req(45,{kind="remote_cmd",req="pause",command="PAUSE"});assert(r.ok and r.mode=="PAUSED"and r.working==1 and r.docks==1)
assert(C.load("usb_host_state").jobs[43] and C.load("usb_host_state").confirmed)
-- Duplicate command after restart preserves state and does not erase the task.
host=cli("run");r=req(45,{kind="remote_cmd",req="pause",command="PAUSE"});assert(r.ok and r.mode=="PAUSED")
r=req(45,{kind="remote_cmd",req="depot",command="DEPOT"});assert(r.ok and r.mode=="DEPOT / DRAIN"and r.working==1)
assert(C.load("usb_host_state").drain and C.load("usb_host_state").jobs[43])
assert(req(44,{kind="view",req="v2",pos=pos(0,4,0)}).status=="VIEW")
assert(req(45,{kind="remote_view",req="v3"}).mode=="DEPOT / DRAIN")
assert(not req(99,{kind="remote_view",req="v4"}))
r=req(45,{kind="remote_cmd",req="pause2",command="PAUSE"});assert(r.ok and r.mode=="PAUSED")
cli("remote","off");host=cli("run");assert(not req(45,{kind="remote_cmd",req="forbidden",command="START"}));assert(req(44,{kind="view",req="v5",pos=pos(0,4,0)}).status=="VIEW")
local after=C.load("usb_host_state");assert(after.place.x==0 and after.hash==P.hash and after.jobs[43]and after.preview==44 and after.remoteID==nil)
print("PASS: authorized Pocket controls, separate preview, rejected forged ID, start guard, save/restart, paused active job retained, depot drain and authorization revoke")
