-- Existing Eclipse Luna fleet configuration import (read-only).
local u="https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua"
local f,e=http.get(u,nil,true);assert(f,e);local s=f.readAll();f.close();assert(load(s,"@usb_install","t",_ENV))("host","eclipse",...)
