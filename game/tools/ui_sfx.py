"""界面与基础操作音效合成器 —— 按《纸间折影》音效制作清单生成 10 条短音效。

只依赖 numpy。输出单声道 48 kHz、16-bit PCM WAV，头部无多余静音，尾部余弦淡出。
固定随机种子 20261215，同一 numpy 版本下重复运行得到相同文件。

用法（在仓库根目录）:
    python game/tools/ui_sfx.py                      # 写入 game/assets/fold_audio/
    python game/tools/ui_sfx.py <输出目录>           # 写入指定目录
    python game/tools/ui_sfx.py <输出目录> --sheet <png路径>   # 另出声谱图质检图

两个家族:
    棋盘音效 —— paper_lift、fold_invalid。文件峰值 −11.5 dBFS，登记 −11 dB，
      与 forest_sfx.py 的 6 条优先音效同一档。
    界面音效 —— ui_* 8 条。现有界面包 ui_confirm / ui_goal_match / ui_level_clear /
      ui_all_clear 是 48 kHz 立体声、峰值 −1.5~−4.8 dBFS、登记 −9~−15 dB，
      折算后有效峰值 −12.5~−17.8 dBFS，比棋盘音效响一档。
      新文件统一峰值 −6.0 dBFS，登记 −10~−14 dB，落在同一区间。

音高家族:
    现有界面音效的主频落在 C 大调：ui_level_clear 为 261 / 1045 / 1317 / 1566 / 2096 Hz
    （C4 / C6 / E6 / G6 / C7），ui_goal_match 为 1317 / 1759 / 2641 / 3526 Hz（E6 / A6 / E7 / A7）。
    新增的带音高音效全部取 C 大调内的音：ui_hint 用 G5，ui_save_ok 尾音用 C7，
    ui_save_fail 用 C5 → A4，暂停开合用 G5↔A5 滑音。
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
# 界面音效专用工具
# --------------------------------------------------------------------------
def tone(n: int, freq: float, partials, attack_ms: float = 4.0) -> np.ndarray:
    """音高明确的单音。partials = ((倍频, 幅度, 衰减 ms), ...)，高次泛音衰减更快。"""
    t = np.arange(n) / SR
    out = np.zeros(n)
    for mult, amp, decay in partials:
        out += amp * np.exp(-t / (decay / 1000.0)) * np.sin(2.0 * np.pi * freq * mult * t)
    attack = min(samples(attack_ms), n)
    out[:attack] *= np.linspace(0.0, 1.0, attack)
    peak = np.max(np.abs(out))
    return out / peak if peak > 0 else out


def glide(n: int, f_start: float, f_end: float, decay_ms: float, attack_ms: float,
          harmonics=(1.0, 0.22)) -> np.ndarray:
    """音高滑动的短音，用于「音高微升 / 轻落」。"""
    t = np.arange(n) / SR
    freq = f_start * (f_end / f_start) ** np.linspace(0.0, 1.0, n)
    phase = 2.0 * np.pi * np.cumsum(freq) / SR
    out = np.zeros(n)
    for index, amp in enumerate(harmonics):
        out += amp * np.sin((index + 1) * phase)
    env = np.exp(-t / (decay_ms / 1000.0))
    attack = min(samples(attack_ms), n)
    env[:attack] *= np.linspace(0.0, 1.0, attack)
    out *= env
    peak = np.max(np.abs(out))
    return out / peak if peak > 0 else out


def sweep_noise(n: int, f_start: float, f_end: float, q: float, rng: np.random.Generator,
                color: str = "white") -> np.ndarray:
    """时变带通：Chamberlin 状态变量滤波器，截止频率从 f_start 指数滑到 f_end。

    截止频率需低于 SR/6（约 8 kHz），本脚本用到的最高值是 5.2 kHz。
    """
    source = noise(n, rng, color)
    cutoff = f_start * (f_end / f_start) ** np.linspace(0.0, 1.0, n)
    coeff = 2.0 * np.sin(np.pi * np.minimum(cutoff, SR / 6.5) / SR)
    damp = 1.0 / q
    low = band_state = 0.0
    out = np.zeros(n)
    for i in range(n):
        low += coeff[i] * band_state
        high = source[i] - low - damp * band_state
        band_state += coeff[i] * high
        out[i] = band_state
    peak = np.max(np.abs(out))
    return out / peak if peak > 0 else out


def soft_attack(x: np.ndarray, attack_ms: float) -> np.ndarray:
    """给模态加一段线性软起音，让硬敲变成软弹。"""
    attack = min(samples(attack_ms), len(x))
    x = x.copy()
    x[:attack] *= np.linspace(0.0, 1.0, attack)
    return x


# --------------------------------------------------------------------------
# 棋盘音效家族（文件峰值 −11.5 dBFS）
# --------------------------------------------------------------------------
def paper_lift(rng: np.random.Generator) -> np.ndarray:
    """起折摩擦：指腹带起纸角的轻擦声。约 85 ms。"""
    n = samples(95)
    buf = np.zeros(n)
    # 轻擦：亮噪声、升余弦起落，没有硬瞬态
    m = samples(80)
    rub = band(noise(m, rng), 2500, 8000) * env_bump(m, 22, 40) * grain(m, 110.0, 0.55, rng)
    place(buf, rub, 0.0, 1.0)
    # 纸角被带起的轻微弹动：一点中频，避免只剩嘶声
    body = band(noise(samples(50), rng), 450, 1100) * env_bump(samples(50), 12, 30)
    place(buf, body, 4.0, 0.22)
    return finalize(buf, -11.5, 16.0)


def fold_invalid(rng: np.random.Generator) -> np.ndarray:
    """无效折叠：闷而短的软弹，避免警报音。约 75 ms。"""
    n = samples(88)
    buf = np.zeros(n)
    # 闷弹：低中频模态 + 3 ms 软起音，没有亮瞬态，和撞倒木的 wood_block 拉开。
    # 模态压在 230~760 Hz：保住「闷」，但 300 Hz 以上要有足够能量，手机扬声器才放得出来
    thud = soft_attack(modal(samples(58), [230, 350, 520, 760], [15, 12, 9, 6],
                             [0.70, 1.0, 0.65, 0.35], rng), 3.0)
    place(buf, thud, 0.0, 1.0)
    # 弹：30 ms 后一下更轻的回弹
    rebound = soft_attack(modal(samples(40), [250, 380, 560], [11, 8, 6], [1.0, 0.70, 0.35], rng), 2.5)
    place(buf, rebound, 30.0, 0.34)
    # 被压住的纸：闷的中频噪声
    place(buf, band(noise(samples(40), rng, "pink"), 300, 1100) * env_decay(samples(40), 2.5, 9.0), 0.0, 0.38)
    return finalize(buf, -11.5, 14.0)


# --------------------------------------------------------------------------
# 界面音效家族（文件峰值 −6.0 dBFS）
# --------------------------------------------------------------------------
def ui_hint(rng: np.random.Generator) -> np.ndarray:
    """请求提示：柔和的木琴单音 G5，短于目标提示。约 130 ms。"""
    n = samples(135)
    buf = np.zeros(n)
    # 马林巴音条按 1:4:10 调音，基频 G5 = 784 Hz
    note = tone(samples(125), 784.0, ((1.0, 1.0, 58.0), (4.0, 0.20, 20.0), (10.0, 0.06, 7.0)), 2.5)
    place(buf, note, 0.0, 1.0)
    # 琴槌：很轻的一下木质敲击
    place(buf, band(noise(samples(20), rng), 400, 1400) * env_decay(samples(20), 1.0, 4.0), 0.0, 0.14)
    return finalize(buf, -6.0, 20.0)


def ui_restart(rng: np.random.Generator) -> np.ndarray:
    """重来／重开：多页纸快速收拢，轻拍归位。约 290 ms。"""
    n = samples(300)
    buf = np.zeros(n)
    # 收拢：四下越来越密、越来越亮的纸声
    for at, lo, hi, amp, length in [
        (0.0, 1800, 5000, 0.55, 62),
        (48.0, 2200, 6000, 0.70, 58),
        (92.0, 2600, 7000, 0.85, 54),
        (130.0, 3000, 8000, 1.00, 50),
    ]:
        m = samples(length)
        page = band(noise(m, rng), lo, hi) * env_bump(m, 10, 30) * grain(m, 140.0, 0.60, rng)
        place(buf, page, at, amp)
    # 轻拍归位
    place(buf, modal(samples(70), [310, 520, 900], [18, 12, 7], [1.0, 0.55, 0.28], rng), 196.0, 0.75)
    place(buf, band(noise(samples(24), rng), 1500, 5000) * env_decay(samples(24), 0.8, 4.0), 196.0, 0.28)
    return finalize(buf, -6.0, 22.0)


def ui_pause_open(rng: np.random.Generator) -> np.ndarray:
    """暂停菜单打开：纸卡滑入，音高微升。约 150 ms。"""
    n = samples(155)
    buf = np.zeros(n)
    # 滑入：带通中心从 1.8 kHz 升到 4.2 kHz
    m = samples(140)
    slide = sweep_noise(m, 1800.0, 4200.0, 2.2, rng) * env_bump(m, 34, 60) * grain(m, 120.0, 0.40, rng)
    place(buf, slide, 0.0, 1.0)
    # 音高微升：G5 滑到 A5
    place(buf, glide(samples(130), 784.0, 880.0, 70.0, 12.0), 6.0, 0.42)
    return finalize(buf, -6.0, 18.0)


def ui_pause_close(rng: np.random.Generator) -> np.ndarray:
    """暂停菜单关闭：短促滑出，音高轻落。约 125 ms。"""
    n = samples(130)
    buf = np.zeros(n)
    # 滑出：带通中心从 4.2 kHz 落回 1.8 kHz，起音比打开更快
    m = samples(112)
    slide = sweep_noise(m, 4200.0, 1800.0, 2.2, rng) * env_bump(m, 14, 70) * grain(m, 120.0, 0.40, rng)
    place(buf, slide, 0.0, 1.0)
    # 音高轻落：A5 滑回 G5
    place(buf, glide(samples(105), 880.0, 784.0, 52.0, 6.0), 2.0, 0.42)
    return finalize(buf, -6.0, 16.0)


def ui_dialog_click(rng: np.random.Generator) -> np.ndarray:
    """对话框通用点击：干净的小木扣。约 60 ms。"""
    n = samples(64)
    buf = np.zeros(n)
    # 短模态为主，几乎没有噪声，听感干净
    place(buf, modal(samples(55), [620, 1150, 1900, 2800], [12, 9, 6, 4], [1.0, 0.70, 0.40, 0.22], rng), 0.0, 1.0)
    place(buf, band(noise(samples(12), rng), 2000, 6000) * env_decay(samples(12), 0.4, 1.5), 0.0, 0.22)
    return finalize(buf, -6.0, 10.0)


def ui_save_ok(rng: np.random.Generator) -> np.ndarray:
    """保存成功：纸页压平后一点清亮尾音。约 215 ms。"""
    n = samples(225)
    buf = np.zeros(n)
    # 纸页压平：柔和的中高频噪声，没有硬瞬态
    m = samples(60)
    flat = band(noise(m, rng), 1500, 5200) * env_bump(m, 12, 34) * grain(m, 130.0, 0.45, rng)
    place(buf, flat, 0.0, 0.60)
    place(buf, band(noise(samples(30), rng), 300, 800) * env_decay(samples(30), 3.0, 9.0), 0.0, 0.25)
    # 清亮尾音：C7 = 2093 Hz，钟琴式泛音 1 : 2.76 : 5.4
    tail = tone(samples(160), 2093.0, ((1.0, 1.0, 80.0), (2.76, 0.30, 42.0), (5.40, 0.12, 18.0)), 2.0)
    place(buf, tail, 62.0, 0.80)
    return finalize(buf, -6.0, 20.0)


def ui_save_fail(rng: np.random.Generator) -> np.ndarray:
    """保存失败：柔和双音下行，避免刺耳。约 270 ms。"""
    n = samples(280)
    buf = np.zeros(n)
    # C5 → A4，小三度下行；只用基频和很弱的二次谐波，7 ms 软起音
    place(buf, tone(samples(115), 523.25, ((1.0, 1.0, 60.0), (2.0, 0.22, 34.0)), 7.0), 0.0, 0.90)
    place(buf, tone(samples(170), 440.00, ((1.0, 1.0, 85.0), (2.0, 0.20, 42.0)), 7.0), 104.0, 1.0)
    return finalize(buf, -6.0, 24.0)


def ui_guide_page(rng: np.random.Generator) -> np.ndarray:
    """教学卡片翻页：薄纸掀页带短尾。约 150 ms。"""
    n = samples(160)
    buf = np.zeros(n)
    # 掀页：带通从 1.6 kHz 扫到 5.2 kHz，像纸页翻过去
    m = samples(95)
    flip = sweep_noise(m, 1600.0, 5200.0, 1.8, rng) * env_bump(m, 26, 46) * grain(m, 160.0, 0.55, rng)
    place(buf, flip, 0.0, 1.0)
    # 短尾：纸页落下的轻响
    k = samples(60)
    tail = band(noise(k, rng), 2800, 8500) * env_decay(k, 6.0, 16.0) * grain(k, 180.0, 0.50, rng)
    place(buf, tail, 84.0, 0.50)
    return finalize(buf, -6.0, 18.0)


SOUNDS = [
    ("paper_lift.wav", "起折摩擦", paper_lift, -11.0),
    ("fold_invalid.wav", "无效折叠", fold_invalid, -11.0),
    ("ui_hint.wav", "请求提示", ui_hint, -13.0),
    ("ui_restart.wav", "重来／重开", ui_restart, -12.0),
    ("ui_pause_open.wav", "暂停菜单打开", ui_pause_open, -13.0),
    ("ui_pause_close.wav", "暂停菜单关闭", ui_pause_close, -13.0),
    ("ui_dialog_click.wav", "对话框通用点击", ui_dialog_click, -14.0),
    ("ui_save_ok.wav", "保存成功", ui_save_ok, -11.0),
    ("ui_save_fail.wav", "保存失败", ui_save_fail, -10.0),
    ("ui_guide_page.wav", "教学卡片翻页", ui_guide_page, -13.0),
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
    rng = np.random.default_rng(20261215)
    paths = []
    print(f"{'文件':<22}{'时长ms':>8}{'峰值dB':>8}{'RMS dB':>8}{'重心Hz':>8}{'峰值@ms':>9}{'头部ms':>8}{'尾dB':>7}")
    for filename, label, maker, _gain in SOUNDS:
        path = os.path.join(out_dir, filename)
        write_wav(path, maker(rng), rng)
        paths.append(path)
        a = analyse(path)
        dist = " ".join(f"{p * 100:4.1f}%" for p in a["dist"])
        print(f"{filename:<22}{a['dur_ms']:8.1f}{a['peak_db']:8.1f}{a['rms_db']:8.1f}{a['centroid']:8.0f}{a['peak_at_ms']:9.1f}{a['head_ms']:8.2f}{a['tail_db']:7.1f}")
        print(f"{'':<22}分带 0-300/300-1k/1k-3k/3k-8k/8k+ : {dist}   ({label})")
    print(f"\n已写入: {out_dir}")
    if sheet_path:
        contact_sheet(paths, sheet_path)
        print(f"声谱图: {sheet_path}")


if __name__ == "__main__":
    main()
