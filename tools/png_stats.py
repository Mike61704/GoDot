import zlib, struct, sys

def png_stats(path):
    d = open(path,'rb').read()
    assert d[:8] == b'\x89PNG\r\n\x1a\n', "not png"
    pos = 8; w=h=bitd=colt=None; idat=b''
    while pos < len(d):
        ln = struct.unpack('>I', d[pos:pos+4])[0]; typ = d[pos+4:pos+8]
        data = d[pos+8:pos+8+ln]
        if typ == b'IHDR':
            w,h,bitd,colt = struct.unpack('>IIBB', data[:10])
        elif typ == b'IDAT':
            idat += data
        elif typ == b'IEND':
            break
        pos += 12+ln
    raw = zlib.decompress(idat)
    ch = {0:1,2:3,3:1,4:2,6:4}[colt]  # grayscale,rgb,palette,ga,rgba
    bpp = ch  # per sample byte (bitd==8)
    stride = w*ch
    # unfilter
    out = bytearray(); prev = bytearray(stride)
    p = 0
    for y in range(h):
        ft = raw[p]; p+=1
        line = bytearray(raw[p:p+stride]); p+=stride
        if ft==1:
            for i in range(ch,stride): line[i]=(line[i]+line[i-ch])&255
        elif ft==2:
            for i in range(stride): line[i]=(line[i]+prev[i])&255
        elif ft==3:
            for i in range(stride):
                a = line[i-ch] if i>=ch else 0
                line[i]=(line[i]+((a+prev[i])>>1))&255
        elif ft==4:
            for i in range(stride):
                a = line[i-ch] if i>=ch else 0
                b = prev[i]; cc = prev[i-ch] if i>=ch else 0
                pa=abs(b-cc); pb=abs(a-cc); pc=abs(a+b-2*cc)
                pr = a if (pa<=pb and pa<=pc) else (b if pb<=pc else cc)
                line[i]=(line[i]+pr)&255
        out += line; prev = line
    # stats (first w*h pixels, RGB assumed ch>=3; treat ch==4/3)
    uniq=set(); lum=[]; rsum=gsum=bsum=0.0; n=0
    # sample every pixel
    for y in range(0,h,4):
        row=y*stride
        for x in range(0,w,4):
            o=row+x*ch
            if ch==2 or ch==6: o=row+x*3
            if colt==2:
                r,g,b = line3(out,row,x) if False else (out[o],out[o+1],out[o+2])
            else:
                r,g,b = out[o],out[o+1],out[o+2]
            uniq.add((r,g,b)); l=(r+g+b)/3.0; lum.append(l)
            rsum+=r; gsum+=g; bsum+=b; n+=1
    mean=(rsum/n/255,gsum/n/255,bsum/n/255)
    ml=sum(lum)/len(lum)
    var=sum((x-ml)**2 for x in lum)/len(lum)
    return dict(path=path,w=w,h=h,colt=colt,ch=ch,uniq=len(uniq),
               mean=[round(v,3) for v in mean], mean_lum=round(ml/255,3),
               luma_sd=round(var**0.5/255,4))

def line3(*a): return (0,0,0)

for p in sys.argv[1:]:
    try: print(png_stats(p))
    except Exception as e: print(p,"ERR",e)
