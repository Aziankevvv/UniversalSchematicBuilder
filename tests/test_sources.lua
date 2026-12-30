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
E.peripheral={call=function(n,m) if m=="size"then return n=="dock1"and 108 or 91 elseif m=="list"then return n=="dock1"and {}or {[1]={name="minecraft:coal_block",damage=0,count=1}}end end,getType=function(n)return n=="left"and"modem"or nil end,wrap=function()return{isWireless=function()return true end}end,find=function()return nil end}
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
local function readstate()return C.load("usb_host_state")end
local s=readstate();s.jobs[43]={task=1,phase="FILL",dock=1,cursor=0};s.leases[1]=43;s.flight={id=43,nonce=7,target=pos(0,8,0)};s.active=true;C.save("usb_host_state",s)
assert(not pcall(cli,"condenser","projecte:condenser_282","minecraft:coal_block@0"))
s=readstate();s.active=false;C.save("usb_host_state",s)
local old=readstate()
assert(not pcall(cli,"condenser","dock1","minecraft:coal_block@0"))
assert(not pcall(cli,"condenser","projecte:condenser_282","minecraft:stone@0"))
cli("condenser","projecte:condenser_282","minecraft:coal_block@0")
local new=readstate();assert(new.sources["projecte:condenser_282"].target=="minecraft:coal_block@0")
assert(new.jobs[43].phase==old.jobs[43].phase and new.leases[1]==43 and new.flight.nonce==7 and new.project==old.project)
assert(not pcall(cli,"store","projecte:condenser_282"))
print("PASS: new condenser while paused with active jobs, lease and flight preserved; wrong template, dock and running host rejected")
