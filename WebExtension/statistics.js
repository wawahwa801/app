let pendingStatistics = Promise.resolve();
let displayFont;

async function readDisplayFont() {
  const response = await fetch(chrome.runtime.getURL("Sacramento-Regular.ttf"));
  if (!response.ok) throw new Error("Sacramento font is missing");
  const bytes = new Uint8Array(await response.arrayBuffer());
  let raw = "";
  for (const byte of bytes) raw += String.fromCharCode(byte);
  return btoa(raw);
}

chrome.runtime.onMessage.addListener((message, sender, reply) => {
  if (sender.id !== chrome.runtime.id) return;
  if (message?.type === "speedbump-font") {
    // Send the packaged bytes so site font and script policies can't override the wall's typeface.
    displayFont ??= readDisplayFont().catch(() => {
      displayFont = undefined;
      return null;
    });
    displayFont.then(reply);
    return true;
  }
  if (message?.type !== "speedbump-stat") return;
  const { event } = message;
  if (event !== "prevented" && event !== "solved") return;

  // One writer serializes counts from all tabs. Keep the message open until the write finishes.
  pendingStatistics = pendingStatistics.then(async () => {
    const { statistics } = await chrome.storage.local.get("statistics");
    await chrome.storage.local.set({
      statistics: { ...statistics, [event]: (statistics?.[event] ?? 0) + 1 },
    });
    reply(true);
  }).catch(() => reply(false));
  return true;
});
