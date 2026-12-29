-- Installed only by explicit selection on an existing computer.
-- Recover this project's interrupted two-file update before starting.
if fs.exists("usb_update_pending")then
 for _,p in ipairs({"usb_common.lua","usb_worker.lua"})do
  if fs.exists(p..".bak")then
   if fs.exists(p)then fs.delete(p)end
   fs.move(p..".bak",p)
  end
  if fs.exists(p..".new")then fs.delete(p..".new")end
 end
 fs.delete("usb_update_pending")
else
 for _,p in ipairs({"usb_common.lua","usb_worker.lua"})do
  if fs.exists(p)and fs.exists(p..".bak")then fs.delete(p..".bak")end
 end
end
sleep(5)
while true do
 if turtle then shell.run("usb_worker","auto")else shell.run("usb_host","run")end
 sleep(5)
end
