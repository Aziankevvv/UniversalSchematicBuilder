-- Dedicated material host + 1-4 Crafty Turtle installer for UniversalSchematicBuilder.
-- Uses the verified, pinned CC-ME crafting engine without replacing the user's old host.
local a={...};local role=a[1] or "host"
local BASE="https://raw.githubusercontent.com/Aziankevvv/CC-ME-SYSTEM/49ddcdf1dfaa1694c3491dc3276e15583432cace/"
local USB="https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/"
local function check(ok,msg) if not ok then error(msg,0) end;return ok end
local function adler(data)
 local x,y=1,0
 for i=1,#data do
  x=(x+data:byte(i))%65521;y=(y+x)%65521
  if i%16384==0 then sleep(0)end
 end
 return y*65536+x
end
local function fetch(url,max,bytes,hash)
 local h,why=http.get(url,nil,true);check(h,"Download failed: "..tostring(why))
 local s=h.readAll();h.close()
 check(type(s)=="string"and #s>0 and #s<=max,"Download exceeds size limit: "..url)
 if bytes then check(#s==bytes and adler(s)==hash,"Wrong release bytes; retry: "..url)end
 return s
end
local function luaCheck(s,name)
 local f,e=load(s,"@"..name,"t",_ENV);check(f,"Invalid Lua file: "..tostring(e))
end
local function once(s,from,to)
 local i,j=s:find(from,1,true);check(i,"Unexpected crafting engine; patch marker missing")
 check(not s:find(from,j+1,true),"Ambiguous crafting engine patch marker")
 return s:sub(1,i-1)..to..s:sub(j+1)
end
local function hostCode(base,extension)
 base=once(base,'local MAX_WORKERS=64','local MAX_WORKERS=4')
 base=once(base,'local HOST_VERSION="1.6 Crafting Queue / 64 Workers"','local HOST_VERSION="USB Material Prep / 4 Workers"')
 base=once(base,'More than 64 workers detected. Select individual workers.','More than 4 workers detected. Select individual Crafty Turtles.')
 base=once(base,'Selection exceeds 64 total; choose individual numbers. Configuration unchanged.','Selection exceeds 4 total; choose individual numbers. Configuration unchanged.')
 base=once(base,'rule.size==91 and slot>=1 and slot<=91','rule.size==91 and slot>=2 and slot<=91')
 base=once(base,'rule.size==84 and slot>=43 and slot<=84','rule.size==84 and slot>=43 and slot<=84 and (not rule.item or key(it)==rule.item)')
 base=once(base,'  return {size=size}','  if item and item~="" then\n    if not item:match("^[%w_:%./%-]+@%d+$") then fail("MK2 target must be an exact item ID@metadata") end\n    return {size=size,item=item}\n  end\n  return {size=size}')
 base=once(base,'local function main()\n',extension..'\nlocal function main()\n')
 base=once(base,'  if args[1]=="learn" then','  if args[1]=="materials" then materialPrep.command(args[2],args[3]);return end\n  if args[1]=="learn" then')
 base=once(base,'return {loadDB=loadDB,commandHelp=commandHelp,','return {materialPrep=materialPrep,loadDB=loadDB,commandHelp=commandHelp,')
 base=once(base,'local lines={"TEKKIT STORAGE // COMMAND REFERENCE",""}','local lines={"USB MATERIAL PREPARATION","storage materials FILE_OR_RAW_GITHUB_URL PLAN|PREPARE","PLAN is read only. PREPARE crafts missing items into shared buffers.","","TEKKIT STORAGE // COMMAND REFERENCE",""}')
 return base
end
local function readBytes(path)
 local f=assert(fs.open(path,"rb"));local s=f.readAll();f.close();return s
end
local function installFiles(files)
 local bytes=0
 for name,data in pairs(files)do
  check(not fs.exists(name..".matnew"),"Remove interrupted installer temporary file "..name..".matnew after inspection.")
  if fs.exists(name)then check(not fs.isDir(name)and readBytes(name)==data,"Different existing file: "..name..". Use a dedicated fresh computer.")
  else bytes=bytes+#data end
 end
 local free=fs.getFreeSpace and fs.getFreeSpace('/') or 'unlimited'
 check(free=='unlimited' or (type(free)=='number' and free>=bytes+4096),"Insufficient disk space (need "..(bytes+4096).." free bytes).")
 for name,data in pairs(files)do
  if not fs.exists(name)then
   local tmp=name..".matnew";local f=assert(fs.open(tmp,"wb"))
   for i=1,#data,8192 do f.write(data:sub(i,i+8191));if i%32768==1 then sleep(0)end end
   f.close();check(readBytes(tmp)==data,"File verification failed: "..name)
   fs.move(tmp,name);print("Installed "..name)
  else print("Verified existing "..name)end
 end
end
local function workerStartup(id)
 return 'sleep(5)\nwhile true do\n shell.run("storage","turtle","'..id..'")\n sleep(5)\nend\n'
end
if rawget(_G,"MATERIAL_INSTALL_TEST")then return {adler=adler,hostCode=hostCode,installFiles=installFiles,workerStartup=workerStartup}end
check(role=="host"or role=="worker","Usage: material_install.lua host | worker HOST_ID [SWITCH]")
check(http,"HTTP API not available")
if role=="worker"then
 check(turtle and type(turtle.craft)=="function","This must be a Crafty Turtle.")
 local id=tonumber(a[2]);check(id and id==math.floor(id)and id>=0 and id<=2147483647,"Enter the separate material host computer ID.")
 id=tostring(id)
 local start=workerStartup(id);local old=nil
 for _,path in ipairs({"startup","startup.lua"})do
  if fs.exists(path)then check(not old,"Both startup files exist; resolve manually");check(not fs.isDir(path),"Startup is a directory; inspect first");old=path end
 end
 if old and readBytes(old)~=start then
  check(a[3]=="SWITCH","Existing startup belongs to another program. Re-run worker installer with SWITCH only if you intend to repurpose it.")
  check(not fs.exists(old..".material_backup"),"Startup backup exists; inspect first")
 end
 local base=fetch(BASE.."storage.lua",250000,232488,1795894615);luaCheck(base,"storage.lua")
 installFiles({["storage.lua"]=base})
 if old and readBytes(old)~=start then fs.move(old,old..".material_backup");print("Saved previous startup as "..old..".material_backup");old=nil end
 if not old then installFiles({["startup.lua"]=start})end
 print("Worker saved for material host "..id..". Reboot to start automatically.")
else
 check(not turtle,"Host installation requires a separate computer, not a Turtle.")
 local base=fetch(BASE.."storage.lua",250000,232488,1795894615)
 local extension=fetch(USB.."material_extension.lua",16000,12464,1621621707)
 local storage=hostCode(base,extension);luaCheck(storage,"storage.lua")
 local db=fetch(BASE.."storage_recipes.db",650000,643292,3092692907)
 local imp=fetch(USB.."usb_import.lua",50000);luaCheck(imp,"usb_import.lua")
 local mat=fetch(USB.."usb_materials.lua",30000);luaCheck(mat,"usb_materials.lua")
 installFiles({["storage.lua"]=storage,["storage_recipes.db"]=db,["usb_import.lua"]=imp,["usb_materials.lua"]=mat})
 print("Material host ready: up to four dedicated Crafty Turtles, direct storage only.")
 print("Run storage setup, then storage workers.")
 print("Use storage materials FILE_OR_RAW_GITHUB_URL PLAN before PREPARE.")
end
