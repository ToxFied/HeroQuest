"""Zargon's voice and the effects that need to sound like real things. Costs ElevenLabs credits,
so it only makes what is missing and stops at a limit. Needs ELEVENLABS_API_KEY, numpy, scipy, ffmpeg.

    elevenlabs.py <audio folder> <folder for the raw downloads> <most credits to spend> [effects|voice]
"""
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from scipy.signal import butter, sosfiltfilt

SR = 44100
API = 'https://api.elevenlabs.io/v1/'
VOICE = 'N2lVS1w4EtoT3dr4eOWO'  # Callum, husky trickster
MODEL = 'eleven_v3'

# Name: seconds, loudest sample, prompt.
EFFECTS = {
    'thud': (0.8, .7, 'a heavy body bumps into a stone wall, single dull thud, dry, close'),
    'freeze': (1.4, .7, 'magic ice crystals snap frozen instantly, crackling frost, single short burst'),
    'reset': (1.0, .6, 'old computer reboot beep followed by a short tape rewind, retro'),
    'unplug': (1.0, .75, 'pulling a heavy power plug out of a socket, electric pop and a machine powering down'),
    'knives': (0.8, .6, 'three small throwing knives thrown fast one after another, sharp metallic whooshes'),
    'gust': (1.3, .65, 'one strong sudden gust of wind blowing through a dungeon corridor'),
    'drum': (1.2, .75, 'marching band snare drum, one short proud flourish ending in a hit, dry'),
    'cloth': (0.6, .5, 'quickly putting on a cloth coat, fabric rustle, single, close'),
    'door': (1.6, .7, 'heavy old wooden dungeon door creaks open, iron hinges, short'),
    'chest': (1.3, .7, 'wooden treasure chest lid opens with a creak and a click of the latch'),
    'dice': (1.0, .65, 'a handful of wooden dice thrown and rolling on a wooden table, close'),
    'boom': (1.8, .85, 'gunpowder barrel explosion in a stone cellar, deep punchy blast, short tail'),
    'hit0': (0.6, .7, 'sword slashes into flesh, single quick hit, game sound effect'),
    'hit1': (1.0, .7, 'heavy punch impact with a leather glove, one loud hit, close microphone'),
    'hit_big': (1.0, .85, 'brutal heavy war hammer blow with a bone crunch, single hit, powerful'),
    'block': (0.7, .65, 'sword blocked by a metal shield, single ringing clang'),
    'swing': (0.5, .45, 'fast sword swing whoosh, single, no impact'),
    'arrow': (0.6, .6, 'bow releases an arrow, string twang and quick whoosh'),
    'coins': (0.9, .5, 'small pouch of gold coins drops on a table, jingle'),
    'buy': (1.0, .55, 'old cash register rings once, drawer opens with coins'),
    'glass': (1.0, .65, 'glass bottle shatters on a stone floor, single'),
    'fire': (1.2, .65, 'burst of flame ignites with a deep whoosh, short'),
    'drink': (1.1, .6, 'person gulps down a drink quickly, two gulps and a satisfied breath'),
    'fall': (1.3, .7, 'person falls down a deep pit, short yell fading away, comedic'),
    'slam': (1.1, .85, 'giant club slams the stone floor, deep impact with small rubble'),
    'web': (0.7, .6, 'sticky wet spider web shot, squelch, single'),
    'trap': (0.8, .7, 'metal spike trap springs out of the floor, mechanical snap'),
    'die': (0.8, .6, 'small goblin dies with a short high grunt, comedic, single'),
    'hero_die': (1.2, .75, 'armoured warrior collapses to the ground with a groan, armour clatter'),
    'stairs': (1.8, .55, 'footsteps of several people walking down stone stairs, echo'),
    'roar_ogre': (1.5, .8, 'big stupid ogre shouts an angry roar, single, deep'),
    'roar_slime_queen': (1.4, .75, 'giant slime monster gurgles angrily, wet bubbling, single'),
    'roar_dragon': (1.8, .85, 'dragon roars, single, huge and threatening'),
    'roar_lich': (1.5, .75, 'old server rack boots up with fans spinning and a ghostly undead moan'),
    'keys': (0.5, .3, 'one key pressed on an old mechanical computer keyboard, single clack, close'),
}

# These have to land the moment they are played, so whatever leads up to them goes.
PROMPT = ('trap', 'web', 'hit0', 'hit1', 'hit_big', 'block', 'swing', 'knives')

# How he says things in each of the moods in zargon_box.gd, and the topics that need something else.
TONES = {'laugh': '[mocking]', 'angry': '[annoyed]', 'shock': '[shocked]', 'smug': '[smug]', 'neutral': ''}
TONE_OF = {
    'title_winner': '[annoyed]', 'title_kevin': '[annoyed]', 'boss_zargon': '[furious]', 'zargon_half': '[panicking]',
    'win': '[defensive]', 'lose': '[gloating]', 'my_command': '[outraged]', 'hero_miss': '[laughs]',
}

# Short noises to open every other line with, by mood, and the syllables he mumbles in.
NOISES = {
    'laugh0': '[evil laugh] Ha ha ha ha!', 'laugh1': '[chuckles] Heh heh heh.', 'laugh2': '[laughs] Ha! Oh, ha ha!',
    'angry0': '[growls] Argh!', 'angry1': '[furious] Oh, come ON!', 'angry2': '[groans] Ugh.',
    'shock0': '[gasps] What?!', 'shock1': '[shocked] Whoa, whoa!', 'shock2': '[shocked] Excuse me?!',
    'smug0': '[smug] Hmm hmm.', 'smug1': '[smug] Ahh.', 'smug2': '[clears throat] Ahem.',
    'neutral0': '[thinking] Hmm.', 'neutral1': '[sighs] Hah.', 'neutral2': '[bored] Mm-hm.',
    'mumble': 'Bah. Doh. Rah. Mee. Koh. Zah. Buh. Gah. Loo. Neh.',
}


def lines():
    """Every line in lore.gd that doesn't have a name to fill in."""
    here = os.path.dirname(os.path.abspath(__file__))
    lore = open(f'{here}/../src/sim/lore.gd').read()
    moods = {}
    for mood, topics in re.findall(r'&"(\w+)": \[(&"hero_miss".*?|&"kill".*?|&"multi_kill".*?|&"title".*?)\]', open(f'{here}/../src/ui/zargon_box.gd').read()):
        moods.update({topic: mood for topic in re.findall(r'&"(\w+)"', topics)})
    block = lore[lore.index('const LINES'):]
    block = block[:block.index('\n}')]
    found = {}
    for topic, texts in re.findall(r'&"(\w+)": \[(.*?)\]', block, re.S):
        mood = moods.get(topic, 'smug' if topic.startswith('cheat_') else 'neutral')
        for text in re.findall(r'"((?:[^"\\]|\\.)*)"', texts):
            if '{' not in text:
                name = slug(text)
                assert name not in found, name
                found[name] = f'{TONE_OF.get(topic, TONES[mood])} {text}'.strip()
    return found


def slug(text):
    """Has to match Sound.slug() in the game."""
    return re.sub(r'[^a-z0-9]+', '_', text.lower()).strip('_')[:60]


def post(path, body, to):
    """Saves the answer and returns what it cost, or -1 when there was nothing to do."""
    if os.path.exists(to):
        return -1
    ask = urllib.request.Request(API + path, json.dumps(body).encode(), {'xi-api-key': os.environ['ELEVENLABS_API_KEY'], 'Content-Type': 'application/json'})
    for wait in (3, 8, 20, 0):
        try:
            with urllib.request.urlopen(ask, timeout=90) as answer:
                data = answer.read()
                cost = answer.headers.get('character-cost')
            break
        except urllib.error.HTTPError as e:
            # Refused requests cost nothing. Too many at once is worth another go.
            if e.code != 429 or not wait:
                sys.exit(f'{e.code}: {e.read().decode()[:300]}')
            time.sleep(wait)
    with open(to, 'wb') as f:
        f.write(data)
    return int(cost or 0)


def read(path):
    raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', path, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, '<f4').astype(float)


def trim(x, quiet=0.012, before=0.004, after=0.06):
    loud = np.flatnonzero(np.abs(x) > np.abs(x).max() * quiet)
    a, b = max(0, loud[0] - int(before * SR)), min(len(x), loud[-1] + int(after * SR))
    x = x[a:b].copy()
    fade = min(len(x) // 4, int(0.05 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


def giant(x):
    """He is much larger than the person who did the talking: lower, with a room around him."""
    k = 0.92
    x = np.interp(np.arange(0, len(x), k), np.arange(len(x)), x)
    low = sosfiltfilt(butter(2, 220, 'low', fs=SR, output='sos'), x)
    out = np.concatenate([x + low * 0.35, np.zeros(int(0.35 * SR))])
    for delay, gain in ((0.023, .16), (0.041, .12), (0.067, .09), (0.103, .06), (0.151, .04), (0.21, .025)):
        d = int(delay * SR)
        out[d:d + len(x)] += x * gain
    return out


def save(x, peak, to, rate=32000, quality=3):
    x = np.clip(x * peak / np.abs(x).max(), -1, 1)
    os.makedirs(os.path.dirname(to), exist_ok=True)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-i', '-', '-ar', str(rate),
                    '-ac', '1', *CODEC, '-q:a', str(quality), to], input=x.astype('<f4').tobytes(), check=True)


VORBIS = 'libvorbis' in subprocess.run(['ffmpeg', '-hide_banner', '-encoders'], capture_output=True, text=True).stdout
CODEC = ['-c:a', 'libvorbis'] if VORBIS else ['-c:a', 'vorbis', '-strict', '-2']


def main(out, raw, limit, only=''):
    os.makedirs(raw, exist_ok=True)
    jobs = []
    if only != 'voice':
        for name, (seconds, _peak, prompt) in EFFECTS.items():
            jobs.append((seconds * 6, 'sound-generation', dict(text=prompt, duration_seconds=max(0.5, seconds), prompt_influence=0.5), f'{raw}/sfx_{name}.mp3'))
    if only != 'effects':
        for name, text in {**NOISES, **lines()}.items():
            jobs.append((len(text) * 0.25, f'text-to-speech/{VOICE}?output_format=mp3_44100_128',
                         dict(text=text, model_id=MODEL, voice_settings=dict(stability=0.5, similarity_boost=0.75)), f'{raw}/say_{name}.mp3'))
    wanted = [j for j in jobs if not os.path.exists(j[3])]
    guess = sum(j[0] for j in wanted)
    print(f'{len(wanted)} to make, about {guess:.0f} credits')
    if guess > limit:
        sys.exit(f'That is over the limit of {limit}.')
    spent = 0
    with ThreadPoolExecutor(2) as pool:
        for i in range(0, len(wanted), 12):
            spent += sum(max(0, n) for n in pool.map(lambda j: post(*j[1:]), wanted[i:i + 12]))
            if spent > limit:
                sys.exit(f'Stopped at {spent} credits.')
    print(f'the server counted {spent}')

    for name, (_seconds, peak, _prompt) in EFFECTS.items():
        if os.path.exists(f'{raw}/sfx_{name}.mp3'):
            x = trim(read(f'{raw}/sfx_{name}.mp3'))
            if name in PROMPT:
                first = np.flatnonzero(np.abs(x) > np.abs(x).max() * 0.35)[0]
                x = x[max(0, first - int(0.05 * SR)):]
            save(x, peak, f'{out}/sfx/{name}.ogg')
    if not os.path.exists(f'{raw}/say_mumble.mp3'):
        return
    for name in [*NOISES, *lines()]:
        x = trim(read(f'{raw}/say_{name}.mp3'))
        if name == 'mumble':
            for i, piece in enumerate(syllables(x)):
                save(giant(piece)[:int(0.2 * SR)], .5, f'{out}/voice/mumble{i}.ogg')
        else:
            save(giant(x), .85, f'{out}/voice/{name}.ogg', 24000, 1)


def syllables(x, most=8):
    """Cuts a row of nonsense words into the loudest separate ones."""
    step = SR // 100
    level = np.array([np.sqrt((x[i:i + step] ** 2).mean()) for i in range(0, len(x) - step, step)])
    on = level > level.max() * 0.16
    pieces, start = [], None
    for i, loud in enumerate([*on, False]):
        if loud and start is None:
            start = i
        elif not loud and start is not None:
            if i - start >= 6:
                pieces.append(trim(x[start * step:(i + 2) * step][:int(0.19 * SR)], after=0.0))
            start = None
    return sorted(pieces, key=lambda p: -np.abs(p).max())[:most]


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]), *sys.argv[4:])
