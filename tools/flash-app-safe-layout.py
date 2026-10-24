"""Inspect the supported AITOY layout without changing flash."""
import argparse, hashlib, json, struct, zlib
from pathlib import Path

def inspect(partition, otadata, app_size):
    rows=[]
    for pos in range(0,0xc00,32):
        entry=partition[pos:pos+32]
        if len(entry)!=32: raise ValueError("分区表读取不完整")
        magic=struct.unpack_from("<H",entry)[0]
        if magic==0xffff: break
        if magic==0xebeb:
            if entry[16:32]!=hashlib.md5(partition[:pos]).digest(): raise ValueError("分区表 MD5 校验失败")
            break
        if magic!=0x50aa: raise ValueError("分区表魔数异常")
        _,typ,sub,offset,size,label,flags=struct.unpack("<HBBII16sI",entry)
        rows.append(dict(type=typ,subtype=sub,offset=offset,size=size,label=label.rstrip(b"\0").decode("ascii")))
    expect={"nvs":(1,2,0x9000,0x4000),"otadata":(1,0,0xd000,0x2000),"ota_0":(0,16,0x20000,0x3f0000),"ota_1":(0,17,0x410000,0x3f0000),"assets":(1,130,0x800000,0x800000)}
    # Label spellings are cosmetic; type/subtype/offset/size are the contract.
    for label,want in expect.items():
        if not any((r["type"],r["subtype"],r["offset"],r["size"])==want for r in rows):
            raise ValueError("分区布局不匹配: "+label+"；请先按开发指南进行整机初始化，本入口不会改分区表")
    if len(otadata)!=8192: raise ValueError("OTA 状态读取不完整")
    if any(struct.unpack_from("<I",otadata,pos+24)[0]==1 for pos in (0,4096)):
        raise ValueError("OTA 应用处于待验证状态；请先启动确认或按初始化流程处理")
    valid=[]
    for slot,pos in enumerate((0,4096)):
        seq=struct.unpack_from("<I",otadata,pos)[0]; state,crc=struct.unpack_from("<II",otadata,pos+24)
        if 0<seq<0xffffffff and state in (0,2) and crc==zlib.crc32(struct.pack("<I",seq),0xffffffff):valid.append((seq,slot,state))
    if not valid:
        if otadata!=b"\xff"*8192:raise ValueError("OTA 状态没有有效记录且非空；拒绝猜测活动应用，请检查启动日志或整机初始化")
        index=0; seq=None
    else:seq,slot,state=max(valid); index=(seq-1)%2
    offset=(0x20000,0x410000)[index]; size=0x3f0000
    if app_size<=0 or app_size>size:raise ValueError("应用大小超出活动分区")
    return dict(active_partition="ota_"+str(index),offset=offset,size=size,ota_sequence=seq,app_size=app_size)

if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("partition");a.add_argument("otadata");a.add_argument("app");args=a.parse_args()
    try:print(json.dumps(inspect(Path(args.partition).read_bytes(),Path(args.otadata).read_bytes(),Path(args.app).stat().st_size),ensure_ascii=False))
    except (ValueError,OSError) as e:print(str(e));raise SystemExit(2)
