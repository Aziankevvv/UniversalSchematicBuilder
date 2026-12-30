-- Universal Schematic Builder | Pocket remote v1
-- Separate from the Neural Interface hologram. No worker or project data written.
local A={...};local cfg="usb_remote_host.txt";local host=tonumber(A[1])
if not host and fs.exists(cfg)then local f=assert(fs.open(cfg,"r"));host=tonumber(f.readAll());f.close()end
assert(host and host>=0 and host<=2147483647 and host==math.floor(host)and host~=os.getComputerID(),"Usage: usb_remote HOST_ID")
local f=assert(fs.open(cfg,"w"));f.write(tostring(host));f.close()
local found=false
for _,n in ipairs(peripheral.getNames())do
 if peripheral.getType(n)=="modem"then local p=peripheral.wrap(n);if p and p.isWireless and p.isWireless()then rednet.open(n);found=true;break end end
end
assert(found,"Attach an Ender or wireless modem")
local PROTO="universal.schematic.builder.v1"
local page,serial=1,0
local view,pending,lastSeen
local notice="Connecting..."
local function send(kind,command)
 serial=serial+1
 local req=tostring(os.epoch and os.epoch("utc")or os.clock())..":"..os.getComputerID()..":"..serial
 local ok=rednet.send(host,{kind=kind,command=command,req=req},PROTO)
 if command then
  pending={req=req,at=os.clock()}
  notice=ok and("Sending "..command.."...")or"Send failed; check modem"
 end
end
local function row(y,s,fg,bg)
 local w,h=term.getSize();if y<1 or y>h then return end
 term.setCursorPos(1,y)
 if term.isColor()then term.setTextColor(fg or colors.white);term.setBackgroundColor(bg or colors.black)end
 term.write((s..string.rep(" ",w)):sub(1,w))
end
local function draw()
 local w,h=term.getSize()
 row(1," USB | POCKET CONTROL",colors.white,colors.blue)
 row(2,"Host "..host.." | "..(lastSeen and os.clock()-lastSeen<5 and "ONLINE"or"OFFLINE"),lastSeen and os.clock()-lastSeen<5 and colors.lime or colors.orange)
 local v=view
 if v then
  local pct=v.total>0 and math.floor(math.min(v.done,v.total)*1000/v.total)/10 or 0
  row(3,v.project,colors.cyan)
  row(4,v.mode.."  "..pct.."%",v.mode=="RUNNING"and colors.lime or colors.yellow)
  row(5,v.done.."/"..v.total.." blocks")
  local bw=math.max(1,w-2);local filled=math.floor(bw*pct/100)
  row(6,"["..string.rep("#",filled)..string.rep("-",bw-filled).."]",colors.lime)
  row(7,("Workers %d/%d online"):format(v.online,v.workers))
  row(8,("Jobs %d | Parked %d"):format(v.working,v.parked))
  row(9,("Docks %d/%d | R %d/%d"):format(v.docks,v.dockTotal,v.region,v.regions))
  if v.cx and v.cz then row(10,("X%d..%d Z%d..%d"):format(v.cx,v.cx+4,v.cz,v.cz+4),colors.yellow)else row(10,"")end
  local per=math.max(0,h-14);local pages=math.max(1,math.ceil(#v.list/math.max(1,per)));page=math.max(1,math.min(page,pages))
  for i=1,per do local r=v.list[(page-1)*per+i];row(10+i,r and(r.id.." "..r.status)or"",r and r.status=="OFFLINE"and colors.red or colors.white)end
  row(h-3,"Page "..page.."/"..pages.." | [N] NEXT")
 else for y=3,h-3 do row(y,y==4 and"Waiting for host..."or"")end end
 row(h-2,notice,pending and colors.yellow or colors.white)
 row(h-1,"[S] START     [P] PAUSE",colors.white,colors.blue)
 row(h,"[D] DEPOT     [Q] EXIT",colors.white,colors.gray)
end
local function command(c)
 if pending then notice="Wait for command result";return end
 if not lastSeen or os.clock()-lastSeen>=5 then notice="Host offline; no command sent";return end
 send("remote_cmd",c)
end
local function nextPage()
 if view then local _,h=term.getSize();local per=math.max(1,h-14);page=page+1;if page>math.max(1,math.ceil(#view.list/per))then page=1 end end
end
send("remote_view");draw()
local timer=os.startTimer(1)
while true do
 local e,a,b,c=os.pullEvent()
 if e=="rednet_message"and a==host and c==PROTO and type(b)=="table"then
  if b.status=="REMOTE"then
   if type(b.list)=="table"and type(b.total)=="number"and type(b.done)=="number"then view=b;lastSeen=os.clock()
    if pending and b.req==pending.req then notice=(b.ok and "OK: "or"Rejected: ")..tostring(b.detail or"");pending=nil
    elseif not pending and notice=="Connecting..."then notice="Connected"end
   end
  elseif pending and b.req==pending.req and b.status=="ERROR"then notice="Rejected: "..tostring(b.detail);pending=nil end
 elseif e=="timer"and a==timer then
  if pending and os.clock()-pending.at>5 then pending=nil;notice="Ack timeout; check status"end
  send("remote_view");timer=os.startTimer(1)
 elseif e=="char"then
  local k=a:lower()
  if k=="q"then break elseif k=="s"then command("START")elseif k=="p"then command("PAUSE")elseif k=="d"then command("DEPOT")elseif k=="n"then nextPage()end
 elseif e=="mouse_click"then
  local _,h=term.getSize()
  if c==h-1 then command(b<=12 and"START"or"PAUSE")
  elseif c==h then if b<=12 then command("DEPOT")else break end
  elseif c==h-3 then nextPage()end
 end
 draw()
end
os.cancelTimer(timer);term.setBackgroundColor(colors.black);term.setTextColor(colors.white);term.clear();term.setCursorPos(1,1)
