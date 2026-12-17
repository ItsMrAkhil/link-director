// Three small hands-on demos on the website, one idea each:
//   #try-pick     click a link, choose where it opens
//   #try-apps     an app link opens in its app, or the app shows up at key 0
//   #try-profiles switch browsers and profiles off and on, and the picker follows
(function () {
  "use strict";
  const ICON = // Hugeicons free (MIT), see the notice in index.html.
  {"chat": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M12 21.5C17.2467 21.5 21.5 17.2467 21.5 12C21.5 6.75329 17.2467 2.5 12 2.5C6.75329 2.5 2.5 6.75329 2.5 12C2.5 13.3377 2.66372 14.5604 3.1189 15.6954C3.81756 17.4374 3.68195 18.9241 2.5 20.5C3.86146 21.1644 5.86811 21.1419 7 20.0725C8.45323 20.9748 10.1636 21.5 12 21.5Z\" stroke=\"currentColor\" stroke-linecap=\"square\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M12.2 12.0002H12M7.69961 11.9999H7.49961M16.6996 11.9999H16.4996M12.4 12.0002C12.4 12.2212 12.2209 12.4002 12 12.4002C11.7791 12.4002 11.6 12.2212 11.6 12.0002C11.6 11.7793 11.7791 11.6002 12 11.6002C12.2209 11.6002 12.4 11.7793 12.4 12.0002ZM7.89961 11.9999C7.89961 12.2208 7.72052 12.3999 7.49961 12.3999C7.2787 12.3999 7.09961 12.2208 7.09961 11.9999C7.09961 11.7789 7.2787 11.5999 7.49961 11.5999C7.72052 11.5999 7.89961 11.7789 7.89961 11.9999ZM16.8996 11.9999C16.8996 12.2208 16.7205 12.3999 16.4996 12.3999C16.2787 12.3999 16.0996 12.2208 16.0996 11.9999C16.0996 11.7789 16.2787 11.5999 16.4996 11.5999C16.7205 11.5999 16.8996 11.7789 16.8996 11.9999Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "search": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M17 17L21 21\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M19 11C19 6.58172 15.4183 3 11 3C6.58172 3 3 6.58172 3 11C3 15.4183 6.58172 19 11 19C15.4183 19 19 15.4183 19 11Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "close": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M18.9991 19L5 5.00098\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M19 5L5.00092 18.999\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "lock": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M22 12C22 17.5228 17.5228 22 12 22C6.47715 22 2 17.5228 2 12C2 6.47715 6.47715 2 12 2C17.5228 2 22 6.47715 22 12Z\" stroke=\"currentColor\" stroke-width=\"1.5\"/><path d=\"M12 13C13.1046 13 14 12.1046 14 11C14 9.89543 13.1046 9 12 9C10.8954 9 10 9.89543 10 11C10 12.1046 10.8954 13 12 13ZM12 13L12 16\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-width=\"1.5\"/></svg>", "drag": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M16 6C16 6.55228 15.5523 7 15 7C14.4477 7 14 6.55228 14 6C14 5.44772 14.4477 5 15 5C15.5523 5 16 5.44772 16 6Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M10 6C10 6.55228 9.55228 7 9 7C8.44772 7 8 6.55228 8 6C8 5.44772 8.44772 5 9 5C9.55228 5 10 5.44772 10 6Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M16 18C16 18.5523 15.5523 19 15 19C14.4477 19 14 18.5523 14 18C14 17.4477 14.4477 17 15 17C15.5523 17 16 17.4477 16 18Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M16 12C16 12.5523 15.5523 13 15 13C14.4477 13 14 12.5523 14 12C14 11.4477 14.4477 11 15 11C15.5523 11 16 11.4477 16 12Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M10 18C10 18.5523 9.55228 19 9 19C8.44772 19 8 18.5523 8 18C8 17.4477 8.44772 17 9 17C9.55228 17 10 17.4477 10 18Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M10 12C10 12.5523 9.55228 13 9 13C8.44772 13 8 12.5523 8 12C8 11.4477 8.44772 11 9 11C9.55228 11 10 11.4477 10 12Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "back": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M15 6C15 6 9.00001 10.4189 9 12C8.99999 13.5812 15 18 15 18\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "forward": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M9.00005 6C9.00005 6 15 10.4189 15 12C15 13.5812 9 18 9 18\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "remove": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M18.8516 16.3743L19.5 6H4.5L5.14839 16.3743C5.315 19.0401 5.39831 20.373 6.26426 21.1865C7.13021 22 8.46571 22 11.1367 22H12.8633C15.5343 22 16.8698 22 17.7357 21.1865C18.6017 20.373 18.685 19.0401 18.8516 16.3743Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M16 6H21M16 6L15.3778 4.34082C15.0007 3.33524 14.8122 2.83245 14.4402 2.50292C14.3213 2.39765 14.1904 2.3069 14.0501 2.2326C13.6109 2 13.074 2 12 2C10.926 2 10.3891 2 9.9499 2.2326C9.8096 2.3069 9.67865 2.39765 9.55982 2.50292C9.18783 2.83245 8.99928 3.33524 8.62219 4.34082L8 6M16 6H8M3 6H8\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M9.5 11V17M14.5 11V17\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "reset": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M20.0092 2V5.13219C20.0092 5.42605 19.6418 5.55908 19.4537 5.33333C17.6226 3.2875 14.9617 2 12 2C6.47715 2 2 6.47715 2 12C2 17.5228 6.47715 22 12 22C17.5228 22 22 17.5228 22 12\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>"};

  // ---------- Shared bits ----------

  const B = {
    chrome: { name: "Chrome", sub: "Default, no profile", icon: "chrome", priv: true },
    work: { name: "Chrome · Work", short: "Work", sub: "you@acme.example", icon: "chrome", badge: "W", color: "#6b4fd8", priv: true },
    personal: { name: "Chrome · Personal", short: "Personal", sub: "you@example.com", icon: "chrome", badge: "P", color: "#2c7a7b", priv: true },
    safari: { name: "Safari", sub: "Default, no profile", icon: "safari", priv: false },
    arc: { name: "Arc", sub: "Current space", icon: "arc", priv: true },
    firefox: { name: "Firefox", sub: "Default, no profile", icon: "firefox", priv: true },
    zoom: { name: "Zoom", sub: "Installed · opens straight in the app", icon: "zoom", app: true },
  };
  const SOURCE = "Team chat";
  const touch = matchMedia("(pointer: coarse)").matches;

  const $ = (html) => { const t = document.createElement("template"); t.innerHTML = html.trim(); return t.content.firstElementChild; };
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
  const img = (name) => `<img src="try/${name}.png" alt="">`;
  // A plain document glyph for the shared doc link (drawn here, not a product logo).
  const DOC = `<svg viewBox="0 0 16 20" aria-hidden="true"><path d="M2 0h8l6 6v12a2 2 0 0 1-2 2H2a2 2 0 0 1-2-2V2a2 2 0 0 1 2-2z" fill="#4285f4"/><path d="M10 0l6 6h-4a2 2 0 0 1-2-2z" fill="#a8c7fa"/><path d="M4 10.5h8M4 13.5h8M4 16.5h5" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/></svg>`;
  const host = (url) => new URL(url).hostname.replace(/^www\./, "");
  const pathOf = (url) => { const u = new URL(url); return u.pathname + u.search; };
  const ico = (t) => `<span class="t-ico">${img(t.icon)}${t.badge ? `<span class="t-badge" style="background:${t.color}">${t.badge}</span>` : ""}</span>`;
  const place = (el, b) => { for (const k of ["left", "top", "width", "height"]) if (b[k] != null) el.style[k] = b[k] + "px"; };

  // A demo: a small desktop drawn at a fixed size and scaled to fit its frame.
  // `layouts` gives a wide and a compact (phone) size with the boxes to place things in.
  function Mini(id, layouts, build) {
    const frame = document.getElementById(id);
    if (!frame) return null;
    const stage = $(`<div class="try-stage" tabindex="-1"></div>`);
    frame.append(stage);
    const tipEl = frame.parentElement.querySelector("[data-tip]");
    const m = { frame, stage, L: null, compact: null, tip: (html) => { if (tipEl) tipEl.innerHTML = `<span>${html}</span>`; } };
    function fit() {
      const compact = frame.clientWidth < 520;
      if (compact !== m.compact) {
        m.compact = compact;
        m.L = compact ? layouts.compact : layouts.wide;
        stage.style.width = m.L.W + "px";
        stage.style.height = m.L.H + "px";
        if (picker && picker.m === m) closePicker();
        build(m);
      }
      const k = Math.min(1.15, frame.clientWidth / m.L.W);
      stage.style.transform = `scale(${k})`;
      frame.style.height = m.L.H * k + "px";
    }
    m.point = (e) => { const r = stage.getBoundingClientRect(), k = r.width / m.L.W; return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k }; };
    stage.addEventListener("click", () => { if (picker && picker.m === m) closePicker(); });
    new ResizeObserver(fit).observe(frame);
    fit();
    return m;
  }

  function chatWindow(messages) {
    return $(`
      <div class="t-win t-chat">
        <div class="t-title"><span class="t-lights"><i></i><i></i><i></i></span><span class="name">${SOURCE} <span class="chan"># design-review</span></span></div>
        <div class="t-msgs">${messages.map((p) => `
          <div class="t-msg"><div class="t-av" style="background:${p.c}">${p.n[0]}</div>
            <div><div class="who">${p.n}<span>${p.t}</span></div><div class="txt">${p.txt}</div></div></div>`).join("")}
        </div>
      </div>`);
  }

  // ---------- The picker, as the app draws it ----------

  let picker = null; // { m, url, opts, sel, query, alt, x, y, width, onChoose }

  function openPicker(m, o) {
    closePicker();
    picker = Object.assign({ m, sel: 0, query: "", alt: false }, o);
    renderPicker();
  }
  function closePicker() {
    if (!picker) return;
    picker.m.stage.querySelector(".t-picker")?.remove();
    const m = picker.m; picker = null;
    m.onPickerClose?.();
  }
  function shown() {
    const q = picker.query.toLowerCase();
    return picker.opts.filter((o) => !q || o.t.name.toLowerCase().includes(q));
  }
  function choose(o, priv) {
    const p = picker;
    p.m.onPickerClose = null;
    closePicker();
    p.onChoose(o.t, priv && !!o.t.priv);
  }
  function rowsHTML(list, sel, alt) {
    return list.map((o, i) => (i === 1 && list[0].t.app ? `<div class="t-label">Browsers</div>` : "") + `
      <button class="t-row${i === sel ? " sel" : ""}" data-i="${i}">
        <span class="t-key">${o.key}</span>${ico(o.t)}
        <span class="t-rt"><div class="n">${o.t.app ? o.t.name + " app" : esc(o.t.name)}</div><div class="s">${esc(o.t.sub)}</div></span>
        ${o.t.app ? `<span class="t-pill">App</span>` : alt && o.t.priv ? `<span class="t-pill">Private</span>` : ""}
      </button>`).join("");
  }
  // Moves the highlight without rebuilding the picker, so it doesn't replay its opening animation.
  function paintSel() {
    picker.m.stage.querySelectorAll(".t-picker .t-row").forEach((r) => r.classList.toggle("sel", +r.dataset.i === picker.sel));
  }
  function renderPicker() {
    const p = picker, m = p.m;
    const old = m.stage.querySelector(".t-picker");
    const list = shown();
    if (p.sel >= list.length) p.sel = Math.max(0, list.length - 1);
    const keys = p.opts.map((o) => +o.key);
    const el = $(`
      <div class="t-picker" role="dialog" aria-label="Choose where to open ${esc(host(p.url))}">
        <div class="t-ph">
          <div class="t-from"><span class="src">${ICON.chat}</span><span>From <b>${SOURCE}</b></span><span class="sp"></span>
            <span class="t-esc">esc</span><button class="t-x" data-close aria-label="Close">${ICON.close}</button></div>
          <div class="t-host">${esc(host(p.url))}</div>
          <div class="t-path">${esc(pathOf(p.url))}</div>
        </div>
        <div class="t-sep"></div>
        <div class="t-filter${p.query ? " active" : ""}">${ICON.search}${p.query ? `<span class="q">${esc(p.query)}</span><span class="t-caret"></span>` : `<span class="t-caret"></span><span>Type to filter</span>`}</div>
        <div class="t-rows">${list.length ? rowsHTML(list, p.sel, p.alt) : `<div class="t-none">Nothing matches “${esc(p.query)}”</div>`}</div>
        <div class="t-sep"></div>
        <div class="t-hints"><span><kbd>${Math.min(...keys)}-${Math.max(...keys)}</kbd> open</span><span><kbd>↩</kbd> open selected</span><span><kbd>⌥</kbd> private</span></div>
      </div>`);
    el.style.width = p.width + "px";
    // Only the first render pops in; later ones (typing, holding Option) swap in place.
    if (old) { el.classList.add("settled"); old.remove(); }
    m.stage.append(el);
    const ht = el.offsetHeight;
    el.style.left = Math.max(12, Math.min(p.x - 40, m.L.W - p.width - 12)) + "px";
    el.style.top = Math.max(12, Math.min(p.y + 14, m.L.H - ht - 12)) + "px";
    el.addEventListener("click", (e) => e.stopPropagation());
    el.querySelector("[data-close]").addEventListener("click", closePicker);
    el.querySelectorAll(".t-row").forEach((b) => {
      b.addEventListener("click", (e) => choose(shown()[+b.dataset.i], e.altKey || p.alt));
    });
  }

  // Keys go to the picker only while one is open.
  document.addEventListener("keydown", (e) => {
    if (!picker || e.metaKey || e.ctrlKey) return;
    const list = shown();
    if (e.key === "Escape") { closePicker(); e.preventDefault(); return; }
    if (e.key === "Alt") { if (!picker.alt) { picker.alt = true; renderPicker(); } return; }
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      if (list.length) picker.sel = (picker.sel + (e.key === "ArrowDown" ? 1 : list.length - 1)) % list.length;
      paintSel(); e.preventDefault(); return;
    }
    if (e.key === "Enter") { if (list[picker.sel]) choose(list[picker.sel], e.altKey); e.preventDefault(); return; }
    const d = /^Digit(\d)$/.exec(e.code);
    if (d) { const o = picker.opts.find((x) => x.key === d[1]); if (o) choose(o, e.altKey); e.preventDefault(); return; }
    if (e.key === "Backspace") { picker.query = picker.query.slice(0, -1); picker.sel = 0; renderPicker(); e.preventDefault(); return; }
    if (e.key.length === 1 && /[\p{L} ]/u.test(e.key) && !e.altKey) { picker.query += e.key; picker.sel = 0; renderPicker(); e.preventDefault(); }
  });
  document.addEventListener("keyup", (e) => { if (e.key === "Alt" && picker && picker.alt) { picker.alt = false; renderPicker(); } });
  window.addEventListener("blur", () => { if (picker && picker.alt) { picker.alt = false; renderPicker(); } });
  // The mouse selects a row only when it really moves. Browsers also send hover events when the
  // rows change under a still cursor, which would undo what the arrow keys just picked.
  let ptr = { x: NaN, y: NaN };
  document.addEventListener("mousemove", (e) => {
    if (e.clientX === ptr.x && e.clientY === ptr.y) return;
    ptr = { x: e.clientX, y: e.clientY };
    if (!picker || !(e.target instanceof Element)) return;
    const row = e.target.closest(".t-picker:not(.t-preview) .t-row");
    if (row && picker.m.stage.contains(row) && +row.dataset.i !== picker.sel) { picker.sel = +row.dataset.i; paintSel(); }
  });

  // ---------- Where a link ends up ----------

  function pageHTML(kind, url, priv) {
    if (priv) return `<div class="t-page private"><div>${ICON.lock}<b>Private window</b><div class="dim">${esc(host(url))}</div></div></div>`;
    if (kind === "doc") return `<div class="t-page doc"><div class="t-sheet"><h4>Q3 roadmap</h4>${[92, 100, 84, 96, 70, 0, 88, 100].map((w) => w ? `<div class="t-line" style="width:${w}%"></div>` : `<div style="height:8px"></div>`).join("")}</div></div>`;
    if (kind === "meeting") return `<div class="t-page meeting">${["P", "S", "A", "Y"].map((c) => `<div class="t-tile">${c}</div>`).join("")}</div>`;
    return `<div class="t-page launch"><div>${img("zoom")}<b>Launch meeting</b><div class="dim">Open in the Zoom app, or join from your browser</div></div></div>`;
  }
  function showWindow(m, box, t, url, kind, priv) {
    m.stage.querySelector(".t-browser")?.remove();
    const title = t.app
      ? `<div class="t-title"><span class="t-lights"><i></i><i></i><i></i></span>${img(t.icon).replace("<img", '<img class="t-appwin-ico"')}<span class="name">Zoom Meeting</span></div>`
      : `<div class="t-title"><span class="t-lights"><i></i><i></i><i></i></span>           <span class="t-url">${ICON.lock}<span><b>${esc(host(url))}</b>${esc(pathOf(url))}</span></span>
           <span class="t-chip${priv ? " private" : ""}">${img(t.icon)}${t.badge ? `<i style="background:${t.color}">${t.badge}</i>` : ""}<span>${priv ? "Private" : esc(t.short || t.name)}</span></span></div>`;
    const win = $(`<div class="t-win t-browser">${title}<div class="t-load"></div>${pageHTML(kind, url, priv)}</div>`);
    // The red light closes the window, as on a Mac.
    const lights = win.querySelector(".t-lights");
    lights.firstElementChild.replaceWith($(`<button class="t-close" aria-label="Close window"></button>`));
    lights.querySelector(".t-close").addEventListener("click", (e) => { e.stopPropagation(); win.remove(); m.onWindowClose?.(); });
    place(win, box);
    m.stage.append(win);
  }
  const where = (t, priv) => (priv ? `a private <strong>${esc(t.name)}</strong> window` : `<strong>${esc(t.name)}</strong>`);

  // ---------- Demo 1: click a link, choose where it opens ----------

  (function () {
    const URL1 = "https://docs.google.com/document/d/1Qx7rT/Q3-roadmap";
    const opts = ["work", "personal", "safari", "arc"].map((k, i) => ({ t: B[k], key: String(i + 1) }));
    let last = null, opened = null;
    const TIP0 = `<strong>${touch ? "Tap" : "Click"} the link</strong> in the chat.`;
    Mini("try-pick", {
      wide: { W: 760, H: 440, chat: { left: 24, top: 28, width: 360 }, win: { left: 400, top: 40, width: 336, height: 300 }, pw: 360 },
      compact: { W: 440, H: 640, chat: { left: 16, top: 20, width: 408 }, win: { left: 16, top: 290, width: 408, height: 330 }, pw: 408 },
    }, (m) => {
      const L = m.L;
      m.stage.innerHTML = "";
      const chat = chatWindow([
        { n: "Priya", c: "#c2185b", t: "9:32", txt: `Draft for Thursday's review: <a class="t-link nudge"><span class="t-lico">${DOC}</span>docs.google.com/document/d/1Qx7rT</a>` },
        { n: "Sam", c: "#00897b", t: "9:34", txt: "Looks good, I'll comment by noon." },
      ]);
      place(chat, L.chat);
      m.stage.append(chat);
      const link = chat.querySelector(".t-link");
      if (opened) { link.classList.remove("nudge"); showWindow(m, L.win, opened.t, URL1, "doc", opened.priv); }
      m.onWindowClose = () => { opened = null; m.tip(TIP0); link.classList.add("nudge"); };
      link.addEventListener("click", (e) => {
        e.stopPropagation();
        link.classList.remove("nudge");
        const p = m.point(e);
        openPicker(m, {
          url: URL1, opts, x: p.x, y: p.y, width: L.pw, sel: Math.max(0, opts.findIndex((o) => o.t === last)),
          onChoose: (t, priv) => {
            last = t; opened = { t, priv };
            showWindow(m, L.win, t, URL1, "doc", priv);
            m.tip(`Opened in ${where(t, priv)}. Click the link again to pick another.`);
          },
        });
        m.onPickerClose = () => m.tip(opened ? "Click the link again to pick another." : TIP0);
        m.tip(touch ? "Now <strong>tap a row</strong> to open the link there." : "Now <strong>press 1 to 4</strong>, or click a row. Hold ⌥ for a private window.");
      });
      if (!opened) m.tip(TIP0);
    });
  })();

  // ---------- Demo 2: app links open in the app, or the app shows up at key 0 ----------

  (function () {
    const URL2 = "https://zoom.us/j/84213377";
    let auto = true;
    const browsers = ["work", "personal", "safari"].map((k, i) => ({ t: B[k], key: String(i + 1) }));
    Mini("try-apps", {
      wide: { W: 600, H: 540, card: { left: 20, top: 20, width: 560 }, chat: { left: 20, top: 112, width: 310 }, win: { left: 290, top: 176, width: 290, height: 230 }, toast: { left: 20, top: 430, width: 350 }, pw: 360 },
      compact: { W: 440, H: 660, card: { left: 16, top: 16, width: 408 }, chat: { left: 16, top: 112, width: 408 }, win: { left: 16, top: 262, width: 408, height: 260 }, toast: { left: 16, top: 546, width: 408 }, pw: 408 },
    }, (m) => {
      const L = m.L;
      m.stage.innerHTML = "";
      const card = $(`
        <div class="t-card">${ico(B.zoom)}
          <span class="t-rt"><div class="n">Open Zoom links in the Zoom app</div><div class="s" data-sub></div></span>
          <button class="t-switch" data-auto aria-label="Open Zoom links in the Zoom app"></button>
        </div>`);
      place(card, L.card);
      const chat = chatWindow([{ n: "Alex", c: "#5e35b1", t: "9:40", txt: `Standup starts now <a class="t-link nudge"><span class="t-lico">${img("zoom")}</span>zoom.us/j/84213377</a>` }]);
      place(chat, L.chat);
      m.stage.append(card, chat);
      const link = chat.querySelector(".t-link");
      const sw = card.querySelector("[data-auto]"), sub = card.querySelector("[data-sub]");
      const clear = () => { m.stage.querySelector(".t-browser")?.remove(); m.stage.querySelector(".t-toast")?.remove(); };
      m.onWindowClose = () => { m.stage.querySelector(".t-toast")?.remove(); tip(); link.classList.add("nudge"); };
      const sync = () => {
        sw.classList.toggle("on", auto);
        sub.textContent = auto ? "On: Zoom links skip the picker" : "Off: Zoom shows up at key 0 in the picker";
      };
      const tip = () => m.tip(auto
        ? "The setting is <strong>on</strong>. <strong>Click the Zoom link.</strong>"
        : "The setting is <strong>off</strong>. <strong>Click the Zoom link</strong> again.");
      sync(); tip();
      sw.addEventListener("click", (e) => {
        e.stopPropagation();
        auto = !auto; sync(); closePicker(); clear(); tip();
        link.classList.add("nudge");
      });
      const toast = (t) => {
        m.stage.querySelector(".t-toast")?.remove();
        const el = $(`<div class="t-toast">${img(t.icon)}<div class="tt"><b>Opened in ${esc(t.name)}</b><span>zoom.us/j/84213377 · from ${SOURCE}</span></div></div>`);
        place(el, L.toast);
        m.stage.append(el);
      };
      const opened = (t, priv) => {
        showWindow(m, L.win, t, URL2, t.app ? "meeting" : "launch", priv);
        toast(t);
        m.tip(auto
          ? `It went <strong>straight to Zoom</strong>, no picker. Now <strong>switch the setting off</strong> and click the link again.`
          : `Opened in ${where(t, priv)}. Switch the setting back on to skip the picker.`);
      };
      link.addEventListener("click", (e) => {
        e.stopPropagation();
        link.classList.remove("nudge");
        clear();
        if (auto) { opened(B.zoom, false); return; }
        const p = m.point(e);
        openPicker(m, { url: URL2, opts: [{ t: B.zoom, key: "0" }, ...browsers], x: p.x, y: p.y, width: L.pw, onChoose: opened });
        m.onPickerClose = tip;
        m.tip(touch ? "<strong>Zoom is at key 0</strong>, above your browsers. Tap a row." : "<strong>Zoom is at key 0</strong>, above your browsers. Press 0 to 3, or click a row.");
      });
    });
  })();

  // ---------- Demo 3: switch browsers and profiles off and on ----------

  (function () {
    const list = [
      // Chrome itself starts off when it has profiles, as in the app.
      { k: "chrome", on: false }, { k: "work", on: true }, { k: "personal", on: true },
      { k: "safari", on: true }, { k: "firefox", on: true }, { k: "arc", on: false },
    ];
    const URL3 = "https://github.com/ItsMrAkhil/link-director";
    Mini("try-profiles", {
      wide: { W: 680, H: 422, panel: { left: 16, top: 16, width: 340 }, prev: { left: 372, top: 16, width: 292 } },
      compact: { W: 440, H: 812, panel: { left: 16, top: 16, width: 408 }, prev: { left: 16, top: 406, width: 408 } },
    }, (m) => {
      const L = m.L;
      m.stage.innerHTML = "";
      const panel = $(`<div class="t-win t-panel"><div class="t-title"><span class="t-lights"><i></i><i></i><i></i></span><span class="name">Settings · Browsers</span></div><div class="t-plist"></div></div>`);
      place(panel, L.panel);
      const prev = $(`<div class="t-picker t-preview" aria-live="polite"></div>`);
      place(prev, L.prev);
      m.stage.append(panel, prev);
      let fresh = null;
      const render = () => {
        let n = 0;
        panel.querySelector(".t-plist").innerHTML = list.map((r, i) => { const t = B[r.k]; return `
          <div class="t-li${r.on ? "" : " off"}">${ico(t)}
            <span class="t-rt"><div class="n">${esc(t.name)}</div><div class="s">${esc(t.sub)}</div></span>
            <button class="t-switch${r.on ? " on" : ""}" data-i="${i}" aria-label="Show ${esc(t.name)} in the picker"></button></div>`; }).join("");
        const shownRows = list.filter((r) => r.on).map((r) => ({ t: B[r.k], key: String(++n), k: r.k }));
        prev.innerHTML = `
          <div class="t-ph"><div class="t-from"><span class="src">${ICON.chat}</span><span>The picker</span></div>
            <div class="t-host">${host(URL3)}</div><div class="t-path">${pathOf(URL3)}</div></div>
          <div class="t-sep"></div>
          <div class="t-rows">${rowsHTML(shownRows, -1, false)}</div>`;
        if (fresh) prev.querySelectorAll(".t-row")[shownRows.findIndex((r) => r.k === fresh)]?.classList.add("fresh");
        panel.querySelectorAll("[data-i]").forEach((b) => b.addEventListener("click", (e) => {
          e.stopPropagation();
          const r = list[+b.dataset.i];
          if (r.on && list.filter((x) => x.on).length === 1) { m.tip("Keep at least one browser shown."); return; }
          r.on = !r.on; fresh = r.on ? r.k : null;
          const c = list.filter((x) => x.on).length;
          m.tip(`<strong>${esc(B[r.k].name)}</strong> is ${r.on ? "back in" : "hidden from"} the picker. ${c} shown, numbered 1 to ${c}.`);
          render();
        }));
      };
      render();
      m.tip("<strong>Switch any browser or profile</strong> off or on, and watch the picker.");
    });
  })();
})();
