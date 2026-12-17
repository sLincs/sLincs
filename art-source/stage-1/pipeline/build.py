from PIL import Image, ImageDraw, ImageOps, ImageEnhance
import numpy as np, glob
from scipy import ndimage as nd
from pathlib import Path
out=Path.cwd()/'game/art/squires/atlas'
import os
os.chdir('/tmp/artb')
def blank(w,h):return Image.new('RGBA',(w,h))
def pic(f):return Image.open(f+'.png').convert('RGBA')
def resize(a,w,h):return a.resize((w,h),Image.Resampling.LANCZOS)
def cut(a,points):
 m=Image.new('L',a.size);ImageDraw.Draw(m).polygon(points,255);a.putalpha(m);return a.crop(a.getbbox())
cap=cut(pic('cap'),[(29,139),(34,105),(44,78),(56,55),(78,36),(99,23),(134,20),(155,23),(178,34),(197,49),(215,78),(195,73),(169,70),(143,71),(118,77),(88,91),(59,110)])
sword=cut(pic('sword'),[(15,30),(22,20),(32,17),(43,20),(51,31),(50,42),(43,49),(46,77),(57,77),(64,84),(63,92),(55,98),(94,208),(86,238),(66,221),(25,108),(13,108),(10,99),(15,91),(23,88),(20,49),(13,41)])
common=np.array(sword);r,g,b,a=common.astype(float).transpose(2,0,1)
m=b>r*1.16
common[m,:3]=np.minimum(255,(b[m,None]*[.88,.54,.33]+[22,7,0])).astype('uint8')
common=Image.fromarray(common)
def clean(a):
 v=np.array(a);l,n=nd.label(v[:,:,3]>110);mask=l==np.bincount(l.ravel())[1:].argmax()+1
 v[:,:,3]=mask*255;v[~mask]=0
 a=Image.fromarray(v);return a.crop(a.getbbox())
def knight(im,portrait=False):
 v=np.array(im);r,g,b,a=v.astype(float).transpose(2,0,1);y,x=np.indices(a.shape)
 m=(y<im.height*(.4 if portrait else .29))&(r>g*1.45)&(b>r*.82)&(b>82)&(g<r*.85)&(b>r*1.04)
 v[m,0]=(r[m]*.31).astype('uint8');v[m,1]=np.maximum(g[m],b[m]*.53).astype('uint8')
 # silver temples
 if portrait:
  m=(x>186)&(x<211+(y-240)*.22)&(y>224)&(y<280)&(b>32)&(b>r)&(a>0)
  v[m,:3]=np.minimum(245,v[m,:3]*1.6+74)
 else:
  m=(y>im.height*.54)&(y<im.height*.72)&(b>g*1.2)&(b>r)&(r>60)
  v[m,0]=(r[m]*.48).astype('uint8')
 return Image.fromarray(v)
def cell(a,x,y,w,h):return a.crop((x*w,y*h,(x+1)*w,(y+1)*h))
def hat(im,i,j,portrait=False):
 if portrait:
  x,y,w,h=[(33,21,88,51),(47,29,83,52),(29,19,90,49),(40,23,94,54)][i]
 else:
  t=im.getbbox()[1]
  x=[76,81,77,78,80][j]+[0,-1,0,0][i]
  y=max(2,t-[2,0,3,4][i])
  w,h= [(66,35),(58,34),(67,36),(70,39)][i]
  if i==1:
   y=t+[21,21,22,15,6][j];x=[83,91,90,82,78][j]
  x-=w//2
 c=resize(cap,w,h)
 if i!=1 or j in [0,4]:c=c.rotate(-17 if j in [0,4] else -9,Image.Resampling.BICUBIC,expand=True);x-=(c.width-w)//2;y-=(c.height-h)//2
 if j==3:c=ImageOps.mirror(c)
 if i==3 and not portrait:y+=3;x+=3
 if i==1 and j==4 and not portrait:
  c=resize(c,78,48);x=41;y=t+1
 im.alpha_composite(c,(x,y))
def equip(im,i,j,k):
 hat(im,i,j)
 v=np.array(im);r,g,b,a=v.astype(float).transpose(2,0,1);y,x=np.indices(a.shape)
 # isolate exposed hands below sleeves
 centers=[
 [[52,146,115,146],[52,146,116,146],[84,145],[59,145,109,145],[46,145,113,145]],
 [[50,142,112,135],[49,141,119,133],[58,143,117,133],[57,140,120,131],[49,140,109,139]],
 [[63,131,114,142],[79,132,112,142],[61,143,110,131],[63,141,112,129],[45,135,111,141]]][k][j]
 m=(r>98)&(g<r*.798)&(g>r*.32)&(b<g*.96)&(a>100)&(y>115)&(y<159)
 lab,n=nd.label(m)
 hand=np.zeros_like(m)
 for l in range(1,n+1):
  yy,xx=np.where(lab==l)
  if len(xx)>85 and b[lab==l].mean()<141 and min((xx.mean()-cx)**2+(yy.mean()-cy)**2 for cx,cy in zip(centers[::2],centers[1::2]))<14**2:
   hand|=lab==l
 if i==3:hand=nd.binary_propagation(hand,mask=hand|((r>180)&(b<163)&(g<r*.86)&(y>118)&(y<159)))
 hand=nd.binary_fill_holes(nd.binary_closing(hand,iterations=1))
 for u in range(3):
  v[hand,u]=np.clip(((g[hand]*.74+r[hand]*.26)-[100,56,100,100][i])*[.89,.49,.31][u]+[57,26,29][u],0,255)
 im=Image.fromarray(v)
 s=resize(sword if i==0 else common,29,75)
 if j<4:s=ImageOps.mirror(s)
 if j==2:s=s.rotate(-17,Image.Resampling.BICUBIC,expand=True)
 sx=[48,54,51,42,88][j];sy=110+int(k!=0)*2
 im.alpha_composite(s,(sx,sy))
 if hand.any():
  mask=nd.binary_fill_holes(nd.binary_closing(hand,iterations=2))
  mask=nd.binary_dilation(mask,iterations=2)
  im.paste(Image.fromarray(v),(0,0),Image.fromarray(mask))
 return im
sprites=blank(768,448);por=blank(960,960);bub=blank(960,1080)
for im,f,h in [(sprites,'sprites',224),(por,'portraits',480),(bub,'bubbles',540)]:im.paste(pic(f).crop((0,0,im.width,h)))
faces=pic('f')
for i,name in enumerate(['01-lincs-level-1','02-imani-level-1','03-pip-level-1','04-lys-level-1','05-odran','06-goblin']):
 sheet=blank(1280,672)
 src=Image.open(glob.glob('0%d*uniform.png'%(i+1))[0]).convert('RGBA') if i<4 else pic('w'+str(i-4))
 if i==5:
  blade=src.crop((380,561,420,606))
  ImageDraw.Draw(blade).polygon([(20,0),(40,0),(40,11)],(0,0,0,0))
  d=ImageDraw.Draw(src)
  d.polygon([(236,915),(248,909),(264,893),(290,960),(233,960)],(0,0,0,0))
  d.polygon([(540,878),(554,897),(600,904),(592,843),(539,843)],(0,0,0,0))
  src.alpha_composite(blade,(100,901));src.alpha_composite(blade,(393,904))
 if i==4:
  d=ImageDraw.Draw(src)
  for y in [0,343,673]:
   for x,t in [(154,100),(483,103),(792,102)]:
    d.polygon([(x-4,y+t),(x+2,y+t-4),(x+7,y+t+22),(x,y+t+14)],'#928697')
    d.line([(x,y+t),(x+3,y+t+13)],'#d3c9cc',2)
 for k in range(3):
  for j in range(5):
   if i<4:
    im=equip(cell(src,j,k,160,224),i,j,k)
   else:
    im=blank(160,224)
    a=clean(src.crop((j*307,k*341,(j+1)*307,(k+1)*341)))
    if i==4:
     a=knight(a)
     if j<3:
      ar=np.array(a); yy,xx=np.indices(ar.shape[:2])
      # recolor the helm inset only
      r,g,b,al=ar.astype(float).transpose(2,0,1)
      gem=(yy<a.height*.24)&(yy>a.height*.1)&(b>g*1.26)&(r>g*1.4)&(b>65)&(r>60)&(al>0)
      ar[gem,:3]=np.stack([r*.4,b*.6,np.minimum(255,b*1.35)],axis=2)[gem];a=Image.fromarray(ar)
    h=[216,154][i-4]-4*int(k>0)
    w=round(a.width*h/a.height)
    a=resize(a,w,h)
    if j in (1,2,3) and k:
     pixels=np.array(a); yy,xx=np.indices((h,w))
     far=(xx>w*.5) if k==1 else (xx<w*.5)
     pixels[far & (yy>h*.81),:3]=(pixels[far & (yy>h*.81),:3]*.77).astype('uint8')
     a=Image.fromarray(pixels)
    bb=a.crop((0,0,w,h//3)).getbbox()
    dx=80-(bb[0]+bb[2])//2
    im.alpha_composite(a,(dx,220-h))
   if i<4:
    v=np.array(im);v[:,:,3]=np.where(v[:,:,3]<85,0,v[:,:,3]);v[v[:,:,3]==0]=0;im=Image.fromarray(v)
    tmp=blank(160,224);tmp.paste(im,(0,220-im.getbbox()[3]));im=tmp
   sheet.paste(im,(j*160,k*224))
   if j in [1,2,3]:sheet.paste(ImageOps.mirror(im),((8-j)*160,k*224))
   if j==1 and k==0:
    for row in ([1] if i<4 else [0,1]):sprites.paste(im.crop((16,0,144,224)),(128*i,224*row))
  if i<4:
   p=cell(pic('portraits'),i,k,160,160);hat(p,i,1,True)
  else:
   a=clean(cell(faces,k,i-4,512,512))
   if i==4:
    a=knight(a,True);d=ImageDraw.Draw(a);d.polygon([(191,232),(205,225),(219,283),(204,265)],"#81758b");d.line([(196,236),(210,268)],"#c2b9c9",4)
   p=blank(160,160);a=resize(a,140 if i==4 else 151,155 if i==4 else 152)
   p.paste(a,((160-a.width)//2,160-a.height))
  bubble=cell(pic('bubbles'),2,k,160,180);c=bubble.getpixel((80,10))
  ImageDraw.Draw(bubble).polygon([(19,10),(140,10),(151,21),(151,137),(140,148),(19,148),(8,137),(8,21)],c)
  bubble.alpha_composite(resize(p,138,138),(11,11))
  for row in ([1] if i<4 else [0,1]):
   por.paste(p,(160*i,180*0+160*(k+row*3)));bub.paste(bubble,(160*i,180*(k+row*3)))
 sheet.save(out/(name+'.png'))
for im,f in [(sprites,'sprites'),(por,'portraits'),(bub,'bubbles')]:im.save(out/(f+'.png'))
review=Image.new('RGB',(960,988),'#182737')
for i in range(6):
 review.paste('#f4e8cf',(i*160,224,i*160+160,448))
 for y in [0,224]:
  a=cell(sprites,i,1,128,224);review.paste(a,(16+i*160,y),a)
for k in range(3):
 a=bub.crop((0,(3+k)*180,960,(4+k)*180));review.paste(a,(0,448+180*k),a)
review.save('contact.png')
