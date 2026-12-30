-- Real host command and return/finish protocol. No real inventories are used.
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
local function item(n,q)return {name="minecraft:"..n,damage=0,count=q}end
local void="railcraft:chest_void_999"
local dock={[5]=item("stone_slab",13),[18]=item("stone",10)}
local destroyed=0;local disabled=false
E.peripheral={call=function(n,m,...)
 if m=="size"then return 108
 elseif m=="list"then assert(n=="dock1");local out={};for i,it in pairs(dock)do out[i]=item(it.name:sub(11),it.count)end;return out
 elseif m=="pushItems"then
  local dst,i,q=...;assert(n=="dock1"and dst==void and dock[i].name=="minecraft:stone_slab")
  if disabled then return 0 end
  assert(q<=dock[i].count);dock[i].count=dock[i].count-q;if dock[i].count==0 then dock[i]=nil end;destroyed=destroyed+q;return q
 end;error(m)
end,getType=function(n)return n=="left"and"modem"or nil end,wrap=function()return{isWireless=function()return true end}end,find=function()return nil end}
E.rednet={open=function()end,send=function(id,m,proto)replies[#replies+1]={id=id,m=m,proto=proto};return true end}
E.USB_TEST=true;E.print=function()end;E.sleep=function()end
local C=E.dofile("usb_common.lua")
local function pos(x,y,z)return {x=x,y=y,z=z}end
local data="USB1\n2 1 1 2 2\nminecraft:stone_slab 0 minecraft:stone_slab 0 64\nminecraft:stone 0 minecraft:stone 0 64\n"..string.char(0,0,0,0,0,1,0,1,0,1,0,0,0,1,0,2)
local P=C.parse(data);files["usb_project_TEST.usb"]=data
local state={seq=0,ids={43},parks={[43]=pos(-4,8,-2)},docks={{name="dock1",pos=pos(-4,4,0)}},sources={},ready={[43]=true},reports={},jobs={[43]={task=1,phase="BUILD",slots={}}},done={},leases={},active=false,confirmed=true,window=1,autoAlign=true,project="TEST",hash=P.hash,place={x=0,y=4,z=0,rot=0,mirror=false}}
C.save("usb_host_state",state);C.save("usb_host_state",state)
local function cli(...)return assert(loadfile("usb_host.lua","t",E))(...)end
assert(not pcall(cli,"void",void))
assert(not pcall(cli,"void","dock1","YES"))
assert(not pcall(cli,"store",void))
cli("void",void,"YES")
local s=C.load("usb_host_state");s.active=true;C.save("usb_host_state",s)
local host=cli("run")
local rnum=0
local function req(kind,extra)
 rnum=rnum+1;local m={kind=kind,req=tostring(rnum),task=1,cursor=1,capVoid=1,pos=state.parks[43]}
 for k,v in pairs(extra or {})do m[k]=v end;host.handle(43,m);return replies[#replies].m
end
assert(req("return",{cargo={["minecraft:stone_slab@0"]=7,["minecraft:stone@0"]=3,["minecraft:coal_block@0"]=2}}).status=="OK")
-- Returned cargo merges with old stock; unrelated additions and future
-- material must be left alone. More slabs than reported are not eligible.
dock[5].count=22;dock[18].count=13;dock[20]=item("coal_block",2)
assert(req("finish").status=="WAIT")
assert(destroyed==7 and dock[5].count==15 and dock[18].count==13 and dock[20].count==2)
-- Restart in the middle of completion; transfer cap was persisted.
host=cli("run");assert(req("finish").status=="OK")
assert(destroyed==7 and host.state().done[1] and not host.state().jobs[43])
assert(req("finish").status=="OK"and destroyed==7)
print("PASS: verified returns only, pre-existing stock, surplus above reported amount, future material, fuel and repeated/restarted completion protected")

-- Separate run: a failed transfer releases the worker; existing stock stays.
local function reset(cargo,cap)
 dock={[5]=item("stone_slab",13),[18]=item("stone",10)}
 state.active=false;state.jobs={[43]={task=1,phase="BUILD",slots={}}};state.done={};state.leases={};state.voidChest=void
 C.save("usb_host_state",state);C.save("usb_host_state",state)
 local t=C.load("usb_host_state");t.active=true;C.save("usb_host_state",t)
 host=cli("run")
 assert(req("return",{cargo=cargo,capVoid=cap}).status=="OK")
 dock[5].count=20
end
reset({["minecraft:stone_slab@0"]=7},1);disabled=true
assert(req("finish").status=="OK"and dock[5].count==20 and destroyed==7)
reset({["minecraft:stone_slab@0"]=7},0);disabled=false
assert(req("finish").status=="OK"and dock[5].count==20 and destroyed==7)
print("PASS: failed transfer and legacy-worker return safely retained")
