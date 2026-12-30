-- Real host command entrypoint and real remote packet handler with persisted checkpoints.
local function serial(v)
 if type(v)=="table"then local t={"{"};for k,x in pairs(v)do t[#t+1]="["..serial(k).."]="..serial(x)..","end;t[#t+1]="}";return table.concat(t)
 elseif type(v)=="string"then return string.format("%q",v)else return tostring(v)end
end
local now=1;local E=setmetatable({},{__index=_G});E._G=E;local files={};local replies={}
E.textutils={serialize=serial,unserialize=function(s)return assert(load("return "..s))()end}
E.fs={exists=function(n)return files[n]~=nil end,delete=function(n)files[n]=nil end,move=function(a,b)assert(files[a]);files[b]=files[a];files[a]=nil end,
 open=function(n,m)if m:sub(1,1)=="r"and not files[n]then return nil end;local v=m:sub(1,1)=="r"and files[n]or"";return {readAll=function()return v end,write=function(s)v=v..s end,close=function()if m:sub(1,1)=="w"then files[n]=v end end}end}
E.dofile=function(n)return assert(loadfile(n,"t",E))()end
E.os=setmetatable({getComputerID=function()return 42 end,clock=function()return now end},{__index=os})
E.peripheral={getType=function(n)return n=="left"and"modem"or nil end,wrap=function()return{isWireless=function()return true end}end,find=function()return nil end}
E.rednet={open=function()end,send=function(id,m,proto)replies[#replies+1]={id=id,m=m,proto=proto};return true end}
E.USB_TEST=true;E.print=function()end
local C=E.dofile("usb_common.lua")
local function pos(x,y,z)return {x=x,y=y,z=z}end
local data="USB1\n1 1 1 1 1\nminecraft:stone 0 minecraft:stone 0 64\n"..string.char(0,0,0,0,0,1,0,1)
local P=C.parse(data);files["usb_project_TEST.usb"]=data
local state={seq=0,ids={43},parks={[43]=pos(-4,8,-2)},docks={{name="dock1",pos=pos(-4,4,0)}},sources={},ready={[43]=true},reports={},jobs={},done={},leases={},active=false,confirmed=true,window=1,autoAlign=true,project="TEST",hash=P.hash,place={x=0,y=4,z=0,rot=0,mirror=false},preview=44}
state.ids={};state.parks={};state.ready={};state.remoteID=150
for i=1,64 do local id=200+i;state.ids[i]=id;state.parks[id]=pos(-4,8,-i);state.ready[id]=true end
C.save("usb_host_state",state);C.save("usb_host_state",state)
local function cli(...)return assert(loadfile("usb_host.lua","t",E))(...)end

local function read(n)local f=assert(io.open(n,"rb"));local s=f:read("*a");f:close();return s end
E.http={get=function(url)
 local name=url:match("([^/]+)$");local data=read(name)
 return{readAll=function()return data end,close=function()end}
end}
local h=cli("run");local q=h.newInbox()
for r=1,20 do for i,id in ipairs(state.ids)do q.push("rednet_message",id,{req="attempt"..r,kind="poll",pos=state.parks[id],fuel=800,limit=20000},C.proto)end end
q.push("rednet_message",999,{req="foreign",kind="poll"},C.proto)
q.push("rednet_message",150,{req="status",kind="remote_view"},C.proto)
q.push("rednet_message",150,{req="depot",kind="remote_cmd",command="DEPOT"},C.proto)
assert(q.pop()[3].req=="depot","DEPOT must take priority")
for i,id in ipairs(state.ids)do local e=q.pop();assert(e[2]==id and e[3].req=="attempt20","FIFO fairness and newest request");h.handle(e[2],e[3]);assert(replies[#replies].m.req=="attempt20")end
assert(q.pop()[3].req=="status"and not q.pop(),"No duplicate retry or unauthorized item")
local r=h.state().reports[201];assert(h.workerStatus(201,r)=="poll")
now=17;assert(h.workerStatus(201,r)=="LINK DELAY")
now=47;assert(h.workerStatus(201,r)=="OFFLINE")
print("PASS: 64-worker retry storm, fair bounded inbox, DEPOT priority, stale status and actual host replies")
