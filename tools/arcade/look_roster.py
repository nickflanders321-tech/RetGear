"""Which older cards wear the new look: every boss, every Legendary creature (their own painted pictures, look_art.py) and every place
(its tall painting, tools/world). Reads every card as the game shows it: tools/harness/.cache/t/cards14.tsv, made by dumpcards.lua.
    python3 tools/arcade/look_roster.py      writes tools/arcade/look_roster.json"""
import csv,json,os,re
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'))
def homes():
    t=open('ArcadeHomes.lua',encoding='utf-8').read(); f,h=t.split('RG.ARCADE_HOME = {')
    return dict((a.replace('\\"','"'),b) for a,b in re.findall(r'\["((?:[^"\\]|\\.)+)"\] = "([^"]+)"',h)), dict((a,(int(b),int(c))) for a,b,c in re.findall(r'\["([^"]+)"\] = \{ (\d+), (\d) \}',f))
# what the game itself shows as a stand-in (a red ball, nothing at all): these keep the ordinary card
PLAIN={'Deathless Marrow','Well of Sorrow'}
def main():
    H,F=homes(); art=open('ArcadeArtFix.lua',encoding='utf-8').read().split('RG.ARCADE_PLACE_FILE')[-1]
    for a,b,c in re.findall(r'\["([^"]+)"\] = \{ (\d+), (\d) \}',art): F.setdefault(a,(int(b),int(c)))
    R=[r for r in csv.DictReader(open('tools/harness/.cache/t/cards14.tsv',encoding='utf-8'),delimiter='\t',quoting=csv.QUOTE_NONE) if 'road' not in r['keys'].split(',')]; B=[]; P=[]
    for r in R:
        if r['tier']=='7' or r['mythic']=='1' or r['name'] in PLAIN: continue
        if r['kind']=='3': P.append(dict(key=r['name'],text=r['text'],dun=r['dun']))
        elif r['kind']=='2' and (re.search(r'\b[Bb]oss\b',r['text']) or r['tier']=='5'):
            v=r['artv']; B.append(dict(key=r['name'],text=r['text'],dun=r['dun'],tier=int(r['tier']),disp=int(v) if v.isdigit() else r['name'],home=H.get(r['name']) or r['dun'],tribe=r['tribe']))
    json.dump(dict(bosses=B,places=P,files=F),open('tools/arcade/look_roster.json','w'),indent=0,ensure_ascii=False)
    print(len(B),'bosses',len(P),'places'); return B,P,F
if __name__=='__main__':
    B,P,F=main(); s=lambda n: re.sub(r'[^a-z0-9]+','-',n.lower()).strip('-'); D='tools/harness/.cache/world/final/'
    ok=lambda h: os.path.exists(D+s(h)+'-t.png') or h in F
    print('no home picture:',[(b['key'],b['home']) for b in B if not ok(b['home'])]); print('no painting:',[p['key'] for p in P if not os.path.exists(D+s(p['key'])+'-t.png')])
