/* global applet */
// Aurora logo for newly created application launchers, same as in dev.getaurora.aurora.desktop.
// This lives in Breeze because all global themes fall back to it, so it isn't limited to the Aurora themes.
// https://github.com/ublue-os/aurora/issues/3376
applet.currentConfigGroup = ["General"]
applet.writeConfig("icon", "distributor-logo-symbolic")
applet.reloadConfig()
