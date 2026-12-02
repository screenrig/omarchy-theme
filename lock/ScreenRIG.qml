// screenRIG lock screen, a design for the Lock Screen Explorer plugin
// (io.github.sirjul1337.lock-explorer). The theme installs it as
// ~/.config/omarchy/lock-designs/ScreenRIG.qml and selects it.
//
// The agent keeps watch: it looks down at the field while you type, squints
// and shakes its head at a wrong password, and smiles when the screen opens.
import QtQuick
import qs.Commons
import "../plugins/io.github.sirjul1337.lock-explorer/designs"
import "../plugins/screenrig.agent"

DesignBase {
  id: lock
  inputItem: field.input

  readonly property color ground: "#2A3547"
  readonly property color well: "#202A38"
  readonly property color amber: "#F8B334"
  readonly property color fg: "#D3D8E0"
  readonly property color bright: "#FFFFFF"
  readonly property color muted: "#9CA3AF"
  readonly property color ember: "#E6664D"
  readonly property string face: "Agave Nerd Font"

  // A 12-column grid with a safe margin of one column.
  readonly property real col: width / 12
  readonly property real unit: Math.max(1, Math.min(width / 1920, height / 1080))

  Rectangle { anchors.fill: parent; color: lock.ground }
  Wallpaper { anchors.fill: parent; lock: lock; blur: 0.9; dim: 0.55; vignette: false; opacity: 0.55 }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    onClicked: { lock.wakeRequested(); lock.forcePasswordFocus() }
    onPositionChanged: function(mouse) {
      lock.wakeRequested()
      agent.target = agent.mapFromItem(lock, mouse.x, mouse.y)
    }
  }

  // ----------------------------------------------------------- top rail

  Row {
    x: lock.col * 0.5
    y: Math.round(48 * lock.unit)
    spacing: 0
    Text { text: "screen"; color: lock.amber; font.family: lock.face; font.pixelSize: Math.round(26 * lock.unit) }
    Text { text: "RIG"; color: lock.bright; font.family: lock.face; font.pixelSize: Math.round(26 * lock.unit); font.bold: true }
  }

  Text {
    anchors.right: parent.right
    anchors.rightMargin: lock.col * 0.5
    y: Math.round(54 * lock.unit)
    text: lock.hostName.toUpperCase() + "  ·  LOCKED"
    color: lock.muted
    font.family: lock.face
    font.pixelSize: Math.round(14 * lock.unit)
    font.letterSpacing: 2.4 * lock.unit
  }

  // A hairline under the rail: the foreground at 14%.
  Rectangle {
    x: lock.col * 0.5
    y: Math.round(96 * lock.unit)
    width: parent.width - lock.col
    height: 1
    color: Qt.rgba(0.827, 0.847, 0.878, 0.14)
  }

  // -------------------------------------------------------------- centre

  Column {
    id: stack
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: Math.round(-20 * lock.unit)
    spacing: Math.round(28 * lock.unit)

    LogoCharacter {
      id: agent
      anchors.horizontalCenter: parent.horizontalCenter
      size: Math.round(200 * lock.unit)
      frameColor: lock.amber
      faceColor: lock.ground
      eyeColor: lock.bright
    }

    Item { width: 1; height: Math.round(4 * lock.unit) }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Qt.formatTime(lock.now, "HH:mm")
      color: lock.bright
      font.family: lock.face
      font.pixelSize: Math.round(112 * lock.unit)
      font.bold: true
      font.letterSpacing: -2 * lock.unit
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Qt.formatDate(lock.now, "dddd d MMMM").toUpperCase()
      color: lock.muted
      font.family: lock.face
      font.pixelSize: Math.round(16 * lock.unit)
      font.letterSpacing: 3 * lock.unit
    }

    Item { width: 1; height: Math.round(10 * lock.unit) }

    PasswordField {
      id: field
      lock: lock
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.round(400 * lock.unit)
      height: Math.round(52 * lock.unit)
      placeholder: "Password"
      outlineThickness: 1
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: lock.errorState ? "Try again" : (lock.authenticatingPassword ? "Checking" : " ")
      color: lock.errorState ? lock.ember : lock.muted
      font.family: lock.face
      font.pixelSize: Math.round(14 * lock.unit)
      font.letterSpacing: 1.6 * lock.unit
    }
  }

  // ------------------------------------------------------------- bottom rail

  Text {
    x: lock.col * 0.5
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Math.round(48 * lock.unit)
    text: "Put your screens in the conversation."
    color: lock.muted
    font.family: lock.face
    font.pixelSize: Math.round(14 * lock.unit)
  }

  Text {
    anchors.right: parent.right
    anchors.rightMargin: lock.col * 0.5
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Math.round(48 * lock.unit)
    text: lock.userName
    color: lock.fg
    font.family: lock.face
    font.pixelSize: Math.round(14 * lock.unit)
  }

  // ------------------------------------------------------- the agent reacts

  // Typing: it looks down at the field and keeps its eyes there.
  onPasswordTextChanged: {
    if (passwordText.length === 0) return
    // Both sit in the same column, so the field's place relative to the
    // agent is the difference of their positions in it.
    var caret = Math.min(1, passwordText.length / 18)
    agent.target = Qt.point(field.x + field.width * (0.25 + 0.5 * caret) - agent.x,
                            field.y + field.height / 2 - agent.y)
    agent.follow = true
    agent.boredomStart = agent.clock
    if (agent.asleep) agent.wakeUp()
    lookAway.restart()
  }
  Timer { id: lookAway; interval: 4000; onTriggered: agent.follow = false }

  onErrorStateChanged: if (errorState) agent.deny()
  onAuthenticatingPasswordChanged: if (authenticatingPassword) agent.glanceAt(Qt.point(agent.width / 2, agent.height * 2), false)
  onWakeRequested: if (agent.asleep) agent.wakeUp()
}
