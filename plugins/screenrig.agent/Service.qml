import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons

// The screenRIG agent: its head lives in the bar (BarWidget.qml), and it draws
// the screensaver over Omarchy's own while that runs. It falls asleep with the
// screensaver, wakes when it ends, smiles on unlock, and plays the theme's
// notification, lock and unlock sounds.
//
// Settings live on this plugin's entry in shell.json:
//   sounds      (bool, default true)  its sounds
//   screensaver (bool, default true)  draw the screenRIG screensaver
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

  readonly property bool sounds: setting("sounds", true) === true
  readonly property bool screensaver: setting("screensaver", true) === true

  property bool dozing: false
  readonly property bool hyprland: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")

  // For the bar head and the screensaver.
  signal celebrate()
  signal sleepNow()
  signal wakeNow()

  readonly property string soundDir: Quickshell.env("HOME") + "/.local/share/sounds/screenrig/stereo/"
  function play(name) {
    if (!sounds) return
    player.command = ["pw-play", "--volume", "0.7", soundDir + name + ".oga"]
    player.running = true
  }
  Process { id: player }

  // ------------------------------------------------------- the screensaver

  // Omarchy's screensaver windows, by address, from Hyprland's own events:
  // openwindow carries "address,workspace,class,title", closewindow the address.
  property var screensaverWindows: ({})

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      var data = event ? String(event.data) : ""
      if (name === "openwindow") {
        var parts = data.split(",")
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

  // ---------------------------------------------------------------- sounds

  // A notification arrived: two blinks out loud, unless Do Not Disturb is on.
  readonly property var notifications: shell && typeof shell.serviceFor === "function"
    ? shell.serviceFor("omarchy.notifications") : null
  Connections {
    target: root.notifications
    ignoreUnknownSignals: true
    function onArrivingChanged() {
      if (!root.notifications || !root.notifications.arriving) return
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

  ShellIpc {
    target: "screenrig.agent"
    function screensaver(on: bool): void { root.previewScreensaver = on }
    function celebrate(): void { root.celebrate(); root.play("complete") }
    function sleep(): void { root.dozing = true; root.sleepNow() }
    function wake(): void { root.dozing = false; root.wakeNow() }
    function play(name: string): void { root.play(name) }
  }
}
