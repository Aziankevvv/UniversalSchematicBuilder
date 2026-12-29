-- Fresh guided setup wrapper.
local u="https://raw.githubusercontent.com/Aziankevvv/UniversalSchematicBuilder/main/usb_install.lua"
local f,e=http.get(u,nil,true);assert(f,e);local s=f.readAll();f.close();assert(load(s,"@usb_install","t",_ENV))("host","new",...)
