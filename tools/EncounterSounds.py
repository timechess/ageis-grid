"""Additional orchestration for ForgeCombat. Timings are in seconds.

The synth layers are always available. With --takes, blend local, isolated
ElevenLabs takes into them offline. Never generate, decode MP3, filter or
wait for the network in the game. All attack times are relative to gameplay.
"""
from functools import lru_cache
from math import gcd

import numpy as np
import soundfile as sf
from scipy import signal


# Important partials in the Orbit / Keys pickups and the following loop.
# The bass is deliberately short. Give the downbeat back to Drive.
ROOT = dict(K=92.50, J=69.30, D=69.30, O=92.50, A=61.74, R=82.41, Y=92.50)
TIMBRE = dict(K='kite', J='lantern', D='wyrm', O='clock', A='press', R='lyre', Y='mirror')


class Palette:
    def __init__(self, takes, rate):
        self.takes = takes
        self.rate = rate
        self.used = {}

    @lru_cache(maxsize=48)
    def read(self, name):
        wave, rate = sf.read(self.takes/(name+'.mp3'), always_2d=True)
        return wave.mean(axis=1), rate

    def layer(self, s, name, level, at=0, crop=0, length=None, speed=1.,
              band=(83, 5900), reverse=False, release=.056):
        """Separate air, metal and body. Match the loudest ten milliseconds,
        not the duration of a tail. Fade the cut edges before summing."""
        if not self.takes:
            return
        raw, rate = self.read(name)
        out = s.y[round(at*self.rate):]
        if length is not None:
            out = out[:round(length*self.rate)]
        wave = raw[round(rate*crop):]
        if reverse:
            if length is not None:
                wave = wave[:round(length*rate*speed)]
            wave = wave[::-1]
        target = round(rate*speed)
        div = gcd(target, self.rate)
        # Avoid enormous rational filters for fine musical ratios.
        if max(target, self.rate)//div > 1200:
            wave = signal.resample(wave, round(len(wave)*self.rate/target))
        elif target != self.rate:
            wave = signal.resample_poly(wave, self.rate//div, target//div)
        cut = signal.butter(3, band, 'bandpass', fs=self.rate, output='sos')
        # Finish the pass before cropping to avoid a discontinuity on attack.
        wave = signal.sosfilt(cut, wave)[:len(out)]
        n = min(round(self.rate*.01), len(wave))
        peak = (np.convolve(wave*wave, np.ones(n)/n, mode='valid').max())**.5
        if peak < 1e-6:
            raise ValueError('Empty layer '+name)
        for side, time in [(wave,.0015),(wave[::-1],release)]:
            size = min(len(wave)//2, round(self.rate*time))
            side[:size] *= np.sin(np.linspace(0, np.pi/2, size))**2
        out[:len(wave)] += wave*(level/peak)
        self.used.setdefault(name, set()).add(self.event)

    def finish(self, name, s):
        """Give existing cues the same material vocabulary as the new ones."""
        self.event = name
        take = self.layer
        if name.startswith(('hit','weak')):
            i = int(name[-1]) if name[-1].isdigit() else 0
            speed = (.978,1.022,.956,1.014)[i]
            # The steel edge arrives slightly after the initial impact so it
            # stays distinct when the projectile and the shot share a frame.
            take(s,'slam0',.161,length=.040,speed=1.39*speed,band=(276,1620),release=.029)
            take(s,'shell0',.183,at=.008,length=.026,speed=.623*speed,band=(387,2550),release=.021)
            take(s,'bolt3',.135,at=.002,crop=.031,length=.019,speed=.80*speed,
                 band=(660,2860),release=.014)
            if name.startswith('weak'):
                take(s,'core2',.118,at=.005,length=.029,speed=1.18*speed,
                     band=(615,3180),release=.021)
                take(s,'breach0',.143,at=.017,length=.044 if i else .085,
                     speed=.909*speed,band=(842,3120),release=.037 if i else .072)
        elif name[-1] in '0123' and name[:-1] in ('gun','pulse'):
            i = int(name[-1])
            rapid = name.startswith('pulse')
            crop = (.0,.002,.032,.001)[i]
            speed = (1.02,1.07,.93,.98)[i]
            if rapid:
                s.y *= .82
                take(s,'gun'+str(i),.238,length=.088,crop=crop,speed=speed*1.19,
                     band=(108,2980),release=.088*.64)
                f = 1.12*[106,112,110,105][i]
                s.modes(.001,[f,2.02*f],.178,.002,.017,.92,.006)
                s.air(.001,(665,2900),.086,.001,.007)
            else:
                # The basic cannon has time for a low recoil note. Give it
                # the heavier valve and reserve the bright snap for pulse.
                s.y *= .62
                take(s,'gun'+str(i),.39,length=.119,crop=crop,speed=speed,
                     band=(74,3190),release=.119*.48)
                f = [95,93,98,100][i]
                s.modes(.001,[f,2.03*f],.288,.002,.032,1.41,.009)
                s.air(.001,(204,791),.152,.002,.014)
                s.air(.001,(920,3165),.122,.001,.011)
                s.sweep(.003,f*13.5,f*3.05,67,.145,.003,.027,.012)
                s.modes(.01,[f*4.18,f*5.33],.063,.003,.031,1.16,.015)
            # One of the original takes has a much brighter upper transient.
            # Soften just that edge, leaving the recoil and timing intact.
            if i==3:
                body = signal.butter(2,1680,fs=self.rate,output='sos')
                s.y = .36*s.y+.64*signal.sosfiltfilt(body,s.y)
            release = .088*.37 if rapid else .119*.48
            s.y *= np.exp(-np.maximum(s.t-release,0)/(.015 if rapid else .029))
            end = .086 if rapid else .118
            s.t, s.y = s.t[:round(end*self.rate)], s.y[:round(end*self.rate)]
        elif name=='blocked':
            take(s,'shell1',.195,length=.063,speed=1.18,band=(196,1790),release=.041)
        elif name in ('shield','armor','break','graze'):
            material, level, speed, lo = {
                'shield':('power3',.228,1.32,296), 'armor':('press1',.248,.64,161),
                'break':('mirror1',.245,.8,508), 'graze':('kite3',.119,1.18,465)
            }[name]
            take(s,material,level,speed=speed,band=(lo,5570))
            if name=='shield':
                take(s,'sonar1',.158,at=.016,length=.142,speed=1.52,band=(356,2010),release=.103)
                s.modes(.032,[414,624,843],.134,.003,.051,.63,.013)
            elif name=='break':
                s.sweep(.04,1654,188,83,.169,.004,.109,.05)
            elif name=='armor':
                s.modes(.004,[73,146,224],.18,.002,.069,.42,.021)
        elif name in ('crack','sever','stagger','storm','collapse','nova','burst'):
            piece, level, speed = {
                'crack':('hit3',.178,.81), 'sever':('mirror3',.205,.91),
                'stagger':('press3',.254,.73), 'storm':('wyrm0',.114,1.09),
                'collapse':('wyrm3',.262,.79), 'nova':('kite1',.201,.93),
                'burst':('gun2',.217,.73)
            }[name]
            take(s,piece,level,speed=speed,band=(89,4630))
            if name=='collapse':
                take(s,'press1',.139,at=.12,speed=.59)
                take(s,'mirror1',.161,at=.36,speed=.66)
                s.modes(.086,[52,74,103],.259,.013,.235,.92,.053)
        elif name=='warn':
            take(s,'scanner1',.111,length=.123,speed=1.31,band=(385,2320),release=.094)
            take(s,'bolt2',.094,crop=.036,length=.042,speed=.68,band=(572,3100),release=.025)
        elif name=='pin':
            for at,speed in ((0,.806),(.112,1.076)):
                take(s,'lock3',.117,at=at,length=.083,speed=speed,band=(351,2640),release=.065)
                take(s,'valve2',.101,at=at,crop=.006,length=.049,speed=.49*speed,
                     band=(966,3140),release=.029)
                s.modes(at,[1175*speed,1759*speed],.088,.002,.021,-.04,.005)
        elif name=='laser':
            take(s,'drive0',.165,length=.408,speed=1.55,reverse=True,band=(103,2460),release=.107)
            take(s,'arcing2',.061,at=.019,length=.386,speed=.56,band=(974,2730),release=.152)
            s.modes(.061,[966,1449],.095,.089,.151,-.64,.192)
        elif name=='launch':
            take(s,'power1',.165,length=.178,speed=1.42,band=(211,3275),release=.112)
            take(s,'turret3',.144,crop=.155,length=.119,speed=.933,band=(342,2788),release=.076)
        elif name.startswith(('arrival_', 'invoke_', 'cast_', 'clock_invoke_', 'clock_cast_')):
            key = name[-1]
            role = 'arrival' if name.startswith('arrival') else 'invoke' if 'invoke' in name else 'cast'
            slot = ['arrival','invoke','cast'].index(role)
            variant = dict(K='102',J='103',D='312',O='201',A='321',R='230',Y='301')[key][slot]
            rate = (.92,1.13,1.06)[slot]
            if key=='R': rate = (.95,1.07,.965)[slot]
            take(s,TIMBRE[key]+variant,(.235,.148,.225)[slot],
                 at=(.06,.012,.0)[slot],speed=rate,band=(95,4830))
            f = ROOT[key]
            if role=='arrival':
                s.modes(.03,[f,2*f,3*f],.099,.035,.22,.25,.064)
            elif role=='invoke':
                s.sweep(.012,277,894,64,.056,.104,.081,.093)
            else:
                s.modes(.002,[f,2*f],.176,.002,.062,.87,.013)
        elif name.startswith(('pluck_', 'damp_')):
            # A pitched pluck from the 258 Hz take shadows the modal string.
            note = name.split('_')[1]
            freq = dict(e3=164.81,g3=196,b3=246.94,e4=329.63,g4=392,b4=493.88,
                        **{'in':246.94,'out':329.63})[note]
            short = name.startswith('damp')
            take(s,'string2',.107 if short else .146, speed=freq/161,
                 length=.072 if short else .217,band=(96,2470))
            s.air(.001,(1380,4280),.036,.001,.011)
        elif name in ('forge_hit','forge_lock','mirror_wake','lantern_jet',
                       'lyre_snap','lyre_touch','clock','tick','clock_tick'):
            shape, level, speed, start = {
                'forge_hit':('press1',.29,.79,.011),'forge_lock':('valve2',.202,.705,.005),
                'mirror_wake':('fold3',.142,.536,.181),'lantern_jet':('jet1',.289,1.37,.173),
                'lyre_snap':('string3',.235,1.08,0),'lyre_touch':('harmonic1',.112,.788,0),
                'clock':('clock0',.166,1.17,0),'tick':('press2',.067,1.23,.103),
                'clock_tick':('bell1',.125,.841,0)
            }[name]
            take(s,shape,level,crop=start,speed=speed,band=(107,4930))
            if name=='mirror_wake':
                take(s,'breach3',.101,at=.019,speed=.648,length=.211,release=.15)
            elif name=='forge_hit':
                take(s,'slam1',.22,crop=.006,speed=.63,length=.188,band=(163,3150))
            elif name=='lantern_jet':
                take(s,'jet0',.118,at=.011,speed=1.23,length=.191,crop=.093,band=(339,2440))
        elif name in ('pulse','cool','hot','vent','heat','purge','slipgate','bloom'):
            voice, speed = {'pulse':('kite1',1.34),'cool':('lantern0',1.81),
                'hot':('press0',1.24),'vent':('wyrm1',1.52),'heat':('gun1',1.43),
                'purge':('press2',.94),'slipgate':('kite0',.84),'bloom':('lantern3',1.1)}[name]
            take(s,voice,.127,speed=speed,band=(168,3920))
            if name=='hot':
                for at in (.002,.079):
                    take(s,'scanner3',.167,at=at,crop=.115,length=.066,speed=1.7,
                         band=(508,2103),release=.035)
            elif name=='cool':
                take(s,'sonar1',.126,at=.041,length=.214,speed=.763,band=(275,1910),release=.15)
        elif name=='gain':
            # Match the pickup's two upper partials to its low A and E.
            for at,ratio in ((.003,.368),(.042,.552)):
                take(s,'prism2',.093,at=at,length=.102,speed=ratio,band=(510,2350),release=.084)
        elif name in ('ping','ready','reset','precision','reprise','laurel'):
            # Short, warm contact beneath the existing confirmation intervals.
            s.plate(0,309 if name in ('gain','ping') else 197,.057,.012)
            s.modes(.008,[123.47,246.94],.055,.003,.052)
        return s

    def passages(self, Voice, emit):
        """Short, non-looping gestures. Late pulses and the final hit are
        separate game events, so they can follow a pause or an interruption."""
        take = self.layer
        for index, key in enumerate(ROOT):
            f = ROOT[key]
            self.event = 'rise_'+key
            s = Voice((.48,.98,.88,1.0,.94,.91,.85)[index],7300+index)
            s.sweep(.01,179,697,127,.124,.081,.132,.176)
            s.modes(0,[2*f,3*f,4*f],.108,.014,.139,-.27,.073)
            if key=='K':
                take(s,'kite0',.193,speed=.80)
                take(s,'sonic3',.164,reverse=True,length=.392,speed=1.54,band=(374,2880))
                s.air(.002,(182,1680),.108,.014,.057)
                s.sweep(.003,326,1721,122,.194,.029,.093,.16)
            elif key=='J':
                take(s,'lantern0',.245,speed=1.38)
                take(s,'jet1',.229,crop=.075,speed=.814,band=(185,3180))
                s.modes(.02,[f,f*2],.238,.072,.24,-.37,.144)
                for j in range(6):
                    s.sweep(.14+.104*j,292+j*67,901+j*149,56,.073,.023,.037,.032)
            elif key=='D':
                take(s,'wyrm0',.211,speed=.92,band=(80,3810))
                take(s,'dragon1',.272,crop=.15,length=.728,reverse=True,speed=1.26,band=(148,3150))
                s.air(.083,(49,476),.29,.182,.167,28)
                s.sweep(.071,208,449,56,.159,.096,.234,.227)
            elif key=='O':
                take(s,'clock0',.211,speed=.816)
                take(s,'watch0',.119,crop=.057,length=.762,speed=.701,band=(523,3740))
                for i in range(5):
                    s.plate(.025+i*.074,310-i*29,.142-i*.016,.044)
                s.modes(.028,[f,2*f,3*f,6*f],.148,.019,.221,.035)
            elif key=='A':
                take(s,'valve2',.154,crop=.004,length=.313,speed=.53,band=(330,3490))
                take(s,'press0',.197,at=.205,speed=.58)
                s.air(.096,(87,725),.162,.016,.168,32)
                s.sweep(.062,131,682,92,.159,.073,.179,.135)
            elif key=='R':
                take(s,'harmonic1',.129,speed=1.05)
                take(s,'harmonic0',.121,at=.242,speed=.748,band=(413,3260))
                for j,note in enumerate([246.94,329.63,392,493.88,659.26]):
                    s.modes(.078*j,[note,2*note,3*note],.15,.007,.16,.013)
                    s.air(.078*j,(719,2970),.046,.006,.016)
            else:
                take(s,'mirror3',.21,speed=1.07)
                take(s,'fold3',.114,crop=.113,length=.48,reverse=True,speed=.641,band=(603,3920))
                take(s,'breach3',.145,at=.139,speed=.648,length=.431,release=.245)
                for j in range(3):
                    s.modes(.074*j,[3*f,7.51*f,11.013*f],.085,.004,.137,.29,.032+j*.023)
            s.space(.36,.24)
            emit(self.event,s,-5.6,-18.1,5160)

            self.event = 'climax_'+key
            s = Voice((.75,1.26,1.31,1.62,1.1,1.56,1.24)[index],7600+index)
            # Small, immediate pressure impulse. Avoid another long sub note
            # over the kick drum. The seven tails then resolve independently.
            s.modes(.001,[f,2*f,3*f],.292,.004,.088,.88,.016)
            s.air(.002,(79,582),.205,.004,.031)
            if key=='K':
                take(s,'kite1',.199,crop=.159,speed=.886,band=(75,1960))
                take(s,'sonic1',.211,at=.053,speed=.926,band=(149,3120))
                take(s,'wyrm1',.212,at=.036,crop=.198,speed=1.15,band=(127,1763))
                s.sweep(.003,1617,125,266,.157,.025,.117,.062)
                s.air(.061,(90,964),.336,.045,.139)
                s.sweep(.082,910,79,69,.143,.023,.167,.093)
                s.modes(.07,[56,92.5,185],.327,.008,.148,.76,.033)
                s.air(.091,(93,631),.382,.002,.041)
                s.scatter(.112,9,.192,.126)
            elif key=='J':
                take(s,'lantern2',.422,speed=.91,band=(55,4200))
                take(s,'jet1',.262,at=.139,speed=.818,band=(132,3800))
                s.sweep(.039,988,71,78,.234,.018,.234,.097)
                s.air(.023,(146,1310),.197,.134,.192,12)
                s.modes(.07,[f,3*f,6*f],.205,.058,.213,-.35,.129)
            elif key=='D':
                take(s,'wyrm3',.317,crop=.176,speed=.79,band=(94,5020))
                take(s,'dragon0',.356,crop=.042,speed=.934,band=(100,3900))
                s.air(.014,(67,408),.263,.012,.243,29)
                s.sweep(.003,737,117,96,.33,.048,.217,.135)
                s.scatter(.06,27,.665,.13,928,4792)
            elif key=='O':
                take(s,'clock2',.406,crop=.006,speed=.95,band=(62,3948))
                # Put the 880 Hz bell partial on the 740 Hz overtone of F#2.
                take(s,'bell1',.256,at=.009,speed=8*f/880,band=(244,3710))
                s.plate(.005,142,.226,.086)
                s.modes(.021,[f,3*f,4.003*f,6.015*f,9*f],.23,.013,.406)
                s.modes(.019,[2*f,3.015*f,6.01*f],.09,.018,.372)
            elif key=='A':
                take(s,'press1',.39,crop=.014,speed=.64)
                take(s,'slam1',.272,at=.027,speed=.537,band=(97,3470))
                s.plate(.01,123.47,.293,.126)
                s.air(.031,(55,801),.365,.012,.124,19)
                s.sweep(.006,612,91,53,.254,.017,.17,.091)
                s.scatter(.105,17,.465,.095)
            elif key=='R':
                take(s,'lyre2',.187,speed=1.277)
                take(s,'harmonic0',.152,at=.041,speed=659.26/695)
                for j,note in enumerate([164.81,246.94,329.63,392,493.88,659.26]):
                    s.modes(j*.012,[note,2.001*note,3.002*note,5.01*note],
                            .179-j*.013,.003,.33,.017)
                    s.air(j*.012,(710,3100),.057,.002,.013)
                s.sweep(.024,1904,439,196,.089,.013,.17,.096)
            else:
                take(s,'mirror1',.349,crop=.003,speed=.87,band=(250,7900))
                take(s,'breach0',.14,at=.047,speed=.724,band=(743,3600))
                take(s,'fold3',.131,at=.074,crop=.153,speed=.5,band=(565,4170))
                s.scatter(.066,26,.497,.083,750,6330)
                for j in range(6):
                    h = [2*f,4*f,6*f,9*f,12*f,16*f][j]
                    s.modes(.042*j,[h,h*2.71],.108-j*.008,.004,.187,.22-j*.066,.031)
            s.space(.74,.33 if key in 'JORY' else .228)
            emit(self.event,s,-3.75,-15.6 if key!='R' else -16.8,6840 if key=='Y' else 5530)

        # Crosswind, then a steep diving pass. Both crests fall between 80
        # and 115 ms, around the centre of the 13- and 12-tick traversals.
        for dive in (False, True):
            self.event = 'flyby_dive' if dive else 'flyby_bank'
            s = Voice(.539 if dive else .494, 7922+int(dive))
            if dive:
                take(s,'kite2',.218,at=.062,speed=.87)
                take(s,'sonic3',.182,crop=.072,length=.348,speed=1.43,band=(165,2760))
                s.sweep(.003,2316,133,169,.147,.021,.094,.066)
                s.modes(.044,[93,186,372],.168,.034,.087,3.01,.051)
            else:
                take(s,'kite0',.156,at=.048,speed=.79)
                take(s,'sonic1',.18,at=.038,speed=1.26,band=(153,2250))
                s.sweep(0,214,1520,127,.154,.046,.053,.071)
                s.sweep(.071,1241,138,97,.197,.019,.063,.044)
            s.air(.015,(284,1870),.169,.068,.067)
            s.air(.069,(80,494),.284,.021,.074)
            s.air(.116,(315,2452),.091,.037,.064,24)
            s.space(.251,.22)
            emit(self.event,s,-5.0,-17.6,4550)

        for i, (name, shape, sec, start, speed, level, f) in enumerate([
                ('flyby','kite1',.586,.142,1.105,.315,111),('feather','kite3',.31,0,.92,.218,221),
                ('undertow','lantern1',.869,0,1.14,.286,104),('silk_pull','lantern3',.39,0,1.32,.132,207.65),
                ('dragon_draw','wyrm0',.74,.032,1.12,.277,139),('dragon_spit','wyrm2',.399,.098,1.185,.333,91),
                ('escapement','clock0',.29,0,1.22,.182,277.18),('rewind','clock3',.464,0,1.19,.194,185),
                ('valve','press2',.568,.106,.85,.104,124),('piston_drive','press3',.729,.038,.713,.266,91),
                ('shatter','mirror1',.66,.0,1.17,.31,370),('aftercut','kite2',.331,.0,.96,.27,146)]):
            self.event = name
            s = Voice(sec, 7800+i)
            take(s,shape,level,crop=start,speed=speed)
            s.modes(.001,[f,2*f,3.01*f],.12,.002,sec*.163,.53,.029)
            if name in ('flyby','feather','aftercut'):
                s.sweep(.002,1674,238,114,.137,.009,.075,.05)
                s.air(.018,(190,1410),.177,.045,.062)
                if name=='flyby':
                    s.air(.081,(82,442),.298,.015,.111)
                    s.sweep(.087,990,93,105,.135,.025,.105,.11)
                    s.air(.09,(240,2395),.132,.027,.104,13)
                    s.modes(.046,[88,176],.184,.029,.072,2.35,.069)
                elif name=='aftercut': s.arc(.003,.17,.11)
            elif name in ('undertow','silk_pull'):
                s.sweep(.016,237,1103,78,.167,.01,sec*.21,sec*.21)
                s.air(.012,(74,1157),.182,.054,sec*.28,16)
                if name=='silk_pull': s.modes(.002,[f*2,f*3,f*4],.136,.003,.082,.72,.015)
            elif name in ('dragon_draw','dragon_spit'):
                inhale = name=='dragon_draw'
                take(s,'dragon1' if inhale else 'dragon0',.24 if inhale else .21,
                     crop=.19 if inhale else .059,length=sec*.93,reverse=inhale,
                     speed=1.32 if inhale else 1.57,band=(176,3420),release=sec*.48)
                s.air(.004,(128,1150),.208,.083 if inhale else .008,sec*.20,23)
                s.sweep(.009,143 if inhale else 1201,1007 if inhale else 205,151,.198,.022,sec*.28,sec*.29)
                if not inhale: s.scatter(.02,9,.192,.094,1037,4720)
            elif name in ('escapement','rewind'):
                take(s,'watch0',.123,crop=.078,length=sec*.9,reverse=name=='rewind',
                     speed=.78 if name=='rewind' else .613,band=(529,3610))
                s.plate(0,319,.213,.03)
                if name=='rewind':
                    for j in range(5): s.plate(.019+j*.042,91+j*56,.098,.032)
                    s.sweep(.01,163,1613,86,.112,.023,.119,.159)
                else:
                    s.plate(.047,197,.126,.026)
                    s.modes(.005,[f,3*f],.085,.002,.053)
            elif name in ('valve','piston_drive'):
                s.air(.034,(115,835),.216,.018,sec*.27,24)
                if name=='piston_drive':
                    s.plate(.008,f,.219,.073)
                    take(s,'press0',.143,at=.101,speed=.831)
                    s.sweep(.05,213,1328,234,.163,.027,.141,.153)
                    s.modes(.062,[81,162,243],.177,.043,.15,-.41,.089)
                else:
                    s.air(.012,(720,4360),.217,.012,.119)
                    s.sweep(.008,1631,183,92,.151,.021,.124,.21)
                    s.modes(.084,[93,113,185],.099,.028,.112,.23,.063)
            else:
                s.scatter(.013,17,.338,.104,820,5520)
                s.modes(.014,[f,1.5*f,2.7*f],.116,.002,.096,.016)
            s.space(sec*.54,.22)
            emit(name,s,-5.0,-17.7,6310 if name=='shatter' else 4980)

    def cockpit(self, Voice, emit):
        # Start and end manoeuvres have an audible bearing even on a phone.
        for i,name in enumerate(('boost','reverse','sling','gate')):
            self.event = name
            span = [.421, .239, .254, .326][i]
            s = Voice(span, 5924+i)
            rise = name in ('boost','gate')
            s.air(0,(96,581),.191,.006,span*.17)
            s.modes(0,[76,142,223],.192,.002,span*.19,.78,.024)
            s.sweep(.007,168 if rise else 723,1226 if rise else 142,137,.223,.01,span*.25,span*.32)
            s.air(.013,(257,2240),.133,.017,span*.24,31)
            if name=='boost':
                self.layer(s,'wyrm1',.17,crop=.115,length=.298,speed=1.51,band=(120,3940))
            if name in ('gate','sling'):
                s.modes(.044,[246.94,369.99,493.88],.135,.009,.067,-.15,.037)
                self.layer(s,'kite3',.132,at=.033,speed=1.31)
            s.space(.175,.193)
            emit(name,s,-6.4,-18.5,4370)
        # Keep selection short, longer gestures spell direction by contour.
        for i,(name, notes, length, spacing) in enumerate([
                ('cursor',[523.25],.088,0), ('fit',[196,293.66],.242,.046),
                ('buy',[329.63,493.88,659.26],.315,.053),
                ('upgrade',[220,329.63,440,659.26],.597,.067),
                ('dock',[293.66,440,587.33],.68,.092),
                ('win',[246.94,329.63,493.88,659.26],.876,.079),
                ('loss',[246.94,185,164.81,82.41],.957,.12),
                ('freeze',[293.66,440,587.33,880],.48,.051),
                ('thaw',[783.99,587.33,392,196],.442,.042),
                ('phase',[164.81,246.94],.368,.058)]):
            self.event = name
            s = Voice(length,6651+i)
            if name in ('freeze','thaw'):
                self.layer(s,'mirror1',.09,speed=1.81 if name=='freeze' else .92,band=(1208,4480))
            if name in ('win','loss','dock'):
                s.air(.004,(115,1705),.071,.08,.093)
                s.modes(.007,[notes[0]*.5,notes[0]],.157,.009,.111,.45)
            if name=='phase':
                s.arc(.0,.142,.093)
                s.sweep(.004,1671,289,115,.127,.009,.049,.041)
            for j,hz in enumerate(notes):
                t = j*spacing
                s.modes(t,[hz,hz*1.502,2*hz],.145,.005,length*.18,.026)
                s.plate(t,hz*.58,.092,.015 if i<2 else .032)
            s.space(length*.57,.182 if i<3 else .281)
            emit(name,s,-6.4,-18.7,3990)
