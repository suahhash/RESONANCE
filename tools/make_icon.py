"""앱 아이콘을 그린다. 불 켜진 창 안의 세 막대. 외부 그림을 쓰지 않는다.
실행: python3 tools/make_icon.py   (playwright, Pillow 필요)
"""
import io, os, struct
from pathlib import Path
from playwright.sync_api import sync_playwright
from PIL import Image
R='<clipPath id="k"><rect x="100" y="100" width="824" height="824" rx="186"/></clipPath>'
GR='<filter id="g" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" seed="3"/><feColorMatrix values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  0 0 0 1.1 -.35"/></filter>'
ROOT=Path(__file__).resolve().parent.parent; os.chdir(ROOT/'assets'/'icon')
DEF='''<radialGradient id="w" cx=".5" cy=".32" r=".8"><stop stop-color="#ffe2a4"/><stop offset=".6" stop-color="#f3b356"/><stop offset="1" stop-color="#cf7f30"/></radialGradient><filter id="b" x="-.5" y="-.5" width="2" height="2"><feGaussianBlur stdDeviation="46"/></filter>'''
def cut(x,w,base,h,d): return f'<polygon points="{x-d},{base} {x+w+d*1.3},{base} {x+w-d},{base-h+d*2.2} {x+d*.7},{base-h-d}" fill="#141b30"/>'
rain=''.join(f'<rect x="{x}" y="{y}" width="6" height="{h}" rx="3" fill="#9db4e2" opacity=".38" transform="rotate(7 {x} {y})"/>' for x,y,h in [(176,250,84),(214,420,70),(168,590,96),(226,690,60),(822,214,90),(858,400,72),(812,540,64),(866,650,88),(300,128,46),(540,122,52),(706,132,44),(400,850,58),(640,846,52),(770,868,40),(250,872,40)])
big=f'''<rect x="100" y="100" width="824" height="824" fill="#1a2440"/>{rain}<rect x="272" y="220" width="480" height="560" fill="#f0a94b" filter="url(#b)" opacity=".62"/>
<rect x="252" y="188" width="520" height="612" fill="#0e1528"/><rect x="280" y="216" width="464" height="546" fill="url(#w)"/>{cut(336,86,762,262,9)}{cut(464,92,762,438,11)}{cut(600,86,762,338,8)}
<rect x="226" y="772" width="572" height="46" fill="#31406a"/>'''
small=f'''<rect x="100" y="100" width="824" height="824" fill="#1a2440"/><rect x="206" y="176" width="612" height="650" fill="url(#w)"/>{cut(268,122,826,300,12)}{cut(444,132,826,520,14)}{cut(636,122,826,400,11)}<rect x="160" y="812" width="704" height="58" fill="#4a5f99"/>'''
def svg(body,grain,box): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}"><defs>{R}{GR}{DEF}</defs><g clip-path="url(#k)">{body}'+(f'<rect x="100" y="100" width="824" height="824" filter="url(#g)" opacity="{grain}" style="mix-blend-mode:overlay"/>' if grain else '')+'</g></svg>'
MAC='0 0 1024 1024'; WIN='84 84 856 856'
open(ROOT/'docs/icon/icon.svg','w').write(svg(big,.16,MAC)); open(ROOT/'docs/icon/icon_small.svg','w').write(svg(small,0,MAC))
im={}
with sync_playwright() as p:
    b=p.chromium.launch(); g=b.new_page()
    for k,box in(('mac',MAC),('win',WIN)):
        for z in(16,24,32,48,64,128,256,512,1024):
            s=svg(small,0,box) if z<=48 else svg(big,.16,box)
            g.set_viewport_size({'width':z,'height':z}); g.set_content(f'<style>*{{margin:0}}svg{{display:block;width:{z}px;height:{z}px}}</style>{s}')
            im[k,z]=Image.open(io.BytesIO(g.screenshot(omit_background=True))).convert('RGBA')
    b.close()
def png(i): o=io.BytesIO(); i.save(o,'PNG',optimize=True); return o.getvalue()
im['win',512].save('icon.png',optimize=True)
E=b''.join(t+struct.pack('>I',len(d)+8)+d for t,d in((t,png(im['mac',z])) for t,z in((b'icp4',16),(b'icp5',32),(b'ic07',128),(b'ic08',256),(b'ic09',512),(b'ic10',1024),(b'ic11',32),(b'ic12',64),(b'ic13',256),(b'ic14',512))))
open('icon.icns','wb').write(b'icns'+struct.pack('>I',len(E)+8)+E)
z=[16,24,32,48,64,128,256]; d=[png(im['win',k]) for k in z]; o=6+16*len(z); h=struct.pack('<HHH',0,1,len(z))
for k,x in zip(z,d): h+=struct.pack('<BBBBHHII',k%256,k%256,0,0,1,32,len(x),o); o+=len(x)
open('icon.ico','wb').write(h+b''.join(d))
