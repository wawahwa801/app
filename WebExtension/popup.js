const ext = globalThis.chrome;
const CHECKBOXES = ["blockInstagram", "blockYoutube", "hideLikes", "hideViews", "hideFollowers"];

ext.storage.local.get(null, (stored) => {
  const settings = { ...SpeedbumpRules.DEFAULTS, ...stored };
  for (const id of CHECKBOXES) {
    const box = document.getElementById(id);
    box.checked = settings[id];
    box.onchange = () => ext.storage.local.set({ [id]: box.checked });
  }
  document.querySelectorAll('input[name="mode"]').forEach((radio) => {
    radio.checked = radio.value === settings.mode;
    radio.onchange = () => ext.storage.local.set({ mode: radio.value });
  });
  const minutes = document.getElementById("unlockMinutes");
  minutes.value = String(settings.unlockMinutes);
  minutes.onchange = () => ext.storage.local.set({ unlockMinutes: Number(minutes.value) });
});

const tabs = [...document.querySelectorAll('[role="tab"]')];
function selectTab(selected) {
  for (const tab of tabs) {
    const active = tab === selected;
    tab.setAttribute("aria-selected", String(active));
    tab.tabIndex = active ? 0 : -1;
    document.getElementById(tab.getAttribute("aria-controls")).hidden = !active;
  }
}

tabs.forEach((tab) => {
  tab.addEventListener("click", () => selectTab(tab));
  tab.addEventListener("keydown", (event) => {
    if (!["ArrowLeft", "ArrowRight", "Home", "End"].includes(event.key)) return;
    event.preventDefault();
    const next = event.key === "Home" ? tabs[0]
      : event.key === "End" ? tabs.at(-1)
      : tabs[(tabs.indexOf(tab) + 1) % tabs.length];
    selectTab(next);
    next.focus();
  });
});

function showStatistics(statistics) {
  for (const event of ["prevented", "solved"]) {
    document.getElementById(event).textContent = (statistics?.[event] ?? 0).toLocaleString();
  }
}

ext.storage.local.get("statistics", ({ statistics }) => showStatistics(statistics));
ext.storage.onChanged.addListener((changes) => {
  if (changes.statistics) showStatistics(changes.statistics.newValue);
});
