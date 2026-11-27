#!/usr/bin/env python3
"""
CLI Asset Pipeline for gd-godot-clanbomber:
  1. Hurry-Up / Sudden-Death Track (music_hurry.ogg, 148 BPM) via FluidSynth + FFmpeg
  2. 36 Map Preview Thumbnails from maps/*.map via numpy + ImageMagick
  3. Custom Blender 3D Bomb (custom_bomb.glb) via Blender headless
"""

import os
import shutil
import struct
import subprocess
import wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
MAPS_DIR = ROOT / "maps"
THUMBS_DIR = ROOT / "assets" / "textures" / "map_thumbs"
MUSIC_DIR = ROOT / "assets" / "audio" / "music"
THUMBS_DIR.mkdir(parents=True, exist_ok=True)
MUSIC_DIR.mkdir(parents=True, exist_ok=True)


def _vlq(val: int) -> bytes:
    out = [val & 0x7F]
    val >>= 7
    while val:
        out.append((val & 0x7F) | 0x80)
        val >>= 7
    return bytes(reversed(out))


def _add_note(events: list, ch: int, pitch: int, vel: int, start_tick: int, dur_tick: int) -> None:
    events.append((start_tick, bytes([0x90 | ch, pitch, vel])))
    events.append((start_tick + dur_tick, bytes([0x80 | ch, pitch, 0])))


def _render_midi_loop(out_name: str, bpm: int, bars_count: int, events: list, sf2: str, tpq: int = 480) -> None:
    events.sort(key=lambda e: e[0])
    trk_data = bytearray()
    last_t = 0
    for t, msg in events:
        trk_data.extend(_vlq(t - last_t))
        trk_data.extend(msg)
        last_t = t
    trk_data.extend(_vlq(0) + b"\xFF\x2F\x00")

    header = b"MThd" + struct.pack(">IHHH", 6, 0, 1, tpq)
    track = b"MTrk" + struct.pack(">I", len(trk_data)) + bytes(trk_data)

    tmp_mid = MUSIC_DIR / f"_tmp_{out_name}.mid"
    tmp_wav = MUSIC_DIR / f"_tmp_{out_name}.wav"
    out_ogg = MUSIC_DIR / f"{out_name}.ogg"
    tmp_mid.write_bytes(header + track)

    subprocess.run(
        ["fluidsynth", "-ni", "-R", "1", "-C", "1", "-g", "1.0", "-F", str(tmp_wav), "-r", "44100", sf2, str(tmp_mid)],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )

    data = tmp_wav.read_bytes()
    pos, channels, sr, pcm_bytes = 12, 2, 44100, b""
    while pos + 8 <= len(data):
        cid = data[pos:pos + 4]
        csz = struct.unpack("<I", data[pos + 4:pos + 8])[0]
        chunk = data[pos + 8:pos + 8 + csz]
        if cid == b"fmt ":
            _, channels, sr, _, _, _ = struct.unpack("<HHIIHH", chunk[:16])
        elif cid == b"data":
            pcm_bytes = chunk
        pos += 8 + csz + (csz & 1)

    raw = (np.frombuffer(pcm_bytes, dtype=np.int16).astype(np.float32) / 32767.0).reshape(-1, channels)
    loop_frames = int(round(sr * bars_count * 4 * (60.0 / float(bpm))))
    if len(raw) >= loop_frames * 2:
        raw = raw[loop_frames:loop_frames * 2]
    peak = float(np.max(np.abs(raw)))
    if peak > 1e-4:
        scaled = np.tanh((raw / peak) * 1.3) * 0.88
        out_pcm = np.clip(scaled * 32767.0, -32767, 32767).astype(np.int16)
        with wave.open(str(tmp_wav), "wb") as wf:
            wf.setnchannels(channels)
            wf.setsampwidth(2)
            wf.setframerate(sr)
            wf.writeframes(out_pcm.tobytes())

    subprocess.run(
        ["ffmpeg", "-y", "-i", str(tmp_wav), "-ac", "2", "-c:a", "vorbis", "-strict", "-2", "-b:a", "192k", str(out_ogg)],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    tmp_mid.unlink(missing_ok=True)
    tmp_wav.unlink(missing_ok=True)
    print("  -> Music:", out_ogg.name)


def generate_clanbomber_music() -> None:
    sf2_candidates = [
        "/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls",
        "/opt/homebrew/Cellar/fluid-synth/2.5.4/share/fluid-synth/sf2/VintageDreamsWaves-v2.sf2",
    ]
    sf2 = next((p for p in sf2_candidates if os.path.exists(p)), None)
    if not (shutil.which("fluidsynth") and shutil.which("ffmpeg") and sf2):
        return

    tpq = 480
    bar_len = tpq * 4
    s16 = tpq // 4

    # 1. Menu Theme: "Fuse & Ignition" — Dramatic tactical countdown (116 BPM, 4 bars, D minor)
    ev_m = [
        (0, b"\xFF\x51\x03" + struct.pack(">I", int(60_000_000 / 116))[1:]),
        (0, bytes([0xC0, 61])), (0, bytes([0xC1, 38])), (0, bytes([0xC2, 45])), (0, bytes([0xC3, 49])),  # Brass, Synth Bass, Pizzicato, Dark Strings
        (0, bytes([0xB0, 91, 90])), (0, bytes([0xB2, 91, 65])), (0, bytes([0xB3, 91, 95])), (0, bytes([0xB9, 91, 55])),
    ]
    m_bars = [(38, [50, 53, 57]), (34, [46, 50, 53]), (31, [43, 46, 50]), (33, [45, 49, 52])]  # Dm - Bb - Gm - A7
    m_brass = [(0, 2, 108), (6, 2, 100), (12, 4, 112)]
    for lp in range(2):
        off = lp * 4 * bar_len
        for bi, (root, chd) in enumerate(m_bars):
            t0 = off + bi * bar_len
            # Dark sustained string chord
            for p in chd:
                _add_note(ev_m, 3, p + 12, 74, t0, bar_len - 20)
            # Pulsing bass ostinato
            for s in range(0, 16, 2):
                _add_note(ev_m, 1, root + (12 if s % 4 == 2 else 0), 106 if s % 4 == 0 else 82, t0 + s * s16, s16 + 10)
            # Ticking pizzicato countdown motif
            for s in range(16):
                p = chd[s % len(chd)] + (12 if s % 4 == 0 else 0)
                _add_note(ev_m, 2, p, 84 if s % 2 == 0 else 64, t0 + s * s16, s16 - 10)
            # Dramatic brass stabs
            for s, d, vel in m_brass:
                for p in chd:
                    _add_note(ev_m, 0, p + 12, vel, t0 + s * s16, d * s16 - 15)
            # Ticking bomb percussion
            for s in range(16):
                st = t0 + s * s16
                if s in (0, 6, 8):
                    _add_note(ev_m, 9, 36, 114, st, s16 * 2)
                if s in (4, 12):
                    _add_note(ev_m, 9, 38, 102, st, s16 * 2)
                _add_note(ev_m, 9, 37 if s % 4 == 0 else 42, 84 if s % 2 == 0 else 60, st, s16 // 2)
    _render_midi_loop("music_menu_custom", 116, 4, ev_m, sf2, tpq)

    # 2. Match Theme: "Detonation Protocol" — Dramatic Bomb-Battle Action (138 BPM, 8 bars, E minor)
    ev_g = [
        (0, b"\xFF\x51\x03" + struct.pack(">I", int(60_000_000 / 138))[1:]),
        (0, bytes([0xC0, 81])), (0, bytes([0xC1, 38])), (0, bytes([0xC2, 61])), (0, bytes([0xC3, 49])),  # Saw Lead, Synth Bass, Brass Section, Strings
        (0, bytes([0xB0, 91, 80])), (0, bytes([0xB2, 91, 85])), (0, bytes([0xB3, 91, 80])), (0, bytes([0xB9, 91, 60])),
    ]
    g_bars = [
        (40, [52, 55, 59]), (36, [48, 52, 55]), (38, [50, 54, 57]), (35, [47, 51, 54]),  # Em - C - D - B7
        (40, [52, 55, 59]), (43, [55, 59, 62]), (33, [45, 48, 52]), (35, [47, 51, 54]),  # Em - G - Am - B7
    ]
    g_lead = [(0, 0, 3), (3, 1, 3), (6, 2, 2), (8, 0, 2), (10, 2, 2), (12, 1, 4)]
    for lp in range(2):
        off = lp * 8 * bar_len
        for bi, (root, chd) in enumerate(g_bars):
            t0 = off + bi * bar_len
            if bi in (0, 4):
                _add_note(ev_g, 9, 49, 108, t0, bar_len)  # Crash on section start
            for p in chd:
                _add_note(ev_g, 3, p + 12, 68, t0, bar_len - 20)
            for s in range(16):
                st = t0 + s * s16
                _add_note(ev_g, 1, root + (12 if s % 4 == 2 else 0), 114 if s % 4 == 0 else 86, st, s16 - 10)
                if s in (0, 6, 8, 10):
                    _add_note(ev_g, 9, 36, 120, st, s16 * 2)
                if s in (4, 12):
                    _add_note(ev_g, 9, 38, 116, st, s16 * 2)
                _add_note(ev_g, 9, 46 if s % 4 == 2 else 42, 80 if s % 2 == 0 else 58, st, s16 // 2)
            # Dramatic brass stabs
            for s in [0, 6, 12]:
                for p in chd:
                    _add_note(ev_g, 2, p + 12, 96, t0 + s * s16, s16 * 2)
            # Urgent minor-key battle motif
            for s, idx, d in g_lead:
                oct_up = 24 if (bi % 2 == 1 and s >= 8) else 12
                _add_note(ev_g, 0, chd[idx] + oct_up, 102, t0 + s * s16, d * s16 - 15)
    _render_midi_loop("music_game_custom", 138, 8, ev_g, sf2, tpq)

    # 3. Hurry-Up Theme: "Critical Fuse" (154 BPM, 4 bars, D minor escalating)
    bpm = 154
    ev_h = [
        (0, b"\xFF\x51\x03" + struct.pack(">I", int(60_000_000 / bpm))[1:]),
        (0, bytes([0xC0, 81])), (0, bytes([0xC1, 38])), (0, bytes([0xC2, 62])),
        (0, bytes([0xB0, 91, 80])), (0, bytes([0xB2, 91, 75])), (0, bytes([0xB9, 91, 50])),
    ]
    h_bars = [(38, [62, 65, 69]), (34, [58, 62, 65]), (36, [60, 64, 67]), (33, [57, 61, 64])]
    for lp in range(2):
        off = lp * 4 * bar_len
        for bi, (root, chd) in enumerate(h_bars):
            t0 = off + bi * bar_len
            for s in range(16):
                st = t0 + s * s16
                _add_note(ev_h, 1, root + (12 if s % 2 == 1 else 0), 114 if s % 4 == 0 else 88, st, s16 - 10)
                if s % 4 == 0:
                    _add_note(ev_h, 9, 36, 122, st, s16 * 2)
                if s in (4, 12):
                    _add_note(ev_h, 9, 38, 118, st, s16 * 2)
                _add_note(ev_h, 9, 42, 84 if s % 2 == 0 else 60, st, s16 // 2)
            for s in [0, 3, 6, 8, 11, 14]:
                _add_note(ev_h, 0, chd[s % len(chd)] + 12, 110, t0 + s * s16, s16 * 2)
            for s in [0, 6, 12]:
                for p in chd:
                    _add_note(ev_h, 2, p, 94, t0 + s * s16, s16 * 2)
    _render_midi_loop("music_hurry", bpm, 4, ev_h, sf2, tpq)


def generate_map_thumbnails() -> None:
    if not shutil.which("magick"):
        return
    palette = {
        "*": (90, 96, 112),    # Stone Wall
        "+": (184, 120, 56),   # Breakable Box
        "-": (42, 46, 56),     # Void / Abyss
        " ": (58, 128, 72),    # Walkable Floor
        "o": (220, 60, 50),    # Map Bomb
        "^": (70, 160, 220), "v": (70, 160, 220), "<": (70, 160, 220), ">": (70, 160, 220),
    }
    count = 0
    for map_file in sorted(MAPS_DIR.glob("*.map")):
        lines = map_file.read_text(encoding="utf-8", errors="ignore").splitlines()
        if len(lines) < 3:
            continue
        grid_lines = lines[2:15]
        h = len(grid_lines)
        w = max(len(r) for r in grid_lines)
        rgb = np.zeros((h, w, 3), dtype=np.uint8)
        for y, row in enumerate(grid_lines):
            for x in range(w):
                ch = row[x] if x < len(row) else "-"
                if ch in "01234567":
                    rgb[y, x] = (255, 220, 40)  # Player Spawn Gold
                else:
                    rgb[y, x] = palette.get(ch, (58, 128, 72))
        tmp_ppm = THUMBS_DIR / "_tmp_map.ppm"
        out_png = THUMBS_DIR / (map_file.stem + ".png")
        tmp_ppm.write_bytes(f"P6\n{w} {h}\n255\n".encode("ascii") + rgb.tobytes())
        subprocess.run(["magick", str(tmp_ppm), "-filter", "Point", "-resize", "136x104!", str(out_png)], check=True)
        tmp_ppm.unlink(missing_ok=True)
        count += 1
    print(f"  -> Generated {count} map thumbnails in map_thumbs/")


def generate_blender_bomb() -> None:
    blender_bin = shutil.which("blender") or ("/Applications/Blender.app/Contents/MacOS/Blender" if os.path.exists("/Applications/Blender.app/Contents/MacOS/Blender") else None)
    script = Path(__file__).resolve().parent / "blender_gen_assets.py"
    if blender_bin and script.exists():
        subprocess.run([blender_bin, "--background", "--python", str(script)], check=True, stdout=subprocess.DEVNULL)


def main() -> None:
    print("[1/3] Generating ClanBomber Celtic/Highland tracks via FluidSynth + FFmpeg...")
    generate_clanbomber_music()
    print("[2/3] Generating 36 map preview thumbnails via numpy + ImageMagick...")
    generate_map_thumbnails()
    print("[3/3] Generating custom_bomb.glb via Blender headless...")
    generate_blender_bomb()
    print("ClanBomber asset pipeline complete!")


if __name__ == "__main__":
    main()
