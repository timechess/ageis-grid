"""Render the flight and boss sound bank. No network access.

Run with Python, NumPy, SciPy and soundfile. Pass individual names to audition
a subset. With --takes DIR, layer the local ElevenLabs takes over the synths
and render the game bank. Without takes the dry previews default to build/sfx.
Use --output DIR to override either destination. To remaster just the three
warning cues, use --alert-source DIR with the original mono warn.ogg, launch.ogg
and pin.ogg. An optional --takes DIR supplies pull2.mp3. All timings in seconds.
"""
import argparse
import copy
import json
from math import tau
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal
from EncounterSounds import Palette

SR = 44100
DEST = Path(__file__).resolve().parents[1] / 'assets/audio/sfx'


class Voice:
    """Synthesize the direct sound. The game owns position and attenuation."""
    def __init__(self, duration, seed):
        self.t = np.arange(round(duration*SR))/SR
        self.rng = np.random.default_rng(seed)
        self.y = np.zeros_like(self.t)

    def span(self, start, rise, decay):
        i = round(SR*start)
        x = self.t[:max(0, min(len(self.y)-i, round((rise+decay*8)*SR)))]
        env = (1-np.exp(-(x/rise)**1.65))*np.exp(-x/decay)
        return self.y[i:i+len(x)], x, env/max(1e-8, env.max(initial=0))

    def air(self, at, band, level, rise, decay, flutter=0):
        """Band-limited pressure and friction, optionally broken into pulses."""
        y, x, env = self.span(at, rise, decay)
        filt = signal.butter(3, band, 'bandpass', fs=SR, output='sos')
        noise = signal.sosfilt(filt, self.rng.standard_normal(len(x)))
        if flutter:
            env *= .71+.29*np.cos(tau*flutter*x+.43*np.sin(tau*5.1*x))
        y += level*env*noise/max(noise.std(), 1e-6)

    def sweep(self, at, f0, f1, width, level, rise, decay, glide):
        """Shift a turbulent band, retaining fine movement even at constant pitch."""
        y, x, env = self.span(at, rise, decay)
        filt = signal.butter(2, width, fs=SR, output='sos')
        a, b = signal.sosfilt(filt, self.rng.standard_normal((2,len(x))))
        phi = tau*(f1*x+(f0-f1)*glide*(1-np.exp(-x/glide)))
        wave = a*np.cos(phi)+b*np.sin(phi)
        y += level*env*wave/max(wave.std(), 1e-6)

    def modes(self, at, frequencies, level, rise, decay, bend=0, glide=.025):
        """Inharmonic structural modes. Higher modes lose energy more quickly."""
        y, x, env = self.span(at, rise, decay)
        position = x+bend*glide*(1-np.exp(-x/glide))
        for i, f in enumerate(frequencies):
            phase = self.rng.uniform(-1.2,1.2)
            partial = np.sin(tau*f*position+phase)
            y += level*partial*env*np.exp(-.27*i*x/decay)/(1+.22*i)

    def plate(self, at, base, level, decay=.058):
        self.modes(at, [base*r for r in (1,1.61,2.82,4.17,6.24,9.31)],
                   level, .0026, decay, .095, .009)
        self.air(at, (base*1.6, 2580), .37*level, .002, .011)

    def scatter(self, at, count, width, level, low=535, high=3400):
        """Small irregular impacts, all bundled into the one gameplay event."""
        for p in np.sort(self.rng.uniform(0,1,count)):
            band = (low*self.rng.uniform(.68,1.35),high*self.rng.uniform(.81,1.23))
            self.air(at+width*p, band, level*(1-.73*p), .0014, self.rng.uniform(.004,.016))

    def arc(self, at, duration, level, low=820):
        """Short electric corona. Irregular impulses excite a pair of moving combs."""
        y, x, env = self.span(at, duration*.09, duration*.34)
        noise = self.rng.standard_normal(len(x))
        grains = self.rng.uniform(size=len(x)) < .022
        noise += signal.lfilter([1], [1,-.79], grains*self.rng.normal(0,2,len(x)))
        band = signal.butter(2, [low,5470], 'bandpass', fs=SR, output='sos')
        noise = signal.sosfilt(band,noise)
        drift = np.exp(-x/(duration*.39))
        wave = noise.copy()
        for offset, depth in [(.0011,.0021),(.0027,.0018)]:
            wave += .72*np.interp(x-offset-depth*drift,x,noise,left=0)
        y += level*env*wave/max(wave.std(),1e-6)

    def space(self, length, mix):
        """A diffuse, dark hull response, baked into the sample for mono playback."""
        u = np.arange(round(length*SR))/SR
        ir = self.rng.standard_normal(len(u))*np.exp(-u*4.3/length)
        ir *= 1-np.exp(-np.maximum(u-.009, 0)/.012)
        ir = signal.sosfilt(signal.butter(2, 2500, fs=SR, output='sos'), ir)
        wet = signal.fftconvolve(self.y, ir)[:len(self.y)]
        self.y += mix*wet*self.y.std()/max(wet.std(),1e-8)

    def render(self, peak, rms, top):
        band = signal.butter(3, [42,top], 'bandpass', fs=SR, output='sos')
        y = signal.sosfiltfilt(band, self.y)
        y = np.tanh(y*.94)
        for edge, duration in [(y,.0018),(y[::-1],min(.087,self.t[-1]*.26))]:
            n = round(duration*SR)
            edge[:n] *= .5-.5*np.cos(np.linspace(0,np.pi,n))
        return y*min(10**(peak/20)/abs(y).max(),10**(rms/20)/np.mean(y*y)**.5)


# The lyre is tuned to the E minor material of all three movements. The
# string length and the pick's distance from the bridge set its harmonics.
STRINGS = {'e3':52, 'g3':55, 'b3':59, 'e4':64, 'g4':67, 'b4':71}


def pluck(s, name, at=0, strength=1.0, damped=False, touch=.218):
    pitch = STRINGS[name]
    f = 440*2**((pitch-69)/12)
    decay = (.083 if damped else .242)*(164.81/f)**.14
    y,x,env = s.span(at, .0047, decay)
    # A stretched string settles in the first few cycles. A weak second
    # polarisation and dispersive partials keep it separate from a sine bell.
    p = x+.0056*.024*(1-np.exp(-x/.024))
    for n in range(1,15):
        freq = f*n*np.sqrt(1+.00013*n*n)
        if freq>4250:
            break
        amplitude = np.sin(np.pi*n*touch)/n**1.2
        amplitude *= 1+.18*(n-1)*np.exp(-x/.044)
        weight = np.exp(-((freq/2600)**1.7)) * np.exp(-x*(n-1)**1.23*3.23)
        theta = tau*freq*p-.12*n
        y += strength*env*weight*amplitude*(.75*np.sin(theta)+.25*np.sin(theta*1.0026+.41))
    # A short finger release and the two shaded resonances of the body.
    s.air(at,(655,2590),strength*.045,.0029,.014)
    s.air(at+.003,(230,1020),strength*.042,.003,.019)
    s.modes(at+.002,[173,268,426],strength*.038,.005,.043)
    s.modes(at+.022,[f*.999,f*2.001],strength*.079,.028,decay*1.18)
    s.air(at+.014,(387,1790),strength*.009,.024,decay*.81)


def lyre(emit):
    for i,note in enumerate(STRINGS):
        for short in (False,True):
            if short and i>3: continue
            s = Voice(.362 if short else .84,825+i)
            pluck(s,note,damped=short,touch=[.145,.157,.16,.168,.193,.201][i])
            s.space(.28 if short else .642,.284 if short else .376)
            emit(('damp_' if short else 'pluck_')+note,s,-6.4,-19.0,3110)
    for i,(name,chord) in enumerate([('pluck_in',('e4','b3')),('pluck_out',('e3','g3'))]):
        s = Voice(.83,834+i)
        pluck(s,chord[0],0,.75,touch=.17)
        pluck(s,chord[1],.032,.72,touch=.145)
        s.space(.438,.31)
        emit(name,s,-6.3,-18.9,3230)
    # Fingertip touches the next string, then lets it ring at the strike.
    s = Voice(.258,836)
    s.air(0,(405,1320),.065,.039,.062)
    s.modes(.004,[246.94,493.88,740.82],.193,.036,.064,-.005)
    s.sweep(.012,511,982,141,.033,.034,.069,.083)
    s.space(.171,.33)
    emit('lyre_touch',s,-9.6,-23.1,2250)
    # A real snapped peg has its own sound. Ordinary notes never fracture.
    s = Voice(.411,837)
    s.air(0,(180,1330),.23,.003,.026)
    s.scatter(.008,5,.048,.112,530,2430)
    s.modes(.004,[164.81,246.94,329.63],.126,.003,.089,.52,.028)
    s.sweep(.014,1330,282,157,.112,.006,.066,.052)
    s.space(.274,.28)
    emit('lyre_snap',s,-6.1,-18.8,3070)


def contacts(emit):
    # A stiff shell gives briefly at the contact point. The foley attack
    # and two damped modes leave space below for the cannon recoil.
    for i, speed in enumerate((.978,1.022,.956,1.014)):
        s = Voice(.058,6851+i)
        s.modes(.002,[387*speed,633*speed],.16,.001,.012,.49,.0035)
        s.modes(.006,[952*speed,1408*speed],.077,.001,.009,.22,.0045)
        emit('hit'+str(i),s,-5.6,-16.6,3270)


def weapons(emit):
    for i in range(4):
        # A valve opens, a short ion trail passes, then the mechanism seats.
        # The rapid variant leaves a larger gap for the next transient.
        for rapid in (False,True):
            s = Voice(.151 if rapid else .196, 730+i+10*rapid)
            f = (1.16 if rapid else 1)*(1,.96,1.04,.985)[i]
            d = .73 if rapid else 1
            s.air(.002,(121,555),.166,.0029,.027*d)
            s.modes(.002,[92*f,129*f,186*f,315*f],.192,.003,.029*d,.57,.009)
            s.sweep(.001,1650*f,241*f,224,.144,.0026,.026*d,.014*d)
            if rapid:
                s.sweep(.002,1840*f,202*f,64,.183,.005,.042*d,.032*d)
                s.modes(.004,[142*f,171*f],.133,.005,.047*d,3.56,.029*d)
            else:
                s.modes(.003,[198*f,297*f],.134,.004,.029,2.91,.015)
                s.sweep(.009,576*f,185*f,85,.131,.007,.036,.034)
            s.arc(.003,.094*d,.061,1280)
            s.air(.019,(321,1528),.061,.011,.032*d)
            s.space(.164*d,.29)
            emit(('pulse' if rapid else 'gun')+str(i),s,-5.5,-18,4050)

    # A deflection has a dull, falling double knock. Its short tail stays
    # clear of the following shot while a shield is up.
    s = Voice(.089,174)
    s.modes(.001,[274,469,739],.243,.002,.012,.27,.006)
    s.modes(.016,[212,329,484],.149,.001,.016,.017)
    emit('blocked',s,-6.3,-18.8,2360)

    s = Voice(.249, 483)
    s.air(0,(442,3100),.191,.061,.035)
    s.air(.018,(118,836),.192,.046,.039)
    s.arc(.033,.12,.108,1260)
    s.air(.059,(92,434),.14,.013,.031)
    s.space(.131,.34)
    emit('graze',s,-6.3,-20.4,3370)


def impacts(emit):
    # Damage to the pilot has a longer time signature than damage to an enemy.
    s = Voice(.314, 508)
    s.air(0,(129,963),.26,.003,.037)
    s.modes(0,[112,176,264,471],.247,.004,.056,.17)
    s.sweep(.003,1620,325,288,.158,.006,.061,.064)
    s.arc(.013,.176,.089)
    s.sweep(.027,463,1014,94,.123,.014,.069,.069)
    s.air(.014,(1650,3590),.055,.009,.051)
    s.space(.21,.23)
    emit('shield',s,-7.0,-19.6,3690)

    s = Voice(.488, 509)
    s.plate(0,213,.208,.043)
    s.arc(.03,.26,.111)
    s.sweep(.005,1700,363,254,.223,.005,.054,.067)
    s.scatter(.01,8,.128,.181)
    s.plate(.081,98,.314,.079)
    s.air(.078,(128,1102),.25,.005,.071)
    s.sweep(.09,2370,381,311,.124,.01,.082,.089)
    s.scatter(.105,11,.22,.116)
    s.space(.26,.35)
    emit('break',s,-7.5,-20.3,3760)

    s = Voice(.405, 511)
    s.plate(0,88,.35,.079)
    s.air(0,(67,568),.32,.004,.067)
    s.air(.003,(413,2100),.223,.002,.048,39)
    s.modes(.01,[57,95,219],.29,.003,.103,.35)
    s.plate(.046,149,.22,.043)
    s.scatter(.026,10,.195,.16,390,2870)
    s.space(.26,.35)
    emit('armor',s,-6.8,-19.6,3250)

    for i, name in enumerate(['crack','sever','stagger','storm','collapse','nova','burst']):
        length = [.315,.475,.66,.755,1.62,.6,.57][i]
        s = Voice(length, 543+i)
        f = [192,154,77,101,65,91,85][i]
        s.plate(0,f,.244,.054)
        s.air(0,(124,1250),.268,.003,.058)
        s.sweep(.005,2500,284,366,.129,.003,.053,.047)
        s.scatter(.009,9,length*.46,.139)
        s.arc(.009,min(.4,length*.52),.078)
        if name=='sever':
            s.sweep(.028,1410,286,118,.197,.012,.081,.077)
            s.plate(.095,116,.17)
        elif name=='storm':
            for j in range(4):
                t = j*.069
                s.sweep(t,347,1670-100*j,266,.148,.024,.097,.073)
                s.air(t,(247,1148),.134,.021,.091,33)
        elif name!='crack':
            s.air(.01,(65,577),.34,.008,length*.17,23)
            s.modes(.018,[f,1.58*f,2.73*f],.264,.013,length*.22,.24,.055)
            if name=='stagger':
                s.plate(.101,145,.308,.097)
                s.air(.108,(156,1940),.136,.018,.089,33)
            if name=='collapse':
                for j, t in enumerate([.115,.259,.39]):
                    s.plate(t,f*(2.23-.48*j),.33,.13)
                    s.air(t,(68,1268-j*240),.244,.01,.154)
                s.sweep(.27,1970,133,223,.15,.076,.23,.157)
                s.air(.382,(315,2520),.048,.095,.29)
            if name=='nova':
                s.sweep(0,475,1860,237,.177,.041,.062,.043)
                s.plate(.055,184,.25,.071)
        s.space(length*.57,.24 if i<2 else .42)
        emit(name,s,-8.5 if i>=5 else -5.1,-21.8 if i>=5 else -16.5,3670)


def unit(y):
    return y/max(1e-8, np.mean(y*y)**.5)


def fade(x, start, end):
    return np.sin(np.clip((x-start)/(end-start), 0, 1)*np.pi/2)**2


def lock_reply(master):
    """Single repeat from the same latch, without retriggering the pair."""
    y = master[round(.112*SR):]
    t = np.arange(len(y))/SR
    # The short answer has to coexist with another ship's release. Bring out
    # the existing third partial as the latch seats, without adding a beat.
    phase = tau*(1902*(t-.052*.011*(1-np.exp(-t/.011)))-21*t)
    mode = np.sin(phase)+.18*np.sin(1.012*phase+.49)+.085*np.sin(1.505*phase-.30)
    ring = mode*fade(t,0,.006)*(1-.46*fade(t,.006,.032))*(1-fade(t,.032,.071))
    body = .60*unit(y)+.80*unit(ring)
    return np.tanh(body*.121)/.121*.057456435


def warning_contour(name, source, takes=None):
    """Finish the mono scanner and muzzle masters before spatial playback."""
    t = np.arange(len(source))/SR

    # Keep the original leading contact. Let one resonance cross the space
    # between cannon strikes and decay before the next close volley.
    release = name == 'launch'
    if release:
        start, middle, end, knee, stop = 2910, 2750, 1410, .036, .088
        rise, fall, tail, decay, amount = .011, .037, .091, .55, .66
        depth, lower, upper, rasp, drive = 19, .285, .082, .105, .13
        body = 1-.42*fade(t,.006,.025)*(1-fade(t,.064,.106))
    else:
        # The scanner starts on the original frame. Its crest comes between
        # the cannon transient and the noisy part of the overlapping vent.
        start, middle, end, knee, stop = 1140, 1760, 1870, .034, .086
        rise, fall, tail, decay, amount = .040, .054, .095, .66, .66
        depth, lower, upper, rasp, drive = 18, .23, .085, .08, .14
        body = 1-.14*fade(t,.009,.030)*(1-fade(t,.064,.125))

    motion = np.sin(tau*38*t+.7)+.58*np.sin(tau*87*t-.29)+.31*np.sin(tau*123*t-2.)
    pitch = start+(middle-start)*fade(t,-.006,knee)+(end-middle)*fade(t,knee,stop)
    phase = np.cumsum(pitch+depth*motion)*tau/SR
    env = fade(t,0,rise)*(1-decay*fade(t,rise,fall))*(1-fade(t,fall,tail))
    mode = np.sin(phase)+lower*np.sin(.501*phase-.32)+upper*np.sin(1.47*phase+.74)*np.exp(-t/.045)
    ring = env*(mode+rasp*np.cos(phase)*motion)
    y = unit(source*body)*np.sqrt(1-amount)+unit(ring)*np.sqrt(amount)

    # Optional air passing through the open port. The dry generator and
    # older source libraries can still render both contours without it.
    if release and takes and (takes/'pull2.mp3').is_file():
        wave, rate = sf.read(takes/'pull2.mp3', always_2d=True)
        air = wave.mean(axis=1)[round(.024*rate):round(.236*rate)]
        air = signal.resample(air, round(len(air)*SR/(rate*1.51)))
        band = signal.butter(3, [770,3400], 'bandpass', fs=SR, output='sos')
        air = signal.sosfiltfilt(band,air)
        for side, n in [(air,148),(air[::-1],round(len(air)*.51))]:
            side[:n] *= np.sin(np.linspace(0,np.pi/2,n))**2
        at = round(.002*SR)
        y += .115*unit(np.pad(air,(at,len(y)-at-len(air))))

    # Preserve headroom and keep the whole event below the old level even
    # with the brighter shape. The game applies its existing distance law.
    y = np.tanh(y*drive)/drive
    # Trims calibrated on decoded Vorbis, including the resampled attack.
    y *= .06747684246 if release else .0561831
    # Round only the tips of the loudest contacts. A global peak trim
    # would reduce the entire sliding resonance for a handful of samples.
    tips = np.abs(y) > .384
    y[tips] = np.sign(y[tips])*(.384+.016*np.tanh((np.abs(y[tips])-.384)/.016))
    return y


def alerts(emit):
    # Search, two-step lock, beam charge, release. The four contours remain
    # different on a small speaker and line up with the visual tells.
    s = Voice(.286,247)
    s.sweep(.002,296,724,53,.118,.012,.056,.044)
    s.modes(.012,[327,490,654],.133,.012,.047,-.28,.032)
    s.modes(.065,[645,983],.058,.012,.052,-.044,.018)
    emit('warn',s,-8,-21,2910)

    s = Voice(.263,243)
    for at,f in [(0,475),(.112,634)]:
        s.modes(at,[f,1.502*f,2.02*f],.194,.004,.028,-.102,.012)
        s.sweep(at,1197,714,113,.123,.004,.018,.014)
    emit('pin',s,-6.5,-19,3080)

    s = Voice(.497,144)
    s.sweep(.001,279,1540,128,.154,.047,.135,.194)
    s.modes(.01,[166,251,499],.129,.057,.111,-.33,.104)
    s.sweep(.044,451,1721,51,.115,.106,.155,.25)
    s.arc(.019,.321,.034)
    emit('laser',s,-6.7,-18.7,3380)

    s = Voice(.220,145)
    s.air(.001,(127,1160),.157,.004,.029)
    s.sweep(0,2080,298,221,.184,.003,.034,.036)
    s.modes(.005,[147,294,495],.165,.003,.039,.69,.015)
    emit('launch',s,-7.0,-20.1,3400)


# The arrival, warning and contact share materials. The warning spreads out
# or rises, the strike starts immediately and the arrival has room to decay.
def signature(s, key, role):
    long = role=='arrival'
    cast = role=='cast'
    scale = 1.72 if long else (.53 if cast else 1)
    rise = .008 if cast else (.058 if long else .032)
    d = .079 if cast else (.186 if long else .121)
    root = {'K':92.50,'J':138.59,'D':69.30,'A':61.74,
            'R':82.41,'Y':138.59,'O':138.59}[key]
    if long or cast:
        s.modes(0,[root,root*1.502,root*3.01],.24,.006,d*1.16,.21,.051)
        s.air(.002,(68,460),.193,.006,d*.92)
    if key=='K':
        # Two near passes of the solar sails. Broadband streaks over F sharp.
        for j in range(2):
            t = j*.139*scale
            start, end = (2190,285) if cast else (368,1870)
            s.sweep(t,start,end,415,.144,rise,d,.085*scale)
            s.arc(t,.222*scale,.087,1460)
            s.air(t,(442,3040),.107,rise*1.48,d*.75)
            s.air(t,(128,692),.188,rise*1.21,d*.77)
            s.modes(t+.012,[185,277.18,554.36],.144,rise,d,.19 if cast else -.17,.076)
        s.sweep(.114*scale,2380,613,171,.076,.039,d,.144)
    elif key=='J':
        # Pressure changes followed by small, irregular liquid cavities.
        s.sweep(0,604 if cast else 218,169 if cast else 566,153,.169,rise,d*1.24,.111)
        s.air(.011,(114,916),.152,rise,d*1.21,11.8)
        s.air(.046,(659,2446),.087,rise,d*1.26,15)
        for j, (off,f) in enumerate([(0,382),(.086,587),(.196,842),(.247,988)]):
            t = .016+off*scale
            p = (318000/f if cast else f)
            s.sweep(t,p*.92,p*1.43,138,.094,.009,.032,.036)
            s.modes(t,[p,p*1.49],.089,.008,.028,-.27,.031)
            s.scatter(t,4,.051,.063,792,2830)
    elif key=='D':
        # Dragging spine plates leading to a low turbulent breath.
        s.air(0,(68,424),.26,rise,d*1.38,31)
        s.sweep(0,878 if cast else 180,182 if cast else 1050,167,.184,rise,d*1.22,.125)
        s.air(.023,(298,1896),.153,rise,d*1.17,41)
        s.modes(.01,[69.3,103.83,139.4,203.9],.164,rise,d*1.42,.12 if cast else -.15,.133)
        for j in range(5):
            t = (.022+j*.065-j*j*.003)*scale
            s.plate(t,116+19*j,.127,.032)
            s.scatter(t,4,.031,.104,660,3440)
    elif key=='A':
        # The two jaws load separately. A muted double clamp vents steam.
        for j in range(2):
            t = j*.173*scale
            s.plate(t,151 if not j else 91,.243,.048)
            s.arc(t+.009,.159,.119,937)
            s.plate(t+.014,226 if j else 174,.132,.047)
            s.air(t,(135,1366),.186,.007,.049)
            s.scatter(t,5,.034,.131)
        s.sweep(.026,218 if not cast else 1130,1273 if not cast else 275,167,.134,.048,d,.145)
        s.air(.182*scale,(750,3810),.11,.012,d*.93,25)
        s.air(.188*scale,(73,602),.205,.019,d)
    elif key=='R':
        if long:
            for j,note in enumerate(['e3','b3','e4','g4']):
                pluck(s,note,.145*j,.63-.064*j,touch=.166+.018*j)
        elif cast:
            # The phase field has a separate release over the musical pickup.
            pluck(s,'b3',0,.45,damped=True)
            pluck(s,'e3',.042,.57,damped=True)
        else:
            # Felt-damped harmonics rise toward the open string. Leave a
            # clear pause before the first damaging note.
            for i,note in enumerate(['e4','b3','g3']):
                tail = Voice(.313,177+i)
                pluck(tail,note,.004,.42,touch=.186)
                end = round((.317+.092*i)*SR)
                window = np.sin(np.linspace(0,np.pi,len(tail.y)))**.75
                s.y[end-len(tail.y):end] += window*tail.y[::-1]
            s.air(.001,(225,1527),.053,.057,.154)
            s.modes(.007,[164.81,329.63],.093,.068,.153)
        s.space(.635 if long else .355,.306)
        return
    elif key=='Y':
        # Two opposed bands and a delayed, softer reflection.
        for j in range(2):
            t = j*.151*scale
            hi, lo = (2012,374) if (j==0)==cast else (391,2084)
            s.sweep(t,hi,lo,302,.097,rise,d*.85,.081*scale)
            s.sweep(t+.024,lo,hi,378,.083,rise,d,.111*scale)
            s.arc(t+.031,.236*scale,.119,1770)
            s.air(t,(360,2760),.112,rise,d,24)
            s.modes(t,[277.18,415.3,554.36],.142,rise,d*1.19,(-1)**j*.039,.093)
        s.scatter(.14*scale,11,.192*scale,.091,925,3940)
    else:
        # Escapement and winding spring. Keep the pitch of the twelve tolls.
        for j, off in enumerate([0,.089,.216,.322]):
            t = off*scale
            s.plate(t,206 if j%2 else 301,.126,.027)
            s.air(t,(566,2710),.158,.002,.017)
        s.modes(0,[207.65,277.18,415.3,555.3],.176,rise,d*1.34)
        s.sweep(0,889 if cast else 283,241 if cast else 961,153,.104,rise,d,.139)
        s.air(.012,(174,1010),.128,rise,d*1.2,23)
    if long:
        s.modes(.158,[root,root*2,root*3],.161,.13,.277)
        s.air(.194,(181,1443),.076,.136,.251)
    s.arc(.009 if cast else .035,d*2.7,.051 if key in "RO" else .073)
    if not cast:
        # Draw the warning inwards, leaving a gap before the release.
        swell = Voice(.31, 408+ord(key))
        swell.air(0,(285,1930),.079,.045,.092)
        swell.arc(.012,.175,.046)
        end = round((.60 if long else .386)*SR)
        s.y[end-len(swell.y):end] += swell.y[::-1]
    s.space(.86 if long else (.342 if cast else .476),.54 if long else .43)


def bosses(emit):
    for i, key in enumerate("KJDARYO"):
        for role, duration, seed in [('arrival',1.42,354),('invoke',.718,580),('cast',.48,775)]:
            s = Voice(duration,seed+i)
            signature(s,key,role)
            name = role+'_'+key
            if key=='O' and role!='arrival':
                # The alternate arrangement keeps its own mechanical accent.
                emit(name,s,-5.1,-17,3550)
                s.plate(.014,225,.198,.034)
                s.modes(.042,[138.59,277.18,415.3],.158,.017,.118)
                name = 'clock_'+name
            emit(name,s,-4.2 if role=='arrival' else -4.8,-15.6,4020)
    for i, name in enumerate(['tick','clock_tick']):
        s = Voice([.193,.181][i], 253+i)
        f = [392,329.63][i]
        s.plate(0,173,.177,.022)
        s.air(0,(481,2384),.097,.003,.024)
        s.modes(0,[f,f*1.502,f*2.009,f*2.67],.217,.004,.047)
        s.space(.124,.26)
        emit(name,s,-5.1,-16.9,2920)
    # The dial reverses just before the first chime. Use a mechanical
    # flyback so the twelve individually pitched tolls keep a clear count.
    s = Voice(.42,255)
    s.air(0,(113,684),.215,.019,.089,25)
    s.sweep(.005,918,207,173,.139,.008,.073,.085)
    for i, at in enumerate([.003,.058,.134,.23]):
        s.plate(at,151+i*19,.124/(1+.33*i),.021)
    s.space(.207,.304)
    emit('clock',s,-6.8,-19.1,2710)


def attacks(emit):
    # One soft wake combines the two wing passes during a mirror swap.
    s = Voice(.352,3101)
    for at, f0, f1 in [(0,1507,418),(.056,413,1160)]:
        s.sweep(at,f0,f1,371,.116,.017,.052,.046)
        s.air(at,(265,1503),.155,.016,.049,21)
    s.arc(.012,.164,.062,1130)
    s.modes(.023,[207.65,277.18,415.3],.096,.021,.073,.025)
    s.space(.258,.384)
    emit('mirror_wake',s,-6.9,-19.3,3240)

    # Two small secondary jets follow the lantern's initial pressure wave.
    s = Voice(.339,3102)
    s.air(.003,(108,672),.192,.008,.049)
    s.sweep(0,917,214,227,.103,.011,.076,.068)
    s.air(.039,(413,1980),.074,.024,.064,22)
    for i,f in enumerate([399,582,795]):
        s.modes(.034+i*.044,[f,f*1.48],.116/(1+i*.2),.008,.021,-.195,.021)
    s.space(.172,.294)
    emit('lantern_jet',s,-6.6,-19.3,2970)

    s = Voice(.291,3103)
    s.air(.0,(303,2018),.143,.041,.067,19)
    s.sweep(.004,321,1208,254,.088,.043,.081,.119)
    for i,at in enumerate([.009,.112]):
        s.plate(at,193+i*20,.129,.026)
        s.air(at,(307,1562),.068,.004,.022)
    s.space(.134,.19)
    emit('forge_lock',s,-6.5,-19.6,2670)
    s = Voice(.486,3104)
    s.plate(.001,94,.276,.073)
    s.modes(.004,[71,111,186,316],.246,.0038,.083,.27,.024)
    s.air(.003,(71,593),.245,.007,.063)
    s.air(.007,(245,1587),.169,.006,.061,37)
    s.scatter(.016,6,.096,.105,425,2313)
    s.air(.062,(537,2352),.079,.029,.078)
    s.space(.331,.318)
    emit('forge_hit',s,-5.1,-17.3,3230)


def feedback(emit):
    # Short positive cues keep a quiet interval. Their attack is softer than
    # the double-pulse lock and free of high, sustained sinusoidal beeps.
    for i,(name, notes, length, spacing) in enumerate([
        ('gain',[220,329.63],.191,.039), ('ping',[277.18,415.3],.239,.051),
        ('bloom',[110,164.81,220],.532,.079), ('slipgate',[277.18,207.65,138.59],.45,.063),
        ('ready',[164.81,329.63],.359,.079), ('reset',[246.94,369.99],.198,.044),
        ('precision',[246.94,329.63,493.88],.409,.073),
        ('reprise',[246.94,369.99,246.94],.396,.072),
        ('laurel',[164.81,246.94,329.63],.421,.078),
    ]):
        s = Voice(length,412+i)
        for j,f in enumerate(notes):
            t = j*spacing
            s.modes(t,[f,f*1.501,f*2.002],.154,.019,length*.23,-.009)
            s.sweep(t,f*2.03,f*2.54,147,.05,.022,length*.19,.077)
            s.air(t,(535,2132),.055,.015,length*.155)
        s.space(length*.89,.55)
        emit(name,s,-5.7 if i<4 else -10,-17.2 if i<4 else -22.5,3090)

    for i,(name,length) in enumerate([('pulse',.564),('cool',.486),('hot',.213),
                                     ('vent',.283),('heat',.114),('purge',.563)]):
        s = Voice(length,555+i)
        up = name in ('pulse','heat','hot')
        s.air(0,(146,1277),.187,.013,length*.22,18)
        s.sweep(.005,368 if up else 1160,1260 if up else 319,303,.123,.018,length*.26,length*.27)
        s.air(.016,(740,3070),.093,.019,length*.23)
        s.arc(.009,length*.68,.062,1160)
        if name=='pulse':
            s.modes(0,[110,164.8,329.63],.204,.023,.123,-.06,.056)
            s.modes(.104,[220,329.63,440],.142,.043,.112,-.014)
            s.plate(.113,185,.081)
        elif name=='cool':
            s.air(.026,(258,1560),.156,.039,.087)
            s.modes(.052,[164.8,247,328],.103,.027,.091,.015)
        elif name=='purge':
            s.plate(.003,131,.217)
            s.air(.118,(80,991),.259,.009,.114,22)
            s.scatter(.125,8,.132,.094)
        elif name=='hot':
            s.plate(.005,122,.211,.044)
            s.plate(.073,122,.193,.042)
        elif name=='heat':
            s.modes(.001,[195,294,414],.165,.004,.021)
        s.space(length*.48,.175)
        emit(name,s,-9.6,-22.6,3290)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,help='output folder (default build/sfx, or assets/audio/sfx with takes)')
    parser.add_argument('--takes',type=Path,help='local MP3 takes, e.g. kite1.mp3')
    parser.add_argument('--report',type=Path,help='write take-to-event mapping as JSON')
    parser.add_argument('--alert-source',type=Path,help='remaster warnings from existing 44.1 kHz mono Ogg cues')
    parser.add_argument('names',nargs='*')
    args = parser.parse_args()
    selected = set(args.names)
    if args.output is None:
        args.output = DEST if args.takes and not args.alert_source else Path(__file__).resolve().parents[1] / 'build/sfx'
    if args.alert_source:
        warnings = {'warn','launch','pin_reply'}
        selected = selected or warnings
        if not selected <= warnings or args.alert_source.resolve()==args.output.resolve():
            parser.error('--alert-source expects a separate output folder and only warn, launch or pin_reply')
    args.output.mkdir(exist_ok=True,parents=True)
    written = set()
    palette = Palette(args.takes,SR)

    def save(name,data):
        assert name not in written, name
        path = args.output/(name+'.ogg')
        sf.write(path,data,SR,format='OGG',subtype='VORBIS')
        check, sr = sf.read(path)
        assert sr==SR and check.shape==data.shape
        assert abs(check).max()<.82 and .025<np.mean(check**2)**.5<.22, name
        written.add(name)

    def emit(name,voice,peak,rms,top):
        answer = name=='pin' and (not selected or 'pin_reply' in selected)
        if selected and name not in selected and not answer:
            return
        if args.alert_source:
            data, rate = sf.read(args.alert_source/(name+'.ogg'))
            if rate!=SR or data.shape!=voice.t.shape or not np.isfinite(data).all():
                parser.error('expected the original mono 44.1 kHz master for '+name)
            palette.used[name+'.ogg'] = {name}
        else:
            # The two clock arrangements share the same dry master.
            if name in ('invoke_O','cast_O'):
                voice = copy.deepcopy(voice)
            palette.finish(name,voice)
            if name in ('break','sever','mirror_wake'):
                top = 5670
            data = voice.render(peak,rms,top)
        if name in ('warn','launch'):
            data = warning_contour(name,data,args.takes)
            if name=='launch' and args.takes and (args.takes/'pull2.mp3').is_file():
                palette.used.setdefault('pull2',set()).add(name)
        if answer:
            save('pin_reply',lock_reply(data))
            for uses in palette.used.values():
                if 'pin' in uses:
                    uses.add('pin_reply')
        if not selected or name in selected:
            save(name,data)

    if args.alert_source:
        alerts(emit)
    else:
        for bank in (weapons,contacts,impacts,alerts,bosses,feedback,lyre,attacks):
            bank(emit)
        palette.passages(Voice,emit)
        palette.cockpit(Voice,emit)
    if args.report:
        report = {k: sorted(v & written) for k,v in palette.used.items() if v & written}
        args.report.write_text(json.dumps(report,indent=2,sort_keys=True),encoding='utf8')
    if selected-written:
        parser.error('Unknown sound names: '+', '.join(sorted(selected-written)))
    print(len(written),'effects verified')


if __name__=='__main__':
    main()
