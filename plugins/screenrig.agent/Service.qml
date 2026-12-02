import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons

// The screenRIG agent as a desk companion. One window per screen sits on the
// desktop layer (under every window, over the wallpaper) in the bottom-right
// corner. It looks at whatever takes your attention (the window that gets
// focus or opens) and at notifications as they arrive, dozes when the
// screensaver starts and wakes when it ends. Clicking it makes it happy.
//
// Settings live on this plugin's entry in shell.json:
//   shown   (bool, default true)   the companion on the desktop
//   sounds  (bool, default true)   its sounds and the theme's event sounds
//   size    (int,  default 96)     head width in px, before font scaling
//   layer   ("desktop" | "above")  under windows, or above them
//   screensaver (bool, default true) draw the screenRIG screensaver
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string pluginId: "screenrig.agent"
  readonly property var entry: {
    var cfg = shell ? shell.shellConfig : null
    var list = cfg && Array.isArray(cfg.plugins) ? cfg.plugins : []
    for (var i = 0; i < list.length; i++)
      if (list[i] && String(list[i].id || "") === pluginId) return list[i]
    return ({})
  }
  function setting(key, fallback) { return entry[key] === undefined ? fallback : entry[key] }

  readonly property bool shown: setting("shown", true) === true
  readonly property bool sounds: setting("sounds", true) === true
  readonly property int size: Math.max(48, Math.min(256, Number(setting("size", 96)) || 96))
  readonly property bool above: String(setting("layer", "desktop")) === "above"

  property bool dozing: false
  readonly property bool hyprland: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")

  // Emitted for the windows: every companion reacts.
  signal celebrate()
  signal glance(real x, real y, bool startled)
  signal sleepNow()
  signal wakeNow()

  readonly property string soundDir: Quickshell.env("HOME") + "/.local/share/sounds/screenrig/stereo/"
  function play(name) {
    if (!sounds) return
    player.command = ["pw-play", "--volume", "0.7", soundDir + name + ".oga"]
    player.running = true
  }
  Process { id: player }

  function updateEntry(change) {
    if (!shell || typeof shell.updateEntryInline !== "function") return
    var current = JSON.parse(JSON.stringify(entry || {}))
    for (var k in change) current[k] = change[k]
    shell.updateEntryInline(pluginId, current)
  }

  function toggleShown() { updateEntry({ shown: !shown }) }

  // ---------------------------------------------------------- the desktop

  // Omarchy's screensaver windows, by address, from Hyprland's own events:
  // openwindow carries "address,workspace,class,title", closewindow the address.
  property var screensaverWindows: ({})

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      var data = event ? String(event.data) : ""
      if (name === "activewindowv2" && data !== "" && data !== ",") {
        Qt.callLater(root.lookAtWindow, data.replace(/^0x/, ""), false)
      } else if (name === "openwindow") {
        var parts = data.split(",")
        if (parts.length >= 3 && parts[2] !== "org.omarchy.screensaver")
          Qt.callLater(root.lookAtWindow, parts[0].replace(/^0x/, ""), true)
        if (parts.length >= 3 && parts[2] === "org.omarchy.screensaver") {
          var next = Object.assign({}, root.screensaverWindows)
          next[parts[0].replace(/^0x/, "")] = true
          root.screensaverWindows = next
          root.syncScreensaver()
        }
      } else if (name === "closewindow" && root.screensaverWindows[data.replace(/^0x/, "")]) {
        var rest = Object.assign({}, root.screensaverWindows)
        delete rest[data.replace(/^0x/, "")]
        root.screensaverWindows = rest
        root.syncScreensaver()
      }
    }
  }

  // The agent's eyes follow your attention: the centre of the window that
  // took focus, in global layout pixels. It knows the window from Hyprland's
  // own list, refreshed for the occasion.
  function lookAtWindow(address, startled) {
    if (dozing) return
    Hyprland.refreshToplevels()
    var levels = Hyprland.toplevels.values
    for (var i = 0; i < levels.length; i++) {
      var ipc = levels[i].lastIpcObject
      if (!ipc || String(ipc.address || "").replace(/^0x/, "") !== address) continue
      if (!ipc.at || !ipc.size) return
      glance(ipc.at[0] + ipc.size[0] / 2, ipc.at[1] + ipc.size[1] / 2, startled)
      return
    }
  }

  function syncScreensaver() {
    var up = Object.keys(screensaverWindows).length > 0
    if (up && !dozing) { dozing = true; sleepNow() }
    else if (!up && dozing) { dozing = false; wakeNow() }
  }

  // A missed closewindow must never leave the screensaver over a live
  // desktop: while it is up, ask Hyprland for the real window list.
  Process {
    id: clientsProbe
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var list = JSON.parse(text)
          var live = {}
          for (var i = 0; i < list.length; i++)
            if (list[i].class === "org.omarchy.screensaver") live[String(list[i].address).replace(/^0x/, "")] = true
          root.screensaverWindows = live
          root.syncScreensaver()
        } catch (e) {}
      }
    }
  }
  Timer {
    interval: 4000
    repeat: true
    running: root.dozing && root.hyprland
    onTriggered: clientsProbe.running = true
  }

  // A notification arrived: look up toward where they appear, and blink twice
  // out loud unless Do Not Disturb is on.
  readonly property var notifications: shell && typeof shell.serviceFor === "function"
    ? shell.serviceFor("omarchy.notifications") : null
  Connections {
    target: root.notifications
    ignoreUnknownSignals: true
    function onArrivingChanged() {
      if (!root.notifications || !root.notifications.arriving) return
      var s = Quickshell.screens.length ? Quickshell.screens[0] : null
      root.glance(s ? s.width : 4000, 0, true)
      if (!root.notifications.doNotDisturb) root.play("message-new-instant")
    }
  }

  // Lock and unlock. The lock screen is the stock service or a clone of it.
  readonly property var lockService: shell && typeof shell.serviceFor === "function"
    ? (shell.serviceFor("omarchy.lock") || shell.serviceFor("io.github.sirjul1337.lock-explorer")) : null
  property bool wasLocked: false
  Connections {
    target: root.lockService
    ignoreUnknownSignals: true
    function onLockedChanged() {
      var now = !!root.lockService.locked
      if (now === root.wasLocked) return
      root.wasLocked = now
      root.play(now ? "screen-lock" : "screen-unlock")
      if (!now) root.celebrate()
    }
  }

  // --------------------------------------------------------------- windows

  Variants {
    model: root.shown ? Quickshell.screens : []
    delegate: Component {
      CompanionWindow {
        required property var modelData
        screen: modelData
        service: root
      }
    }
  }

  // The screenRIG screensaver, over Omarchy's own while it runs.
  readonly property bool screensaver: setting("screensaver", true) === true
  property bool previewScreensaver: false
  Variants {
    model: (root.screensaver && root.dozing) || root.previewScreensaver ? Quickshell.screens : []
    delegate: Component {
      ScreensaverWindow {
        required property var modelData
        screen: modelData
        service: root
      }
    }
  }

  ShellIpc {
    target: "screenrig.agent"
    function screensaver(on: bool): void { root.previewScreensaver = on }
    function celebrate(): void { root.celebrate(); root.play("complete") }
    function sleep(): void { root.dozing = true; root.sleepNow() }
    function wake(): void { root.dozing = false; root.wakeNow() }
    function toggle(): void { root.toggleShown() }
    function play(name: string): void { root.play(name) }
  }
}
