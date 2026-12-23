"""Original modal miniatures. Offline synthesis, no samples. Run from project root."""
import numpy as np
from pathlib import Path
import subprocess as sp
S=44100
out=Path('assets/score');out.mkdir(parents=True,exist_ok=True)
# D Dorian, common four-beat harmonic grid across the landscape stems.
chords=[(38,57,62,65,69),(36,55,60,64,67),(43,59,62,67,71),(38,57,62,65,69),
 (41,57,60,65,69),(36,55,60,64,67),(43,55,62,67,69),(38,57,62,64,69)]
melody=[[62,67,65,64],[60,64,67],[69,71,69,67],[65,64,62],[69,72,69],[67,64,60],[62,67,69,67],[64,62],
 [74,72,69,65],[67,72,76],[74,71,67,69],[65,64,62],[65,69,72,74],[76,72,67],[71,69,67],[64,62]]
for idx,name in enumerate(['title','road','night','danger','lute']):
 rng=np.random.default_rng(721+idx);beat=60/(96 if name=='lute' else 74);bars=16 if name=='lute' else 24 if name=='title' else 32
 n=round(S*bars*4*beat);y=np.zeros((n,2),np.float32)
 def note(at,key,length,amp,kind='pluck',pan=0):
  t=np.arange(round(length*beat*S))/S;f=440*2**((key-69)/12);phase=2*np.pi*t*f
  if kind=='pluck':
   z=sum(v*np.sin(phase*h*(1+.00008*h*h))*np.exp(-t*(1.7+h*.62)) for h,v in enumerate([0,1,.47,.27,.09,.13,.05,.03]) if h)
   z+=.085*rng.normal(size=len(t))*np.exp(-125*t);attack=.003
  elif kind=='drum':
   z=np.sin(phase+5*(1-np.exp(-35*t)))*np.exp(-6*t)+.09*rng.normal(size=len(t))*np.exp(-36*t);attack=.004
  else:
   phase+=.11*np.sin(2*np.pi*4.8*t)*np.minimum(1,t*2)
   z=(np.sin(phase)+.25*np.sin(phase*2+.4)+.14*np.sin(phase*3)+.08*np.sin(phase*4))*(.85+.15*np.cos(3*t))
   z+=.38*np.sin(phase*1.002);attack=.22 if kind=='bow' else .6
   z*=np.sin(np.pi*t/(length*beat))**.7
  z*=amp*np.minimum(1,t/attack)*np.minimum(1,(t[-1]-t)/.09)
  i=round(S*(at*beat+rng.uniform(-.011,.011)))%n
  stereo=np.column_stack((z*(1-pan),z*(1+pan)));m=min(n-i,len(t));y[i:i+m]+=stereo[:m];y[:len(t)-m]+=stereo[m:]
 for b in range(bars):
  c=chords[b%8];a=4*b;phrase=melody[b%16]
  if name=='danger':
   note(a,38,4.6,.58,'bow');note(a,45 if b%4!=3 else 46,4,.31,'bow',.17)
   for j in [0,1.5,3]:note(a+j,35,.85,.56 if j==0 else .25,'drum')
   for j in range(8):note(a+j/2,[50,57,62,60,50,57,55,53][j],.64,.27 if j%3 else .48,'pluck',-.13)
   if b%4==2:note(a,67,2,.19,'bow');note(a+2,65,2,.16,'bow')
   continue
  if name!='lute':
   note(a,c[0],5,.34,'pad',-.12);note(a+.12,c[1],4.6,.19,'pad',.24)
  if name=='night':
   if b%4 in [0,1]:note(a+.5,c[3]+12,3,.14,'pluck',.32);note(a+2,c[2]+12,3,.12,'pluck',-.26)
   if b%8==6:note(a,62,6,.15,'bow')
   continue
  if name=='road' and b%8 in (3,4,5,7):continue
  pattern=[0,2,1,3,2,1] if name=='lute' else [0,1,2,3]
  for j,h in enumerate(pattern):
   if name=='road' and j%2:continue
   note(a+[0,.55,1.5,2,2.56,3.5][j],c[h]+(12 if h==0 else 0),2,.32*rng.uniform(.76,1.1),'pluck',-.21)
  if name=='road' and b%8!=0:continue
  for j,k in enumerate(phrase):
   at=[0,1,2,3.5][j] if len(phrase)==4 else [0,1.5,2.5][j]
   note(a+at,k+(12 if name=='lute' and b>=8 and k<68 else 0),2.1,.48,'pluck',.16)
  if name=='title' and 7<b<20:note(a+.08,phrase[0]-12,3.9,.23,'bow',.29)
 dry=y.copy()
 for ms,g in [(41,.12),(83,.093),(137,.066),(229,.042),(367,.029),(511,.018)]:
  y+=np.roll(dry[:,::-1],int(S*ms/1000),axis=0)*g*(.45 if name=='lute' else 1)
 y*=.71/np.max(np.abs(y))
 sp.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(S),'-ac','2','-i','-','-ac','1' if name=='lute' else '2','-c:a','libvorbis','-q:a','5',str(out/(name+'.ogg'))],input=y.astype('<f4').tobytes(),check=True)
 print(name,round(n/S,2),flush=True)
