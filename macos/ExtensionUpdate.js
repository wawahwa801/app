importScripts("statistics.js");

const alarmName = "speedbump-local-update";

async function checkForUpdate() {
  try {
    const response = await fetch(chrome.runtime.getURL("build-id.txt"), { cache: "no-store" });
    const installed = response.ok ? (await response.text()).trim() : "";
    if (/^[a-f0-9]{64}$/.test(installed) && installed !== LOADED_BUILD_ID) {
      chrome.runtime.reload();
    }
  } catch {
    // The next alarm retries if the bundle was being replaced.
  }
}

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === alarmName) void checkForUpdate();
});

async function start() {
  if (!(await chrome.alarms.get(alarmName))) {
    await chrome.alarms.create(alarmName, { periodInMinutes: 0.5 });
  }
  await checkForUpdate();
}

chrome.runtime.onInstalled.addListener(() => void start());
chrome.runtime.onStartup.addListener(() => void start());
void start();
