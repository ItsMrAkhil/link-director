// The hands-on demo at the top of the website: a small Mac desktop where links go through a
// picker that looks and behaves like Link Director's, with its menu bar menu and Settings.
(function () {
  "use strict";
  const ICON = // Hugeicons free (MIT), see the notice in index.html.
  {"chat": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M12 21.5C17.2467 21.5 21.5 17.2467 21.5 12C21.5 6.75329 17.2467 2.5 12 2.5C6.75329 2.5 2.5 6.75329 2.5 12C2.5 13.3377 2.66372 14.5604 3.1189 15.6954C3.81756 17.4374 3.68195 18.9241 2.5 20.5C3.86146 21.1644 5.86811 21.1419 7 20.0725C8.45323 20.9748 10.1636 21.5 12 21.5Z\" stroke=\"currentColor\" stroke-linecap=\"square\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M12.2 12.0002H12M7.69961 11.9999H7.49961M16.6996 11.9999H16.4996M12.4 12.0002C12.4 12.2212 12.2209 12.4002 12 12.4002C11.7791 12.4002 11.6 12.2212 11.6 12.0002C11.6 11.7793 11.7791 11.6002 12 11.6002C12.2209 11.6002 12.4 11.7793 12.4 12.0002ZM7.89961 11.9999C7.89961 12.2208 7.72052 12.3999 7.49961 12.3999C7.2787 12.3999 7.09961 12.2208 7.09961 11.9999C7.09961 11.7789 7.2787 11.5999 7.49961 11.5999C7.72052 11.5999 7.89961 11.7789 7.89961 11.9999ZM16.8996 11.9999C16.8996 12.2208 16.7205 12.3999 16.4996 12.3999C16.2787 12.3999 16.0996 12.2208 16.0996 11.9999C16.0996 11.7789 16.2787 11.5999 16.4996 11.5999C16.7205 11.5999 16.8996 11.7789 16.8996 11.9999Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "search": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M17 17L21 21\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M19 11C19 6.58172 15.4183 3 11 3C6.58172 3 3 6.58172 3 11C3 15.4183 6.58172 19 11 19C15.4183 19 19 15.4183 19 11Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "close": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M18.9991 19L5 5.00098\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M19 5L5.00092 18.999\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "lock": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M22 12C22 17.5228 17.5228 22 12 22C6.47715 22 2 17.5228 2 12C2 6.47715 6.47715 2 12 2C17.5228 2 22 6.47715 22 12Z\" stroke=\"currentColor\" stroke-width=\"1.5\"/><path d=\"M12 13C13.1046 13 14 12.1046 14 11C14 9.89543 13.1046 9 12 9C10.8954 9 10 9.89543 10 11C10 12.1046 10.8954 13 12 13ZM12 13L12 16\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-width=\"1.5\"/></svg>", "drag": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M16 6C16 6.55228 15.5523 7 15 7C14.4477 7 14 6.55228 14 6C14 5.44772 14.4477 5 15 5C15.5523 5 16 5.44772 16 6Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M10 6C10 6.55228 9.55228 7 9 7C8.44772 7 8 6.55228 8 6C8 5.44772 8.44772 5 9 5C9.55228 5 10 5.44772 10 6Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M16 18C16 18.5523 15.5523 19 15 19C14.4477 19 14 18.5523 14 18C14 17.4477 14.4477 17 15 17C15.5523 17 16 17.4477 16 18Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M16 12C16 12.5523 15.5523 13 15 13C14.4477 13 14 12.5523 14 12C14 11.4477 14.4477 11 15 11C15.5523 11 16 11.4477 16 12Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M10 18C10 18.5523 9.55228 19 9 19C8.44772 19 8 18.5523 8 18C8 17.4477 8.44772 17 9 17C9.55228 17 10 17.4477 10 18Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M10 12C10 12.5523 9.55228 13 9 13C8.44772 13 8 12.5523 8 12C8 11.4477 8.44772 11 9 11C9.55228 11 10 11.4477 10 12Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "back": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M15 6C15 6 9.00001 10.4189 9 12C8.99999 13.5812 15 18 15 18\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "forward": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M9.00005 6C9.00005 6 15 10.4189 15 12C15 13.5812 9 18 9 18\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "remove": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M18.8516 16.3743L19.5 6H4.5L5.14839 16.3743C5.315 19.0401 5.39831 20.373 6.26426 21.1865C7.13021 22 8.46571 22 11.1367 22H12.8633C15.5343 22 16.8698 22 17.7357 21.1865C18.6017 20.373 18.685 19.0401 18.8516 16.3743Z\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M16 6H21M16 6L15.3778 4.34082C15.0007 3.33524 14.8122 2.83245 14.4402 2.50292C14.3213 2.39765 14.1904 2.3069 14.0501 2.2326C13.6109 2 13.074 2 12 2C10.926 2 10.3891 2 9.9499 2.2326C9.8096 2.3069 9.67865 2.39765 9.55982 2.50292C9.18783 2.83245 8.99928 3.33524 8.62219 4.34082L8 6M16 6H8M3 6H8\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/><path d=\"M9.5 11V17M14.5 11V17\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>", "reset": "<svg viewBox=\"0 0 24 24\" fill=\"none\"><path d=\"M20.0092 2V5.13219C20.0092 5.42605 19.6418 5.55908 19.4537 5.33333C17.6226 3.2875 14.9617 2 12 2C6.47715 2 2 6.47715 2 12C2 17.5228 6.47715 22 12 22C17.5228 22 22 17.5228 22 12\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.5\"/></svg>"};

  const root = document.getElementById("ld-try");
  if (!root) return;
  const frame = root.parentElement;
  // The desktop is drawn at a fixed size and scaled to fit; phones get a taller, narrower one.
  let W = 1000, H = 600;
  const tipEl = document.getElementById("try-tip");

  // ---------- State ----------

  const START = () => ({
    browsers: [
      { id: "chrome-work", name: "Chrome · Work", sub: "you@acme.example", icon: "chrome", badge: "W", color: "#6b4fd8", on: true, priv: true },
      { id: "chrome-personal", name: "Chrome · Personal", sub: "you@example.com", icon: "chrome", badge: "P", color: "#2c7a7b", on: true, priv: true },
      { id: "safari", name: "Safari", sub: "Single profile", icon: "safari", on: true, priv: false },
      { id: "arc", name: "Arc", sub: "Current space", icon: "arc", on: true, priv: true },
      { id: "brave", name: "Brave", sub: "One profile", icon: "brave", on: true, priv: true },
    ],
    apps: [
      { id: "figma", name: "Figma", icon: "figma", domain: "figma.com", mode: "ask" },
      { id: "zoom", name: "Zoom", icon: "zoom", domain: "zoom.us", mode: "auto" },
    ],
    rules: [],          // { host, target }
    lastUsed: {},       // host → target id
    recent: [],         // { url, target, source }
    pickerOn: true,
    steps: new Set(),   // which tips are done
  });
  let S = START();

  const LINKS = [
    { url: "https://docs.google.com/document/d/1Qx7rT/Q3-roadmap", label: "docs.google.com/document/d/1Qx7rT" },
    { url: "https://www.figma.com/design/8x2Hq/Checkout-flow?node-id=1-2", label: "figma.com/design/8x2Hq/Checkout-flow" },
    { url: "https://zoom.us/j/84213377", label: "zoom.us/j/84213377" },
  ];
  const SOURCE = "Team chat";

  // Transient UI state.
  let picker = null;   // { url, options, sel, query, remember, alt, x, y }
  let menuOpen = false;
  let settingsTab = null;
  let toast = null;    // { icon, title, sub, action, onAction }
  let toastTimer = 0;
  let result = null;   // { kind: "browser" | "app", target, url, priv }

  // ---------- Helpers ----------

  const $ = (html) => { const t = document.createElement("template"); t.innerHTML = html.trim(); return t.content.firstElementChild; };
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
  const img = (name) => `<img src="try/${name}.png" alt="">`;
  const host = (url) => new URL(url).hostname.replace(/^www\./, "");
  const pathOf = (url) => { const u = new URL(url); return u.pathname + u.search; };
  const visible = () => S.browsers.filter((b) => b.on);
  const appFor = (url) => S.apps.find((a) => host(url) === a.domain || host(url).endsWith("." + a.domain));
  const byId = (id) => S.browsers.find((b) => b.id === id) || S.apps.find((a) => a.id === id);
  const isApp = (t) => !!t.domain;
  const label = (t) => (isApp(t) ? t.name : t.name);
  const ico = (t) => `<span class="t-ico">${img(t.icon)}${t.badge ? `<span class="t-badge" style="background:${t.color}">${t.badge}</span>` : ""}</span>`;

  // ---------- Tips ----------

  const TIPS = [
    { id: "docs", text: "<strong>Click the Google Docs link</strong> in the chat, then press a number or click a row." },
    { id: "figma", text: "Now <strong>try the Figma link</strong>: the Figma app shows up at key <strong>0</strong>." },
    { id: "zoom", text: "The <strong>Zoom link</strong> skips the picker and opens straight in Zoom. Try it." },
    { id: "menu", text: "Open the <strong>menu bar icon</strong> at the top right for recent links and Settings." },
    { id: "settings", text: "In <strong>Settings</strong>, drag browsers to reorder or switch some off, then click a link again." },
    { id: "done", text: "That's Link Director. <strong>Tip:</strong> turn on <strong>Always open … with my choice</strong> in the picker to make a rule." },
  ];
  function done(id) { S.steps.add(id); renderTip(); }
  function renderTip() {
    if (!tipEl) return;
    const i = TIPS.findIndex((t) => !S.steps.has(t.id));
    const t = TIPS[i === -1 ? TIPS.length - 1 : i];
    tipEl.innerHTML = `<span class="step">${Math.min(i === -1 ? TIPS.length : i + 1, TIPS.length)}</span><span>${t.text}</span>`;
    nudge(t.id);
  }
  function nudge(id) {
    root.querySelectorAll(".nudge").forEach((e) => e.classList.remove("nudge"));
    const map = { docs: 0, figma: 1, zoom: 2 };
    if (id in map) root.querySelectorAll(".t-link")[map[id]]?.classList.add("nudge");
    if (id === "menu") root.querySelector(".t-glyph")?.classList.add("nudge");
  }

  // ---------- Desktop ----------

  function buildDesktop() {
    root.innerHTML = "";
    root.append($(`
      <div class="t-menubar">
        <span class="app">${SOURCE}</span><span class="item">File</span><span class="item">Edit</span><span class="item">View</span>
        <div class="right">
          <button class="t-glyph" aria-label="Link Director menu" title="Link Director"></button>
          <span>Thu 9:41</span>
        </div>
      </div>`));
    const people = [
      { n: "Priya", c: "#c2185b", t: "9:32", txt: `Draft for Thursday's review: <a class="t-link" data-i="0">${LINKS[0].label}</a>` },
      { n: "Sam", c: "#00897b", t: "9:36", txt: `Updated the checkout flow <a class="t-link" data-i="1">${LINKS[1].label}</a>` },
      { n: "Alex", c: "#5e35b1", t: "9:40", txt: `Standup starts now <a class="t-link" data-i="2">${LINKS[2].label}</a>` },
    ];
    root.append($(`
      <div class="t-win t-chat">
        <div class="t-title"><span class="t-lights"><i></i><i></i><i></i></span><span class="name">${SOURCE} <span class="chan"># design-review</span></span></div>
        <div class="t-msgs">${people.map((p) => `
          <div class="t-msg"><div class="t-av" style="background:${p.c}">${p.n[0]}</div>
            <div><div class="who">${p.n}<span>${p.t}</span></div><div class="txt">${p.txt}</div></div></div>`).join("")}
        </div>
      </div>`));
    root.append($(`<div class="t-layer"></div>`));
    root.querySelector(".t-glyph").addEventListener("click", (e) => { e.stopPropagation(); toggleMenu(); });
    root.querySelectorAll(".t-link").forEach((a) => a.addEventListener("click", (e) => {
      e.stopPropagation();
      const p = point(e);
      clickLink(LINKS[+a.dataset.i].url, p.x, p.y);
    }));
  }

  // Stage coordinates of a pointer event, allowing for the scale.
  function point(e) {
    const r = root.getBoundingClientRect(), k = r.width / W;
    return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k };
  }

  // ---------- Routing, as the app does it ----------

  function clickLink(url, x, y) {
    closeMenu();
    const h = host(url);
    if (h === "docs.google.com") done("docs");
    if (h === "figma.com") done("figma");
    if (h === "zoom.us") done("zoom");

    const rule = S.rules.find((r) => r.host === h);
    if (rule && byId(rule.target)) {
      const t = byId(rule.target);
      open(t, url, false);
      showToast(t, `Opened in ${label(t)}`, `${h} · your rule`, "Change", () => openPicker(url, W - 440, 60));
      return;
    }
    if (!S.pickerOn) {
      const t = visible()[0];
      if (!t) return;
      open(t, url, false);
      showToast(t, `Opened in ${label(t)}`, "The picker is off", "Choose", () => openPicker(url, W - 440, 60));
      return;
    }
    const app = appFor(url);
    if (app && app.mode === "auto") {
      open(app, url, false);
      showToast(app, `Opened in ${app.name}`, h + pathOf(url), "Choose a browser", () => openPicker(url, W - 440, 60, true));
      return;
    }
    openPicker(url, x, y);
  }

  function options(url, skipApp) {
    const list = [];
    const app = appFor(url);
    if (app && app.mode !== "off" && !skipApp) list.push({ t: app, key: "0" });
    visible().slice(0, 9).forEach((b, i) => list.push({ t: b, key: String(i + 1) }));
    return list;
  }

  function open(t, url, priv) {
    result = { t, url, priv };
    S.lastUsed[host(url)] = t.id;
    S.recent = [{ url, t, priv }, ...S.recent.filter((r) => r.url !== url)].slice(0, 3);
    renderResult();
  }

  // ---------- Picker ----------

  function openPicker(url, x, y, skipApp) {
    closeMenu();
    const opts = options(url, skipApp);
    const last = S.lastUsed[host(url)];
    let sel = Math.max(0, opts.findIndex((o) => o.t.id === last));
    picker = { url, opts, sel, query: "", remember: false, alt: false, x, y };
    dismissToast();
    renderPicker();
  }
  function closePicker() { picker = null; renderPicker(); }
  function shown() {
    if (!picker) return [];
    const q = picker.query.toLowerCase();
    return picker.opts.filter((o) => !q || label(o.t).toLowerCase().includes(q));
  }
  function choose(o, priv) {
    if (!picker) return;
    const url = picker.url;
    if (picker.remember) S.rules = [...S.rules.filter((r) => r.host !== host(url)), { host: host(url), target: o.t.id }];
    closePicker();
    open(o.t, url, priv && !!o.t.priv);
  }

  function renderPicker() {
    root.querySelector(".t-picker")?.remove();
    if (!picker) return;
    const p = picker, list = shown(), h = host(p.url);
    if (p.sel >= list.length) p.sel = Math.max(0, list.length - 1);
    const hasApp = list.some((o) => isApp(o.t));
    const keys = p.opts.map((o) => +o.key);
    const range = keys.length ? `${Math.min(...keys)}-${Math.max(...keys)}` : "";
    const row = (o, i) => `
      <button class="t-row${i === p.sel ? " sel" : ""}" data-i="${i}">
        <span class="t-key">${o.key}</span>${ico(o.t)}
        <span class="t-rt"><div class="n">${isApp(o.t) ? o.t.name + " app" : esc(o.t.name)}</div>
          <div class="s">${isApp(o.t) ? "Installed · opens straight in the app" : esc(o.t.sub)}</div></span>
        ${isApp(o.t) ? `<span class="t-pill">App</span>` : p.alt && o.t.priv ? `<span class="t-pill">Private</span>` : ""}
      </button>`;
    const el = $(`
      <div class="t-picker" role="dialog" aria-label="Choose where to open ${esc(h)}">
        <div class="t-ph">
          <div class="t-from"><span class="src">${ICON.chat}</span><span>From <b>${SOURCE}</b></span><span class="sp"></span>
            <span class="t-esc">esc</span><button class="t-x" data-close aria-label="Close">${ICON.close}</button></div>
          <div class="t-host">${esc(h)}</div>
          <div class="t-path">${esc(pathOf(p.url))}</div>
        </div>
        <div class="t-sep"></div>
        <div class="t-filter${p.query ? " active" : ""}">${ICON.search}${p.query ? `<span class="q">${esc(p.query)}</span><span class="t-caret"></span>` : `<span class="t-caret"></span><span>Type to filter</span>`}</div>
        <div class="t-rows">
          ${list.length === 0 ? `<div class="t-none">Nothing matches “${esc(p.query)}”</div>` : ""}
          ${list.map((o, i) => (hasApp && i === 1 && isApp(list[0].t) ? `<div class="t-label">Browsers</div>` : "") + row(o, i)).join("")}
        </div>
        <div class="t-sep"></div>
        <div class="t-pf">
          <div class="t-always"><span>Always open <b>${esc(h)}</b> with my choice</span><button class="t-switch${p.remember ? " on" : ""}" data-remember aria-label="Always open with my choice"></button></div>
          <div class="t-hints"><span><kbd>${range}</kbd> open</span><span><kbd>↩</kbd> open selected</span><span><kbd>⌥</kbd> private</span></div>
        </div>
      </div>`);
    root.append(el);
    // Near the pointer, kept inside the desktop.
    const ht = el.offsetHeight;
    const w = el.offsetWidth;
    el.style.left = Math.max(12, Math.min(p.x - 40, W - w - 12)) + "px";
    el.style.top = Math.max(34, Math.min(p.y + 16, H - ht - 12)) + "px";
    el.addEventListener("click", (e) => e.stopPropagation());
    el.querySelector("[data-close]").addEventListener("click", closePicker);
    el.querySelector("[data-remember]").addEventListener("click", () => { p.remember = !p.remember; renderPicker(); });
    el.querySelectorAll(".t-row").forEach((b) => {
      b.addEventListener("mouseenter", () => { if (p.sel !== +b.dataset.i) { p.sel = +b.dataset.i; markSel(); } });
      b.addEventListener("click", (e) => choose(shown()[+b.dataset.i], e.altKey || p.alt));
    });
  }
  function markSel() {
    root.querySelectorAll(".t-picker .t-row").forEach((b) => b.classList.toggle("sel", +b.dataset.i === picker.sel));
  }

  // ---------- Where the link opened ----------

  function renderResult() {
    root.querySelector(".t-layer").innerHTML = "";
    if (!result) return;
    const { t, url, priv } = result, h = host(url);
    let page = "";
    if (priv) {
      page = `<div class="t-page private"><div>${ICON.lock}<b>Private window</b><div style="opacity:.7;margin-top:4px">${esc(h)}</div></div></div>`;
    } else if (h === "docs.google.com") {
      page = `<div class="t-page doc"><div class="t-sheet"><h4>Q3 roadmap</h4>${[92, 100, 84, 96, 70, 0, 88, 100, 62].map((w) => w ? `<div class="t-line" style="width:${w}%"></div>` : `<div style="height:10px"></div>`).join("")}</div></div>`;
    } else if (h === "figma.com") {
      page = `<div class="t-page canvas"><div class="t-side">${[80, 60, 70, 50, 65].map((w) => `<div class="t-line" style="width:${w}%"></div>`).join("")}</div>
        <div class="t-board"><div class="t-frame" data-l="Cart" style="left:24px;top:40px;width:96px;height:180px"></div>
        <div class="t-frame" data-l="Checkout" style="left:136px;top:40px;width:96px;height:180px"></div>
        <div class="t-frame" data-l="Done" style="left:248px;top:40px;width:96px;height:180px"></div></div></div>`;
    } else {
      page = `<div class="t-page meeting">${["P", "S", "A", "Y"].map((c) => `<div class="t-tile">${c}</div>`).join("")}</div>`;
    }
    const titleBar = isApp(t)
      ? `<div class="t-title"><span class="t-lights"><button data-close aria-label="Close"></button><i></i><i></i></span>
           <img class="t-appwin-ico" src="try/${t.icon}.png" alt=""><span class="name">${t.id === "zoom" ? "Zoom Meeting" : "Checkout flow · Figma"}</span></div>`
      : `<div class="t-title"><span class="t-lights"><button data-close aria-label="Close"></button><i></i><i></i></span>
           <span class="t-nav">${ICON.back}${ICON.forward}</span>
           <span class="t-url">${ICON.lock}<span><b>${esc(h)}</b>${esc(pathOf(url))}</span></span>
           <span class="t-chip${priv ? " private" : ""}">${img(t.icon)}${t.badge ? `<i style="background:${t.color}">${t.badge}</i>` : ""}<span>${priv ? "Private" : esc(t.badge ? t.name.split(" · ")[1] : t.name)}</span></span></div>`;
    const win = $(`<div class="t-win t-browser">${titleBar}<div class="t-load"></div>${page}</div>`);
    win.querySelector("[data-close]").addEventListener("click", (e) => { e.stopPropagation(); result = null; renderResult(); });
    root.querySelector(".t-layer").append(win);
  }

  // ---------- Notice ----------

  function showToast(t, title, sub, action, onAction) {
    toast = { t, title, sub, action, onAction };
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { toast = null; renderToast(); }, 5000);
    renderToast();
  }
  function dismissToast() { clearTimeout(toastTimer); toast = null; renderToast(); }
  function renderToast() {
    root.querySelector(".t-toast")?.remove();
    if (!toast) return;
    const el = $(`<div class="t-toast">${img(toast.t.icon)}<div class="tt"><b>${esc(toast.title)}</b><span>${esc(toast.sub)}</span></div>
      ${toast.action ? `<button class="t-act">${esc(toast.action)}</button>` : ""}</div>`);
    el.addEventListener("click", (e) => e.stopPropagation());
    const a = el.querySelector(".t-act");
    if (a) a.addEventListener("click", () => { const f = toast.onAction; toast = null; renderToast(); f(); });
    root.append(el);
  }

  // ---------- Menu bar menu ----------

  function toggleMenu() { menuOpen ? closeMenu() : openMenu(); }
  function openMenu() { closePicker(); dismissToast(); menuOpen = true; done("menu"); renderMenu(); }
  function closeMenu() { if (!menuOpen) return; menuOpen = false; renderMenu(); }
  function renderMenu() {
    root.querySelector(".t-menu")?.remove();
    root.querySelector(".t-glyph").classList.toggle("open", menuOpen);
    if (!menuOpen) return;
    const last = S.recent[0];
    const el = $(`
      <div class="t-menu" role="menu">
        <div class="t-mhead"><div class="tt"><b>Ask where to open links</b><span>${S.pickerOn ? "Shows the picker for every link" : "Links open in " + esc(visible()[0]?.name || "your first browser")}</span></div>
          <button class="t-switch${S.pickerOn ? " on" : ""}" data-toggle aria-label="Ask where to open links"></button></div>
        <div class="t-mline"></div>
        <div class="t-mlabel">Recent links</div>
        ${S.recent.length ? S.recent.map((r, i) => `
          <button class="t-mrow" data-recent="${i}">${img(r.t.icon)}<span class="tt"><div>${esc(host(r.url) + pathOf(r.url))}</div>
            <small>${esc(label(r.t))}${r.priv ? " (private)" : ""} · from ${SOURCE}</small></span><span class="sc">now</span></button>`).join("")
          : `<div class="t-mempty">Links you open show up here.</div>`}
        <button class="t-mrow" data-again ${last ? "" : "disabled"}><span class="tt"><div>Open last link in another browser…</div></span><span class="sc">⌥⌘L</span></button>
        <div class="t-mline"></div>
        <button class="t-mrow" data-settings><span class="tt"><div>Settings…</div></span><span class="sc">⌘,</span></button>
      </div>`);
    el.addEventListener("click", (e) => e.stopPropagation());
    el.querySelector("[data-toggle]").addEventListener("click", () => { S.pickerOn = !S.pickerOn; renderMenu(); });
    el.querySelectorAll("[data-recent]").forEach((b) => b.addEventListener("click", () => {
      const r = S.recent[+b.dataset.recent]; closeMenu(); open(r.t, r.url, r.priv);
    }));
    el.querySelector("[data-again]").addEventListener("click", () => { if (!last) return; closeMenu(); openPicker(last.url, W - 440, 60); });
    el.querySelector("[data-settings]").addEventListener("click", () => { closeMenu(); openSettings("browsers"); });
    root.append(el);
  }

  // ---------- Settings ----------

  function openSettings(tab) { settingsTab = tab; done("settings"); renderSettings(); }
  function renderSettings() {
    root.querySelector(".t-settings")?.remove();
    if (!settingsTab) return;
    const tab = settingsTab;
    let body = "";
    if (tab === "browsers") {
      let n = 0;
      body = `<h5>In the picker</h5><div class="hint">Drag to reorder. Order sets the number key. Switch off the ones you don't use.</div>
        <div class="t-list" data-list>${S.browsers.map((b) => { const k = b.on ? ++n : 0; return `
          <div class="t-li${b.on ? "" : " off"}" data-id="${b.id}"><span class="t-drag" aria-label="Drag to reorder">${ICON.drag}</span>
            <span class="t-key">${k && k <= 9 ? k : "·"}</span>${ico(b)}
            <span class="t-rt"><div class="n">${esc(b.name)}</div><div class="s">${esc(b.sub)}</div></span>
            <button class="t-switch${b.on ? " on" : ""}" data-on="${b.id}" aria-label="Show ${esc(b.name)} in the picker"></button></div>`; }).join("")}</div>`;
    } else if (tab === "apps") {
      const modes = [["auto", "Open automatically"], ["ask", "Show as 0"], ["off", "Off"]];
      body = `<h5>Apps</h5><div class="hint">Links that belong to an installed app can open straight in it, or show it at key 0 in the picker.</div>
        <div class="t-list">${S.apps.map((a) => `
          <div class="t-li">${ico(a)}<span class="t-rt"><div class="n">${a.name}</div><div class="s">${a.domain} links</div></span>
            <span class="t-seg">${modes.map(([m, l]) => `<button class="${a.mode === m ? "on" : ""}" data-app="${a.id}" data-mode="${m}">${l}</button>`).join("")}</span></div>`).join("")}</div>`;
    } else {
      body = `<h5>Rules</h5><div class="hint">Links that match a rule open without the picker, with a notice and a Change button.</div>
        ${S.rules.length ? `<div class="t-list">${S.rules.map((r, i) => { const t = byId(r.target); return `
          <div class="t-li"><span class="t-rt"><div class="n">${esc(r.host)}</div><div class="s">Is on this site, or its subdomains</div></span>
            <span class="t-arrow">→</span>${ico(t)}<span style="min-width:120px;font-weight:600">${esc(label(t))}</span>
            <button class="t-del" data-del="${i}" aria-label="Remove rule">${ICON.remove}</button></div>`; }).join("")}</div>`
          : `<div class="t-empty">No rules yet. In the picker, turn on <b>Always open … with my choice</b> before you pick.</div>`}`;
    }
    const el = $(`
      <div class="t-win t-settings" role="dialog" aria-label="Link Director Settings">
        <div class="t-title"><span class="t-lights"><button data-close aria-label="Close Settings"></button><i></i><i></i></span>
          <span class="t-tabs">${[["browsers", "Browsers"], ["apps", "Apps"], ["rules", "Rules"]].map(([k, l]) => `<button class="${k === tab ? "on" : ""}" data-tab="${k}">${l}</button>`).join("")}</span>
          <span style="width:52px"></span></div>
        <div class="t-sbody">${body}</div>
      </div>`);
    el.addEventListener("click", (e) => e.stopPropagation());
    el.querySelector("[data-close]").addEventListener("click", () => { settingsTab = null; renderSettings(); });
    el.querySelectorAll("[data-tab]").forEach((b) => b.addEventListener("click", () => { settingsTab = b.dataset.tab; renderSettings(); }));
    el.querySelectorAll("[data-on]").forEach((b) => b.addEventListener("click", () => {
      const x = S.browsers.find((y) => y.id === b.dataset.on);
      if (x.on && visible().length === 1) return; // keep at least one
      x.on = !x.on; renderSettings();
    }));
    el.querySelectorAll("[data-app]").forEach((b) => b.addEventListener("click", () => {
      S.apps.find((a) => a.id === b.dataset.app).mode = b.dataset.mode; renderSettings();
    }));
    el.querySelectorAll("[data-del]").forEach((b) => b.addEventListener("click", () => { S.rules.splice(+b.dataset.del, 1); renderSettings(); }));
    const list = el.querySelector("[data-list]");
    if (list) enableDrag(list);
    root.append(el);
  }

  // Drag a browser row up or down, by its handle or anywhere on the row; mouse and touch.
  function enableDrag(list) {
    list.querySelectorAll(".t-li").forEach((li) => li.addEventListener("pointerdown", (e) => {
      if (e.button !== 0 || e.target.closest("button")) return;
      e.preventDefault();
      const rows = [...list.children], from = rows.indexOf(li);
      const k = root.getBoundingClientRect().width / W;
      const rowH = li.offsetHeight, startY = e.clientY;
      let to = from, moved = false;
      const move = (ev) => {
        const dy = (ev.clientY - startY) / k;
        if (!moved && Math.abs(dy) < 3) return;
        moved = true;
        li.classList.add("dragging");
        li.style.transform = `translateY(${dy}px)`;
        to = Math.max(0, Math.min(rows.length - 1, from + Math.round(dy / rowH)));
        rows.forEach((r, i) => {
          if (r === li) return;
          const shift = from < to && i > from && i <= to ? -rowH : from > to && i < from && i >= to ? rowH : 0;
          r.style.transition = "transform .12s";
          r.style.transform = shift ? `translateY(${shift}px)` : "";
        });
      };
      const up = () => {
        window.removeEventListener("pointermove", move);
        window.removeEventListener("pointerup", up);
        window.removeEventListener("pointercancel", up);
        if (moved && to !== from) { const [b] = S.browsers.splice(from, 1); S.browsers.splice(to, 0, b); }
        renderSettings();
      };
      window.addEventListener("pointermove", move);
      window.addEventListener("pointerup", up);
      window.addEventListener("pointercancel", up);
    }));
  }

  // ---------- Keyboard: only while the picker or a menu is open ----------

  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && (picker || menuOpen || settingsTab)) {
      if (picker) closePicker(); else if (menuOpen) closeMenu(); else { settingsTab = null; renderSettings(); }
      e.preventDefault(); return;
    }
    if (!picker || e.metaKey || e.ctrlKey) return;
    const list = shown();
    if (e.key === "Alt") { if (!picker.alt) { picker.alt = true; renderPicker(); } return; }
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      if (list.length) picker.sel = (picker.sel + (e.key === "ArrowDown" ? 1 : list.length - 1)) % list.length;
      markSel(); e.preventDefault(); return;
    }
    if (e.key === "Enter") { if (list[picker.sel]) choose(list[picker.sel], e.altKey); e.preventDefault(); return; }
    const digit = /^Digit(\d)$/.exec(e.code);
    if (digit) {
      const o = picker.opts.find((x) => x.key === digit[1]);
      if (o) choose(o, e.altKey);
      e.preventDefault(); return;
    }
    if (e.key === "Backspace") { picker.query = picker.query.slice(0, -1); picker.sel = 0; renderPicker(); e.preventDefault(); return; }
    if (e.key.length === 1 && /[\p{L} .·-]/u.test(e.key) && !e.altKey) {
      picker.query += e.key; picker.sel = 0; renderPicker(); e.preventDefault();
    }
  });
  document.addEventListener("keyup", (e) => { if (e.key === "Alt" && picker && picker.alt) { picker.alt = false; renderPicker(); } });
  window.addEventListener("blur", () => { if (picker && picker.alt) { picker.alt = false; renderPicker(); } });

  // A click on the desktop closes the picker and the menu, as on a Mac.
  root.addEventListener("click", () => { if (picker) closePicker(); closeMenu(); });

  // ---------- Fit the 1000 × 600 desktop to the page ----------

  function fit() {
    const compact = frame.clientWidth < 720;
    if (compact !== root.classList.contains("compact")) {
      root.classList.toggle("compact", compact);
      [W, H] = compact ? [460, 660] : [1000, 600];
      picker = null; menuOpen = false; renderPicker(); renderMenu();
    }
    const k = Math.min(1, frame.clientWidth / W);
    root.style.transform = `scale(${k})`;
    frame.style.height = H * k + "px";
  }
  new ResizeObserver(fit).observe(frame);

  // ---------- Start, and Reset ----------

  function reset() {
    S = START(); picker = null; menuOpen = false; settingsTab = null; toast = null; result = null;
    buildDesktop(); renderTip(); fit();
  }
  document.getElementById("try-reset")?.addEventListener("click", reset);
  reset();
})();
