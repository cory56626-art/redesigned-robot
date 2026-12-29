# The few pictures that are of more than one thing: arrows in a bunch, a splint, a quiver. Reads items.json and items2.json (what
# to draw for each item, as render.js takes it) and writes items3.json. Order: garments.py, compose.py, render.js, sheet.py
import json,math,os
S=os.environ.get('MARROW_ICONS',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','build','icons'))+'/'
I=json.load(open(S+'items2.json')); src=json.load(open(S+'items.json'))
def rot(ax,a):
    c,s=math.cos(a),math.sin(a)
    return {'x':[1,0,0,0,c,-s,0,s,c],'y':[c,0,s,0,1,0,-s,0,c],'z':[c,-s,0,s,c,0,0,0,1]}[ax]
def P(m,at,size,r=None,d='build'):
    return {'glb':S+d+'/props/'+m+'.glb','size':size,'at':list(at)+(r or rot('z',0))}
a=src['arrows']['parts'][0]; w=a['size']; L=w[2]
arrows=[{**a,'size':[w[0]*1.7,w[1]*1.7,L],'at':[x,y,z]+rot('y',t)} for x,z,y,t in ((-.24,.02,0,.11),(0,-.08,.06,0),(.24,.05,0,-.11))]
I['arrows'].update(parts=arrows,kind='tool')
I['blunts'].update(parts=arrows+[P('stone',(x+q*math.sin(t)*L/2,y,z+q*L/2*math.cos(t)),[.2,.2,.24],None,'iconbuild') for x,z,y,t in ((-.24,.02,0,.11),(0,-.08,.06,0),(.24,.05,0,-.11)) for q in (-1,)],kind='tool')
I['splint'].update(parts=[P('plank1',(-.17,0,0),[.16,1.7,.07],rot('z',.03)),P('plank1',(.17,.05,0),[.16,1.6,.07],rot('z',-.04)),P('lash_rags',(0,.42,0),[.62,.3,.24]),P('lash_rags',(0,-.42,0),[.62,.3,.24])],kind='tool')
I['mechanism'].update(parts=[P('gun38_cyl',(-.16,-.05,0),[.3,.3,.32],rot('y',.7)),P('gun38_ham',(.2,.13,0),[.09,.34,.3],rot('y',1.2)),P('gun12_bolt',(.05,-.3,.1),[.12,.14,.62],rot('y',1.3))],turn=[.35,.3,0],kind='supply')
wp=src['wovenpack']['parts'][0]
QQ=-math.pi/2
def ring(y): return {'glb':S+'iconbuild/props/cord.glb','size':[.62,.62*.4,.62],'at':[0,y,0]+rot('z',0)}
I['quiver'].update(parts=[P('emptytin',(0,0,0),[.5,1.5,.5],None,'iconbuild'),ring(.45),ring(-.4)]+[{**a,'size':[w[0]*1.5,w[1]*1.5,L*.75],'at':[x,.72,z]+rot('x',q)} for x,z,q in ((-.12,.06,QQ),(.02,-.08,QQ+.05),(.13,.08,QQ-.04))],turn=[.3,.3,-.42],kind='supply')
# (stood up a little and seen from over it, or a belt's a line)
I['toolbelt']={'kind':'supply','turn':[.62,.5,0],'parts':[P('wear_toolbelt',(0,0,0),[1.852,.58,1.08])]}
I['sling']={'kind':'supply','turn':[.1,.75,0],'parts':[P('wear_sling',(0,0,0),[1.368,1.701,1.327])]}
# (and from the side a crossbow's only a gun)
if 'crossbow' in I: I['crossbow'].update(turn=[.9,-.8,0],kind='supply')
# (and a lamp wants to be looking at you)
for n in ('headlamp','woolhatlamp','hardhatlamp','hockeyhelmetlamp'):
    if n in I: I[n].update(turn=[.36,.62,0])
json.dump(I,open(S+'items3.json','w'))
for n,x in I.items():
    for q in x['parts']:
        if not os.path.exists(q['glb']): print('no',n,q['glb'])
print(src['wovenpack']['parts'][0]['glb'])
