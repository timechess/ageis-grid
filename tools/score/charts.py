"""Original score for Aegis Grid. GPL-3.0-only.

Each entry has a tempo, two eight-bar chord sequences, a form, percussion
intensities, and two four-bar lead phrases. The melody notation is
sixteenth index / pitch with octave / duration in sixteenths. No inputs,
sample libraries, network, or machine-local assets are used.
"""
from dataclasses import dataclass

@dataclass(frozen=True)
class Chart:
    name: str
    folder: str
    bpm: int
    harmony: tuple
    form: str
    dynamics: tuple
    lead: tuple

SCORES = [
    Chart("Parallax", "01_Title", 88, (
        "D:m9 Bb:M9 F:M7 C:add D:m9 Bb:M9 G:m9 A:s4",
        "G:m9 Bb:M7 D:m9 A:m7 Bb:M7 C:add A:s4 A:7"),
        "AABA", (0.18, 0.62, 0.77, 0.46), (
        "3D4/5 9A4/4 14E5/2 |0F5/7 10D5/3 14A4/2 |0C5/7 8A4/4 13G4/2 |0E4/10 13G4/2",
        "0A4/6 7D5/3 12F5/4 |0E5/4 6D5/8 |2C5/4 7A4/3 11G4/4 |0E4/5 6C#4/4 13E4/3")),
    Chart("Lantern Pier", "02_Dock", 78, (
        "A:M9 C#:m7 F#:m9 D:M9 B:m7 E:s4 A:M9 E:add",
        "D:M9 C#:m7 B:m9 E:7 F#:m7 C#:m7 D:M9 E:s4"),
        "ABAA", (0.4,0.54,0.70,0.33), (
        "2C#4/4 7E4/2 10B4/5 |2G#4/4 8E4/3 12C#4/3 |0A4/4 6G#4/2 9E4/5 |2F#4/8 12A4/3",
        "0F#4/4 6D4/3 11C#4/3 |1B3/4 6F#4/4 12E4/2 |0C#4/4 8E4/3 12B4/3 |0G#4/7 10F#4/3 14B3/2")),
    Chart("Free Return", "03_Vector", 116, (
        "F#:m9 A:add D:M9 B:m7 F#:m7 E:add D:M9 E:s4",
        "D:M9 F#:m7 E:add B:m7 D:M9 A:add B:m9 C#:7"),
        "AABBA", (0.68,0.89,0.74,0.42,1.0), (
        "0C#5/3 4A4/2 7C#5/2 10F#5/4 15E5/1 |0C#5/6 8B4/3 12A4/3 |1F#4/3 5A4/2 8E5/5 |0D5/3 5B4/4 10F#4/4",
        "0A4/4 6C#5/2 8F#5/5 |0E5/4 6B4/3 11G#4/3 |0F#4/5 7A4/3 11E5/4 |0F#5/4 6E5/4 12B4/3")),
    Chart("Three to Port", "04_Warp", 129, (
        "B:m9 B:m7 G:M7 A:add B:m9 D:M9 G:M7 F#:s4",
        "E:m9 G:M7 D:M9 A:add G:M7 A:s4 B:m7 F#:7"),
        "AABABA", (0.68,0.93,0.98,0.49,0.87,1.0), (
        "0B3/2 3F#4/2 6B4/3 10C#5/2 13D5/2 |0F#4/4 6A4/3 12B4/3 |0D5/2 3G4/2 6B4/4 13A4/2 |0E4/4 6A4/2 10B4/5",
        "0B4/4 5F#4/2 8D5/3 12C#5/2 |0A4/4 6C#5/2 9E5/2 12F#5/3 |1B4/6 9G4/4 |0F#4/6 8C#4/3 12F#4/3")),
    Chart("Iron Meridian", "05_Guard", 138, (
        "G:m9 Eb:M7 C:m9 D:s4 G:m7 Bb:add Eb:M7 F:add",
        "C:m9 D:7 G:m9 G:m7 Eb:M7 C:m9 D:s4 D:7"),
        "ABAABA", (0.88,0.97,0.49,0.86,1.0,1.0), (
        "0G3/4 5D4/2 8G4/4 14A4/2 |0Bb4/6 7G4/5 |0Eb4/3 4G4/3 8D5/5 |0D4/4 6A4/4 13G4/2",
        "0D5/5 8Bb4/2 11G4/3 |0F4/6 8D4/4 13F4/2 |0G4/4 6Bb4/2 9D5/5 |0C5/4 6A4/3 11F4/3")),
    Chart("In Escapement", "06_Arbiter", 149, (
        "C#:m9 A:M7 B:add G#:7 C#:m9 E:M7 F#:m7 G#:7",
        "A:M7 E:M7 B:add C#:m7 F#:m9 D#:dim G#:s4 G#:7"),
        "AABABBA", (0.8,1.0,0.82,0.55,0.95,0.83,1.0), (
        "0C#4/3 4G#4/2 7D#5/2 10E5/4 |0C#5/4 5A4/2 8E5/4 14C#5/2 |0B4/3 4F#4/3 8C#5/5 |0G#4/3 4D#4/2 7G#4/4 13C5/3",
        "0G#4/3 4C#5/3 8G#5/4 14F#5/2 |0E5/4 6B4/3 11D#5/4 |0C#5/2 3A4/2 6F#4/3 10E4/4 |0D#4/4 6G#4/4 10C5/3 14D#5/2")),
    Chart("Last Occultation", "07_Singularity", 156, (
        "D:m9 Bb:M7 G:m9 A:7 D:m9 C:add Bb:M7 A:s4",
        "G:m9 F:M7 Bb:M9 C:add G:m9 Bb:M7 A:s4 A:7"),
        "ABAAABBA", (0.92,1.0,0.75,0.42,0.88,1.0,0.8,1.0), (
        "0D4/2 3A4/3 7E5/2 10F5/5 |0D5/3 4A4/3 8Bb4/3 12D5/3 |0F5/4 6D5/3 10A4/4 |0E5/5 8C#5/2 12A4/3",
        "0D5/4 6A4/3 10F5/4 |0G5/3 4E5/4 10C5/3 |0D5/6 8A4/2 11F4/3 |0E4/6 8A4/3 12C#5/3")),
]

# Scoring uses inversions above a dedicated monophonic bass part.
CHORDS = {
    "m9": (0,3,7,10,14), "M9":(0,4,7,11,14),
    "M7":(0,4,7,11), "m7":(0,3,7,10), "add":(0,4,7,14),
    "s4":(0,5,7,10), "7":(0,4,7,10), "dim":(0,3,6,9)
}

PITCH = dict(C=0,D=2,E=4,F=5,G=7,A=9,B=11)
def tone(note):
    return (PITCH[note[0]]+int("#" in note)-int("b" in note))%12

def harmony(symbol):
    note,quality=symbol.split(":")
    root=36+tone(note)
    if root>=44: root-=12
    return root, CHORDS[quality]

def lead_events(phrase):
    for bar,cell in enumerate(phrase.split("|")):
        for word in cell.split():
            key,dur=word.split("/")
            # First alphabetic character starts the written pitch.
            boundary=next(i for i,c in enumerate(key) if c.isalpha())
            when=int(key[:boundary])
            midi=12*(1+int(key[-1]))+tone(key[boundary:-1])
            yield bar,when,midi,int(dur)
