"""三主题裁刀音效合成器 —— 按《纸间折影》音效制作清单生成 3 条主题裁剪声。

只依赖 numpy。输出单声道 48 kHz、16-bit PCM WAV，头部无多余静音，尾部余弦淡出。
固定随机种子 20261214，同一 numpy 版本下重复运行得到相同文件。

用法（在仓库根目录）:
    python game/tools/theme_cutter_sfx.py                      # 写入 game/assets/fold_audio/
    python game/tools/theme_cutter_sfx.py <输出目录>           # 写入指定目录
    python game/tools/theme_cutter_sfx.py <输出目录> --sheet <png路径>   # 另出声谱图质检图

设计依据:
    三条音效在裁剪落定时按主题选一条，替代现有的通用裁剪声 paper_cut.wav。
    现有 paper_cut.wav 重心 6757 Hz、94.7% 能量在 3 kHz 以上，是一条纯亮噪声。
    三条变体要在同一个「纸」的家族里各自立住：
      森林 = 捕兽夹咬合（金属夹齿、弹簧回震）+ 纸纤维断裂，对照现有裁切声突出咬合感；
      海洋 = 圆润贝壳轻碰（软起音模态）+ 一颗上滑水泡，短尾，不铺浪声；
      天空 = 细小电火花（极短脉冲串）+ 纸片脆裂，压住高频与低频，不做长雷鸣。

画面时序（见 theme_cutter.gd 与 board_view.gd）:
    主题裁刀在落定后的反馈阶段播放，全程 0.34 秒，phase 由 0 走到 1。
    closing = smoothstep(0.05,0.42,phase) * (1 - smoothstep(0.62,1.0,phase))，
    帧号 = roundi(closing * 2)。帧号到 2 即夹口完全合拢、贝壳闭合、闪电击中纸角，
    对应 phase 约 0.30，即落定后约 100 ms。接入说明见 design-assets/forest/sfx-integration.md。
"""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np

from forest_sfx import (
    SR,
    analyse,
    band,
    contact_sheet,
    env_bump,
    env_decay,
    finalize,
    grain,
    modal,
    noise,
    place,
    samples,
    write_wav,
)


# --------------------------------------------------------------------------
# 主题裁刀专用工具
# --------------------------------------------------------------------------
def bubble(n: int, f0: float, f1: float, rise_ms: float, decay_ms: float) -> np.ndarray:
    """水泡：音高由 f0 上滑到 f1 的衰减正弦，接近 Minnaert 气泡的收缩过程。"""
    t = np.arange(n) / SR
    freq = f0 + (f1 - f0) * (1.0 - np.exp(-t / (rise_ms / 1000.0)))
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    env = np.exp(-t / (decay_ms / 1000.0))
    attack = min(samples(2.0), n)
    env[:attack] *= np.linspace(0.0, 1.0, attack)
    return np.sin(phase) * env


def spark(n: int, rate_hz: float, rng: np.random.Generator, lo: float, hi: float) -> np.ndarray:
    """电火花：一串极短的噪声脉冲，位置与幅度随机，带通后形成细碎的电流噼啪。"""
    buf = np.zeros(n)
    count = max(int(round(n / SR * rate_hz)), 1)
    for _ in range(count):
        length = samples(rng.uniform(0.5, 1.8))
        position = int(rng.integers(0, max(n - length, 1)))
        burst = rng.standard_normal(length) * np.exp(-np.arange(length) / (length / 3.0))
        end = min(position + length, n)
        buf[position:end] += burst[: end - position] * rng.uniform(0.35, 1.0)
    return band(buf, lo, hi)


def soft_attack(x: np.ndarray, attack_ms: float) -> np.ndarray:
    """给模态加一段线性软起音，让硬敲变成圆润的轻碰。"""
    attack = min(samples(attack_ms), len(x))
    x = x.copy()
    x[:attack] *= np.linspace(0.0, 1.0, attack)
    return x


# --------------------------------------------------------------------------
# 三条主题裁刀音效
# --------------------------------------------------------------------------
def cut_forest(rng: np.random.Generator) -> np.ndarray:
    """咔嚓夹：两片钢齿撞合，止扣落下，弹簧短促回震。"""
    n = samples(150)
    buf = np.zeros(n)
    # The contact cue already fires on the closed frame. Keep the attack there.
    place(buf, modal(samples(40), [342, 733], [11, 6], [1.0, 0.67], rng), 0, 0.86)
    place(buf, modal(samples(90), [1170, 1747, 2840, 3936, 5610], [24, 19, 27, 14, 9],
                     [0.48, 0.64, 1, 0.68, 0.36], rng), 1.5, 0.95)
    place(buf, band(noise(samples(26), rng), 840, 7300) * env_decay(samples(26), 0.2, 5), 0, 1.0)
    m = samples(78)
    tear = band(noise(m, rng), 2300, 7800) * env_decay(m, 1.0, 14) * grain(m, 190, 0.80, rng)
    place(buf, tear, 2, 0.42)

    # Separate seed so changes to the latch never shift the shell or lightning.
    steel = np.random.default_rng(491)
    for at, weight in [(5, 0.62), (29, 0.87), (39, 0.35), (57, 0.15)]:
        pop = band(noise(samples(20), steel), 480, 5800)
        place(buf, pop * env_decay(len(pop), 0.15, 3.6), at, weight)
        latch = modal(samples(86), [466, 924, 1931, 3212, 5050],
                      [11, 13, 22, 19, 10], [1, .84, .5, .61, .41], steel)
        place(buf, soft_attack(latch, .3), at, weight)
    spring = modal(n, [1385, 1412, 2407, 3825, 3850], [43, 37, 32, 27, 32],
                   [.54, .5, .66, .71, .54], steel)
    place(buf, soft_attack(spring, 1.5), 7, .59)
    return finalize(np.tanh(buf * .78), -10.0, 17)


def cut_ocean(rng: np.random.Generator) -> np.ndarray:
    """吞纸贝：圆润的贝壳轻碰，跟一颗水泡。约 175 ms。"""
    n = samples(185)
    buf = np.zeros(n)
    # 贝壳闭合：模态偏圆润，2 ms 软起音，避免变成硬敲
    shell = soft_attack(modal(samples(110), [760, 1280, 1960, 2900], [34, 24, 15, 9],
                              [1.00, 0.75, 0.45, 0.22], rng), 2.0)
    place(buf, shell, 0.0, 1.0)
    # 贝壳内的空腔：一点暖中频，让轻碰有厚度
    place(buf, band(noise(samples(50), rng, "pink"), 250, 700) * env_decay(samples(50), 3.0, 14.0), 0.0, 0.28)
    # 轻碰瞬态：高频压到 4.2 kHz 以下，保持圆润
    place(buf, band(noise(samples(26), rng), 1200, 4200) * env_decay(samples(26), 1.2, 4.0), 0.0, 0.24)
    # 纸被吞入：很轻的一层纸面摩擦，保住「裁纸」的辨识度，但不让它盖过贝壳的圆润
    m = samples(44)
    slip = band(noise(m, rng), 2000, 6000) * env_decay(m, 4.0, 11.0) * grain(m, 150.0, 0.50, rng)
    place(buf, slip, 1.0, 0.55)
    # 一颗水泡：音高上滑的衰减正弦，短尾，不铺浪声
    place(buf, bubble(samples(72), 620.0, 1280.0, 26.0, 40.0), 70.0, 0.55)
    return finalize(buf, -11.5, 16.0)


def cut_sky(rng: np.random.Generator) -> np.ndarray:
    """碎纸雷云：细小电火花加纸片脆裂声。约 160 ms。"""
    n = samples(170)
    buf = np.zeros(n)
    # 闪电击中纸角：短促的电流爆裂
    place(buf, band(noise(samples(30), rng), 2500, 9000) * env_decay(samples(30), 0.4, 5.0), 0.0, 0.70)
    # 电火花：极短脉冲串，高频压到 9 kHz 以内
    m = samples(90)
    zap = spark(m, 700.0, rng, 3500, 9000) * env_decay(m, 1.0, 26.0)
    place(buf, zap, 2.0, 0.60)
    # 纸片脆裂：三下递减的短亮噪声
    for at, gain in [(12.0, 0.85), (33.0, 0.62), (57.0, 0.42)]:
        k = samples(34)
        crack = band(noise(k, rng), 2600, 8000) * env_decay(k, 0.5, 7.0) * grain(k, 240.0, 0.70, rng)
        place(buf, crack, at, gain)
    # 一点分量：极短的低中频闷击，只给重量，不做长雷鸣。模态压在 300 Hz 以上，避免低频堆积
    place(buf, modal(samples(60), [310, 470], [12, 8], [1.0, 0.60], rng), 0.0, 0.14)
    # 峰值比海洋那条高 1.5 dB：火花是极短的脉冲串，不补一点整体会显得比现有裁切声弱
    return finalize(buf, -10.0, 14.0)


SOUNDS = [
    ("cut_forest.wav", "咔嚓夹", cut_forest, -11.0),
    ("cut_ocean.wav", "吞纸贝", cut_ocean, -11.0),
    ("cut_sky.wav", "碎纸雷云", cut_sky, -11.0),
]


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    sheet_path = None
    if "--sheet" in sys.argv:
        sheet_path = sys.argv[sys.argv.index("--sheet") + 1]
        args = [a for a in args if a != sheet_path]
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = args[0] if args else os.path.normpath(os.path.join(here, "..", "assets", "fold_audio"))
    os.makedirs(out_dir, exist_ok=True)
    rng = np.random.default_rng(20261214)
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
