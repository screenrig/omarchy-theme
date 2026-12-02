import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons

// One screen's companion: the agent's head standing on a hairline shelf in the
// bottom-right corner. Only the head takes clicks; the rest of the window lets
// them through.
PanelWindow {
  id: window

  property var service: null

  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property int headSize: Math.round((service ? service.size : 96) * Style.fontScale)
  readonly property int margin: Math.round(headSize * 0.5)

  anchors { bottom: true; right: true }
  margins { bottom: margin; right: margin }
  implicitWidth: headSize + 48
  implicitHeight: Math.round(headSize * 176 / 224) + 48
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: service && service.above ? WlrLayer.Top : WlrLayer.Bottom
  WlrLayershell.namespace: "screenrig-agent"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region { item: character }

  // The window's top-left in global layout pixels.
  readonly property real originX: (monitor ? monitor.x : 0) + (screen ? screen.width : 0) - width - margin
  readonly property real originY: (monitor ? monitor.y : 0) + (screen ? screen.height : 0) - height - margin

  function localPoint(gx, gy) {
    return Qt.point(gx - originX - character.x, gy - originY - character.y)
  }

  Connections {
    target: window.service
    function onGlance(x, y, startled) {
      character.follow = false
      character.glanceAt(window.localPoint(x, y), startled)
      stillTimer.restart()
    }
    function onCelebrate() { character.celebrate() }
    function onSleepNow() { character.follow = false; character.sleep() }
    function onWakeNow() { character.wakeUp() }
  }

  Timer {
    id: stillTimer
    interval: 2600
    onTriggered: character.follow = false
  }

  // The shelf: a hairline the head stands on, the foreground at 14%.
  Rectangle {
    anchors.horizontalCenter: character.horizontalCenter
    y: character.y + character.height + 6
    width: character.width + 28
    height: 1
    color: Qt.rgba(Color.foreground.r, Color.foreground.g, Color.foreground.b, 0.14)
  }

  LogoCharacter {
    id: character
    size: window.headSize
    x: (window.width - width) / 2
    y: 20
    frameColor: "#F8B334"
    faceColor: "#2A3547"
    eyeColor: "#FFFFFF"

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      hoverEnabled: true
      onEntered: if (!character.asleep) character.glanceAt(Qt.point(mouseX, mouseY), true)
      onPositionChanged: function(mouse) {
        character.target = Qt.point(mouse.x, mouse.y)
        character.follow = true
        stillTimer.restart()
      }
      onClicked: function(mouse) {
        if (!window.service) return
        if (mouse.button === Qt.RightButton) {
          window.service.toggleShown()
          return
        }
        if (character.asleep) { character.wakeUp(); window.service.play("screen-unlock") }
        else { character.celebrate(); window.service.play("complete") }
      }
    }
  }
}
