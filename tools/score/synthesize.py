"""Aegis Grid — Parallax soundtrack. Licensed GPL-3.0-only.

Analytic voices, percussion, stereo spaces and a sample-aligned loop mixer.
Run with Python 3.11+, NumPy, SciPy, FFmpeg (libvorbis) and pyloudnorm. The renderer
reads only charts.py and never reads an existing recording or a soundfont.
"""
from __future__ import annotations
from pathlib import Path
import argparse, math, concurrent.futures
import numpy as np
from scipy import signal, ndimage
import pyloudnorm as pyln
import subprocess
from charts import SCORES, harmony, lead_events

SR = 44100
TAU = 2 * np.pi
NAMES = ("Orbit","Keys","Drive","Pulse")
F = np.float32

def clock(seconds):
    return np.arange(max(2,round(SR*seconds)), dtype=F)/SR

def amp(db):
    return 10**(db/20)

def freq(key):
    return 440*2**((key-69)/12)

def fade(t,a,s,r):
    attack = np.minimum(1,t/max(.0001,a))
    tail = np.clip((t-s)/max(.001,r),0,1)
    return attack*(2-attack)*(1-tail)**2

def filt(x,kind,cut,order=2,loop=False):
    sos=signal.butter(order,cut,fs=SR,btype=kind,output='sos').astype(F)
    if loop:
        pre=int(SR*.35)
        return signal.sosfilt(sos,np.concatenate([x[-pre:],x],axis=0),axis=0)[pre:]
    return signal.sosfilt(sos,x,axis=0)

def note_sets(root, shape, lo=55):
    return sorted(root+s+12*k for s in shape for k in range(-1,6) if lo<=root+s+12*k<lo+12)

def nearest(key, root, shape):
    choices=[n for n in range(key-4,key+5) if (n-root)%12 in {x%12 for x in shape}]
    return min(choices,key=lambda n:(abs(n-key),n))

def pan(stereo,side):
    # Keep the low register centered. Power is equal on both sides at zero.
    return stereo*np.array([math.sqrt(1-side),math.sqrt(1+side)],dtype=F)

def fold(buf, at, wave):
    at=at%len(buf)
    n=min(len(buf)-at,len(wave))
    buf[at:at+n]+=wave[:n]
    if n<len(wave): buf[:len(wave)-n]+=wave[n:]

def shift(x,sec):
    return np.roll(x,round(SR*sec),axis=0)

def room(x,rng,decay,wet):
    # Seamless convolution with sparse stone reflections followed by a diffuse tail.
    t=clock(decay)
    ir=np.exp(-5.4*t/decay)*fade(t,.055,decay*.78,decay*.22)
    for ch in (0,1):
        noise=rng.standard_normal(len(t),dtype=F)
        reflections=ir*filt(noise,'bandpass',[350,5700])
        reflections*=.78/np.linalg.norm(reflections)
        for when,g in [(.019,.28),(.037,-.20),(.061,.18),(.103,.14)]:
            reflections[int((when+rng.uniform(-.004,.004))*SR)]+=g
        dry=filt(x[:,ch],'highpass',180,loop=True)
        verb=signal.oaconvolve(dry,reflections)
        verb[:len(t)-1]+=verb[len(x):]
        x[:,ch]+=verb[:len(x)]*wet
    return x

def echo(x,sec,wet):
    tap=filt(x,'bandpass',[270,5800],loop=True)
    for k in range(1,5):
        x+=shift(tap[:,::-1] if k%2 else tap,sec*k)*(wet*.52**(k-1))
    return x

def synth_pad(note, t, phase, index):
    # Detuning and slightly different bowing on each side give a wide string bed.
    w=TAU*freq(note)*t
    lfo=np.sin(TAU*.23*t+phase)
    bend=.17*np.sin(TAU*4.82*t+phase)*np.minimum(t,1)
    a=w*.9971+phase+lfo*.49+bend
    b=w*1.0023+phase*.6-lfo*.39-bend
    center=.4*np.sin(w+phase+0.077*np.sin(2*w))
    bright=[.17,.08,.16,.20,.25,.22,.26][index]
    def side(p,q):
        return (center+.7*np.sin(p)+.24*np.sin(q)
                +bright*(np.sin(2*p)+.58*np.sin(3*p+phase)+.22*np.sin(5*p)))
    return np.column_stack((side(a,b),side(b,a))).astype(F)

def keys(note, duration, rng, cue, kind="glass"):
    rel={"glass":1.55, "tine":.85, "reed":.42, "brass":.35, "bell":.53, "pulse":.16}[kind]
    t=clock(duration+rel)
    pitch=freq(note)
    # A slight pitch transient gives the glass and tines a physical attack.
    w=TAU*pitch*t+.018*(1-np.exp(-60*t))*min(8,pitch/100)
    if kind in ("glass","bell","tine"):
        bright={"glass":.74,"bell":1.12,"tine":.35}[kind]
        transient=np.exp(-13*t)*bright
        e=fade(t,.004,duration,rel)*(.36*np.exp(-1.6*t)+.64*np.exp(-4.3*t))
        body=np.sin(w+(.10+transient)*np.sin(w*2.006))
        upper=(.24*np.sin(2.003*w)+.15*np.sin(3.001*w+.08*np.sin(5*w))+.07*np.sin(4.96*w))*np.exp(-4.3*t)
        click=(.17*np.sin(w*5.997)+.12*np.sin(w*7.07))*np.exp(-28*t)
        bell=(body+bright*upper+bright*click)*e
        if kind=="tine": bell+=.35*np.sin(w*.998+.32)*fade(t,.018,duration,rel)*np.exp(-2.2*t)
        if kind=="glass": bell+=.14*np.sin(w*1.0034+.25)*fade(t,.045,duration,rel)*np.exp(-1.5*t)
        return bell
    vibrato=.15*np.sin(5.18*TAU*t)*np.minimum(1,t*2.9)
    p=w+vibrato
    fast=(kind=="pulse")
    brass=(kind=="brass")
    e=fade(t,.003 if fast else .023,duration,rel)
    color=.32+.49*np.exp(-11*t) if fast else .37+.28*np.exp(-6*t)
    sound=np.sin(p+color*np.sin(w*1.001))
    sound+=.23*np.sin(2*p+.3)+.13*np.sin(3*p)
    sound+=.21*np.sin(w*1.004-.25)+.17*np.sin(w*.996+.19)
    if brass:
        sound+=.21*np.sin(4*p)+.12*np.sin(5*p)+.45*np.sin(p*.5)
    if fast: e*=np.exp(-10*t)
    return np.tanh(.87*sound)*e

def low(note,duration,strength):
    t=clock(duration+.072)
    phase=TAU*freq(note)*t-.25*np.exp(-34*t)
    env=fade(t,.004,duration,.072)*(.72+.28*np.exp(-5.4*t))
    tone=np.sin(phase)+.46*np.sin(2*phase)+(.13+.18*strength)*np.sin(3*phase+.5)
    tone+=strength*(.17*np.sin(4*phase)+.11*np.sin(5*phase))*np.exp(-9*t)
    return np.tanh(tone*1.12)*env

def drums(name,rng,cue):
    seconds={"kick":.47,"snare":.42,"hat":.107,"open":.34,"rim":.17,"tom":.39,"ride":1.65}
    t=clock(seconds[name])
    noise=rng.standard_normal(len(t),dtype=F)
    if name=="kick":
        f=[48,55,52,53,47,51,48][cue]
        p=TAU*(t*f+2.4*(1-np.exp(-37*t))+.57*(1-np.exp(-350*t)))
        tick=filt(noise,'bandpass',[1350,6050])*.27*np.exp(-330*t)
        thump=np.tanh(1.58*(np.sin(p)+.25*np.sin(2*p)*np.exp(-14*t)))
        return (thump*np.exp(-10.1*t)+tick)*fade(t,.0008,.29,.18)
    if name=="snare":
        clang=np.sin(TAU*(180*t+1.05*(1-np.exp(-41*t))))+.43*np.sin(323*TAU*t)
        tap=.23*(1+np.sin(t*TAU*95.0))*np.exp(-60*t)
        skin=.64*clang*np.exp(-28*t)
        snap=filt(noise,'bandpass',[1000,8700])*(.64+tap)*np.exp(-13*t)
        return np.tanh(.9*(skin+snap))*fade(t,.001,.21,.21)
    if name=="tom":
        return np.tanh(np.sin(TAU*(84*t+1.8*(1-np.exp(-38*t))))*1.45)*np.exp(-13*t)*fade(t,.001,.25,.14)
    if name=="rim":
        tone=.43*np.sin(912*TAU*t)+.54*np.sin(711*TAU*t)+.29*np.sin(1342*TAU*t)
        return (tone*np.exp(-57*t)+.44*noise*np.exp(-79*t))*fade(t,.001,.08,.09)
    color=filt(noise,"bandpass",[6400,14400],order=3)
    metal=sum(np.sin(t*TAU*k) for k in (5421,6632,8011,9127,10511))*.056
    return (color+metal)*np.exp(-t*{"hat":72,"open":16,"ride":3.7}[name])*fade(t,.0015,seconds[name]*.52,seconds[name]*.48)

class Session:
    def __init__(self, index):
        self.id = index
        self.chart = SCORES[index]
        self.rng = np.random.default_rng(802093+index*431)
        self.bars=8*len(self.chart.form)
        self.beat=60/self.chart.bpm
        self.step=self.beat/4
        self.n=round(self.bars*self.beat*4*SR)
        self.stems=np.zeros((4,self.n,2),dtype=F)
        self.duck=np.zeros(self.n,dtype=F)
        self.kit={s:[drums(s,self.rng,index) for _ in range(4)] for s in ("kick","snare","hat","open","rim","tom","ride")}
        self.leads=[list(lead_events(phrase)) for phrase in self.chart.lead]
        self.palette=["glass","tine","reed","glass","brass","reed","brass"][index]

    def at(self,tick):
        return round(tick*self.step*SR)

    def add(self,stem,at,wave,gain,side=0.0):
        if wave.ndim==1: wave=wave[:,None]
        fold(self.stems[stem],self.at(at),pan(wave,side)*gain)

    def hit(self,which,at,gain=1.0,side=0):
        rng=self.rng
        note=self.kit[which][rng.integers(4)]
        self.add(2,at,note,gain*rng.uniform(.94,1.045),side)
        if which=="kick":
            t=clock(.32)
            curve=fade(t,.002,.03,.28)**1.9
            fold(self.duck,self.at(at),curve*min(1,gain))

    def strings(self,root,shape,bar,density):
        at=bar*16
        voiced=note_sets(root,shape,50)
        high=(max(voiced)+12 if self.id!=1 else voiced[-2]+12)
        if high<75: voiced.append(high)
        for j,voice in enumerate(voiced):
            a=.37 if self.id<2 else .16
            delay=self.rng.uniform(.01,.13)
            span=self.step*16
            t=clock(span+1.02)
            e=fade(t,a+delay,span-.06,.95)
            if self.id>=2:
                # A shadow of the pulse pattern under long-bowed strings.
                p=.32 if self.id in (3,5,6) else .13
                e*=1.0-p*.5*(1-np.cos(TAU*t/self.beat))
            w=synth_pad(voice,t,self.rng.uniform(-1,1),self.id)
            amount=(.6+.4*density)*(.51 if voice>=68 else .81)
            self.add(0,at-.26,w*e[:,None],amount,(.25 if j%2 else -.28))
        if bar%4==0 or bar%4==2 and self.id>=4:
            t=clock(self.beat*3.9)
            bow=fade(t,.068,self.beat*1.32,self.beat*2.4)
            w=TAU*freq(root+12)*t
            horn=np.sin(w+.31*np.sin(.998*w))+.43*np.sin(w*.995)+.25*np.sin(2.003*w)
            self.add(0,at,horn*bow,.73 if self.id<4 else .97)
        if bar%8==7 or bar%4==3 and density>.85:
            t=clock(2.7*self.beat)
            air=filt(self.rng.standard_normal(len(t),dtype=F),'bandpass',[1100,10200])
            air*=np.minimum(1,t/(2.52*self.beat))**3*fade(t,.01,2.52*self.beat,.18*self.beat)
            self.add(0,at+5.2,air,.18 if self.id<2 else .40,-.25)

    def melody(self,root,shape,bar,section,variant,density):
        within=bar%8
        at=bar*16
        switch=int((within>=4) != variant)
        phrase=self.leads[switch]
        rest=section>0 and (density<.56 and within in [0,2,5])
        airy=section>0 and density<.60
        for j,(n,position,original,length) in enumerate(phrase):
            if n!=bar%4: continue
            if rest and length<6: continue
            note=nearest(original,root,shape) if variant or (section>0 and not section%3) else original
            # Keep a clear middle register for the answer, and leave room for gunfire.
            if airy and note>62: note-=12
            if section%3==2 and note<58: note+=12
            when=at+position+.02*self.rng.random()
            if self.id==1 and position%4==2: when+=.20
            if not section and not bar and position==0: when+=1.4
            length_sec=(min(16-position,length)+.03)*self.step
            kind="tine" if airy else self.palette
            wave=keys(note,length_sec,self.rng,self.id,kind)
            strength=(.82 if length<3 else 1)*(.75+.24*density)*self.rng.uniform(.94,1.04)
            self.add(1,when,wave,strength,.06)
            if kind in ("reed","brass") or (density>.66 and length>=4):
                self.add(1,when+.015,keys(note,length_sec,self.rng,self.id,"glass"),.48,-.12)
            if density>.78 and note>=63 and length>=3:
                voice=nearest(note-5,root,shape)
                self.add(1,when+.045,keys(voice,length_sec*.92,self.rng,self.id,"tine"),.35,-.26)
            if self.id>=4 and density>.84 and j%4==0 and note<71:
                self.add(1,when+.07,keys(note+12,length_sec*.58,self.rng,self.id,"bell"),.18,.36)
        # A phrase-end response in the spaces left by the melody.
        if bar%4 in (1,3) and (section or self.id==1):
            voicing=note_sets(root,shape,68)
            hits=[10,13] if density<.77 else [9,11,14]
            for j,tick in enumerate(hits):
                note=voicing[(section+j+bar)%len(voicing)]
                self.add(1,at+tick,keys(note,self.step*1.9,self.rng,self.id,"tine"),.24,.39)

    def sequencer(self,root,shape,bar,section,variant,density):
        at=16*bar
        voiced=note_sets(root,shape,57)+note_sets(root,shape,69)[:3]
        pattern=(
            (0,3,5,2,1,4,3,5),(2,0,3,1,2,5,0,4),(0,2,4,1,3,2,4,6),
            (0,4,2,1,5,2,3,6),(0,1,3,0,2,4,5,1),(2,4,3,1,2,5,4,6),(0,2,4,6,5,3,2,1)
        )[self.id]
        if variant: pattern=pattern[::-1]
        positions=list(range(0,16,2))
        if self.id==0: positions=[0,3,6,9,12,14] if section else [2,6,12]
        elif self.id==1: positions=[0,4.4,7,10.33,12,14.33]
        elif self.id==3: positions=[0,3,5,6,9,11,12,14]
        elif self.id==4: positions=[0,3,6,8,10,13,14,15]
        elif self.id==6: positions=[0,2,3,5,6,8,10,11,12,14,15]
        if density>.81 and self.id in (3,5,6) and bar%2==1:
            positions=sorted(set(positions+[1,5,9,13,15]))
        if density<.55 and self.id>1: positions=positions[::2]
        if bar%8==7 and section%2: positions=[v for v in positions if v<12]
        for j,sub in enumerate(positions):
            note=voiced[pattern[(j+section%3)%8]%len(voiced)]
            accent=.74 if sub%4==0 else .52
            if self.id<2:
                instrument="glass" if self.id==0 else "tine"
            else:
                instrument="bell" if j%5==0 else "pulse"
            span=self.step*(1.2 if self.id>1 else 2.85)
            wave=keys(note,span,self.rng,self.id,instrument)
            self.add(3,at+sub,wave,accent*(.76+.26*density),(.4 if j%2 else -.42))
        # A pair of quiet alternating escapement ticks supports boss cues.
        if self.id in (5,6):
            for tick in [0,4,8,12]:
                self.add(3,at+tick,self.kit["rim"][tick//4],.24,.48 if tick%8 else -.45)

    def rhythm(self,root,shape,bar,section,density):
        at=16*bar
        cue=self.id
        kick_patterns=[
            [0,10],[0,7,10],[0,6,10],[0,3,6,10,12],[0,3,7,11,13],[0,4,7,10,12],[0,3,6,8,11,14]
        ]
        bass_patterns=[
            [0,8,12],[0,6,10,14],[0,3,6,8,10,14],[0,2,5,6,8,11,12,14],
            [0,3,5,7,10,12,14],[0,2,4,7,8,10,12,15],[0,2,3,6,8,10,11,14]
        ]
        kicks=kick_patterns[cue].copy()
        bass=bass_patterns[cue].copy()
        sparse=density<.56
        if cue==0:
            if not section: kicks=[] if bar%2 else [0]
            if bar%4==3: kicks=[0]
        elif cue==1:
            if bar%2: kicks=[0,6,11]
        elif sparse:
            kicks=[0,10] if bar%2==0 else [0]
            bass=[0,6,10]
        elif bar%4==3:
            kicks=sorted(set([tick for tick in kicks if tick<12]+[13,15]))
        elif section%3==2:
            kicks=[0,4,8,12]
        if bar%8==7 and cue>=2: kicks=[k for k in kicks if k<12]
        for k in kicks:
            self.hit("kick",at+k,(.58+.42*density)*(1.02 if k%4==0 else .78))
        for j,k in enumerate(bass):
            key=root
            if j==len(bass)-1 and bar%2: key+=7 if 7 in shape else 6
            elif j%4==2: key+=12
            elif j%3==1 and cue in (3,5,6): key+=7
            until=(bass[j+1] if j+1<len(bass) else 16)-k
            length=self.step*until*(.91 if cue<2 else .7)
            gain=(.42 if cue<2 else .51)*(.81 if key>45 else 1.)
            self.add(2,at+k,low(key,length,density*.86),gain*(.88+.12*density))
        if cue==0 and section==0: return
        if cue in (0,1):
            for k in [4,12] if cue==1 else [8]:
                self.hit("rim",at+k,.30*density,-.24)
        else:
            back=[8] if cue==4 or sparse else [4,12]
            for k in back:
                self.hit("snare",at+k,.72*density,.06)
                self.hit("rim",at+k+.09,.29*density,-.21)
            if bar%2==1:
                self.hit("snare",at+6.96,.16*density,.18)
            if bar%4==3:
                for j,k in enumerate([10,12,13.5,15]):
                    self.hit("tom" if j%2 else "snare",at+k,(.27+.08*j)*density,.35-j*.20)
        for k in range(16):
            if cue<2 and k not in (2,6,10,14): continue
            if k%2 and (density<.85 or k not in [3,9,13,15]): continue
            if sparse and k%4==0: continue
            if bar%8==7 and k>12: continue
            when=k+self.rng.uniform(-.026,.026)+(.25 if cue==1 else 0)
            g=.29 if k%4==2 else .13
            self.hit("open" if k==14 and cue>1 and not sparse else "hat",at+when,g*density,.3 if k%4==2 else -.34)
        if bar%8==0 and section and not sparse:
            self.hit("ride",at,.26,.36)

    def instrument(self):
        for section,form in enumerate(self.chart.form):
            density=self.chart.dynamics[section]
            for local,symbol in enumerate(self.chart.harmony[int(form=="B")].split()):
                root,shape=harmony(symbol)
                bar=8*section+local
                self.strings(root,shape,bar,density)
                self.melody(root,shape,bar,section,form=="B",density)
                self.sequencer(root,shape,bar,section,form=="B",density)
                self.rhythm(root,shape,bar,section,density)

    def mix(self):
        rng=self.rng
        level=pyln.Meter(SR)
        # Integrated levels preserve a timbral distinction between the dock,
        # propulsion music, heavier guards and the two boss movements.
        targets=[
            [-22.0,-21.0,-25.0,-29.5],[-23.5,-21.0,-24.0,-28.0],
            [-24.0,-22.8,-20.6,-26.5],[-24.5,-22.7,-20.3,-25.6],
            [-23.8,-22.8,-20.3,-27.2],[-24.0,-22.4,-20.5,-26.0],
            [-23.6,-22.9,-20.5,-25.9]
        ][self.id]
        self.stems[0]=room(self.stems[0],rng,3.35,.34)
        self.stems[1]=room(echo(self.stems[1],.75*self.beat,.255),rng,2.48,.31)
        self.stems[2]=room(self.stems[2],rng,.73,.092)
        self.stems[3]=room(echo(self.stems[3],.75*self.beat,.26),rng,1.72,.22)
        duck=np.minimum(1,self.duck[:,None])
        for i,s in enumerate(self.stems):
            s*=1-duck*[.27,.095,.0,.19][i]
            s[:]=filt(s,'bandpass',[(88,8900),(112,10400),(27,15100),(217,10000)][i],loop=True)
            # Soft saturation controls transient density per stem before the common bus.
            rms=np.sqrt(np.mean(s*s))
            threshold=rms*[4.2,5.8,4.8,5.8][i]
            s[:]=np.tanh(s/threshold)
            s*=amp(targets[i]-level.integrated_loudness(s))
        mix=self.stems.sum(axis=0)
        lufs=level.integrated_loudness(mix)
        self.stems*=amp((-17.5 if self.id<2 else -16.7)-lufs)
        # Link compression across every stem, including the first and last bar.
        mix=self.stems.sum(axis=0)
        hot=np.tensordot(np.array([1,amp(2.3),amp(3.6),amp(5.8)],dtype=F),self.stems,axes=1)
        peak=np.maximum(abs(mix)/.74,abs(hot)/.96).max(axis=1)
        window=ndimage.maximum_filter1d(peak,round(.076*SR),mode='wrap')
        scale=ndimage.uniform_filter1d(1/np.maximum(window,1),round(.048*SR),mode='wrap')
        self.stems*=scale[None,:,None]
        result=self.stems.sum(axis=0)
        return level.integrated_loudness(result),float(np.max(abs(result)))

    def render(self,dest):
        self.instrument()
        lufs,peak=self.mix()
        folder=dest/self.chart.folder
        folder.mkdir(parents=True,exist_ok=True)
        for i,name in enumerate(NAMES):
            cmd=['ffmpeg','-v','error','-f','f32le','-ar',str(SR),'-ac','2','-i','pipe:0',
                 '-map_metadata','-1','-c:a','libvorbis','-q:a','4.5','-fflags','+bitexact',
                 '-flags:a','+bitexact',str(folder/(name+'.ogg'))]
            subprocess.run(cmd,input=self.stems[i].astype('<f4',copy=False).tobytes(),check=True)
        return f"{self.chart.folder}  {self.chart.name}  {self.n/SR:.2f} s  {lufs:.2f} LUFS  {20*math.log10(peak):.2f} dBFS"

def build(args):
    i,folder=args
    return Session(i).render(folder)

def main():
    p=argparse.ArgumentParser()
    p.add_argument("out", type=Path,help="Destination BGM folder. Render to a new empty directory before replacing any game assets.")
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--cues",default="1,2,3,4,5,6,7")
    a=p.parse_args()
    cues=list(dict.fromkeys(int(s)-1 for s in a.cues.split(',')))
    if not cues or any(i not in range(7) for i in cues): p.error("Use cue numbers 1 to 7")
    if any((a.out/SCORES[i].folder).exists() for i in cues): p.error("Output exists. Choose a fresh folder.")
    with concurrent.futures.ProcessPoolExecutor(max_workers=max(1,min(a.jobs,4))) as pool:
        for report in pool.map(build,[(i,a.out) for i in cues]): print(report,flush=True)

if __name__=="__main__": main()
