"""Проверка плавности прокрутки «как на телефоне» прямо на ноутбуке (Windows), без мака.

Chromium в режиме телефона (390×844, DPR 3, касания), процессор замедлен в N раз (как средний смартфон),
прокрутка — настоящий жест пальцем через DevTools (Input.synthesizeScrollGesture, со скоростью и паузами),
замер — длительность КАЖДОГО кадра (requestAnimationFrame) + «долгие кадры» (long-animation-frame) с позицией прокрутки.

Запуск:
  python -I -X utf8 C:\\Projects\\ios-check\\local\\smooth_check.py https://nur.skiyar-templates.workers.dev
  ... --cpu 6 --steps 40 --px 60 --speed 300 --pause 400 --ua android|iphone --video
Итог: таблица в консоли + report.json (+ видео .webm) в папке --out.
Порог: на телефоне хорошо — ≤ 5% кадров дольше 16,7 мс и ни одного дольше 50 мс в зоне эффекта.
"""
import argparse, json, statistics, sys, time
from pathlib import Path
from playwright.sync_api import sync_playwright

UA = {
    "android": "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36",
    "iphone": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
}

RECORDER = """
(() => {
  window.__frames = []; window.__loaf = [];
  let last = 0;
  const tick = t => { if (last) window.__frames.push([+(t - last).toFixed(2), Math.round(scrollY)]); last = t; requestAnimationFrame(tick); };
  requestAnimationFrame(tick);
  try {
    new PerformanceObserver(l => l.getEntries().forEach(e => window.__loaf.push({
      d: Math.round(e.duration), y: Math.round(scrollY),
      src: (e.scripts || []).map(s => (s.sourceURL || '').split('/').pop() + ':' + (s.sourceFunctionName || '?')).slice(0, 3)
    }))).observe({type: 'long-animation-frame', buffered: false});
  } catch (e) {}
})();
"""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("url")
    ap.add_argument("--cpu", type=float, default=4, help="замедление процессора (4 = средний телефон, 6 = слабый)")
    ap.add_argument("--steps", type=int, default=30)
    ap.add_argument("--px", type=int, default=120, help="пикселей за один свайп")
    ap.add_argument("--speed", type=int, default=400, help="скорость пальца, px/s")
    ap.add_argument("--pause", type=int, default=300, help="пауза между свайпами, мс")
    ap.add_argument("--wait", type=float, default=6, help="сек ждать после загрузки (прелоадер)")
    ap.add_argument("--ua", choices=list(UA), default="android")
    ap.add_argument("--video", action="store_true", help="записать видео прокрутки (.webm)")
    ap.add_argument("--headed", action="store_true", help="показать окно браузера")
    ap.add_argument("--out", default=None)
    ap.add_argument("--css", default="", help="эксперимент: CSS, добавляемый на страницу (напр. '*{backdrop-filter:none!important}')")
    ap.add_argument("--no-video", action="store_true", help="эксперимент: остановить все <video>")
    ap.add_argument("--block", action="append", default=[], help="эксперимент: не загружать файлы, чей адрес содержит эту строку (можно несколько)")
    a = ap.parse_args()
    out = Path(a.out or f"smooth-{time.strftime('%Y%m%d-%H%M%S')}"); out.mkdir(parents=True, exist_ok=True)

    with sync_playwright() as p:
        browser = p.chromium.launch(headless=not a.headed)
        ctx = browser.new_context(viewport={"width": 390, "height": 844}, device_scale_factor=3,
                                  is_mobile=True, has_touch=True, user_agent=UA[a.ua],
                                  record_video_dir=str(out) if a.video else None,
                                  record_video_size={"width": 390, "height": 844} if a.video else None)
        page = ctx.new_page()
        for pat in a.block:
            page.route(f"**/*{pat}*", lambda r: r.abort())
        cdp = ctx.new_cdp_session(page)
        page.goto(a.url, wait_until="load", timeout=90000)
        time.sleep(a.wait)
        if a.css:
            page.add_style_tag(content=a.css)
        if a.no_video:
            page.evaluate("document.querySelectorAll('video').forEach(v => { v.pause(); v.removeAttribute('autoplay'); })")
        cdp.send("Emulation.setCPUThrottlingRate", {"rate": a.cpu})
        page.evaluate(RECORDER)
        time.sleep(1)
        page.evaluate("window.__frames.length = 0")  # кадры в покое не считаем
        t0 = time.time()
        # Палец: касание → движение вверх каждые ~16 мс со скоростью speed → короткое удержание (без инерции) → отпускание
        n = max(2, round(a.px / a.speed / 0.016))
        for _ in range(a.steps):
            y0 = 620
            cdp.send("Input.dispatchTouchEvent", {"type": "touchStart", "touchPoints": [{"x": 195, "y": y0}]})
            for i in range(1, n + 1):
                cdp.send("Input.dispatchTouchEvent", {"type": "touchMove", "touchPoints": [{"x": 195, "y": y0 - a.px * i / n}]})
                time.sleep(0.016)
            time.sleep(0.1)
            cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
            time.sleep(a.pause / 1000)
        dur = time.time() - t0
        time.sleep(0.5)
        frames = page.evaluate("window.__frames")
        loaf = page.evaluate("window.__loaf")
        end_y = page.evaluate("Math.round(scrollY)")
        sections = page.evaluate("""[...document.querySelectorAll('body > section, main > section, header, footer')]
          .map(s => [s.id || (s.className || '').toString().split(' ')[0] || s.tagName.toLowerCase(),
                     Math.round(s.getBoundingClientRect().top + scrollY), Math.round(s.offsetHeight)])""")
        page.screenshot(path=str(out / "end.png"))
        ctx.close(); browser.close()

    dts = [f[0] for f in frames]
    if not dts:
        sys.exit("кадров не записано")
    slow = [f for f in frames if f[0] > 16.7 * 1.2]
    very = [f for f in frames if f[0] > 50]
    rep = {
        "url": a.url, "cpu_slowdown": a.cpu, "ua": a.ua, "gesture": {"steps": a.steps, "px": a.px, "speed": a.speed, "pause_ms": a.pause},
        "scrolled_to": end_y, "seconds": round(dur, 1), "frames": len(dts),
        "fps_avg": round(1000 / statistics.mean(dts), 1),
        "frame_ms_median": statistics.median(dts), "frame_ms_p95": sorted(dts)[int(len(dts) * .95) - 1], "frame_ms_worst": max(dts),
        "pct_over_20ms": round(100 * len(slow) / len(dts), 1), "frames_over_50ms": len(very),
        "worst_frames_at_scrollY": sorted(frames, key=lambda f: -f[0])[:10],
        "long_animation_frames": sorted(loaf, key=lambda e: -e["d"])[:10],
    }
    # Разбивка по секциям: кадр относим к секции, которая под верхней третью экрана
    per = []
    for name, top, h in sections:
        fs = [f[0] for f in frames if top <= f[1] + 280 < top + h]
        if len(fs) >= 10:
            per.append({"section": name, "frames": len(fs), "pct_over_20ms": round(100 * sum(d > 20 for d in fs) / len(fs), 1),
                        "worst_ms": max(fs)})
    rep["by_section"] = per
    rep["all_frames"] = frames
    (out / "report.json").write_text(json.dumps(rep, ensure_ascii=False, indent=1), encoding="utf-8")
    ok = rep["pct_over_20ms"] <= 5 and rep["frames_over_50ms"] == 0
    print(f"{'ПЛАВНО' if ok else 'ЕСТЬ РЫВКИ'} | CPU ×{a.cpu} | {rep['fps_avg']} fps в среднем | "
          f"медиана {rep['frame_ms_median']} мс, p95 {rep['frame_ms_p95']} мс, худший {rep['frame_ms_worst']} мс | "
          f"{rep['pct_over_20ms']}% кадров > 20 мс, {rep['frames_over_50ms']} кадров > 50 мс | прокручено до {end_y}px")
    print("Худшие кадры [мс, scrollY]:", rep["worst_frames_at_scrollY"][:6])
    for s in per:
        print(f"  {s['section']:<12} {s['frames']:>4} кадров, {s['pct_over_20ms']:>5}% > 20 мс, худший {s['worst_ms']} мс")
    if loaf:
        print("Долгие кадры (скрипт):", rep["long_animation_frames"][:4])
    print("Отчёт:", out.resolve())


if __name__ == "__main__":
    main()
