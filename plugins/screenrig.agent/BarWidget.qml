import QtQuick
import qs.Commons
import qs.Ui

// The Omarchy menu button, worn by the agent: the colour logomark, alive,
// blinking and glancing in the bar. It behaves like the stock button:
// left-click opens the Omarchy menu, right-click opens a terminal.
BarWidget {
  id: root
  moduleName: "screenrig.agent"

  readonly property var svc: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor(moduleName) : null

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    iconComponent: Component {
      Item {
        LogoCharacter {
          id: head
          size: Math.round(button.iconSize * 1.45)
          x: Math.round((parent.width - width) / 2)
          y: Math.round((parent.height - height) / 2)
          frameColor: "#F8B334"
          faceColor: "#2A3547"
          eyeColor: "#FFFFFF"
          Connections {
            target: root.svc
            function onCelebrate() { head.celebrate() }
            function onSleepNow() { head.sleep() }
            function onWakeNow() { head.wakeUp() }
          }
        }
      }
    }
    onPressed: function(buttonCode) {
      if (!root.bar) return
      if (buttonCode === Qt.RightButton) {
        root.bar.run("xdg-terminal-exec")
        return
      }
      if (root.svc) root.svc.play("screenrig-panel-pop")
      root.bar.run("omarchy-shell shell toggle omarchy.menu '{\"menu\":\"root\"}'")
    }
  }
}
