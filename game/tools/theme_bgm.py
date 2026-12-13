"""三主题独立 BGM 合成器 —— 按《纸间折影》音效制作清单生成 3 首循环音乐。

只依赖 numpy；导出 OGG 需要 soundfile（pip install soundfile）。

用法（在仓库根目录）:
    python game/tools/theme_bgm.py                          # OGG 写入 game/assets/fold_audio/
    python game/tools/theme_bgm.py <ogg目录> <母带目录>     # 分别指定
    python game/tools/theme_bgm.py <ogg目录> <母带目录> --only forest

输出:
    bgm_forest.ogg / bgm_ocean.ogg / bgm_sky.ogg   48 kHz 立体声 OGG Vorbis
    同名 .wav                                        48 kHz 立体声 24-bit 无损母带

共用动机:
    E5 G5 A5 G5 | E5 D5 C5 —— 两小节的上行拱形。
    三首共用这段动机和同一条八小节和声（C–Am–F–G–C–Am–Dm–G），
    靠乐器、节奏与音区区分场景。

对齐现有素材:
    现有 bgm_loop_v2.ogg 为 48 kHz 立体声、60 秒、峰值 −1.22 dBFS、RMS −21.31 dBFS，
    最强音高落在 E5~E6 的 C 大调音阶上。新的三首同样取 C 大调，
    归一化到 RMS −21.3 dBFS，与现有音乐同一档，切换主题时不跳音量。

各主题的清单约束:
    森林 —— 木琴、尼龙弦和稀疏拨奏，温暖平稳；避免与木墙、压板使用相同节奏重音
            → 不放任何打击乐，木琴放在 C5~C6 的柔和音区，拨奏每两小节才出现一次。
    海洋 —— 柔和电钢琴、流动分解和弦与缓慢起伏的低音；给海浪和气泡留空间，不铺持续浪声
            → 全曲不含噪声铺底；分解和弦与电钢琴压在 87~523 Hz，
              避开 cut_ocean 水泡所在的 620~1280 Hz。
    天空 —— 气声木管、轻弦和少量钟琴，旋律留白；避开风声频段，勿与目标提示音撞音
            → 旋律最高到 C6（1047 Hz），不碰 ui_goal_match 的 E6/A6/E7/A7
              （1317/1759/2641/3526 Hz）；钟琴只用 G6/C7/D7；弦乐垫在 87~440 Hz。

循环无缝:
    所有音符叠加到环形缓冲上，超出结尾的部分绕回开头；混响用环形卷积，
    尾音同样绕回。母带首尾在数学上连续，OGG 编码后再实测接缝。
"""
from __future__ import annotations

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from forest_sfx import SR, band, noise

TARGET_RMS_DB = -21.3
PEAK_CEILING_DB = -1.5
REVERB_SEND = {"forest": 0.22, "ocean": 0.26, "sky": 0.32}

NOTE_INDEX = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name: str) -> float:
    """音名转频率，支持 C5、F#4、Bb3。"""
    letter = name[0]
    rest = name[1:]
    offset = 0
    while rest[0] in "#b":
        offset += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    midi = 12 * (int(rest) + 1) + NOTE_INDEX[letter] + offset
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


# --------------------------------------------------------------------------
# 乐器
# --------------------------------------------------------------------------
def marimba(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """木琴：音条按 1:4:10 调音；音越低延音越长。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    sustain = 0.62 * (523.25 / freq) ** 0.45
    out = np.zeros(n)
    for mult, amp, scale in ((1.0, 1.0, 1.0), (4.0, 0.42, 0.32), (10.0, 0.15, 0.12)):
        f = freq * mult
        if f > 15000:
            continue
        out += amp * np.exp(-t / (sustain * scale)) * np.sin(2.0 * np.pi * f * t)
    m = min(int(0.020 * SR), n)
    out[:m] += 0.22 * band(noise(m, rng), 700, 5000) * np.exp(-np.arange(m) / (m / 3.0))
    attack = min(int(0.002 * SR), n)
    out[:attack] *= np.linspace(0.0, 1.0, attack)
    release = min(int(0.05 * SR), n)
    out[-release:] *= np.linspace(1.0, 0.0, release)
    return out * vel


def nylon(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """尼龙弦：拨弦位置在 1/5 处的加法合成，高次谐波衰减更快。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, 17):
        f = freq * k
        if f > 9000:
            break
        amp = np.sin(k * np.pi * 0.22) / k ** 0.72
        decay = 1.5 / (1.0 + 0.34 * (k - 1))
        out += amp * np.exp(-t / decay) * np.sin(2.0 * np.pi * f * t + rng.uniform(0.0, 0.3))
    attack = min(int(0.003 * SR), n)
    out[:attack] *= np.linspace(0.0, 1.0, attack)
    release = min(int(0.08 * SR), n)
    out[-release:] *= np.linspace(1.0, 0.0, release)
    return out * vel


def pluck(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """拨奏：比尼龙弦更短、更亮的拨弦。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, 19):
        f = freq * k
        if f > 8000:
            break
        amp = np.sin(k * np.pi * 0.18) / k ** 0.82
        decay = 0.85 / (1.0 + 0.38 * (k - 1))
        out += amp * np.exp(-t / decay) * np.sin(2.0 * np.pi * f * t + rng.uniform(0.0, 0.3))
    attack = min(int(0.002 * SR), n)
    out[:attack] *= np.linspace(0.0, 1.0, attack)
    release = min(int(0.06 * SR), n)
    out[-release:] *= np.linspace(1.0, 0.0, release)
    return out * vel


def epiano(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """电钢琴：FM 合成，调制指数随时间衰减；加一点 14 倍频的音叉泛音。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    index = 4.2 * vel * np.exp(-t / 0.45) + 0.75
    carrier = np.sin(2.0 * np.pi * freq * t + index * np.sin(2.0 * np.pi * freq * t))
    tine = 0.0
    if freq * 14.0 < 15000:
        tine = 0.30 * np.exp(-t / 0.10) * np.sin(2.0 * np.pi * freq * 14.0 * t)
    env = np.exp(-t / 1.7)
    attack = min(int(0.005 * SR), n)
    env[:attack] *= np.linspace(0.0, 1.0, attack)
    release = min(int(0.14 * SR), n)
    env[-release:] *= np.linspace(1.0, 0.0, release)
    return (carrier * env + tine) * vel


def bass(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """低音：正弦加弱二、三次谐波，缓起缓收。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = (np.sin(2.0 * np.pi * freq * t)
           + 0.38 * np.sin(2.0 * np.pi * 2.0 * freq * t)
           + 0.16 * np.sin(2.0 * np.pi * 3.0 * freq * t)
           + 0.07 * np.sin(2.0 * np.pi * 4.0 * freq * t))
    env = np.ones(n)
    attack = min(int(0.22 * SR), n)
    env[:attack] = 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    release = min(int(0.34 * SR), n)
    env[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(release) / release)
    return out * env * vel


def woodwind(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """气声木管：基频加弱奇次谐波，叠一层音高附近的窄带气息噪声，缓起。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    vibrato = 1.0 + 0.0035 * np.sin(2.0 * np.pi * 4.8 * t) * np.clip((t - 0.3) / 0.5, 0.0, 1.0)
    phase = 2.0 * np.pi * np.cumsum(freq * vibrato) / SR
    tone = np.sin(phase) + 0.26 * np.sin(3.0 * phase) + 0.11 * np.sin(5.0 * phase) + 0.04 * np.sin(7.0 * phase)
    breath = band(noise(n, rng), freq * 0.92, freq * 1.10)
    out = 0.84 * tone + 0.30 * breath
    env = np.ones(n)
    attack = min(int(0.14 * SR), n)
    env[:attack] = 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    release = min(int(0.22 * SR), n)
    env[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(release) / release)
    return out * env * vel


def strings(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """轻弦：两组微失谐的谐波，缓起缓收。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for detune in (-0.0032, 0.0032):
        f = freq * (1.0 + detune)
        for k in range(1, 8):
            fk = f * k
            if fk > 6500:
                break
            out += (1.0 / k ** 1.28) * np.sin(2.0 * np.pi * fk * t + rng.uniform(0.0, 2.0 * np.pi))
    env = np.ones(n)
    attack = min(int(0.38 * SR), n)
    env[:attack] = 0.5 - 0.5 * np.cos(np.pi * np.arange(attack) / attack)
    release = min(int(0.46 * SR), n)
    env[-release:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(release) / release)
    return out * env * vel * 0.5


def glock(freq: float, dur: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """钟琴：1 : 2.76 : 5.4 的金属泛音，延音长。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for mult, amp, decay in ((1.0, 1.0, 1.5), (2.76, 0.32, 0.65), (5.40, 0.12, 0.22)):
        f = freq * mult
        if f > 16000:
            continue
        out += amp * np.exp(-t / decay) * np.sin(2.0 * np.pi * f * t)
    attack = min(int(0.0015 * SR), n)
    out[:attack] *= np.linspace(0.0, 1.0, attack)
    release = min(int(0.08 * SR), n)
    out[-release:] *= np.linspace(1.0, 0.0, release)
    return out * vel


INSTRUMENTS = {
    "marimba": marimba,
    "nylon": nylon,
    "pluck": pluck,
    "epiano": epiano,
    "bass": bass,
    "woodwind": woodwind,
    "strings": strings,
    "glock": glock,
}


# --------------------------------------------------------------------------
# 环形混音与混响
# --------------------------------------------------------------------------
def add_wrapped(buf: np.ndarray, sig: np.ndarray, at_s: float, gain: float, pan: float) -> None:
    """把单声道 sig 叠加到立体声环形缓冲，超出结尾的部分绕回开头。"""
    total = buf.shape[0]
    start = int(round(at_s * SR)) % total
    index = (start + np.arange(len(sig))) % total
    left = np.cos((pan + 1.0) * np.pi / 4.0)
    right = np.sin((pan + 1.0) * np.pi / 4.0)
    np.add.at(buf[:, 0], index, sig * gain * left)
    np.add.at(buf[:, 1], index, sig * gain * right)


def reverb_ir(rng: np.random.Generator, seconds: float, decay: float) -> np.ndarray:
    """合成的房间脉冲响应：指数衰减噪声，高频衰减更快。"""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    ir = np.zeros((n, 2))
    for ch in range(2):
        raw = rng.standard_normal(n) * np.exp(-t / decay)
        bright = band(raw, 300, 5200)
        dark = band(raw, 150, 1600)
        mix = np.clip(t / 0.35, 0.0, 1.0)
        ir[:, ch] = bright * (1.0 - mix) + dark * mix
    pre = int(0.012 * SR)
    ir = np.vstack([np.zeros((pre, 2)), ir])
    return ir / np.sqrt((ir ** 2).sum(axis=0)).max()


def circular_reverb(dry: np.ndarray, ir: np.ndarray, send: float) -> np.ndarray:
    """环形卷积混响：尾音绕回开头，循环接缝处不会有混响断层。"""
    total = dry.shape[0]
    padded = np.zeros((total, 2))
    keep = min(len(ir), total)
    padded[:keep] = ir[:keep]
    wet = np.fft.irfft(np.fft.rfft(dry, axis=0) * np.fft.rfft(padded, axis=0), n=total, axis=0)
    return dry + wet * send


def soft_limit(x: np.ndarray, ceiling: float) -> np.ndarray:
    """无记忆软限幅，只压超过阈值的峰值；逐点运算，不破坏循环接缝。"""
    threshold = ceiling * 0.72
    over = np.abs(x) > threshold
    out = x.copy()
    out[over] = np.sign(x[over]) * (threshold + (ceiling - threshold) * np.tanh(
        (np.abs(x[over]) - threshold) / (ceiling - threshold)))
    return out


# --------------------------------------------------------------------------
# 共用和声与动机
# --------------------------------------------------------------------------
PROGRESSION = ["C", "Am", "F", "G", "C", "Am", "Dm", "G"]
CHORD_TONES = {
    "C": ("C", "E", "G"),
    "Am": ("A", "C", "E"),
    "F": ("F", "A", "C"),
    "G": ("G", "B", "D"),
    "Dm": ("D", "F", "A"),
}


def chord_at(bar: int) -> str:
    return PROGRESSION[bar % 8]


# --------------------------------------------------------------------------
# 森林遗迹：木琴、尼龙弦、稀疏拨奏
# --------------------------------------------------------------------------
FOREST_BPM = 84.0
FOREST_BARS = 32

FOREST_MELODY = [
    # (小节, 拍, 音, 时值拍)
    (0, 0.0, "E5", 1.0), (0, 1.0, "G5", 1.0), (0, 2.0, "A5", 1.0), (0, 3.0, "G5", 1.0),
    (1, 0.0, "E5", 1.5), (1, 1.5, "D5", 0.5), (1, 2.0, "C5", 2.0),
    (2, 0.0, "A5", 1.0), (2, 1.0, "C6", 1.0), (2, 2.0, "A5", 1.0), (2, 3.0, "G5", 1.0),
    (3, 0.0, "F5", 1.5), (3, 1.5, "E5", 0.5), (3, 2.0, "D5", 2.0),
    (4, 0.0, "E5", 1.0), (4, 1.0, "G5", 1.0), (4, 2.0, "A5", 1.0), (4, 3.0, "G5", 1.0),
    (5, 0.0, "E5", 1.5), (5, 1.5, "D5", 0.5), (5, 2.0, "C5", 2.0),
    (6, 0.0, "C5", 1.0), (6, 1.0, "D5", 1.0), (6, 2.0, "F5", 1.0), (6, 3.0, "D5", 1.0),
    (7, 0.0, "E5", 3.0),
]

FOREST_ARPEGGIO = {
    "C": ("C3", "G3", "E4", "G4"),
    "Am": ("A2", "E3", "C4", "E4"),
    "F": ("F2", "C3", "A3", "C4"),
    "G": ("G2", "D3", "B3", "D4"),
    "Dm": ("D3", "A3", "F4", "A4"),
}

FOREST_BASS = {"C": "C3", "Am": "A2", "F": "F2", "G": "G2", "Dm": "D3"}


def score_forest(rng: np.random.Generator) -> np.ndarray:
    beat = 60.0 / FOREST_BPM
    total = int(round(FOREST_BARS * 4 * beat * SR))
    buf = np.zeros((total, 2))
    for bar in range(FOREST_BARS):
        chord = chord_at(bar)
        cycle = bar // 8
        base = bar * 4 * beat
        # 木琴旋律：第 2、4 轮留白，只保留长音
        for src_bar, beat_pos, note, dur in FOREST_MELODY:
            if src_bar != bar % 8:
                continue
            if cycle % 2 == 1 and dur < 2.0:
                continue
            vel = 0.62 if cycle % 2 == 0 else 0.50
            sig = marimba(hz(note), dur * beat + 0.5, vel, rng)
            add_wrapped(buf, sig, base + beat_pos * beat, 1.0, -0.18)
            # 低八度重叠：把 200~500 Hz 和 4 倍泛音所在的 1~2 kHz 填起来，
            # 否则马林巴音条按 1:4:10 调音，频谱会全堆在 500~1000 Hz
            low = marimba(hz(note) / 2.0, dur * beat + 0.5, vel * 0.42, rng)
            add_wrapped(buf, low, base + beat_pos * beat, 1.0, -0.18)
        # 尼龙弦分解和弦：每拍一个音，温暖平稳
        for index, note in enumerate(FOREST_ARPEGGIO[chord]):
            sig = nylon(hz(note), 2.4, 0.22, rng)
            add_wrapped(buf, sig, base + index * beat, 1.0, 0.25)
        # 稀疏拨奏：每两小节一次，第 3 拍偶尔补一下
        if bar % 2 == 0:
            sig = pluck(hz(FOREST_BASS[chord]), 2.2, 0.20, rng)
            add_wrapped(buf, sig, base, 1.0, 0.0)
        elif bar % 4 == 1:
            sig = pluck(hz(FOREST_BASS[chord]), 1.6, 0.13, rng)
            add_wrapped(buf, sig, base + 2 * beat, 1.0, 0.0)
    return buf


# --------------------------------------------------------------------------
# 浅海浮台：电钢琴、流动分解和弦、缓慢起伏的低音
# --------------------------------------------------------------------------
OCEAN_BPM = 72.0
OCEAN_BARS = 32

OCEAN_ARPEGGIO = {
    "C": ("C3", "G3", "C4", "E4", "G4", "E4", "C4", "G3"),
    "Am": ("A2", "E3", "A3", "C4", "E4", "C4", "A3", "E3"),
    "F": ("F2", "C3", "F3", "A3", "C4", "A3", "F3", "C3"),
    "G": ("G2", "D3", "G3", "B3", "D4", "B3", "G3", "D3"),
    "Dm": ("D3", "A3", "D4", "F4", "A4", "F4", "D4", "A3"),
}

OCEAN_DYAD = {
    "C": ("C4", "E4"),
    "Am": ("A3", "C4"),
    "F": ("F3", "A3"),
    "G": ("G3", "B3"),
    "Dm": ("D4", "F4"),
}

OCEAN_BASS = {"C": "C3", "Am": "A2", "F": "F2", "G": "G2", "Dm": "D3"}

OCEAN_MOTIF = [
    (0, 0.0, "E4", 1.0), (0, 1.0, "G4", 1.0), (0, 2.0, "A4", 1.0), (0, 3.0, "G4", 1.0),
    (1, 0.0, "E4", 1.5), (1, 1.5, "D4", 0.5), (1, 2.0, "C4", 2.0),
    (4, 0.0, "E4", 1.0), (4, 1.0, "G4", 1.0), (4, 2.0, "A4", 1.0), (4, 3.0, "G4", 1.0),
    (5, 0.0, "E4", 1.5), (5, 1.5, "D4", 0.5), (5, 2.0, "C4", 2.0),
]


def score_ocean(rng: np.random.Generator) -> np.ndarray:
    beat = 60.0 / OCEAN_BPM
    total = int(round(OCEAN_BARS * 4 * beat * SR))
    buf = np.zeros((total, 2))
    for bar in range(OCEAN_BARS):
        chord = chord_at(bar)
        cycle = bar // 8
        base = bar * 4 * beat
        # 共用动机：比森林低一个八度放在 330~440 Hz，
        # 这样既保留同一段旋律，又不占 cut_ocean 水泡所在的 620~1280 Hz
        for src_bar, beat_pos, note, dur in OCEAN_MOTIF:
            if src_bar != bar % 8 or cycle % 2 == 1:
                continue
            sig = epiano(hz(note), dur * beat + 0.4, 0.40, rng)
            add_wrapped(buf, sig, base + beat_pos * beat, 1.0, 0.05)
        # 流动分解和弦：八分音符，起伏的力度
        for index, note in enumerate(OCEAN_ARPEGGIO[chord]):
            if cycle % 4 == 3 and index % 2 == 1:
                continue  # 最后一轮留白，给海浪和气泡让位
            vel = 0.18 + 0.09 * np.sin(index / 7.0 * np.pi)
            sig = epiano(hz(note), 1.5, vel, rng)
            add_wrapped(buf, sig, base + index * beat / 2.0, 1.0, -0.30 + 0.08 * index)
        # 小节首的长音双音
        for note in OCEAN_DYAD[chord]:
            sig = epiano(hz(note), 4 * beat, 0.22, rng)
            add_wrapped(buf, sig, base, 1.0, 0.22)
        # 缓慢起伏的低音：每两小节一次
        if bar % 2 == 0:
            sig = bass(hz(OCEAN_BASS[chord]), 8 * beat, 0.18, rng)
            add_wrapped(buf, sig, base, 1.0, 0.0)
    return buf


# --------------------------------------------------------------------------
# 云端秘境：气声木管、轻弦、少量钟琴
# --------------------------------------------------------------------------
SKY_BPM = 66.0
SKY_BARS = 24

SKY_MELODY = [
    # 前两小节是原样动机 E5 G5 A5 G5 | E5 D5 C5，每个音留一点气口；
    # 之后是带休止的应答，整段保持「旋律留白」
    (0, 0.0, "E5", 0.85), (0, 1.0, "G5", 0.85), (0, 2.0, "A5", 0.85), (0, 3.0, "G5", 0.85),
    (1, 0.0, "E5", 1.3), (1, 1.5, "D5", 0.5), (1, 2.0, "C5", 1.6),
    (2, 0.0, "A5", 0.85), (2, 2.0, "C6", 0.85),
    (3, 0.0, "G5", 1.6),
    (4, 0.0, "E5", 0.85), (4, 1.0, "G5", 0.85), (4, 2.0, "A5", 0.85), (4, 3.0, "G5", 0.85),
    (5, 0.0, "E5", 1.3), (5, 1.5, "D5", 0.5), (5, 2.0, "C5", 1.6),
    (6, 0.0, "D5", 0.85), (6, 2.0, "F5", 0.85),
    (7, 0.0, "E5", 2.6),
]

SKY_GLOCK = [(1, 2.0, "G6"), (3, 2.0, "C7"), (5, 2.0, "G6"), (7, 2.0, "D7")]

SKY_PAD = {
    "C": ("C3", "G3", "C4", "G4"),
    "Am": ("A2", "E3", "A3", "E4"),
    "F": ("F2", "C3", "F3", "C4"),
    "G": ("G2", "D3", "G3", "D4"),
    "Dm": ("D3", "A3", "D4", "A4"),
}


def score_sky(rng: np.random.Generator) -> np.ndarray:
    beat = 60.0 / SKY_BPM
    total = int(round(SKY_BARS * 4 * beat * SR))
    buf = np.zeros((total, 2))
    for bar in range(SKY_BARS):
        chord = chord_at(bar)
        cycle = bar // 8
        base = bar * 4 * beat
        # 气声木管：动机原样走两小节，之后带休止
        for src_bar, beat_pos, note, dur in SKY_MELODY:
            if src_bar != bar % 8:
                continue
            if cycle == 1 and beat_pos > 0.0:
                continue  # 第二轮只留每小节第一个音
            sig = woodwind(hz(note), dur * beat, 0.30, rng)
            add_wrapped(buf, sig, base + beat_pos * beat, 1.0, -0.12)
        # 轻弦垫底：全在 87~440 Hz，避开风声频段
        for index, note in enumerate(SKY_PAD[chord]):
            sig = strings(hz(note), 4 * beat + 0.4, 0.16, rng)
            add_wrapped(buf, sig, base, 1.0, -0.35 + 0.23 * index)
        # 少量钟琴：只用 G6/C7/D7，避开 E6/A6/E7/A7
        for src_bar, beat_pos, note in SKY_GLOCK:
            if src_bar != bar % 8 or cycle == 2:
                continue
            sig = glock(hz(note), 2.5, 0.16, rng)
            add_wrapped(buf, sig, base + beat_pos * beat, 1.0, 0.32)
    return buf


# --------------------------------------------------------------------------
# 导出
# --------------------------------------------------------------------------
TRACKS = {
    "forest": ("bgm_forest.ogg", "森林遗迹", score_forest, FOREST_BARS, FOREST_BPM, 75.0, 100.0),
    "ocean": ("bgm_ocean.ogg", "浅海浮台", score_ocean, OCEAN_BARS, OCEAN_BPM, 80.0, 110.0),
    "sky": ("bgm_sky.ogg", "云端秘境", score_sky, SKY_BARS, SKY_BPM, 75.0, 105.0),
}


def master(dry: np.ndarray, send: float, rng: np.random.Generator) -> np.ndarray:
    wet = circular_reverb(dry, reverb_ir(rng, 2.2, 0.62), send)
    rms = np.sqrt(np.mean(wet ** 2))
    wet = wet * (10 ** (TARGET_RMS_DB / 20.0) / rms)
    return soft_limit(wet, 10 ** (PEAK_CEILING_DB / 20.0))


def write_ogg(path: str, x: np.ndarray) -> None:
    """分块写 OGG Vorbis。

    本机的 libsndfile 一次写入几十秒的整段数据会让进程直接崩掉（10 秒正常、30 秒以上无输出退出），
    改成每秒一块写入后正常。
    """
    import soundfile as sf
    with sf.SoundFile(path, "w", SR, x.shape[1], format="OGG", subtype="VORBIS") as handle:
        step = SR
        for start in range(0, len(x), step):
            handle.write(x[start:start + step])


def write_master(path: str, x: np.ndarray) -> None:
    """24-bit PCM WAV 无损母带。"""
    import soundfile as sf
    sf.write(path, x, SR, subtype="PCM_24")


def report(name: str, x: np.ndarray) -> None:
    mono = x.mean(axis=1)
    peak = 20 * np.log10(np.abs(x).max())
    rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)))
    spec = np.abs(np.fft.rfft(mono))
    f = np.fft.rfftfreq(len(mono), 1.0 / SR)
    total = (spec ** 2).sum()
    dist = " ".join(f"{(spec[(f >= lo) & (f < hi)] ** 2).sum() / total * 100:4.1f}%"
                    for lo, hi in [(0, 200), (200, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 24000)])
    step = np.abs(np.diff(x, axis=0))
    seam = np.abs(x[0] - x[-1]).max()
    print(f"  {name:16s} {len(x) / SR:7.2f}s  峰值 {peak:6.2f} dBFS  RMS {rms:6.2f} dBFS")
    print(f"  {'':16s} 分带 0-200/200-500/500-1k/1k-2k/2k-4k/4k+ : {dist}")
    print(f"  {'':16s} 接缝差 {seam:.5f}  全曲相邻样本差中位 {np.median(step):.5f} 99 分位 {np.quantile(step, 0.99):.5f}")


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    only = None
    if "--only" in sys.argv:
        only = sys.argv[sys.argv.index("--only") + 1]
        args = [a for a in args if a != only]
    here = os.path.dirname(os.path.abspath(__file__))
    ogg_dir = args[0] if args else os.path.normpath(os.path.join(here, "..", "assets", "fold_audio"))
    master_dir = args[1] if len(args) > 1 else os.path.normpath(
        os.path.join(here, "..", "..", "deliverables", "audio", "theme-bgm"))
    os.makedirs(ogg_dir, exist_ok=True)
    os.makedirs(master_dir, exist_ok=True)
    try:
        import soundfile as sf
    except ImportError:
        sf = None
        print("未安装 soundfile，只导出无损母带 WAV。安装: pip install soundfile")

    for key, (filename, label, scorer, bars, bpm, lo, hi) in TRACKS.items():
        if only and key != only:
            continue
        rng = np.random.default_rng({"forest": 20261216, "ocean": 20261217, "sky": 20261218}[key])
        print(f"\n{label} {filename}  开始合成 {bars} 小节 @ {bpm:.0f} BPM", flush=True)
        dry = scorer(rng)
        x = master(dry, REVERB_SEND[key], rng)
        dur = len(x) / SR
        ok = "OK" if lo <= dur <= hi else "超出"
        print(f"  时长 {dur:.2f}s  清单区间 {lo:.0f}-{hi:.0f}s  {ok}", flush=True)
        report("无损母带", x)
        stem = os.path.splitext(filename)[0]
        wav_path = os.path.join(master_dir, stem + ".wav")
        if sf:
            write_master(wav_path, x)
        else:
            _write_wav24(wav_path, x)
        print(f"  母带: {wav_path}  ({os.path.getsize(wav_path) / 1e6:.1f} MB)", flush=True)
        if sf:
            ogg_path = os.path.join(ogg_dir, filename)
            write_ogg(ogg_path, x)
            back, _ = sf.read(ogg_path, always_2d=True)
            seam = np.abs(back[0] - back[-1]).max()
            print(f"  OGG: {ogg_path}  ({os.path.getsize(ogg_path) / 1e3:.0f} KB)  "
                  f"解码回读 {len(back) / SR:.2f}s  接缝差 {seam:.5f}  "
                  f"峰值 {20 * np.log10(np.abs(back).max()):6.2f} dBFS", flush=True)


def _write_wav24(path: str, x: np.ndarray) -> None:
    """没有 soundfile 时的兜底：24-bit PCM WAV。"""
    import wave
    pcm = np.clip(np.round(x * 8388607.0), -8388608, 8388607).astype(np.int32)
    raw = pcm.astype("<i4").tobytes()
    packed = bytearray(len(pcm) * 3)
    flat = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 4)
    packed[0::3] = flat[:, 0]
    packed[1::3] = flat[:, 1]
    packed[2::3] = flat[:, 2]
    with wave.open(path, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(3)
        w.setframerate(SR)
        w.writeframes(bytes(packed))


if __name__ == "__main__":
    main()
