"""Read only a copied 8.00 save. Offline checks, no game simulation."""
import gzip, re, sys
from pathlib import Path
from collections import Counter, defaultdict
from xml.etree import ElementTree as ET

root = Path(__file__).resolve().parents[1]
md = ET.parse(root / 'md/renab_sov_defence.xml')
shape = re.findall(r'macro\.(\w+)',md.find(".//set_value[@name='$shape']").get('exact'))
fit = Counter({g.get('macro'):0 for g in md.findall('.//groups/*')})
for g in md.findall('.//groups/*'):
    fit[g.get('macro')] += int(g.get('exact'))
defence = {shape[5],shape[6]}
data = gzip.open(sys.argv[1],'rb').read()
print(data.split(b'<game ',1)[1].split(b'/>',1)[0][:95])
ref = re.search(rb'<value name="\$SovInvitedFactions" type="table" value="(\d+)"',data)[1]
tables = re.findall(rb'<ref id="'+ref+rb'">\s*(<key .*?)</ref>',data,re.S)
assert len(tables)==1
partners=dict((a.decode(),b.decode()) for a,b in re.findall(rb'<key type="component" value="([^"]+)"/>\s*<value type="faction" value="([^"]+)"/>',tables[0]))
print('partners',partners)
candidates=defaultdict(list)
orders=Counter(re.findall(rb'<build id="[^"]+" type="expand"[^>]* component="([^"]+)"',data))
excluded=Counter()
stack=[]
def attr(tag, key):
    m=re.search(b' '+key+b'="([^"]*)"',tag)
    return m[1].decode() if m else ''
def inspect(st, sector):
    entries=st.findall('./construction/sequence/entry')
    code=st.get('code')
    posts={p.get('id'):p.get('component') for p in st.findall('./control/post')}
    owner=st.get('owner')
    if owner=='player':
        excluded['player']+=1
        return
    if owner!='hapes': return
    if code=='EIT-181': # test oracle only, independent of selection
        if '--fixture' in sys.argv: assert all(posts.get(k) for k in ('manager','engineer','defence'))
        verified=Counter()
        for m in st.findall('./connections/connection/component'):
            if m.get('macro') in defence:
                items=Counter(p.get('macro') for p in m.findall('./connections/connection/component') if p.get('class') in ('turret','shieldgenerator','missileturret'))
                if items==fit: verified[m.get('macro')]+=1
        print('reference modules matching installed fit',verified)
        if '--fixture' in sys.argv: assert set(verified)==defence
    if sector[1]!='player' or partners.get(sector[0])!=owner:
        excluded['other sector']+=1
        return
    if [e.get('macro') for e in entries]!=shape or st.get('macro')!='station_gen_factory_base_01_macro' or float(st.get('spawntime','0'))<=0:
        excluded['other plan or origin']+=1
        return
    modules=[m for m in st.findall('./connections/connection/component') if m.get('construction')]
    assert Counter(m.get('construction') for m in modules)==Counter(e.get('id') for e in entries)
    gear=Counter(p.get('class') for m in [st]+modules for p in m.findall('./connections/connection/component') if p.get('class') in ('turret','missileturret','shieldgenerator'))
    wrecks=sum(m.get('state')=='wreck' for m in modules)
    desired=len(st.findall('./construction/sequence/entry/upgrades/groups/*'))
    missing=[k for k in ('manager','engineer','defence') if not posts.get(k)]
    if '--fixture' in sys.argv: assert missing==['engineer','defence']
    print(code,'vacant',missing,'expansion orders',orders[st.get('id').encode()])
    print(sector[2],code,'installed',dict(gear),'desired group entries',desired,'wrecks',wrecks)
    candidates[sector[0]].append((code,sum(gear.values()),desired,wrecks))
for token in re.finditer(rb'<component class="(?:sector|station)" [^>]+>|</?component(?: [^>]*)?>',data):
    tag=token[0]
    if tag.startswith(b'</'):
        obj=stack.pop()
        if obj and obj[0]=='station':
            inspect(ET.fromstring(data[obj[1]:token.end()]),obj[2])
    elif not tag.endswith(b'/>'):
        obj=None
        if tag.startswith(b'<component class="sector"'):
            obj=('sector',(attr(tag,b'id'),attr(tag,b'owner'),attr(tag,b'macro')))
        elif tag.startswith(b'<component class="station"'):
            sector=next((a[1] for a in reversed(stack) if a and a[0]=='sector'),('','',''))
            obj=('station',token.start(),sector)
        stack.append(obj)
print('excluded',excluded)
print('unique', [v[0] for v in candidates.values() if len(v)==1])
if '--fixture' in sys.argv:
    assert sorted(v[0] for v in candidates.values() if len(v)==1)==[('LYT-692',0,0,0),('VFK-560',0,0,15),('YXK-626',0,0,0)]
