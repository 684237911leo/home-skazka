"""Одна команда для всех эффектов и частиц (тред 1-15).

Из корня репозитория:
    python3 tools/art/fx_all.py
Пишет assets/sprites/fx/*.png, assets/sprites/fx/fx.json и сцены scenes/fx/<имя>.tscn.
Превью: python3 tools/art/fx_preview.py <папка>.

Формат fx.json:
  effects.<имя>.duration — сколько секунд эффект испускает/крутится (для разовых — длина анимации);
  effects.<имя>.layers   — слои, тип "anim" (полоса кадров), "particles", "glow", "number".
Все смещения в пикселях мира относительно точки FX.spawn (y вниз).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import fx_draw as D  # noqa: E402
from fx_palette import CHIP_MATERIALS  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites", "fx")
SCENES = os.path.join(ROOT, "scenes", "fx")
RES = "res://assets/sprites/fx/"


def save_strip(name, frames):
    w, h = frames[0].size
    s = D.new(w * len(frames), h)
    for i, f in enumerate(frames):
        s.alpha_composite(f, (i * w, 0))
    s.save(os.path.join(OUT, name + ".png"))
    return {"tex": RES + name + ".png", "w": w, "h": h, "frames": len(frames)}


def anim(strip, fps, offset, loop=False):
    d = dict(strip)
    d.update({"type": "anim", "fps": fps, "loop": loop, "offset": offset})
    return d


def parts(strip, **kw):
    d = dict(strip)
    d["type"] = "particles"
    d.update(kw)
    return d


def build():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(SCENES, exist_ok=True)
    E = {}

    # крошки копания: разлёт вверх-в стороны, падают под тяжестью
    for mat in CHIP_MATERIALS:
        st = save_strip("chips_" + mat, D.chips(mat))
        light = mat in ("leaves",)
        E["dig_chips_" + mat] = {"duration": 0.05, "layers": [parts(
            st, frame_mode="random", burst=7, lifetime=[0.35, 0.6],
            angle=[-160, -20], speed=[45, 95], gravity=[0, 260 if light else 420],
            damping=0.6 if light else 0.0, area=[8, 6], blink=0.25)]}

    st = save_strip("block_break", D.block_break())
    E["block_break"] = {"duration": 6 / 16, "layers": [anim(st, 16, [-12, -12])]}

    st = save_strip("land_dust", D.land_dust())
    E["land_dust"] = {"duration": 5 / 16, "layers": [anim(st, 16, [-16, -8])]}

    st = save_strip("step_dust", D.step_dust())
    E["step_dust"] = {"duration": 3 / 12, "layers": [anim(st, 12, [-4, -6])]}

    st = save_strip("hit_spark", D.hit_spark())
    E["hit_spark"] = {"duration": 4 / 20, "layers": [anim(st, 20, [-7, -7])]}

    # цифры урона: атлас и слой "number" (значение и вид — в params)
    D.number_atlas().save(os.path.join(OUT, "numbers.png"))
    E["damage_numbers"] = {"duration": 0.9, "layers": [{
        "type": "number", "tex": RES + "numbers.png", "w": 7, "h": 9,
        "glyphs": D.GLYPH_ORDER, "kinds": D.NUMBER_KINDS,
        "rise": 14, "rise_time": 0.6, "blink": 0.25, "crit_pop": 0.12}]}

    ash = save_strip("ash_grains", D.ash_grains())
    chunk = save_strip("ash_chunks", D.ash_chunks())
    E["zombie_crumble_dust"] = {"duration": 0.9, "layers": [
        parts(ash, frame_mode="random", rate=60, burst=10, lifetime=[0.6, 1.1],
              angle=[-110, -70], speed=[10, 30], gravity=[0, -20], damping=0.8,
              sway=[6, 3.0], area=[14, 40], offset=[0, -22], blink=0.3),
        parts(chunk, frame_mode="random", burst=6, lifetime=[0.4, 0.7],
              angle=[-150, -30], speed=[25, 60], gravity=[0, 380], area=[12, 30],
              offset=[0, -18], blink=0.2)]}

    ember = save_strip("embers", D.embers())
    smoke = save_strip("smoke", D.smoke())
    warm = save_strip("glow_warm", D.glow(32, "#ff9a3a"))
    # факел: пламя рисует 1-05 (объект torch), здесь только искры, дым и свет
    E["torch_fire"] = {"duration": 2.0, "loop": True, "layers": [
        dict(warm, type="glow", center=[0, -12], flicker=0.18, fps=10),
        parts(ember, frame_mode="life", rate=4, lifetime=[0.4, 0.8], angle=[-105, -75],
              speed=[14, 26], gravity=[0, -10], sway=[5, 4.0], area=[3, 1], offset=[0, -10]),
        parts(smoke, frame_mode="life", rate=2.5, lifetime=[0.8, 1.2], angle=[-95, -85],
              speed=[10, 16], gravity=[0, -4], sway=[4, 1.6], area=[2, 1], offset=[0, -14])]}

    st = save_strip("campfire", D.campfire())
    E["campfire"] = {"duration": 2.0, "loop": True, "layers": [
        dict(warm, type="glow", center=[0, -10], flicker=0.18, fps=10, scale=2),
        anim(st, 12, [-12, -24], loop=True),
        parts(ember, frame_mode="life", rate=7, lifetime=[0.5, 0.9], angle=[-110, -70],
              speed=[22, 40], gravity=[0, -12], sway=[8, 3.5], area=[10, 2], offset=[0, -14]),
        parts(smoke, frame_mode="life", rate=3, lifetime=[1.2, 1.7], angle=[-95, -85],
              speed=[12, 18], gravity=[0, -4], sway=[6, 1.3], area=[4, 1], offset=[0, -22])]}

    E["smoke"] = {"duration": 2.0, "loop": True, "layers": [
        parts(smoke, frame_mode="life", rate=3.5, lifetime=[1.4, 2.0], angle=[-96, -84],
              speed=[11, 17], gravity=[6, -3], sway=[5, 1.2], area=[3, 1], blink=0.15)]}

    z = save_strip("sleep_z", D.sleep_z())
    E["sleep_z"] = {"duration": 2.4, "loop": True, "layers": [
        parts(z, frame_mode="life", rate=1.25, lifetime=[1.6, 1.6], angle=[-70, -70],
              speed=[12, 12], sway=[6, 2.0], area=[0, 0], blink=0.2)]}

    st = save_strip("water_splash", D.water_splash())
    E["water_splash"] = {"duration": 6 / 16, "layers": [anim(st, 16, [-8, -12])]}
    st = save_strip("water_stream", D.water_stream())
    E["water_stream"] = {"duration": 1.5, "loop": True, "layers": [anim(st, 16, [0, -1], loop=True)]}

    lv = save_strip("leaves", D.leaves())
    E["leaf_fall"] = {"duration": 0.2, "layers": [
        parts(lv, frame_mode="flip", burst=6, rate=10, lifetime=[1.6, 2.4], angle=[60, 120],
              speed=[4, 12], gravity=[0, 14], damping=0.4, sway=[14, 2.4], area=[28, 16],
              blink=0.2)]}

    st = save_strip("level_up", D.level_up())
    gold = save_strip("glow_gold", D.glow(32, "#ffd23e"))
    E["level_up"] = {"duration": 10 / 20, "layers": [
        dict(gold, type="glow", center=[0, -2], flicker=0.0, fade=True),
        anim(st, 20, [-24, -30])]}

    st = save_strip("pickup_sparkle", D.pickup_sparkle())
    E["pickup_sparkle"] = {"duration": 4 / 16, "layers": [anim(st, 16, [-4, -4])]}

    pb = save_strip("portal_bits", D.portal_bits())
    violet = save_strip("glow_portal", D.glow(32, "#9a5aff"))
    E["portal_sparkles"] = {"duration": 2.0, "loop": True, "layers": [
        dict(violet, type="glow", center=[0, -16], flicker=0.12, fps=6, scale=2),
        parts(pb, frame_mode="random", rate=14, lifetime=[0.7, 1.3], angle=[-120, -60],
              speed=[8, 22], gravity=[0, -8], sway=[8, 2.2], area=[28, 40], blink=0.35)]}

    hb = save_strip("heal_bits", D.heal_bits())
    E["heal"] = {"duration": 0.5, "layers": [
        parts(hb, frame_mode="random", burst=5, rate=8, lifetime=[0.6, 0.9],
              angle=[-100, -80], speed=[18, 30], sway=[4, 3.0], area=[16, 24],
              offset=[0, -20], blink=0.3)]}

    cr = save_strip("crumbs", D.crumbs())
    E["eat_crumbs"] = {"duration": 0.35, "layers": [
        parts(cr, frame_mode="random", burst=5, rate=12, lifetime=[0.35, 0.55],
              angle=[-120, -60], speed=[20, 45], gravity=[0, 380], area=[4, 2], blink=0.25)]}

    data = {
        "version": 1,
        "generator": "tools/art/fx_all.py",
        "shaders": {"hit_flash": "res://assets/shaders/hit_flash.gdshader"},
        "effects": E,
    }
    with open(os.path.join(OUT, "fx.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1, sort_keys=True)
        f.write("\n")

    # сцена на каждый эффект: корень FxEffect с именем эффекта
    for name in E:
        with open(os.path.join(SCENES, name + ".tscn"), "w", encoding="utf-8") as f:
            f.write('[gd_scene load_steps=2 format=3]\n\n'
                    '[ext_resource type="Script" path="res://scripts/fx/fx_effect.gd" id="1_fx"]\n\n'
                    '[node name="%s" type="Node2D"]\n'
                    'script = ExtResource("1_fx")\n'
                    'fx_name = &"%s"\n' % (name, name))
    return data


if __name__ == "__main__":
    d = build()
    print("эффектов:", len(d["effects"]), "->", OUT)
