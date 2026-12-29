-- Universal Schematic Builder placement preview
local C=dofile("usb_common.lua")
local A={...};local host=assert(C.integer(A[1]),"Usage: usb_preview HOST_ID [GPS_Y_OFFSET]")
local dy=tonumber(A[2]or 0)or 0
local g
for _,n in ipairs(peripheral.getNames())do
 local p=peripheral.wrap(n);if p and p.canvas3d then g=p;break end
end
C.modem()
local group,textObject
local function clear()
 if group then pcall(group.remove);group=nil end
 if textObject then pcall(textObject.remove);textObject=nil end
end
local function show(r,p)
 clear()
 term.clear();term.setCursorPos(1,1);print("UNIVERSAL BUILDER PREVIEW")
 if r.status~="VIEW"then print(r.detail or r.status);return end
 local q=r.place;print(r.project.." | "..r.total.." blocks");print("Origin "..C.pos(q));print(("Size %d x %d x %d"):format(r.w,r.h,r.l));print("Rotation "..q.rot.." degrees | mirror "..tostring(q.mirror));print("Q = exit")
 if not g then print("No Overlay Glasses module; text preview only.");return end
 group=g.canvas3d().create()
 local function pt(x,y,z)return {x-p.x,y-p.y+dy,z-p.z}end
 local function line(a,b)group.addLine(pt(a[1],a[2],a[3]),pt(b[1],b[2],b[3]),2,0x33CCFFFF)end
 local x,y,z=q.x,q.y,q.z;local X,Y,Z=x+r.w,y+r.h,z+r.l
 local v={{x,y,z},{X,y,z},{X,y,Z},{x,y,Z},{x,Y,z},{X,Y,z},{X,Y,Z},{x,Y,Z}}
 for _,e in ipairs({{1,2},{2,3},{3,4},{4,1},{5,6},{6,7},{7,8},{8,5},{1,5},{2,6},{3,7},{4,8}})do line(v[e[1]],v[e[2]])end
 -- Origin marker and orientation axes: red +X, green +Y, cyan +Z.
 group.addBox(x-p.x,y-p.y+dy,z-p.z,1,1,1,0xFFFF0080)
 for _,b in ipairs(r.boxes or {})do group.addBox(b.x-p.x,b.y-p.y+dy,b.z-p.z,b.w,b.h,b.d,0x3399FF58)end
 textObject=g.canvas().addText({8,8},r.project.." | "..C.pos(q).." | "..q.rot.." deg",0xFFFFFFFF,1)
end
local function loop()
 while true do
  local x,y,z=gps.locate(5)
  if x then
   local p={x=x,y=y,z=z};local req=tostring(os.clock())
   rednet.send(host,{kind="view",req=req,pos=p},C.proto)
   local untilAt=os.clock()+4;local r
   repeat local id,m=rednet.receive(C.proto,math.max(.05,untilAt-os.clock()));if id==host and type(m)=="table"and m.req==req then r=m;break end until os.clock()>=untilAt
   if r then local xx,yy,zz=gps.locate(5);if xx then show(r,{x=xx,y=yy,z=zz})else clear()end else clear();print("Host not responding")end
  else clear();print("GPS unavailable")end
  sleep(2)
 end
end
local function key()while true do local _,c=os.pullEvent("char");if c:lower()=="q"then return end end end
local ok,e=pcall(function()parallel.waitForAny(loop,key)end);clear();if not ok then error(e,0)end
