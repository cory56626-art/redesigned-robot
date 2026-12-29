# skins.py RAW OUT : surfaces to try on in the preview (page.html, opt.skin). RAW holds ambientCG materials (CC0), unzipped 1K-JPG, a folder each.
# Three looks: a clean, b weathered, c painted. The colour's kept middling and nearly grey, so a wall's still whatever colour its part is.
import sys,os,json,numpy as np
from PIL import Image, ImageFilter
raw,out=sys.argv[1],sys.argv[2]; N=512
A={'Siding':('WoodSiding009',5,.3),'WoodPlanks':('Planks012',7,.45),'Wood':('PaintedWood008A',5,.1),'Plaster':('PaintedPlaster017',7,.3),'Concrete':('Concrete044D',14,.4),'Brick':('Bricks059',6,.6),'CorrodedMetal':('Metal022',7,.6),
 'Metal':('Rust004',5,.2),'RoofShingles':('RoofingTiles003',9,.4),'Slate':('RoofingTiles003',9,.4),'Cobblestone':('PavingStones070',9,.4),'CeramicTiles':('Concrete034',6,.2),
 'g.LeafyGrass':('Ground048',9,.6),'g.Grass':('Ground037',11,.7),'g.Ground':('Ground103',10,.6),'g.Mud':('Ground103',9,.5),'g.Rock':('Rock030',14,.4),'g.Limestone':('Rock030',16,.4),'g.Basalt':('Rock058',12,.4),
 'g.Sand':('Ground080',12,.4),'g.Cobblestone':('PavingStones070',9,.4),'g.Asphalt':('Asphalt031',9,.2)}
B=dict(A); B.update({'Siding':('WoodSiding001',7,.7),'WoodPlanks':('Planks012',6,.8),'Wood':('WoodSiding001',7,.6),'Plaster':('PaintedPlaster014',9,.8),'Concrete':('Concrete042A',9,.8),'Brick':('Bricks097',6,.7),'CorrodedMetal':('Metal022',6,1),
 'g.Grass':('Ground068',11,.8),'g.Ground':('Ground068',11,.7),'CeramicTiles':('PaintedPlaster015',7,.6)})
def load(i,k,mode='RGB'):
    p=f'{raw}/{i}/{i}_1K-JPG_{k}.jpg'
    return Image.open(p).convert(mode).resize((N,N),Image.LANCZOS) if os.path.exists(p) else None
def lin(a): return np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def srgb(a): return np.where(a<=.0031308,a*12.92,1.055*np.clip(a,0,None)**(1/2.4)-.055)
def wrap(im,f):  # filter without a seam
    big=Image.new(im.mode,(N+64,N+64)); [big.paste(im,(x*N+32,y*N+32)) for x in(-1,0,1) for y in(-1,0,1)]
    return f(big).crop((32,32,32+N,32+N))
man={}
for look,T in (('a',A),('b',B),('c',A)):
    os.makedirs(f'{out}/{look}',exist_ok=True); man[look]={}
    for m,(i,tile,sat) in T.items():
        if look=='c': tile=round(tile*1.5,1)
        c=load(i,'Color'); n=load(i,'NormalGL'); r=load(i,'Roughness','L'); ao=load(i,'AmbientOcclusion','L'); h=load(i,'Displacement','L')
        if look=='c':
            c=wrap(c,lambda x:x.filter(ImageFilter.MedianFilter(13)).filter(ImageFilter.MedianFilter(13)).filter(ImageFilter.MedianFilter(9)))
            n=wrap(n,lambda x:x.filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.GaussianBlur(2.5)))
        a=lin(np.asarray(c).astype(float)/255); L=(a*[.2126,.7152,.0722]).sum(2,keepdims=True)
        a=L+(a-L)*sat
        if look=='c': # fewer, plainer tones, edges kept
            q=3; l2=L/L.mean(); s=np.clip(l2,.05,3); st=np.exp(np.round(np.log(s)*q)/q); a=a*(.1+.9*st/np.maximum(s,.05))
        # the shade in the cracks goes into the colour, so there's depth to it even where a phone leaves the bumps out
        k=np.ones((N,N,1))
        if ao: k=k*(np.asarray(ao).astype(float)/255)[...,None]**1.6
        if h:
            q=h if look!='c' else wrap(h,lambda x:x.filter(ImageFilter.MedianFilter(7)))
            d=np.asarray(q).astype(float)/255; d=(d-np.percentile(d,2))/(np.percentile(d,60)-np.percentile(d,2)+1e-3); k=k*(.55+.45*np.clip(d,0,1))[...,None]
        a=a*k
        a=a/a.mean()*.55                     # one middling brightness, so what colour it is stays the part's business
        mean=a.reshape(-1,3).mean(0); a=a*(1-.75*(1-.55/mean))  # and most of its own cast taken out
        f=f'{m.replace("g.","g_")}'
        Image.fromarray((np.clip(srgb(np.clip(a,0,1)),0,1)*255).astype('uint8')).save(f'{out}/{look}/{f}_c.jpg',quality=90)
        n.save(f'{out}/{look}/{f}_n.jpg',quality=92); (r or Image.new('L',(N,N),220)).convert('RGB').save(f'{out}/{look}/{f}_r.jpg',quality=88)
        man[look][m]=tile
json.dump(man,open(f'{out}/skins.json','w'))
