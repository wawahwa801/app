(function () {
  const R = globalThis.SpeedbumpRules;
  const ext = globalThis.chrome;
  const site = R.siteOf(location.hostname);
  if (!site) return;

  const STATE_KEY = "speedbump-session";
  const HIDDEN_ATTR = "data-speedbump-hidden";
  let settings = { ...R.DEFAULTS };
  let unlockedUntil = 0;
  let wall = null;
  let countedAttempt = false;
  let requestedFont = false;
  let lastPath = null;
  let lastAllowed = true;
  let scanQueued = false;

  function readSession() {
    try {
      return JSON.parse(sessionStorage.getItem(STATE_KEY));
    } catch {
      return null;
    }
  }

  function writeSession(state) {
    try {
      sessionStorage.setItem(STATE_KEY, JSON.stringify(state));
    } catch {
      // Private browsing can refuse storage. A sent reel then shows the wall, which is safe.
    }
  }

  function isEnabled() {
    return site === "instagram" ? settings.blockInstagram : settings.blockYoutube;
  }

  function isBlockedPath() {
    const path = location.pathname;
    if (site === "youtube") return !R.evaluateYoutube(path).allowed;
    // Evaluate once per path, since the sent-reel state changes as it's read.
    if (path !== lastPath) {
      const result = R.evaluateInstagram(path, readSession());
      writeSession(result.state);
      lastPath = path;
      lastAllowed = result.allowed;
      queueScan();
    }
    return !lastAllowed;
  }

  function check() {
    const blocked = isBlockedPath();
    if (blocked && isEnabled() && Date.now() >= unlockedUntil && document.documentElement) {
      showWall();
    } else {
      countedAttempt = false;
      removeWall();
    }
    if (wall) {
      if (!wall.host.isConnected) mountWall();
      // At document_start the body may arrive after the wall.
      if (document.body && !document.body.inert) {
        document.body.inert = true;
        wall.inertBody = document.body;
      }
      document.querySelectorAll("video").forEach((video) => video.pause());
    }
  }

  function removeWall() {
    if (!wall) return;
    if (wall.inertBody) wall.inertBody.inert = false;
    wall.dialog.close?.();
    wall.host.remove();
    clearInterval(wall.timer);
    document.removeEventListener("visibilitychange", wall.updateWait);
    wall = null;
  }

  function goBack() {
    const before = location.href;
    history.back();
    setTimeout(() => {
      if (location.href === before) location.assign("/");
    }, 800);
  }

  function record(event) {
    try {
      ext.runtime.sendMessage({ type: "speedbump-stat", event }, () => {
        void ext.runtime.lastError;
      });
    } catch {
      // The browser can replace the extension before an already-open tab reloads.
    }
  }

  function unlock(solved) {
    if (!wall) return;
    if (solved) record("solved");
    unlockedUntil = Date.now() + settings.unlockMinutes * 60000;
    countedAttempt = false;
    ext.storage.local.set({ [`unlockedUntil_${site}`]: unlockedUntil });
    removeWall();
  }

  function element(tag, props = {}, ...children) {
    const node = Object.assign(document.createElement(tag), props);
    node.append(...children);
    return node;
  }

  function mountWall() {
    const { host, dialog } = wall;
    document.documentElement.append(host);
    if (typeof dialog.showModal === "function") {
      // Sites can cover a fixed overlay. A modal is placed above document stacking contexts.
      if (dialog.open) dialog.close();
      dialog.showModal();
    } else {
      dialog.open = true;
      dialog.focus();
    }
  }

  function showWall() {
    if (wall) return;
    if (!requestedFont && typeof FontFace === "function") {
      requestedFont = true;
      try {
        ext.runtime.sendMessage({ type: "speedbump-font" }, (encoded) => {
          if (ext.runtime.lastError || !encoded) return;
          const bytes = Uint8Array.from(atob(encoded), (char) => char.charCodeAt(0));
          const font = new FontFace("Tendere Sacramento", bytes);
          font.load().then((loaded) => document.fonts.add(loaded)).catch(() => {});
        });
      } catch {
        // The fallback face remains available in a tab still running the old extension.
      }
    }
    const host = element("div");
    host.style.cssText = "all:initial!important;position:fixed!important;inset:0!important;z-index:2147483647!important;display:block!important";
    const shadow = host.attachShadow({ mode: "closed" });
    const styles = `
      :host { color-scheme: light dark; }
      .wall {
        --ink: #292824; --muted: #615c56; --base: #eae7e4; --glass: #fff9f1c9;
        --edge: #ffffffcf; --line: #493d382e; --accent: #a33e16; --teal: #206b65; --error: #a12922;
        position: fixed; inset: 0; width: 100%; height: 100%; max-width: none; max-height: none;
        margin: 0; border: 0; overflow: auto; overscroll-behavior: contain; box-sizing: border-box;
        display: grid; padding: clamp(18px, 5vw, 64px); outline: none;
        background: radial-gradient(ellipse at 13% 6%, #ecab805e, transparent 45%),
          radial-gradient(ellipse at 89% 95%, #5aaaa445, transparent 46%), var(--base);
        color: var(--ink); font: 16px/1.55 -apple-system, system-ui, sans-serif;
      }
      .wall::backdrop { background: var(--base, #eae7e4); }
      .inner {
        box-sizing: border-box; width: min(100%, 510px); margin: auto; padding: clamp(22px, 5vw, 40px);
        display: flex; flex-direction: column; gap: 14px; border: 1px solid var(--edge); border-radius: 32px;
        background: linear-gradient(145deg, var(--glass), transparent), var(--glass);
        box-shadow: inset 0 1px 0 var(--edge), 0 24px 64px #261d1522;
        animation: arrive 230ms ease-out;
      }
      .inner p, h1 { margin: 0; }
      .brand { color: var(--accent); font: 400 clamp(48px, 9vw, 66px)/1.14 "Tendere Sacramento", "Snell Roundhand", cursive; }
      h1 { font-size: clamp(19px, 4vw, 25px); font-weight: 650; line-height: 1.25; }
      .timer { display: grid; gap: 8px; padding: 14px 16px; border: 1px solid var(--line); border-radius: 18px; background: var(--glass); }
      .count { color: var(--teal); font-size: 47px; line-height: 1.07; font-weight: 300; font-variant-numeric: tabular-nums; }
      progress { width: 100%; height: 6px; appearance: none; border: 0; border-radius: 6px; overflow: hidden; background: var(--line); accent-color: var(--teal); }
      progress::-webkit-progress-bar { background: transparent; }
      progress::-webkit-progress-value { border-radius: 6px; background: var(--teal); }
      small { color: var(--muted); }
      button, input { font: inherit; border: 1px solid var(--line); border-radius: 14px; padding: 10px 14px; width: 100%; box-sizing: border-box; }
      button { background: var(--glass); color: var(--ink); cursor: pointer; transition: background-color 150ms, border-color 150ms; }
      button:hover:not(:disabled) { border-color: var(--accent); }
      button.primary { background: #a33e16; border-color: transparent; color: white; font-weight: 600; }
      button.primary:hover:not(:disabled) { background: #8d3010; }
      button:disabled { opacity: .55; cursor: default; }
      button:focus-visible, input:focus-visible { outline: 2px solid var(--teal); outline-offset: 2px; }
      input { background: var(--glass); color: var(--ink); }
      .error { color: var(--error); }
      .error:empty { display: none; }
      @keyframes arrive { from { transform: translateY(7px); } to { transform: none; } }
      @media (prefers-reduced-motion: reduce) { .inner { animation: none; } button { transition: none; } }
      @media (prefers-color-scheme: dark) {
        .wall { --ink: #f7f1ea; --muted: #c6bcb4; --base: #211f1f; --glass: #363130ae;
          --edge: #f3d7c435; --line: #e9cabd53; --accent: #ffac7e; --teal: #8bcfc3; --error: #ff9b93; }
      }
    `;
    if ("adoptedStyleSheets" in shadow && typeof CSSStyleSheet.prototype.replaceSync === "function") {
      // Safari can refuse a <style> element under the page's content security policy.
      const sheet = new CSSStyleSheet();
      sheet.replaceSync(styles);
      shadow.adoptedStyleSheets = [sheet];
    } else {
      shadow.append(element("style", { textContent: styles }));
    }
    const inner = element("div", { className: "inner" });
    const dialog = element("dialog", { className: "wall" }, inner);
    dialog.setAttribute("role", "dialog");
    dialog.setAttribute("aria-modal", "true");
    dialog.setAttribute("aria-labelledby", "tendere-blocked-section");
    dialog.addEventListener("cancel", (event) => {
      event.preventDefault();
      goBack();
    });
    shadow.append(dialog);
    inner.append(element("header", {},
      element("div", { className: "brand", textContent: "Tendere" }),
      element("h1", { id: "tendere-blocked-section", textContent: site === "instagram" ? "Instagram Reels" : "YouTube Shorts" }),
    ));
    wall = { host, dialog, timer: null };
    if (settings.mode === "aime") buildAime(inner);
    else buildWait(inner);
    inner.append(
      element("button", { textContent: "Go back", onclick: goBack }),
      element("small", { textContent: `Opens for ${settings.unlockMinutes} min once you get through.` }),
    );
    mountWall();
    if (!countedAttempt) {
      countedAttempt = true;
      record("prevented");
    }
  }

  function buildWait(inner) {
    const count = element("div", { className: "count" });
    const progress = element("progress", { max: R.WAIT_SECONDS, value: 0 });
    progress.setAttribute("aria-label", "Time waited");
    const proceed = element("button", { className: "primary", textContent: "Wait…", disabled: true, onclick: () => unlock(false) });
    inner.append(element("p", { textContent: "Still want to go in? Stay on this page for a minute." }),
      element("div", { className: "timer" }, count, progress), proceed);
    let end = Date.now() + R.WAIT_SECONDS * 1000;
    const tick = () => {
      // Leaving the tab restarts the minute, so the time can't pass in the background.
      if (document.hidden) end = Date.now() + R.WAIT_SECONDS * 1000;
      const left = Math.max(0, Math.ceil((end - Date.now()) / 1000));
      const label = `${left}s`;
      if (label !== count.textContent) count.textContent = label;
      progress.value = R.WAIT_SECONDS - left;
      proceed.disabled = left > 0;
      const buttonTitle = left > 0 ? "Wait…" : "Continue";
      if (proceed.textContent !== buttonTitle) proceed.textContent = buttonTitle;
    };
    wall.updateWait = () => {
      end = Date.now() + R.WAIT_SECONDS * 1000;
      tick();
    };
    document.addEventListener("visibilitychange", wall.updateWait);
    wall.timer = setInterval(() => {
      if (proceed.disabled) tick();
    }, 250);
    tick();
  }

  function buildAime(inner) {
    const problems = globalThis.SPEEDBUMP_PROBLEMS;
    let problem = problems[Math.floor(Math.random() * problems.length)];
    const text = element("p", { textContent: problem.text });
    const input = element("input", { inputMode: "numeric", maxLength: 3, placeholder: "Answer" });
    const message = element("p", { className: "error" });
    input.setAttribute("aria-label", "Answer");
    message.setAttribute("role", "status");
    const submit = element("button", { className: "primary", textContent: "Submit" });
    const other = element("button", { textContent: "Different problem" });
    const lock = () => {
      let left = R.WRONG_ANSWER_LOCK_SECONDS;
      submit.disabled = other.disabled = true;
      const step = () => {
        submit.textContent = left > 0 ? `Try again in ${left}s` : "Submit";
        if (left <= 0) {
          submit.disabled = other.disabled = false;
          clearInterval(wall.timer);
        }
        left -= 1;
      };
      wall.timer = setInterval(step, 1000);
      step();
    };
    submit.onclick = () => {
      if (R.isCorrectAnswer(input.value, problem.answer)) return unlock(true);
      input.value = "";
      message.textContent = "That's not it.";
      lock();
    };
    input.addEventListener("keydown", (event) => {
      if (event.key === "Enter") submit.click();
    });
    other.onclick = () => {
      const rest = problems.filter((p) => p.id !== problem.id);
      problem = rest[Math.floor(Math.random() * rest.length)];
      text.textContent = problem.text;
      input.value = "";
      message.textContent = "";
      lock();
    };
    inner.append(
      element("p", { textContent: "Solve this to go in. The answer is an integer from 000 to 999." }),
      text, input, message, submit, other,
    );
  }

  function scanMetrics() {
    scanQueued = false;
    const inChat = /^\/direct(?:\/|$)/.test(location.pathname);
    document.querySelectorAll(`[${HIDDEN_ATTR}]`).forEach((node) => {
      const key = R.metricSetting(node.textContent);
      if (inChat || !key || !settings[key]) {
        node.style.removeProperty("opacity");
        node.removeAttribute(HIDDEN_ATTR);
      }
    });
    // Never touch chats, where a message could read "5 likes".
    if (site !== "instagram" || inChat) return;
    if (!settings.hideLikes && !settings.hideViews && !settings.hideFollowers) return;
    document.querySelectorAll("a, span, div, li, section").forEach((node) => {
      if (node.hasAttribute(HIDDEN_ATTR) || node.childElementCount > 4) return;
      const key = R.metricSetting(node.textContent);
      if (key && settings[key]) {
        // Opacity keeps the element tappable, so a follower-list link still opens.
        node.style.setProperty("opacity", "0", "important");
        node.setAttribute(HIDDEN_ATTR, "");
      }
    });
  }

  function queueScan() {
    if (scanQueued) return;
    scanQueued = true;
    setTimeout(scanMetrics, 200);
  }

  function start() {
    ext.storage.local.get(null, (stored) => {
      settings = { ...R.DEFAULTS, ...stored };
      unlockedUntil = stored[`unlockedUntil_${site}`] || 0;
      check();
      queueScan();
      new MutationObserver(queueScan).observe(document, { childList: true, subtree: true, characterData: true });
      // Both sites navigate without page loads, and they do it from page scripts this
      // script can't hook, so the path is checked on a short interval instead.
      setInterval(check, 400);
    });
    ext.storage.onChanged.addListener((changes) => {
      for (const [key, change] of Object.entries(changes)) settings[key] = change.newValue;
      if (changes[`unlockedUntil_${site}`]) unlockedUntil = changes[`unlockedUntil_${site}`].newValue;
      if (changes.mode) removeWall();
      check();
      queueScan();
    });
  }

  start();
})();
