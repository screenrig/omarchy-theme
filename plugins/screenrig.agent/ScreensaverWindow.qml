import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons

// The screenRIG screensaver. Omarchy's idle service still starts and stops
// its own screensaver window (class org.omarchy.screensaver), which keeps the
// keyboard and decides when to leave; this layer is drawn over it, takes no
// input, and goes when that window goes.
//
// The agent sleeps, breathing, under the time. Every minute the group drifts
// to a new spot so nothing stays lit on one place of the panel, and now and
// then the agent opens its eyes, looks around, and dozes off again.
PanelWindow {
  id: window

  property var service: null

  anchors { top: true; bottom: true; left: true; right: true }
  color: "#19212C"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "screenrig-screensaver"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {}

  readonly property real unit: Math.max(1, Math.min(width / 1920, height / 1080))
  property date now: new Date()
  Timer { interval: 1000; running: true; repeat: true; onTriggered: window.now = new Date() }

  // Fade in from black over the stock screensaver.
  Rectangle {
    id: veil
    anchors.fill: parent
    color: "#000000"
    opacity: 1
    Component.onCompleted: fadeIn.start()
    NumberAnimation on opacity { id: fadeIn; running: false; to: 0; duration: 1400; easing.type: Easing.InOutQuad }
    z: 10
  }

  Item {
    id: group
    width: Math.round(420 * window.unit)
    height: column.implicitHeight
    x: (window.width - width) / 2
    y: (window.height - height) / 2

    // Placed in the centre first; only the minute drifts animate.
    property bool drifting: false
    Behavior on x { enabled: group.drifting; NumberAnimation { duration: 9000; easing.type: Easing.InOutSine } }
    Behavior on y { enabled: group.drifting; NumberAnimation { duration: 9000; easing.type: Easing.InOutSine } }

    Column {
      id: column
      width: parent.width
      spacing: Math.round(26 * window.unit)

      LogoCharacter {
        id: agent
        anchors.horizontalCenter: parent.horizontalCenter
        size: Math.round(180 * window.unit)
        frameColor: "#F8B334"
        faceColor: "#2A3547"
        eyeColor: "#FFFFFF"
        Component.onCompleted: sleep()
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatTime(window.now, "HH:mm")
        color: "#D3D8E0"
        opacity: 0.9
        font.family: "Agave Nerd Font"
        font.pixelSize: Math.round(84 * window.unit)
        font.bold: true
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDate(window.now, "dddd d MMMM").toUpperCase()
        color: "#9CA3AF"
        font.family: "Agave Nerd Font"
        font.pixelSize: Math.round(15 * window.unit)
        font.letterSpacing: 3 * window.unit
      }
    }
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Math.round(56 * window.unit)
    opacity: 0.8
    Text { text: "screen"; color: "#F8B334"; font.family: "Agave Nerd Font"; font.pixelSize: Math.round(18 * window.unit) }
    Text { text: "RIG"; color: "#FFFFFF"; font.family: "Agave Nerd Font"; font.pixelSize: Math.round(18 * window.unit); font.bold: true }
  }

  // Drift: a new spot inside the middle 60% of the screen every minute.
  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: {
      group.drifting = true
      var mx = window.width * 0.2, my = window.height * 0.16
      group.x = mx + Math.random() * Math.max(0, window.width - 2 * mx - group.width)
      group.y = my + Math.random() * Math.max(0, window.height - 2 * my - group.height)
    }
  }

  // A peek now and then: wake, look around, doze again.
  Timer {
    id: peek
    interval: 35000 + Math.random() * 40000
    running: true
    repeat: true
    onTriggered: {
      interval = 35000 + Math.random() * 40000
      agent.wakeUp()
      resleep.restart()
    }
  }
  Timer { id: resleep; interval: 3200; onTriggered: agent.sleep() }
}
