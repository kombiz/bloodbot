import { resolve } from "node:path";

// The fixture also holds database credentials and API secrets. Only pass the
// settings required to reach the user's display, fonts and Vulkan driver.
export function clientLaunch(verify: boolean) {
  const build = resolve("apps/blood-bot/build");
  const env: NodeJS.ProcessEnv = { PATH: process.env.PATH };
  if (process.platform === "linux") {
    for (const key of [
      "HOME",
      "LANG",
      "LC_ALL",
      "LC_CTYPE",
      "DISPLAY",
      "XAUTHORITY",
      "WAYLAND_DISPLAY",
      "XDG_RUNTIME_DIR",
      "XDG_CONFIG_HOME",
      "XDG_CACHE_HOME",
      "XDG_DATA_HOME",
      "XDG_DATA_DIRS",
      "DBUS_SESSION_BUS_ADDRESS",
      "VK_DRIVER_FILES",
      "VK_ICD_FILENAMES",
    ]) {
      const value = process.env[key];
      if (value) env[key] = value;
    }
    // Blood 0.0.25 only supports GPU readback on headless Linux surfaces.
    // Verification instead captures the real, visible X11 window.
    if (verify) {
      if (!env.DISPLAY) throw Error("Linux verification needs X11. Run under xvfb-run -a.");
      delete env.WAYLAND_DISPLAY;
    }
    const root = resolve(build, verify ? "linux-verify" : "linux");
    env.BLOOD_BOT_ASSETS = resolve(root, "share/bloodbot");
    return { executable: resolve(root, "bin/BloodBot"), env };
  }
  const root = resolve(build, verify ? "Verify.app" : "Blood Bot.app", "Contents");
  env.BLOOD_BOT_ASSETS = resolve(root, "Resources");
  return { executable: resolve(root, "MacOS/BloodBot"), env };
}
