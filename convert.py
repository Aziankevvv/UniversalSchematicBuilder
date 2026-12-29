#!/usr/bin/env python3
"""Convert a Minecraft 1.12.2 Alpha .schematic to an inert USB1 binary plan.
No third-party Python packages. Does not execute input data.
"""
import argparse, csv, gzip, io, json, struct, sys
from collections import Counter
from pathlib import Path

# Only blocks whose tested placement model is a full/ordinary block placed down.
# Direction-sensitive variants (stairs, doors, machines, fluids, gravity blocks)
# are deliberately not silently flattened.
# id: (registry name, allowed metadata)
VANILLA = {
 1:("stone",range(7)),2:("grass",[0]),3:("dirt",[0,1,2]),4:("cobblestone",[0]),
 5:("planks",range(6)),14:("gold_ore",[0]),15:("iron_ore",[0]),16:("coal_ore",[0]),
 17:("log",range(4)),19:("sponge",[0,1]),20:("glass",[0]),21:("lapis_ore",[0]),
 22:("lapis_block",[0]),24:("sandstone",[0,1,2]),35:("wool",range(16)),
 41:("gold_block",[0]),42:("iron_block",[0]),45:("brick_block",[0]),47:("bookshelf",[0]),
 48:("mossy_cobblestone",[0]),49:("obsidian",[0]),56:("diamond_ore",[0]),
 57:("diamond_block",[0]),73:("redstone_ore",[0]),79:("ice",[0]),80:("snow",[0]),
 82:("clay",[0]),87:("netherrack",[0]),88:("soul_sand",[0]),89:("glowstone",[0]),
 95:("stained_glass",range(16)),98:("stonebrick",range(4)),103:("melon_block",[0]),
 110:("mycelium",[0]),112:("nether_brick",[0]),121:("end_stone",[0]),
 129:("emerald_ore",[0]),133:("emerald_block",[0]),152:("redstone_block",[0]),
 153:("quartz_ore",[0]),155:("quartz_block",[0,1,2]),159:("stained_hardened_clay",range(16)),
 162:("log2",[0,1]),165:("slime",[0]),168:("prismarine",[0,1,2]),169:("sea_lantern",[0]),
 172:("hardened_clay",[0]),173:("coal_block",[0]),174:("packed_ice",[0]),
 179:("red_sandstone",[0,1,2]),201:("purpur_block",[0]),202:("purpur_pillar",[0]),
 206:("end_bricks",[0]),213:("magma",[0]),214:("nether_wart_block",[0]),
 215:("red_nether_brick",[0]),216:("bone_block",[0]),251:("concrete",range(16))
}
# Full blocks with item registry name equal to block name; IDs are overridden by
# SchematicaMapping when present, as Forge registry IDs can vary by world.
BY_NAME={"minecraft:"+name:(name,set(metas)) for name,metas in VANILLA.values()}
class NBT:
    def __init__(self,data): self.f=io.BytesIO(data)
    def read(self,n):
        if not 0<=n<=128*1024*1024: raise ValueError("Invalid NBT length")
        v=self.f.read(n)
        if len(v)!=n: raise ValueError("Truncated NBT")
        return v
    def num(self,fmt): return struct.unpack(">"+fmt,self.read(struct.calcsize(">"+fmt)))[0]
    def string(self): return self.read(self.num("H")).decode("utf-8")
    def payload(self,t,depth=0):
        if depth>64: raise ValueError("NBT nesting limit")
        if t in (1,2,3,4,5,6): return self.num({1:"b",2:"h",3:"i",4:"q",5:"f",6:"d"}[t])
        if t==7: return self.read(self.num("i"))
        if t==8: return self.string()
        if t==9:
            kind,n=self.num("B"),self.num("i")
            if not 0<=n<=5_000_000 or (kind==0 and n): raise ValueError("Invalid NBT list")
            return [self.payload(kind,depth+1) for _ in range(n)]
        if t==10:
            out={}
            while True:
                k=self.num("B")
                if not k:return out
                name=self.string()
                if name in out: raise ValueError("Duplicate NBT key")
                out[name]=self.payload(k,depth+1)
        if t in (11,12):
            n=self.num("i"); size=4 if t==11 else 8
            return self.read(n*size)
        raise ValueError("Unknown NBT tag "+str(t))
    def root(self):
        if self.num("B")!=10: raise ValueError("Not an NBT compound")
        self.string();return self.payload(10)
def read_schematic(path):
    with open(path,"rb") as f:
        if f.read(2)==b"\x1f\x8b":
            f.seek(0)
            with gzip.GzipFile(fileobj=f) as g:data=g.read(128*1024*1024+1)
        else:
            f.seek(0);data=f.read(128*1024*1024+1)
    if len(data)>128*1024*1024:raise ValueError("Uncompressed schematic too large")
    n=NBT(data).root()
    if n.get("Materials")!="Alpha":raise ValueError("Use Minecraft 1.12.2 Alpha .schematic (not .schem/.litematic)")
    w,h,l=(n[k] for k in ("Width","Height","Length"));v=w*h*l
    if not (1<=w<=4096 and 1<=l<=4096 and 1<=h<=252 and v<=32_000_000):
        raise ValueError("Dimensions exceed first-release world height/volume limits")
    b,m=n["Blocks"],n["Data"];a=n.get("AddBlocks",b"")
    if len(b)!=v or len(m)!=v or (a and len(a)<(v+1)//2):raise ValueError("Inconsistent block arrays")
    mapping={}
    for name,i in n.get("SchematicaMapping",{}).items():
        if isinstance(i,int): mapping[i&4095]=name
    # Some tools write a numeric-key mapping.
    for i,name in n.get("BlockIDs",{}).items():
        if isinstance(name,str) and str(i).isdigit(): mapping[int(i)]=name
    def block(idx):
        hi=((a[idx//2]>>(4 if ((idx%2==0) if "SchematicaMapping" in n else (idx%2==1)) else 0))&15) if a else 0
        if not a and n.get("Add"): hi=n["Add"][idx]&15
        return b[idx]+(hi<<8),m[idx]&15
    return n,w,h,l,mapping,block

def convert(src,dst,custom=None,skip=False):
    n,w,h,l,reg,get=read_schematic(src)
    custom=custom or {}; unresolved=Counter(); tally=Counter(); palette=[]; pindex={}; runs=bytearray()
    cache={}
    def identify(b,d):
        k=(b,d)
        if k in cache:return cache[k]
        name=reg.get(b)
        if name is None and b in VANILLA:name="minecraft:"+VANILLA[b][0]
        if b==0 or name=="minecraft:air":v=None
        elif name in BY_NAME and d in BY_NAME[name][1]: v=(name,d,name,d,64)
        else:
            rule=custom.get(f"{name or b}@{d}")
            if isinstance(rule,dict) and rule.get("verified_placement_down") is True and rule.get("rotation_invariant") is True:
                item=rule["item"]; im=int(rule["item_meta"]); bn=rule.get("block",name); bm=int(rule.get("block_meta",d)); stack=int(rule.get("stack",64))
                if not isinstance(bn,str) or not item or not 1<=stack<=64 or not 0<=im<=32767 or not 0<=bm<=15:raise ValueError("Invalid explicit mapping")
                v=(item,im,bn,bm,stack)
            else:v=False
        cache[k]=v;return v
    tile={(x.get("x"),x.get("y"),x.get("z")) for x in n.get("TileEntities",[]) if isinstance(x,dict)}
    entities=len(n.get("Entities",[]))
    for y in range(h):
        for z in range(l):
            last=None;start=0;length=0
            def emit():
                if length:
                    runs.extend(struct.pack(">HHBBH",start,z,y,length,pindex[last]))
            for x in range(w):
                b,d=get(x+(y*l+z)*w)
                p=identify(b,d)
                if (x,y,z) in tile:p=False
                if p is False:unresolved[f"{reg.get(b,'numeric:'+str(b))}@{d}"+(" (tile entity)" if (x,y,z) in tile else "")]+=1;p=None
                if p:
                    tally[p]+=1
                    if p not in pindex:pindex[p]=len(palette)+1;palette.append(p)
                if p==last and p is not None and length<255:length+=1
                else:
                    emit();last=p;start=x;length=1 if p else 0
            emit()
    report=dst.with_suffix(".materials.csv")
    with report.open("w",newline="",encoding="utf-8") as f:
        writer=csv.writer(f);writer.writerow(["status","item","item_meta","block","block_meta","count"])
        for p,q in sorted(tally.items()):writer.writerow(["supported",*p[:4],q])
        for k,q in sorted(unresolved.items()):writer.writerow(["unsupported",k,"","","",q])
        if entities:writer.writerow(["unsupported","entities","","","",entities])
    if (unresolved or entities) and not skip:
        raise ValueError(f"{sum(unresolved.values())} unsupported blocks and {entities} entities. See {report.name}; no plan written. Use verified mapping or explicitly --skip-unsupported.")
    if not tally:raise ValueError("No supported blocks")
    if len(palette)>65535:raise ValueError("Palette too large")
    header="USB1\n%d %d %d %d %d\n"%(w,h,l,len(palette),sum(tally.values()))
    for item,im,bn,bm,stack in palette:
        for name in (item,bn):
            if not name or not all(c.isalnum() or c in ":_./-" for c in name):raise ValueError("Invalid registry name")
        header+=f"{item} {im} {bn} {bm} {stack}\n"
    data=header.encode("ascii")+runs
    if len(data)>650000:raise ValueError(f"Plan {len(data)} bytes exceeds 650 KB; split schematic into smaller projects")
    dst.write_bytes(data)
    return dict(blocks=sum(tally.values()),size=[w,h,l],runs=len(runs)//8,palette=len(palette),bytes=len(data),unsupported=sum(unresolved.values()),entities=entities)
def main():
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("schematic",type=Path);a.add_argument("output",type=Path);a.add_argument("--mapping",type=Path);a.add_argument("--skip-unsupported",action="store_true");args=a.parse_args()
    if args.output.exists():a.error("Output exists; choose a fresh name")
    try:
        custom=json.loads(args.mapping.read_text()) if args.mapping else None
        print(json.dumps(convert(args.schematic,args.output,custom,args.skip_unsupported),indent=2))
    except (ValueError,KeyError,OSError,struct.error) as e:
        print("ERROR:",e,file=sys.stderr);return 1
    return 0
if __name__=="__main__":sys.exit(main())
