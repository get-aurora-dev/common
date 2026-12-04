/* global applet */
// Default pinned apps for newly created task managers, e.g. Add Panel > Default Panel.
// Plasma's built-in default pins Discover, which we don't ship.
// This lives in Breeze because all global themes fall back to it, so it isn't limited to the Aurora themes.
// Only runs when the widget gets created, pinned apps of existing panels are not touched.
// Keep in sync with dev.getaurora.aurora.desktop/contents/layouts/org.kde.plasma.desktop-layout.js
// https://github.com/ublue-os/aurora/issues/3376
applet.currentConfigGroup = ["General"]
applet.writeConfig("launchers", [
    "preferred://browser",
    "applications:io.github.kolunmi.Bazaar.desktop",
    "applications:org.kde.konsole.desktop",
    "preferred://filemanager"
])
applet.reloadConfig()
