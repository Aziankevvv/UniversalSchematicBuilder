-- One-command bootstrap; never overwrites Eclipse programs/checkpoints.
local A={...};local role=A[1]or"host"
local URL="https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/"
local function readBytes(p)local f=assert(fs.open(p,"rb"));local s=f.readAll();f.close();return s end
local function download(p)
 local h,e=http.get(URL..p,nil,true);assert(h,"Download failed: "..tostring(e))
 local data=h.readAll();h.close();assert(type(data)=="string"and #data>100 and load(data,"@"..p),"Invalid release file "..p)
 if fs.exists(p)then assert(readBytes(p)==data,"Different existing USB program: "..p..". Use central update or preserve backup.");return end
 local temp=p..".install";assert(not fs.exists(temp),"Remove incomplete USB .install file before retry")
 local f=assert(fs.open(temp,"wb"));for i=1,#data,8192 do f.write(data:sub(i,i+8191));sleep(0)end;f.close()
 assert(readBytes(temp)==data,"File verification failed");fs.move(temp,p)
end
if role=="host"then
 assert(not turtle,"Run HOST install on the construction computer")
 download("usb_common.lua");download("usb_import.lua");download("usb_host.lua");download("usb_startup.lua")
 if not(fs.exists("usb_host_state.a")or fs.exists("usb_host_state.b"))then shell.run("usb_host","setup",A[2]or"new")end
 assert(fs.exists("usb_host_state.a")or fs.exists("usb_host_state.b"),"Host setup incomplete")
elseif role=="worker"then
 assert(turtle,"Run WORKER install on a Turtle");local host=assert(tonumber(A[2]),"Enter host ID")
 download("usb_common.lua");download("usb_worker.lua");download("usb_startup.lua")
 if not(fs.exists("usb_worker_state.a")or fs.exists("usb_worker_state.b"))then
  local level=turtle.getFuelLevel()
  if level~="unlimited"and level<400 then
   for i=1,16 do local it=turtle.getItemDetail(i);if it and it.name=="minecraft:coal_block"and it.count==1 then turtle.select(i);assert(turtle.refuel(1));break end end
  end
  shell.run("usb_worker","setup",tostring(host))
 end
 assert(fs.exists("usb_worker_state.a")or fs.exists("usb_worker_state.b"),"Worker registration incomplete; preserve all old checkpoints")
elseif role=="preview"then
 download("usb_common.lua");download("usb_preview.lua");print("Run usb_preview HOST_ID");return
else error("Usage: usb_install host new|eclipse [SWITCH] | worker HOST_ID [SWITCH] | preview")end
assert(not(fs.exists("startup")and fs.exists("startup.lua")),"Two startup files present; resolve manually")
local old=fs.exists("startup")and"startup"or(fs.exists("startup.lua")and"startup.lua")
local wantSwitch=A[3]=="SWITCH"
if old and not wantSwitch then
 print("Existing startup preserved. To run automatically, use explicit SWITCH only after stopping Eclipse Luna.")
elseif old and readBytes(old)~=readBytes("usb_startup.lua")then
 assert(not(fs.exists("usb_original_startup_backup")or fs.exists("usb_original_startup_backup.lua")),"An original startup backup already exists")
 local b=old=="startup"and"usb_original_startup_backup"or"usb_original_startup_backup.lua"
 fs.move(old,b);fs.copy("usb_startup.lua","startup.lua")
 print("Original startup saved as "..b)
elseif not old then fs.copy("usb_startup.lua","startup.lua")end
if role=="worker"then
 if fs.exists("startup.lua")and readBytes("startup.lua")==readBytes("usb_startup.lua")then print("Worker installed; rebooting into USB.");sleep(1);os.reboot()
 else print("Worker installed. Do not start both systems. Re-run installer with SWITCH to activate automatic USB startup.")end
else print("Host installed. Run usb_host run.")end
