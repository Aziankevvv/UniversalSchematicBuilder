local E=setmetatable({},{__index=_G});E._G=E;local files,events,sent,lines={}, {},{},{}
local now=0;local to=42
E.fs={exists=function(n)return files[n]~=nil end,open=function(n,m)local v=m=="r"and files[n]or"";return{readAll=function()return v end,write=function(s)v=v..s end,close=function()if m=="w"then files[n]=v end end}end}
E.peripheral={getNames=function()return{"left"}end,getType=function()return"modem"end,wrap=function()return{isWireless=function()return true end}end}
E.colors={white=1,blue=2,lime=3,orange=4,cyan=5,yellow=6,red=7,gray=8,black=9}
local cy
E.term={getSize=function()return 26,20 end,isColor=function()return true end,setCursorPos=function(x,y)assert(x==1 and y>=1 and y<=20);cy=y end,setTextColor=function()end,setBackgroundColor=function()end,write=function(s)assert(#s==26);lines[cy]=s end,clear=function()end}
local function response(req,mode,detail,ok)return {req=req,status="REMOTE",project="TEST",mode=mode,total=200,done=100,online=64,workers=64,working=8,parked=56,docks=4,dockTotal=16,region=1,regions=3,cx=240,cz=730,list={{id=43,status="READY"}},ok=ok,detail=detail}end
local received=false
E.rednet={open=function()end,send=function(id,m,proto)
 assert(id==to and proto=="universal.schematic.builder.v1");sent[#sent+1]=m
 if m.kind=="remote_view"and not received then
  received=true;events[#events+1]={"rednet_message",99,response(m.req,"RUNNING"),proto}
  events[#events+1]={"rednet_message",42,response(m.req,"PAUSED"),proto}
  events[#events+1]={"char","s"}
 elseif m.kind=="remote_cmd"then
  assert(m.command=="START");events[#events+1]={"rednet_message",42,response(m.req,"RUNNING","Started",true),proto};events[#events+1]={"char","q"}
 end
 return true
end}
E.os=setmetatable({getComputerID=function()return 45 end,clock=function()return now end,epoch=function()return 100000+now end,startTimer=function()return 1 end,cancelTimer=function()end,pullEvent=function()now=now+.2;local e=table.remove(events,1);assert(e,"Unexpected wait");return table.unpack(e)end},{__index=os})
assert(loadfile("usb_remote.lua","t",E))("42")
assert(files["usb_remote_host.txt"]=="42"and #sent==2 and sent[2].command=="START")
assert(lines[4]:find("RUNNING",1,true)and lines[18]:find("OK: Started",1,true))
print("PASS: real Pocket program connects, ignores another sender, sends one START, displays verified reply, saves host ID")
