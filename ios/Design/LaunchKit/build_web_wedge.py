#!/usr/bin/env python3
"""
Builds a 100% self-contained interactive browser flip-clock Pomodoro web wedge
at Design/LaunchKit/web-timer-wedge.html — ready to drop onto tick-and-kin.theory-a.com
as a zero-CAC SEO & try-before-you-download funnel.
"""
import base64
import json
import subprocess
import tempfile
from pathlib import Path

IOS_ROOT = Path("/Users/davidjiang/Documents/GitHub/whaleTimer/ios")
CATALOG = IOS_ROOT / "Banke/Assets.xcassets"
VOICES = IOS_ROOT / "Banke/Audio/Voices/en"
CHIME = IOS_ROOT / "Banke/completion.wav"
OUT_HTML = IOS_ROOT / "Design/LaunchKit/web-timer-wedge.html"


def file_to_data_uri(path: Path, mime: str) -> str:
    return f"data:{mime};base64,{base64.b64encode(path.read_bytes()).decode('ascii')}"


def room_jpg_uri(asset_name: str) -> str:
    src = CATALOG / f"{asset_name}.imageset/room.png"
    with tempfile.NamedTemporaryFile(suffix=".jpg", delete=False) as tf:
        tmp = Path(tf.name)
    try:
        subprocess.run(
            ["sips", "-s", "format", "jpeg", "-s", "formatOptions", "84", "-Z", "1280", str(src), "--out", str(tmp)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return file_to_data_uri(tmp, "image/jpeg")
    finally:
        tmp.unlink(missing_ok=True)


def crop_pose_png_uri(sprite_asset: str, cell_idx: int) -> str:
    """Crops 2x2 pose sheet (0=TL idle, 1=TR focus, 2=BL rest, 3=BR happy) preserving alpha."""
    src = CATALOG / f"{sprite_asset}.imageset/poses.png"
    col = cell_idx % 2
    row = cell_idx // 2
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp = Path(tf.name)
    try:
        subprocess.run(
            [
                "/opt/homebrew/bin/ffmpeg",
                "-nostdin", "-y", "-loglevel", "error",
                "-i", str(src),
                "-vf", f"crop=iw/2:ih/2:{col}*iw/2:{row}*ih/2,scale=540:-1",
                str(tmp),
            ],
            check=True,
        )
        return file_to_data_uri(tmp, "image/png")
    finally:
        tmp.unlink(missing_ok=True)


def icon_uri() -> str:
    src = CATALOG / "AppIcon.appiconset/icon.png"
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp = Path(tf.name)
    try:
        subprocess.run(
            ["sips", "-s", "format", "png", "-Z", "128", str(src), "--out", str(tmp)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return file_to_data_uri(tmp, "image/png")
    finally:
        tmp.unlink(missing_ok=True)


def main():
    chime_uri = file_to_data_uri(CHIME, "audio/wav")
    app_icon = icon_uri()

    worlds = [
        {
            "id": "mochi",
            "name": "Mochi",
            "world": "Sunny Window",
            "greetingText": "A little company. A little progress.",
            "completeText": "Well done! Time for a little break.",
            "room": room_jpg_uri("duo-room-window"),
            "poses": {
                "idle": crop_pose_png_uri("duo-sprite-mochi", 0),
                "focus": crop_pose_png_uri("duo-sprite-mochi", 1),
                "rest": crop_pose_png_uri("duo-sprite-mochi", 2),
                "happy": crop_pose_png_uri("duo-sprite-mochi", 3),
            },
            "audio": {
                "greeting": file_to_data_uri(VOICES / "mochi/greeting.m4a", "audio/mp4"),
                "go": file_to_data_uri(VOICES / "mochi/go.m4a", "audio/mp4"),
                "complete": file_to_data_uri(VOICES / "mochi/focusComplete.m4a", "audio/mp4"),
            },
            "theme": {
                "topA": "#233b5d", "topB": "#34567d",
                "botA": "#294363", "botB": "#395d83",
                "seam": "#10213a", "hinge": "#8bbcd4", "digit": "#eef9ff", "sep": "#536e91",
                "accent": "#233b5d", "accentText": "#eef9ff",
            },
        },
        {
            "id": "jun",
            "name": "Jun",
            "world": "Midnight Café",
            "greetingText": "The café is open. Take your time.",
            "completeText": "Well done! Time for a little break.",
            "room": room_jpg_uri("duo-room-cafe"),
            "poses": {
                "idle": crop_pose_png_uri("duo-sprite-jun", 0),
                "focus": crop_pose_png_uri("duo-sprite-jun", 1),
                "rest": crop_pose_png_uri("duo-sprite-jun", 2),
                "happy": crop_pose_png_uri("duo-sprite-jun", 3),
            },
            "audio": {
                "greeting": file_to_data_uri(VOICES / "jun/greeting.m4a", "audio/mp4"),
                "go": file_to_data_uri(VOICES / "jun/go.m4a", "audio/mp4"),
                "complete": file_to_data_uri(VOICES / "jun/focusComplete.m4a", "audio/mp4"),
            },
            "theme": {
                "topA": "#382e32", "topB": "#604744",
                "botA": "#493739", "botB": "#68504b",
                "seam": "#262333", "hinge": "#e4b27d", "digit": "#ffecd0", "sep": "#946b52",
                "accent": "#493739", "accentText": "#ffecd0",
            },
        },
        {
            "id": "maris",
            "name": "Maris",
            "world": "Dawn Patrol",
            "greetingText": "Let’s find a little light together.",
            "completeText": "Well done! Time for a little break.",
            "room": room_jpg_uri("duo-room-harbor"),
            "poses": {
                "idle": crop_pose_png_uri("duo-sprite-maris", 0),
                "focus": crop_pose_png_uri("duo-sprite-maris", 1),
                "rest": crop_pose_png_uri("duo-sprite-maris", 2),
                "happy": crop_pose_png_uri("duo-sprite-maris", 3),
            },
            "audio": {
                "greeting": file_to_data_uri(VOICES / "wisp/greeting.m4a", "audio/mp4"),
                "go": file_to_data_uri(VOICES / "wisp/go.m4a", "audio/mp4"),
                "complete": file_to_data_uri(VOICES / "wisp/focusComplete.m4a", "audio/mp4"),
            },
            "theme": {
                "topA": "#16433f", "topB": "#29675e",
                "botA": "#20524c", "botB": "#36796c",
                "seam": "#103632", "hinge": "#ffbf87", "digit": "#fff4dc", "sep": "#457e70",
                "accent": "#16433f", "accentText": "#fff4dc",
            },
        },
    ]

    html_doc = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Tick &amp; Kin — Cozy Flip-Clock Pomodoro Timer</title>
<meta name="description" content="A calm flip-clock Pomodoro study timer with illustrated companions and gentle voices. Free, offline, zero ads, zero subscriptions.">
<style>
  :root {{
    --top-a: #16433f; --top-b: #29675e;
    --bot-a: #20524c; --bot-b: #36796c;
    --seam: #103632; --hinge: #ffbf87; --digit: #fff4dc; --sep: #457e70;
    --accent: #16433f; --accent-text: #fff4dc;
    --ink: #14383f; --ink-soft: #4e696d;
  }}
  * {{ box-sizing: border-box; }}
  html, body {{ margin: 0; padding: 0; min-height: 100%; }}
  body {{
    font: 15px/1.5 -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", system-ui, sans-serif;
    color: var(--ink);
    background: #f9efe1;
    display: flex;
    flex-direction: column;
    min-height: 100vh;
    overflow-x: hidden;
  }}
  .stage-bg {{
    position: fixed; inset: 0; z-index: -2;
    background-size: cover; background-position: center 62%;
    transition: background-image 0.45s ease;
  }}
  .stage-veil {{
    position: fixed; inset: 0; z-index: -1;
    background: linear-gradient(180deg, rgba(255,248,236,0.72) 0%, rgba(255,248,236,0.16) 44%, rgba(255,244,228,0.78) 100%);
  }}
  header.nav {{
    display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between;
    gap: 12px; max-width: 960px; width: 100%; margin: 16px auto 0; padding: 0 18px;
  }}
  .brand-pill {{
    display: inline-flex; align-items: center; gap: 10px;
    background: rgba(255,250,240,0.92); backdrop-filter: blur(10px);
    border: 1px solid rgba(255,255,255,0.85); border-radius: 999px;
    padding: 6px 16px 6px 8px; box-shadow: 0 8px 24px rgba(18,45,52,0.10);
  }}
  .brand-pill img {{ width: 32px; height: 32px; border-radius: 8px; }}
  .brand-pill strong {{ font: 700 15px/1 Georgia, serif; letter-spacing: -0.01em; }}
  .brand-pill span {{ font-size: 12px; color: var(--ink-soft); }}
  .world-switcher {{
    display: inline-flex; gap: 6px;
    background: rgba(255,250,240,0.88); backdrop-filter: blur(10px);
    border: 1px solid rgba(255,255,255,0.85); border-radius: 999px;
    padding: 5px; box-shadow: 0 8px 24px rgba(18,45,52,0.10);
  }}
  .world-btn {{
    border: none; background: transparent; color: var(--ink-soft);
    border-radius: 999px; padding: 7px 14px; font: 600 13px/1 inherit; cursor: pointer;
    transition: all 0.16s ease;
  }}
  .world-btn.active {{ background: var(--accent); color: var(--accent-text); }}
  .sound-btn {{
    border: 1px solid rgba(255,255,255,0.85); background: rgba(255,250,240,0.92);
    color: var(--ink); border-radius: 999px; padding: 8px 14px; font: 600 13px/1 inherit;
    cursor: pointer; box-shadow: 0 8px 24px rgba(18,45,52,0.10);
  }}
  main.center {{
    flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center;
    padding: 16px 18px 22px; max-width: 720px; width: 100%; margin: 0 auto;
  }}
  .bubble {{
    background: rgba(255,252,245,0.95); border: 1px solid rgba(255,255,255,0.9);
    border-radius: 999px; padding: 9px 20px; font: 600 14px/1.3 inherit; color: var(--ink);
    box-shadow: 0 10px 26px rgba(18,45,52,0.14);
    margin-bottom: 10px; min-height: 38px; transition: opacity 0.25s ease, transform 0.25s ease;
  }}
  .companion-stage {{
    height: 230px; display: flex; align-items: flex-end; justify-content: center;
    margin-bottom: -14px; position: relative; z-index: 2; pointer-events: none;
  }}
  .companion-stage img {{
    height: 220px; width: auto; object-fit: contain;
    filter: drop-shadow(0 12px 18px rgba(14,38,42,0.28));
    animation: gentleBob 3.4s ease-in-out infinite;
    pointer-events: auto; cursor: pointer;
  }}
  @keyframes gentleBob {{
    0%, 100% {{ transform: translateY(0); }}
    50% {{ transform: translateY(-6px); }}
  }}
  .clock-card {{
    width: 100%; max-width: 560px;
    background: rgba(255,250,240,0.94); backdrop-filter: blur(12px);
    border: 1px solid rgba(255,255,255,0.9); border-radius: 28px;
    padding: 26px 24px 22px;
    box-shadow: 0 18px 46px rgba(16,42,48,0.18);
    text-align: center;
  }}
  .mode-line {{
    display: flex; align-items: center; justify-content: space-between;
    font: 700 11.5px/1 ui-monospace, SFMono-Regular, Menlo, monospace;
    letter-spacing: 0.08em; text-transform: uppercase; color: var(--ink-soft);
    margin-bottom: 16px; padding: 0 6px;
  }}
  .flip-row {{
    display: flex; align-items: center; justify-content: center; gap: 10px;
    margin-bottom: 20px; user-select: none;
  }}
  .tile {{
    position: relative; width: 92px; height: 118px; border-radius: 15px;
    overflow: hidden; box-shadow: 0 10px 22px rgba(14,36,42,0.24);
    background: var(--seam);
  }}
  .tile-top, .tile-bot {{
    position: absolute; left: 0; right: 0; height: 50%;
  }}
  .tile-top {{ top: 0; background: linear-gradient(180deg, var(--top-a), var(--top-b)); }}
  .tile-bot {{ bottom: 0; background: linear-gradient(180deg, var(--bot-a), var(--bot-b)); }}
  .tile-digit {{
    position: absolute; inset: 0; display: flex; align-items: center; justify-content: center;
    font: 800 72px/1 ui-rounded, "SF Pro Rounded", -apple-system, system-ui, sans-serif;
    color: var(--digit); z-index: 2;
  }}
  .tile.flipping .tile-digit {{ animation: digitPop 0.24s ease; }}
  @keyframes digitPop {{
    0% {{ transform: scaleY(1); }}
    45% {{ transform: scaleY(0.18); }}
    100% {{ transform: scaleY(1); }}
  }}
  .tile-seam {{
    position: absolute; left: 0; right: 0; top: calc(50% - 1.5px); height: 3px;
    background: var(--seam); opacity: 0.85; z-index: 3;
  }}
  .tile-hinge-l, .tile-hinge-r {{
    position: absolute; top: calc(50% - 7px); width: 5px; height: 14px;
    border-radius: 2px; background: var(--hinge); z-index: 4;
  }}
  .tile-hinge-l {{ left: 5px; }}
  .tile-hinge-r {{ right: 5px; }}
  .colon {{
    display: flex; flex-direction: column; gap: 18px; padding: 0 2px;
  }}
  .colon span {{
    width: 11px; height: 11px; border-radius: 50%; background: var(--sep);
  }}
  .presets {{
    display: flex; flex-wrap: wrap; justify-content: center; gap: 7px; margin-bottom: 16px;
  }}
  .preset-btn {{
    border: 1px solid rgba(20,56,63,0.14); background: rgba(255,255,255,0.75);
    color: var(--ink); border-radius: 999px; padding: 6px 13px;
    font: 600 13px/1 inherit; cursor: pointer;
  }}
  .preset-btn.active {{ background: var(--accent); color: var(--accent-text); border-color: var(--accent); }}
  .controls {{ display: flex; gap: 10px; justify-content: center; align-items: center; }}
  .btn-main {{
    border: none; border-radius: 14px; padding: 13px 32px;
    background: var(--accent); color: var(--accent-text);
    font: 700 15px/1 inherit; cursor: pointer; min-width: 170px;
    box-shadow: 0 8px 20px rgba(16,54,50,0.22); transition: transform 0.1s ease;
  }}
  .btn-main:active {{ transform: scale(0.98); }}
  .btn-ghost {{
    border: 1px solid rgba(20,56,63,0.18); border-radius: 14px; padding: 13px 18px;
    background: rgba(255,255,255,0.8); color: var(--ink); font: 600 14px/1 inherit; cursor: pointer;
  }}
  .kbd-hint {{ margin-top: 12px; font-size: 12px; color: var(--ink-soft); }}
  footer.upsell {{
    max-width: 820px; width: calc(100% - 36px); margin: 0 auto 20px;
    background: rgba(255,250,240,0.92); backdrop-filter: blur(10px);
    border: 1px solid rgba(255,255,255,0.88); border-radius: 18px;
    padding: 14px 18px; display: flex; flex-wrap: wrap; align-items: center;
    justify-content: space-between; gap: 12px;
    box-shadow: 0 10px 28px rgba(16,42,48,0.12);
  }}
  .upsell p {{ margin: 0; font-size: 13.5px; color: var(--ink-soft); max-width: 520px; }}
  .upsell strong {{ color: var(--ink); }}
  .cta-link {{
    display: inline-block; text-decoration: none;
    background: #16433f; color: #fff4dc; border-radius: 999px;
    padding: 10px 18px; font: 700 13.5px/1 inherit; white-space: nowrap;
  }}
  @media (max-width: 520px) {{
    .tile {{ width: 66px; height: 88px; }}
    .tile-digit {{ font-size: 52px; }}
    .companion-stage {{ height: 180px; }}
    .companion-stage img {{ height: 170px; }}
  }}
</style>
</head>
<body>
  <div class="stage-bg" id="stageBg"></div>
  <div class="stage-veil"></div>

  <header class="nav">
    <div class="brand-pill">
      <img src="{app_icon}" alt="Tick & Kin">
      <strong>Tick &amp; Kin</strong>
    </div>
    <div class="world-switcher" id="worldSwitcher">
      <button type="button" class="world-btn" data-world="mochi">Mochi · Window</button>
      <button type="button" class="world-btn" data-world="jun">Jun · Café</button>
      <button type="button" class="world-btn active" data-world="maris">Maris · Harbor</button>
    </div>
    <button type="button" class="sound-btn" id="soundBtn">🔊 Voices On</button>
  </header>

  <main class="center">
    <div class="bubble" id="bubble">“Let’s find a little light together.”</div>
    <div class="companion-stage">
      <img id="spriteImg" alt="Focus companion">
    </div>
    <section class="clock-card">
      <div class="mode-line">
        <span id="statusLabel">READY TO FOCUS</span>
        <span id="worldLabel">DAWN PATROL</span>
      </div>
      <div class="flip-row" aria-live="off">
        <div class="tile" id="t0"><div class="tile-top"></div><div class="tile-bot"></div><div class="tile-digit">2</div><div class="tile-seam"></div><div class="tile-hinge-l"></div><div class="tile-hinge-r"></div></div>
        <div class="tile" id="t1"><div class="tile-top"></div><div class="tile-bot"></div><div class="tile-digit">5</div><div class="tile-seam"></div><div class="tile-hinge-l"></div><div class="tile-hinge-r"></div></div>
        <div class="colon"><span></span><span></span></div>
        <div class="tile" id="t2"><div class="tile-top"></div><div class="tile-bot"></div><div class="tile-digit">0</div><div class="tile-seam"></div><div class="tile-hinge-l"></div><div class="tile-hinge-r"></div></div>
        <div class="tile" id="t3"><div class="tile-top"></div><div class="tile-bot"></div><div class="tile-digit">0</div><div class="tile-seam"></div><div class="tile-hinge-l"></div><div class="tile-hinge-r"></div></div>
      </div>
      <div class="presets" id="presets">
        <button type="button" class="preset-btn active" data-mins="25">25 min</button>
        <button type="button" class="preset-btn" data-mins="15">15 min</button>
        <button type="button" class="preset-btn" data-mins="10">10 min</button>
        <button type="button" class="preset-btn" data-mins="5">5 min break</button>
        <button type="button" class="preset-btn" data-mins="1">1 min quick</button>
      </div>
      <div class="controls">
        <button type="button" class="btn-main" id="toggleBtn">▶ Start focusing</button>
        <button type="button" class="btn-ghost" id="resetBtn">Reset</button>
      </div>
      <div class="kbd-hint">Space to start or pause · R to reset · Click companion to say hi</div>
    </section>
  </main>

  <footer class="upsell">
    <p><strong>Take Tick &amp; Kin to your desk.</strong> 15 companions, Lock Screen Live Activities &amp; Widgets on iPhone and iPad — free to start, never a subscription.</p>
    <a class="cta-link" href="#download-ios" id="iosCta">Get the iOS App →</a>
  </footer>

<script>
(function() {{
  // Replace "#download-ios" below with your exact App Store URL when deploying to tick-and-kin.theory-a.com
  const APP_STORE_URL = "https://tick-and-kin.theory-a.com/";
  const WORLDS = {json.dumps(worlds)};
  const CHIME_URI = {json.dumps(chime_uri)};

  const byId = Object.fromEntries(WORLDS.map(w => [w.id, w]));
  let current = byId.maris;
  let durationSec = 25 * 60;
  let remainingSec = durationSec;
  let running = false;
  let finished = false;
  let soundOn = true;
  let timerHandle = null;
  let endAt = 0;
  let lastDigits = "2500";
  let activeAudio = null;

  const stageBg = document.getElementById('stageBg');
  const spriteImg = document.getElementById('spriteImg');
  const bubble = document.getElementById('bubble');
  const statusLabel = document.getElementById('statusLabel');
  const worldLabel = document.getElementById('worldLabel');
  const toggleBtn = document.getElementById('toggleBtn');
  const resetBtn = document.getElementById('resetBtn');
  const soundBtn = document.getElementById('soundBtn');
  const iosCta = document.getElementById('iosCta');
  const tiles = [0,1,2,3].map(i => document.getElementById('t' + i));

  iosCta.addEventListener('click', (e) => {{
    e.preventDefault();
    window.open(APP_STORE_URL, '_blank', 'noopener');
  }});

  function playUri(uri, vol) {{
    if (!soundOn || !uri) return;
    try {{
      if (activeAudio) {{ activeAudio.pause(); }}
      const a = new Audio(uri);
      a.volume = vol || 0.9;
      activeAudio = a;
      a.play().catch(() => {{}});
    }} catch (e) {{}}
  }}

  function setSprite(pose) {{
    spriteImg.src = current.poses[pose] || current.poses.idle;
  }}

  function applyWorld(id, speak) {{
    current = byId[id] || byId.maris;
    const t = current.theme;
    const root = document.documentElement.style;
    root.setProperty('--top-a', t.topA); root.setProperty('--top-b', t.topB);
    root.setProperty('--bot-a', t.botA); root.setProperty('--bot-b', t.botB);
    root.setProperty('--seam', t.seam); root.setProperty('--hinge', t.hinge);
    root.setProperty('--digit', t.digit); root.setProperty('--sep', t.sep);
    root.setProperty('--accent', t.accent); root.setProperty('--accent-text', t.accentText);
    stageBg.style.backgroundImage = 'url("' + current.room + '")';
    worldLabel.textContent = current.world.toUpperCase();
    document.querySelectorAll('.world-btn').forEach(b => b.classList.toggle('active', b.dataset.world === id));
    if (finished) {{
      setSprite('happy');
      bubble.textContent = '“' + current.completeText + '”';
    }} else if (running) {{
      setSprite('focus');
      bubble.textContent = 'Focusing with ' + current.name + '...';
    }} else {{
      setSprite('idle');
      bubble.textContent = '“' + current.greetingText + '”';
      if (speak) playUri(current.audio.greeting, 0.85);
    }}
  }}

  function renderClock(sec, animate) {{
    const s = Math.max(0, Math.ceil(sec));
    const mm = String(Math.floor(s / 60)).padStart(2, '0');
    const ss = String(s % 60).padStart(2, '0');
    const digits = mm + ss;
    for (let i = 0; i < 4; i++) {{
      if (digits[i] !== lastDigits[i]) {{
        tiles[i].querySelector('.tile-digit').textContent = digits[i];
        if (animate) {{
          tiles[i].classList.remove('flipping');
          void tiles[i].offsetWidth;
          tiles[i].classList.add('flipping');
        }}
      }}
    }}
    lastDigits = digits;
    document.title = running ? (mm + ':' + ss + ' · Tick & Kin') : 'Tick & Kin — Cozy Flip-Clock Pomodoro Timer';
  }}

  function finishSession() {{
    running = false;
    finished = true;
    clearInterval(timerHandle);
    remainingSec = 0;
    renderClock(0, true);
    setSprite('happy');
    statusLabel.textContent = 'SESSION COMPLETE';
    bubble.textContent = '“' + current.completeText + '”';
    toggleBtn.textContent = '▶ Start again';
    playUri(CHIME_URI, 0.85);
    setTimeout(() => playUri(current.audio.complete, 0.92), 750);
  }}

  function startTimer() {{
    if (finished || remainingSec <= 0) {{
      remainingSec = durationSec;
      finished = false;
    }}
    running = true;
    endAt = Date.now() + remainingSec * 1000;
    setSprite('focus');
    statusLabel.textContent = 'FOCUSING · ' + current.name.toUpperCase();
    bubble.textContent = '“Let’s begin!”';
    toggleBtn.textContent = '⏸ Pause';
    playUri(current.audio.go, 0.85);
    clearInterval(timerHandle);
    timerHandle = setInterval(() => {{
      const left = (endAt - Date.now()) / 1000;
      if (left <= 0) {{
        finishSession();
      }} else {{
        remainingSec = left;
        renderClock(left, true);
      }}
    }}, 200);
  }}

  function pauseTimer() {{
    running = false;
    clearInterval(timerHandle);
    setSprite('rest');
    statusLabel.textContent = 'PAUSED';
    bubble.textContent = 'Paused — take a breath whenever you need.';
    toggleBtn.textContent = '▶ Resume';
  }}

  function resetTimer() {{
    running = false;
    finished = false;
    clearInterval(timerHandle);
    remainingSec = durationSec;
    renderClock(remainingSec, false);
    setSprite('idle');
    statusLabel.textContent = 'READY TO FOCUS';
    bubble.textContent = '“' + current.greetingText + '”';
    toggleBtn.textContent = '▶ Start focusing';
  }}

  toggleBtn.addEventListener('click', () => running ? pauseTimer() : startTimer());
  resetBtn.addEventListener('click', resetTimer);
  spriteImg.style.cursor = 'pointer';
  spriteImg.addEventListener('click', () => {{
    if (!running) {{
      setSprite('happy');
      bubble.textContent = '“' + current.greetingText + '”';
      playUri(current.audio.greeting, 0.88);
    }}
  }});
  soundBtn.addEventListener('click', () => {{
    soundOn = !soundOn;
    soundBtn.textContent = soundOn ? '🔊 Voices On' : '🔇 Muted';
  }});

  document.querySelectorAll('.world-btn').forEach(btn => {{
    btn.addEventListener('click', () => applyWorld(btn.dataset.world, true));
  }});

  document.querySelectorAll('.preset-btn').forEach(btn => {{
    btn.addEventListener('click', () => {{
      document.querySelectorAll('.preset-btn').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      durationSec = parseInt(btn.dataset.mins, 10) * 60;
      resetTimer();
    }});
  }});

  window.addEventListener('keydown', (e) => {{
    if (e.target && ['INPUT', 'TEXTAREA'].includes(e.target.tagName)) return;
    if (e.code === 'Space') {{ e.preventDefault(); running ? pauseTimer() : startTimer(); }}
    if (e.key === 'r' || e.key === 'R') {{ resetTimer(); }}
  }});

  applyWorld('maris', false);
  renderClock(remainingSec, false);
}})();
</script>
</body>
</html>
'''
    OUT_HTML.write_text(html_doc, encoding="utf-8")
    print(f"Wrote {OUT_HTML} ({OUT_HTML.stat().st_size / (1024*1024):.2f} MB)")


if __name__ == "__main__":
    main()
