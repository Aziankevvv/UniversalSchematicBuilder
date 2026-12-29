local function bytes(p)local f=assert(io.open(p,'rb'));local d=f:read('*a');f:close();return d end
local base,db,ext=bytes('base.lua'),bytes('storage_recipes.db'),bytes('material_extension.lua')
local source={['storage.lua']=base,['storage_recipes.db']=db,['material_extension.lua']=ext,['usb_import.lua']=bytes('usb_import.lua'),['usb_materials.lua']=bytes('usb_materials.lua')}
local files={};local diskCap=1000000
local function used()local n=0;for _,s in pairs(files)do n=n+#s end;return n end
sleep=function()end
fs={exists=function(p)return files[p]~=nil end,isDir=function()return false end,getFreeSpace=function()return diskCap-used()end,
 move=function(from,to)assert(files[from]and not files[to]);files[to]=files[from];files[from]=nil end,
 open=function(p,m)
  if m=='rb'then if not files[p]then return nil end;return {readAll=function()return files[p]end,close=function()end}end
  assert(m=='wb');return {write=function(s)files[p]=(files[p]or '')..s;assert(used()<=diskCap)end,close=function()end}
 end}
http={get=function(url,headers,binary)
 assert(binary);local name=url:match('/([^/]+)$');assert(source[name],url)
 return {readAll=function()return source[name]end,close=function()end}
end}
MATERIAL_INSTALL_TEST=true
local I=assert(loadfile('material_install.lua'))();MATERIAL_INSTALL_TEST=nil
local function run(...)return assert(loadfile('material_install.lua'))(...)end
assert(I.adler(base)==1795894615 and I.adler(db)==3092692907 and I.adler(ext)==1621621707)
run('host');assert(files['storage.lua']==I.hostCode(base,ext) and files['storage_recipes.db']==db and not files['material_extension.lua'])
assert(files['usb_import.lua']==source['usb_import.lua'] and files['usb_materials.lua']==source['usb_materials.lua'])
assert(used()<950000);local old=used();run('host');assert(used()==old)
local f=assert(io.open('storage.lua','wb'));f:write(files['storage.lua']);f:close()
files={['storage.lua']='unrelated code'};assert(not pcall(run,'host'));assert(files['storage.lua']=='unrelated code'and not files['storage_recipes.db'])
files={};diskCap=1000;assert(not pcall(run,'host'));assert(not next(files));diskCap=1000000
files={['startup.lua']='old startup'};turtle={craft=function()end};assert(not pcall(run,'worker','7028'));assert(files['startup.lua']=='old startup'and not files['storage.lua'])
run('worker','7028','SWITCH');assert(files['storage.lua']==base and not files['storage_recipes.db']and files['startup.lua']==I.workerStartup('7028')and files['startup.lua.material_backup']=='old startup')
run('worker','7028');assert(files['startup.lua.material_backup']=='old startup')
print('PASS: actual host install and rerun, byte verification, capacity check, protect existing host program, worker install+explicit startup backup, disk footprint '..old..' bytes.')
