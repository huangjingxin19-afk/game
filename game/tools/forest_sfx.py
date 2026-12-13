"""森林章音效合成器 —— 按《纸间折影》音效制作清单生成 6 条优先音效。

只依赖 numpy。输出单声道 48 kHz、16-bit PCM WAV，头部无多余静音，尾部余弦淡出。
固定随机种子 20261213，同一 numpy 版本下重复运行得到相同文件。

用法（在仓库根目录）:
    python game/tools/forest_sfx.py                      # 写入 game/assets/fold_audio/
    python game/tools/forest_sfx.py <输出目录>           # 写入指定目录
    python game/tools/forest_sfx.py <输出目录> --sheet <png路径>   # 另出声谱图质检图

设计依据:
    现有棋盘音效 paper_settle / paper_cut 的频谱重心约 4.2 kHz / 6.8 kHz，
    起音峰值落在 3~5 ms，能量集中在 3~8 kHz；portal.wav 集中在 300~1000 Hz。
    本脚本沿用同一家族：纸声 = 亮噪声 + 极快起音；木头 = 低频模态共振 + 暖中频。
"""
from __future__ import annotations

import os
import struct
import sys
import wave
import zlib

import numpy as np

SR = 48000


# --------------------------------------------------------------------------
# 基础工具
# --------------------------------------------------------------------------
def samples(ms: float) -> int:
    return int(round(SR * ms / 1000.0))


def noise(n: int, rng: np.random.Generator, color: str = "white") -> np.ndarray:
    """白 / 粉 / 褐噪声，频域整形，输出归一化到单位峰值。"""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    f[0] = f[1] if n > 1 else 1.0
    if color == "pink":
        spec /= np.sqrt(f)
    elif color == "brown":
        spec /= f
    out = np.fft.irfft(spec, n)
    peak = np.max(np.abs(out))
    return out / peak if peak > 0 else out


def _edge(f: np.ndarray, fc: float, octaves: float, rising: bool) -> np.ndarray:
    """对数频率上的升余弦过渡，rising=True 时从 0 升到 1。"""
    lo = fc / (2.0 ** octaves)
    hi = fc * (2.0 ** octaves)
    pos = np.clip((np.log2(np.maximum(f, 1e-6)) - np.log2(lo)) / (np.log2(hi) - np.log2(lo)), 0.0, 1.0)
    curve = 0.5 - 0.5 * np.cos(np.pi * pos)
    return curve if rising else 1.0 - curve


def band(x: np.ndarray, lo: float, hi: float, lo_oct: float = 0.45, hi_oct: float = 0.45) -> np.ndarray:
    """零相位带通：频域升余弦掩膜，不产生预振铃。"""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    mask = _edge(f, lo, lo_oct, True) * _edge(f, hi, hi_oct, False)
    out = np.fft.irfft(spec * mask, n)
    peak = np.max(np.abs(out))
    return out / peak if peak > 0 else out


def modal(n: int, freqs, decays_ms, amps, rng: np.random.Generator) -> np.ndarray:
    """模态合成：一组指数衰减的正弦，模拟木块/石板的共振体。"""
    t = np.arange(n) / SR
    out = np.zeros(n)
    for freq, decay, amp in zip(freqs, decays_ms, amps):
        phase = rng.uniform(0.0, 2.0 * np.pi)
        out += amp * np.exp(-t / (decay / 1000.0)) * np.sin(2.0 * np.pi * freq * t + phase)
    peak = np.max(np.abs(out))
    return out / peak if peak > 0 else out


def env_decay(n: int, attack_ms: float, tau_ms: float) -> np.ndarray:
    """快起音 + 指数衰减。"""
    t = np.arange(n) / SR
    attack = max(attack_ms / 1000.0, 1e-5)
    rise = np.clip(t / attack, 0.0, 1.0)
    return rise * np.exp(-np.maximum(t - attack, 0.0) / (tau_ms / 1000.0))


def env_bump(n: int, attack_ms: float, release_ms: float) -> np.ndarray:
    """升余弦起落，用于摩擦、拂过这类没有硬瞬态的成分。"""
    a = max(samples(attack_ms), 1)
    r = max(samples(release_ms), 1)
    env = np.ones(n)
    a = min(a, n)
    env[:a] = 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    r = min(r, n)
    env[n - r:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    return env


def grain(n: int, rate_hz: float, depth: float, rng: np.random.Generator) -> np.ndarray:
    """颗粒调制：低速率随机幅度，让噪声有摩擦的颗粒感而不是平滑嘶声。"""
    step = max(int(SR / rate_hz), 1)
    points = rng.uniform(0.0, 1.0, n // step + 2)
    raw = np.interp(np.arange(n), np.arange(len(points)) * step, points)
    win = max(step // 2, 1)
    kernel = np.hanning(win * 2 + 1)
    kernel /= kernel.sum()
    smooth = np.convolve(raw, kernel, mode="same")
    smooth = (smooth - smooth.min()) / max(smooth.max() - smooth.min(), 1e-9)
    return (1.0 - depth) + depth * smooth


def place(buf: np.ndarray, sig: np.ndarray, at_ms: float, gain: float = 1.0) -> None:
    """把 sig 混入 buf 的 at_ms 位置，越界部分截断。"""
    start = samples(at_ms)
    if start >= len(buf):
        return
    end = min(start + len(sig), len(buf))
    buf[start:end] += sig[: end - start] * gain


def finalize(x: np.ndarray, peak_db: float, fade_out_ms: float = 12.0) -> np.ndarray:
    """去头部静音、起音防爆、尾部淡出、归一化到指定峰值。"""
    peak = np.max(np.abs(x))
    if peak > 0:
        x = x / peak
    # 去掉低于 -50 dB 的头部静音，保留 0.3 ms 预卷
    threshold = 10 ** (-50 / 20.0)
    idx = int(np.argmax(np.abs(x) > threshold))
    keep = max(idx - samples(0.3), 0)
    x = x[keep:]
    # 0.3 ms 淡入，避免起点爆音
    fin = min(samples(0.3), len(x))
    x[:fin] *= np.linspace(0.0, 1.0, fin)
    # 尾部升余弦淡出
    fout = min(samples(fade_out_ms), len(x))
    x[len(x) - fout:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(fout) / fout)
    return x * (10 ** (peak_db / 20.0))


def write_wav(path: str, x: np.ndarray, rng: np.random.Generator) -> None:
    """写 16-bit PCM 单声道，带 TPDF 抖动。"""
    dither = (rng.uniform(-0.5, 0.5, len(x)) + rng.uniform(-0.5, 0.5, len(x))) / 32768.0
    pcm = np.clip(np.round((x + dither) * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


# --------------------------------------------------------------------------
# 六条优先音效
# --------------------------------------------------------------------------
def wood_block(rng: np.random.Generator) -> np.ndarray:
    """倒木碰撞：木块轻叩，带一点纸边回弹。约 130 ms。"""
    n = samples(140)
    buf = np.zeros(n)
    # 木块共振体：最低模态压到 240 Hz，木头偏暖
    place(buf, modal(samples(120), [240, 385, 615, 1180, 1760], [26, 22, 14, 9, 6],
                     [0.55, 1.0, 0.55, 0.30, 0.18], rng), 0.0, 1.0)
    # 敲击瞬态
    place(buf, band(noise(samples(30), rng), 1200, 5000) * env_decay(samples(30), 0.6, 4.0), 0.0, 0.45)
    # 纸边回弹：延后的小亮噪声
    tail = band(noise(samples(46), rng), 3500, 9000) * env_bump(samples(46), 5, 30)
    place(buf, tail, 38.0, 0.34)
    return finalize(buf, -11.5, 14.0)


def paper_layer(rng: np.random.Generator) -> np.ndarray:
    """切换纸层：两张薄纸错开，轻而清晰。约 85 ms。"""
    n = samples(95)
    buf = np.zeros(n)
    first = band(noise(samples(50), rng), 2200, 8500) * env_decay(samples(50), 5.0, 16.0)
    place(buf, first, 0.0, 1.0)
    second = band(noise(samples(50), rng), 3000, 10000) * env_decay(samples(50), 4.0, 14.0)
    place(buf, second, 22.0, 0.72)
    # 纸体：很轻的中频，避免只剩嘶声
    body = band(noise(samples(40), rng), 500, 1200) * env_decay(samples(40), 3.0, 12.0)
    place(buf, body, 2.0, 0.16)
    return finalize(buf, -11.5, 10.0)


def plate_press(rng: np.random.Generator) -> np.ndarray:
    """压板下沉：苔藓石板轻扣，短而沉。约 145 ms。"""
    n = samples(155)
    buf = np.zeros(n)
    # 石板共振体：模态压在 170~520 Hz 保住「沉」，同时让 300~1000 Hz 立起来，手机扬声器才听得到
    place(buf, modal(samples(140), [170, 310, 520, 840, 1350], [40, 30, 20, 12, 7],
                     [0.70, 0.95, 0.70, 0.42, 0.25], rng), 0.0, 1.0)
    # 闷响瞬态
    place(buf, band(noise(samples(40), rng, "pink"), 200, 900) * env_decay(samples(40), 2.0, 12.0), 0.0, 0.45)
    # 苔藓吸掉了大部分高频，只留一点石面轻擦
    place(buf, band(noise(samples(20), rng), 700, 2200) * env_decay(samples(20), 1.0, 5.0), 0.0, 0.12)
    return finalize(buf, -13.5, 18.0)


def vine_travel(rng: np.random.Generator) -> np.ndarray:
    """藤蔓传导：两三片叶子依次拂过，亮度微升。约 380 ms。"""
    n = samples(395)
    buf = np.zeros(n)
    passes = [
        # 起点 ms, 频带 lo, hi, 幅度, 时长 ms
        (0.0, 1600, 4500, 0.50, 125),
        (120.0, 2200, 6000, 0.85, 125),
        (245.0, 3000, 8000, 1.00, 135),
    ]
    for start, lo, hi, amp, length in passes:
        m = samples(length)
        leaf = band(noise(m, rng), lo, hi) * env_bump(m, 32, 78) * grain(m, 90.0, 0.60, rng)
        place(buf, leaf, start, amp)
    return finalize(buf, -12.5, 22.0)


def log_sink(rng: np.random.Generator) -> np.ndarray:
    """倒木沉降：木质摩擦，收尾轻扣。约 320 ms。"""
    n = samples(330)
    buf = np.zeros(n)
    # 木质摩擦：暖中频 + 颗粒调制
    m = samples(250)
    rub = band(noise(m, rng, "pink"), 220, 1400) * env_bump(m, 42, 46) * grain(m, 55.0, 0.70, rng)
    place(buf, rub, 0.0, 1.0)
    # 低频滚动：只留一点，避免吃掉小扬声器听不到的余量
    m2 = samples(240)
    rumble = band(noise(m2, rng, "brown"), 90, 220) * env_bump(m2, 50, 60)
    place(buf, rumble, 4.0, 0.22)
    # 收尾轻扣
    place(buf, modal(samples(80), [300, 540, 980], [22, 14, 8], [0.80, 0.40, 0.20], rng), 245.0, 0.85)
    place(buf, band(noise(samples(20), rng), 900, 3500) * env_decay(samples(20), 0.8, 5.0), 245.0, 0.24)
    return finalize(buf, -11.5, 16.0)


def paper_undo(rng: np.random.Generator) -> np.ndarray:
    """撤销：纸边弹回，尾端微微上扬。约 130 ms。"""
    n = samples(140)
    buf = np.zeros(n)
    # 弹回
    snap = band(noise(samples(60), rng), 2500, 8000) * env_decay(samples(60), 5.0, 22.0)
    place(buf, snap, 0.0, 1.0)
    place(buf, band(noise(samples(40), rng), 700, 1400) * env_decay(samples(40), 3.0, 12.0), 0.0, 0.15)
    # 尾端上扬：低带淡出、高带淡入，亮度上行但不带音高
    m = samples(80)
    rise = env_bump(m, 30, 44)
    fade = np.linspace(0.0, 1.0, m)
    low_part = band(noise(m, rng), 2000, 5000) * (1.0 - fade)
    high_part = band(noise(m, rng), 4500, 10000) * fade
    place(buf, (low_part + high_part) * rise, 52.0, 0.55)
    return finalize(buf, -11.5, 14.0)


SOUNDS = [
    ("wood_block.wav", "倒木碰撞", wood_block, -11.0),
    ("paper_layer.wav", "切换纸层", paper_layer, -11.0),
    ("plate_press.wav", "压板下沉", plate_press, -11.0),
    ("vine_travel.wav", "藤蔓传导", vine_travel, -11.0),
    ("log_sink.wav", "倒木沉降", log_sink, -11.0),
    ("paper_undo.wav", "撤销", paper_undo, -11.0),
]


# --------------------------------------------------------------------------
# 质检：频谱与包络
# --------------------------------------------------------------------------
def analyse(path: str) -> dict:
    with wave.open(path, "rb") as w:
        sr, n, ch = w.getframerate(), w.getnframes(), w.getnchannels()
        x = np.frombuffer(w.readframes(n), dtype="<i2").astype(np.float64) / 32768.0
    spec = np.abs(np.fft.rfft(x))
    f = np.fft.rfftfreq(len(x), 1.0 / sr)
    centroid = float((spec * f).sum() / spec.sum())
    total = (spec ** 2).sum()
    bands = [(0, 300), (300, 1000), (1000, 3000), (3000, 8000), (8000, 24000)]
    dist = [(spec[(f >= lo) & (f < hi)] ** 2).sum() / total for lo, hi in bands]
    head = int(np.argmax(np.abs(x) > 10 ** (-50 / 20.0) * np.max(np.abs(x))))
    tail_db = 20 * np.log10(max(np.max(np.abs(x[-samples(2):])), 1e-9))
    return {
        "sr": sr,
        "ch": ch,
        "dur_ms": len(x) / sr * 1000.0,
        "peak_db": 20 * np.log10(np.max(np.abs(x))),
        "rms_db": 20 * np.log10(np.sqrt(np.mean(x ** 2))),
        "centroid": centroid,
        "dist": dist,
        "head_ms": head / sr * 1000.0,
        "tail_db": tail_db,
        "peak_at_ms": int(np.argmax(np.abs(x))) / sr * 1000.0,
    }


def write_png(path: str, image: np.ndarray) -> None:
    """最小 PNG 编码器，image 为 HxWx3 的 uint8。"""
    height, width, _ = image.shape
    raw = b"".join(b"\x00" + image[y].tobytes() for y in range(height))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as fh:
        fh.write(png)


def spectrogram(x: np.ndarray, width: int, height: int) -> np.ndarray:
    """对数频率声谱图，0~16 kHz，亮 = 强。"""
    win = 512
    hop = max(len(x) // width, 1)
    frames = []
    for start in range(0, max(len(x) - win, 1), hop):
        seg = x[start:start + win]
        if len(seg) < win:
            seg = np.pad(seg, (0, win - len(seg)))
        frames.append(np.abs(np.fft.rfft(seg * np.hanning(win))))
    if not frames:
        frames = [np.zeros(win // 2 + 1)]
    mag = np.array(frames).T
    f = np.fft.rfftfreq(win, 1.0 / SR)
    target = np.geomspace(60.0, 16000.0, height)
    rows = np.array([np.interp(target, f, mag[:, i]) for i in range(mag.shape[1])]).T
    db = 20 * np.log10(np.maximum(rows, 1e-6))
    db = np.clip((db - db.max() + 70.0) / 70.0, 0.0, 1.0)
    cols = np.clip((np.arange(width) * db.shape[1] / width).astype(int), 0, db.shape[1] - 1)
    db = db[:, cols][::-1]
    return (255 - (db * 255).astype(np.uint8))[:, :, None].repeat(3, axis=2)


def contact_sheet(paths, out_png: str) -> None:
    """每条音效一行：上半波形，下半声谱图。"""
    panel_w, wave_h, spec_h, gap = 300, 60, 110, 6
    rows = len(paths)
    height = rows * (wave_h + spec_h + gap) + gap
    image = np.full((height, panel_w + 2 * gap, 3), 255, dtype=np.uint8)
    for row, path in enumerate(paths):
        with wave.open(path, "rb") as w:
            x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
        top = gap + row * (wave_h + spec_h + gap)
        # 波形
        cols = np.clip((np.arange(panel_w) * len(x) / panel_w).astype(int), 0, len(x) - 1)
        peak = np.max(np.abs(x)) or 1.0
        for cx in range(panel_w):
            seg = x[max(cols[cx] - 2, 0):cols[cx] + 3]
            hi = int((1.0 - np.max(seg) / peak) * (wave_h - 1) / 2)
            lo = int((1.0 - np.min(seg) / peak) * (wave_h - 1) / 2)
            image[top + hi:top + lo + 1, gap + cx] = (40, 90, 160)
        # 声谱图
        image[top + wave_h:top + wave_h + spec_h, gap:gap + panel_w] = spectrogram(x, panel_w, spec_h)
    write_png(out_png, image)


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    sheet_path = None
    if "--sheet" in sys.argv:
        sheet_path = sys.argv[sys.argv.index("--sheet") + 1]
        args = [a for a in args if a != sheet_path]
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = args[0] if args else os.path.normpath(os.path.join(here, "..", "assets", "fold_audio"))
    os.makedirs(out_dir, exist_ok=True)
    rng = np.random.default_rng(20261213)
    paths = []
    print(f"{'文件':<18}{'时长ms':>8}{'峰值dB':>8}{'RMS dB':>8}{'重心Hz':>8}{'峰值@ms':>9}{'头部ms':>8}{'尾dB':>7}")
    for filename, label, maker, _gain in SOUNDS:
        path = os.path.join(out_dir, filename)
        write_wav(path, maker(rng), rng)
        paths.append(path)
        a = analyse(path)
        dist = " ".join(f"{p * 100:4.1f}%" for p in a["dist"])
        print(f"{filename:<18}{a['dur_ms']:8.1f}{a['peak_db']:8.1f}{a['rms_db']:8.1f}{a['centroid']:8.0f}{a['peak_at_ms']:9.1f}{a['head_ms']:8.2f}{a['tail_db']:7.1f}")
        print(f"{'':<18}分带 0-300/300-1k/1k-3k/3k-8k/8k+ : {dist}   ({label})")
    print(f"\n已写入: {out_dir}")
    if sheet_path:
        contact_sheet(paths, sheet_path)
        print(f"声谱图: {sheet_path}")


if __name__ == "__main__":
    main()
