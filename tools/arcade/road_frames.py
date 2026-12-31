"""The road cards' frames: every style is drawn once as a web page over black and once over white, and what differs between the two is
the part you can see through (`html` writes the pages, road_frames.sh photographs them with Chrome, `cut` makes road/frame-STYLE.png)."""
import sys,os,random,re
HERE=os.path.dirname(os.path.abspath(__file__)); os.chdir(os.path.join(HERE,'..','..'))
R='tools/harness/.cache/road/'
STY=['leg','ep','ra','story','ink','place','post','comp','page','trim','com','two','al','ho','day','night','pan0','pan1','pan2','lun','lov','egg','sun','hal','win']
HOLI=('lun','lov','egg','sun','hal','win'); PX,PY,COL=692,962,7
def orn(kind):     # a holiday's border: its own pieces set round the edge
    q=random.Random(kind); o=[]
    pts=[(x,y) for x in range(8,672,44) for y in (6,936)]+[(x,y) for y in range(50,930,44) for x in (6,666)]
    for i,(x,y) in enumerate(pts):
        if kind=='win':
            for _ in range(5): a=q.uniform(0,360); o.append(f'<ellipse cx="{x}" cy="{y}" rx="5" ry="26" fill="{q.choice(("#1f5a34","#2f7a48","#17462a"))}" transform="rotate({a:.0f} {x} {y})"/>')
            if q.random()<.45: o.append(f'<circle cx="{x+q.uniform(-9,9):.0f}" cy="{y+q.uniform(-9,9):.0f}" r="8" fill="#d0342c"/><circle cx="{x-2}" cy="{y-3}" r="2.4" fill="#ffd0c0"/>')
            if q.random()<.6: o.append(f'<ellipse cx="{x}" cy="{y-9}" rx="17" ry="6" fill="#f4f9ff" opacity=".92"/>')
        elif kind=='lov':
            a=q.uniform(0,360)
            for r,c in ((20,"#8e1f3e"),(14,"#c43358"),(8,"#ec6f8e")): o.append(f'<path d="M{x-r} {y}A{r} {r} 0 1 1 {x+r} {y}A{r*.8:.0f} {r*.8:.0f} 0 1 1 {x-r} {y}Z" fill="{c}" transform="rotate({a:.0f} {x} {y})"/>')
            if q.random()<.5: o.append(f'<ellipse cx="{x}" cy="{y+20}" rx="6" ry="15" fill="#3f7a45" transform="rotate({a+40:.0f} {x} {y})"/>')
        elif kind=='lun':
            o.append(f'<path d="M{x-24} {y}q8 -20 22 -10q14 -14 24 4q10 6 2 14q-30 8 -48 -8z" fill="{q.choice(("#c9d6ee","#9fb4dc","#e6eefb"))}" stroke="#5b74a8" stroke-width="2"/>')
            if q.random()<.3 and 40<y<900: o.append(f'<line x1="{x}" y1="{y}" x2="{x}" y2="{y+16}" stroke="#caa25a" stroke-width="2"/><ellipse cx="{x}" cy="{y+32}" rx="15" ry="18" fill="#d8382c"/><ellipse cx="{x}" cy="{y+32}" rx="7" ry="17" fill="#ff9a4a" opacity=".8"/><rect x="{x-8}" y="{y+13}" width="16" height="5" fill="#e8c168"/>')
        elif kind=='egg':  # paper bunting and daisies
            c=("#e2574c","#f2b134","#4fb0a5","#5b86d4","#9c6bd0")[i%5]
            if (i//2)%2: o.append(f'<path d="M{x-23} {y-13}L{x+23} {y-13}L{x} {y+24}Z" fill="{c}" stroke="#fff6dc" stroke-width="3" transform="rotate({0 if y<900 else 180} {x} {y})"/>')
            else:
                for k in range(8): o.append(f'<ellipse cx="{x}" cy="{y-13}" rx="6" ry="12" fill="#fffdf2" stroke="#d9cfae" stroke-width="1" transform="rotate({k*45} {x} {y})"/>')
                o.append(f'<circle cx="{x}" cy="{y}" r="8" fill="#f4b62e"/>')
        elif kind=='sun':  # tongues of flame, standing outwards, with a garland of embers
            a=180 if y<20 else 0 if y>920 else (90 if x<20 else -90)
            for w,h,c in ((22,46,"#8e1c10"),(17,36,"#e0541a"),(10,24,"#ffb52e"),(5,13,"#fff0a6")): o.append(f'<path d="M{x-w} {y+10}Q{x-w} {y-h*.35:.0f} {x+q.uniform(-7,7):.0f} {y-h*.55:.0f}Q{x+w*.5:.0f} {y-h*.2:.0f} {x+w} {y+10}Z" fill="{c}" transform="rotate({a} {x} {y})"/>')
        else:              # hallow's end: bramble, bats and pumpkins
            a=q.uniform(-30,30); o.append(f'<path d="M{x-26} {y+4}q13 -18 26 -4q13 14 26 -4" fill="none" stroke="#2b1a2e" stroke-width="11"/><path d="M{x-26} {y+2}q13 -18 26 -4q13 14 26 -4" fill="none" stroke="#6b4a72" stroke-width="4"/><path d="M{x-4} {y-6}l4 -14l5 12z" fill="#43294a"/>')
            if i%3==0: o.append(f'<g transform="rotate({a:.0f} {x} {y})"><ellipse cx="{x-9}" cy="{y}" rx="13" ry="15" fill="#c4530f"/><ellipse cx="{x+9}" cy="{y}" rx="13" ry="15" fill="#c4530f"/><ellipse cx="{x}" cy="{y}" rx="12" ry="16" fill="#ef7d1d"/><path d="M{x-10} {y-3}l6 -5l2 6zM{x+10} {y-3}l-6 -5l-2 6zM{x-10} {y+4}q10 9 20 0q-10 14 -20 0z" fill="#ffe27a"/><rect x="{x-2}" y="{y-22}" width="5" height="8" fill="#4c7a34"/></g>')
    return f'<svg class=orn viewBox="0 0 672 942">{"".join(o)}</svg>'
CSS='''*{box-sizing:border-box;margin:0}body{width:4844px;height:3848px;background:BG;position:relative}.s{position:absolute;width:672px;height:942px}.card{position:absolute;inset:0;border-radius:30px}.fr{position:absolute;inset:0;border-radius:30px}.pic{position:absolute;background:BG}
.leg .fr{border:13px solid;border-color:#ffe9a6 #d79a35 #8d5716 #f0bb55;box-shadow:inset 0 0 0 3px #3a2108,inset 0 0 26px #0009}.ep .fr{border-color:#eedcff #a56be0 #5b2a93 #c79af2;box-shadow:inset 0 0 0 3px #22083a,inset 0 0 26px #0009}.ra .fr{border-color:#d9ecff #5c9be6 #23508f #92c2f6;box-shadow:inset 0 0 0 3px #08182e,inset 0 0 26px #0009}
.place .fr{inset:20px;border:4px solid #fff3d6;border-radius:18px;box-shadow:0 0 0 2px #0005,inset 0 0 0 2px #0005}.place .tx{position:absolute;left:52px;right:52px;top:706px;height:182px;background:#0d1420d0;border:2px solid #fff3d6aa;border-radius:14px}.place .pl{position:absolute;top:689px;left:186px;width:300px;height:36px;background:#fff3d6;border-radius:20px}
.post{background:#f3e7cb;box-shadow:inset 0 0 0 3px #b9a67d}.post .pic{inset:26px 26px 268px;border-radius:4px;box-shadow:inset 0 0 0 3px #0004}.post .slab{position:absolute;left:26px;right:26px;bottom:26px;height:242px;background:BG}.post .dash{position:absolute;left:110px;right:84px;top:796px;border-top:3px dashed #fff6dcaa}
.comp{background:#f6ead0}.comp .pic{inset:24px 24px 236px;border-radius:26px 26px 60% 60%/26px 26px 9% 9%}.comp .fr{border:4px solid #c79a5a;inset:9px;border-radius:24px}
.page{background:radial-gradient(#f3e4bf,#e0c98f 75%,#c2a160);--k:#0000}.page .fr{inset:18px;border:9px double var(--k);border-radius:16px;background:linear-gradient(var(--k),var(--k)) 22px 505px/calc(100% - 44px) 3px no-repeat}.page .fr:before,.page .fr:after{content:"❖";position:absolute;font-size:46px;color:var(--k);left:50%;margin-left:-22px;bottom:-37px;width:44px;text-align:center;line-height:44px}.page .fr:before{bottom:auto;top:-31px}.page .pic{left:48px;top:120px;width:576px;height:404px;border-radius:120px 120px 10px 10px/60px 60px 10px 10px;box-shadow:0 0 0 7px var(--k),0 0 0 11px #f0dfb4}.cap{position:absolute;left:78px;top:612px;width:104px;height:104px;background:var(--k);border-radius:8px}
.trim{background:none!important;--k:KK!important}.trim .pic{box-shadow:0 0 0 7px KK!important}
.com{background:linear-gradient(#3b4250,#1d212a)}.com .pic{inset:46px 42px 396px;border-radius:270px 270px 10px 10px/150px 150px 10px 10px;box-shadow:0 0 0 7px #8a93a3,0 0 0 11px #12151b}.com .fr{border:9px solid;border-color:#a4adbd #6e7686 #3d434f #8b93a3}.com .tx{position:absolute;top:556px;left:44px;right:44px;height:336px;background:linear-gradient(#f3e6c6,#dcc898);border-radius:12px;box-shadow:0 0 0 5px #6e7686}
.bg .fr{border:32px solid #0000;background:linear-gradient(90deg,#2f5fae,#1d3f7d 49.6%,#d8b25a 49.6% 50.4%,#8f2018 50.4%,#c23a26) border-box;-webkit-mask:linear-gradient(#000 0 0) padding-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;mask-composite:exclude}.bg .in{position:absolute;inset:32px;box-shadow:inset 0 0 0 4px #1b1206}.bg .da{position:absolute;inset:6px;border:4px dashed #e9cf8e99;border-radius:24px}.al .fr{background:linear-gradient(#5b8be0,#173672) border-box}.ho .fr{background:linear-gradient(#d9502f,#5f120d) border-box}.bg .tx{position:absolute;left:32px;right:32px;bottom:32px;height:290px;background:linear-gradient(#0000,#0b0d12e8 26%)}.bg .rb{position:absolute;left:48px;right:48px;top:642px;height:70px;background:linear-gradient(90deg,#24519e 50%,#a02a1c 50%);clip-path:polygon(0 0,100% 0,97% 50%,100% 100%,0 100%,3% 50%)}.al .rb{background:#24519e}.ho .rb{background:#a02a1c}
.story .fr{border:9px solid #f3e3bb;box-shadow:inset 0 0 0 3px #2a1a0a}.ink .fr{border-color:#f7f0dd}
.dn .fr{border:20px solid #f7edd4;box-shadow:inset 0 0 0 3px #b89a5e}.dn .o{position:absolute;top:-6px;left:295px;width:82px;height:82px;border-radius:50%;background:#f6b93b;box-shadow:0 0 0 6px #f7edd4}.dn .o svg{position:absolute;inset:0}.dn .tx{position:absolute;left:50px;right:50px;bottom:48px;background:#f9f0dae8;border-radius:14px;height:212px}.night .fr{border-color:#0c1230;box-shadow:inset 0 0 0 3px #aebfe8}.night .o{background:#1a2350;box-shadow:0 0 0 6px #0c1230,0 0 0 8px #aebfe8}.night .tx{background:#0a1030dc}
.pan,.pan .fr{border-radius:0}.pan .fr{border:solid #e8c777;border-width:13px 0;box-shadow:inset 0 3px #3a2108,inset 0 -3px #3a2108}.pan .tx{position:absolute;left:44px;right:44px;bottom:62px;background:#170d08cc;border-radius:14px;height:206px}.p0 .fr{border-left-width:13px;border-radius:30px 0 0 30px}.p2 .fr{border-right-width:13px;border-radius:0 30px 30px 0}.pips{position:absolute;bottom:24px;left:0;right:0;text-align:center}.pips u{display:inline-block;width:20px;height:20px;margin:0 6px;border-radius:50%;border:3px solid #ffe6a8}.pips .on{background:#ffe6a8}
.orn{position:absolute;inset:0;width:672px;height:942px;overflow:hidden;filter:drop-shadow(0 3px 4px #000a)}.hol .fr{border:12px solid var(--e)}.lun{--e:#5b74a8}.lov{--e:#6a1530}.egg{--e:#b8862f}.sun{--e:#8e2a10}.hal{--e:#2b1a2e}.win{--e:#17462a}'''
SUN='<svg viewBox="0 0 82 82"><g stroke="#fff8df" stroke-width="5" stroke-linecap="round">'+''.join('<line x1="41" y1="13" x2="41" y2="20" transform="rotate(%d 41 41)"/>'%a for a in range(0,360,45))+'</g><circle cx="41" cy="41" r="13" fill="#fff8df"/></svg>'
MOON='<svg viewBox="0 0 82 82"><path d="M50 17A25 25 0 1 0 64 52A21 21 0 0 1 50 17Z" fill="#e8efff"/></svg>'
def one(k):
    base={'ep':'leg ep','ra':'leg ra','ink':'story ink','two':'bg','al':'bg al','ho':'bg ho','day':'dn','night':'dn night','trim':'page trim'}.get(k,k)
    if k in HOLI: base='hol '+k
    if k[:3]=='pan': base='pan p'+k[3]
    x=''
    if base[:4] in('post','comp','page') or k=='com': x+='<div class=pic></div>'
    if k=='post': x+='<div class=slab></div><div class=dash></div>'
    else: x+='<div class=fr></div>'
    if k=='place': x+='<div class=tx></div><div class=pl></div>'
    if k in('page','trim'): x+='<div class=cap></div>'
    if k=='com' or k[:3]=='pan' or base[:2]=='dn': x+='<div class=tx></div>'
    if base[:2]=='bg': x+='<div class=in></div><div class=da></div><div class=tx></div><div class=rb></div>'
    if base[:2]=='dn': x+='<div class=o>%s</div>'%(SUN if k=='day' else MOON)
    if k[:3]=='pan': x+='<div class=pips>'+''.join('<u class=on></u>' if j==int(k[3]) else '<u></u>' for j in range(3))+'</div>'
    if k in HOLI: x+=orn(k)
    return '<div class="card %s">%s</div>'%(base,x)
def cell(i): return i%COL*PX+10,i//COL*PY+10
if sys.argv[1]=='html':
    for n,bg,kk in (('b','#000','#000'),('w','#fff','#000'),('t','#000','#fff')):
        h='<!doctype html><meta charset=utf-8><style>'+CSS.replace('BG',bg).replace('KK',kk)+'</style>'+''.join('<div class=s style="left:%dpx;top:%dpx">%s</div>'%(*cell(i),one(k)) for i,k in enumerate(STY)); open(R+'frames-%s.html'%n,'w',encoding='utf-8').write(h)
else:
    import numpy as np; from PIL import Image
    A={n:np.asarray(Image.open(R+'frames-%s.png'%n).convert('RGB'),np.float32)/255 for n in 'bwt'}
    for i,k in enumerate(STY):
        x,y=cell(i); b,w,t=(A[n][y:y+942,x:x+672] for n in 'bwt')
        if k=='trim': a=t.mean(-1); rgb=np.ones_like(b)
        else: a=(1-(w-b)).mean(-1).clip(0,1); rgb=np.where(a[...,None]>.004,b/np.maximum(a[...,None],.004),0).clip(0,1)
        Image.fromarray((np.dstack([rgb,a])*255+.5).astype(np.uint8),'RGBA').save(R+'frame-%s.png'%k)
    S=Image.new('RGB',(9*230,3*330),(70,110,90))
    for i,k in enumerate(STY): f=Image.open(R+'frame-%s.png'%k).resize((224,314),Image.LANCZOS); S.paste(f,(i%9*230+3,i//9*330+8),f)
    S.save(R+'sheet-frames.png')
