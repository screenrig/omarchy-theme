import QtQuick 2.15
import QtQuick.Shapes 1.15

// screenRIG login. Keeps the stock Omarchy contract: userModel.lastUser,
// the uwsm-preferring session index, sddm.login on Return, the
// loginFailed / loginSucceeded handling and initial focus.
Rectangle {
  id: root
  width: 1920
  height: 1080
  color: c.ground

  QtObject {
    id: c
    readonly property color ground: "#2A3547"
    readonly property color well: "#202A38"
    readonly property color fg: "#D3D8E0"
    readonly property color bright: "#FFFFFF"
    readonly property color muted: "#9CA3AF"
    readonly property color amber: "#F8B334"
    readonly property color error: "#E6664D"
    readonly property color hair: Qt.rgba(0xD3 / 255, 0xD8 / 255, 0xE0 / 255, 0.14)
  }

  FontLoader { id: agave; source: "fonts/agave-regular.ttf" }
  FontLoader { id: agaveBold; source: "fonts/agave-bold.ttf" }
  readonly property string face: agave.name !== "" ? agave.name : "monospace"

  // 12-column grid; the safe margin is half a column.
  readonly property real unit: Math.min(width / 1920, height / 1080)
  readonly property real col: width / 12
  readonly property real margin: Math.round(col / 2)

  property string currentUser: userModel.lastUser
  property bool loginFailed: false
  property int sessionIndex: {
    for (var i = 0; i < sessionModel.rowCount(); i++) {
      var name = (sessionModel.data(sessionModel.index(i, 0), Qt.DisplayRole) || "").toString()
      if (name.indexOf("uwsm") !== -1)
        return i
    }
    return sessionModel.lastIndex
  }
  // SDDM's SessionModel keeps the name in NameRole (Qt.UserRole + 4)
  readonly property string sessionName:
    (sessionModel.data(sessionModel.index(sessionIndex, 0), Qt.UserRole + 4) || "").toString()

  Connections {
    target: sddm
    function onLoginFailed() {
      root.loginFailed = true
      password.text = ""
      password.focus = true
    }
    function onLoginSucceeded() {
      root.loginFailed = false
    }
  }

  // Optional hero, under a 55% ground overlay (theme.conf: background=...)
  readonly property string backgroundSource: (typeof config !== "undefined" && config.background) ? config.background : ""
  Image {
    anchors.fill: parent
    visible: root.backgroundSource !== ""
    source: root.backgroundSource
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
  }
  Rectangle {
    anchors.fill: parent
    visible: root.backgroundSource !== ""
    color: c.ground
    opacity: (typeof config !== "undefined" && config.backgroundOverlay) ? Number(config.backgroundOverlay) : 0.55
  }

  // ---------------------------------------------------------------- top-left
  Image {
    id: wordmark
    source: "wordmark.png"
    x: root.margin - Math.round(height * 24 / 596)   // the raster has a 24/596 pad
    y: root.margin - Math.round(height * 24 / 596)
    height: Math.round(44 * root.unit)
    width: Math.round(height * sourceSize.width / Math.max(1, sourceSize.height))
    smooth: true
    mipmap: true
  }

  Column {
    x: root.margin
    y: Math.round(root.height * 0.22)
    spacing: Math.round(8 * root.unit)

    Text {
      id: clock
      font.family: root.face
      font.pixelSize: Math.round(128 * root.unit)
      font.features: { "tnum": 1 }
      color: c.bright
      text: Qt.formatTime(now.date, "HH:mm")
    }
    Text {
      font.family: root.face
      font.pixelSize: Math.round(18 * root.unit)
      font.letterSpacing: Math.round(18 * root.unit * 0.12)
      color: c.muted
      text: Qt.formatDate(now.date, "dddd d MMMM yyyy").toUpperCase()
    }
  }

  QtObject { id: now; property date date: new Date() }
  Timer {
    interval: 1000; running: true; repeat: true
    onTriggered: now.date = new Date()
  }

  // --------------------------------------------------------------- top-right
  Row {
    anchors.right: parent.right
    anchors.rightMargin: root.margin
    y: root.margin
    spacing: Math.round(32 * root.unit)

    Repeater {
      model: [
        { label: "RESTART", ok: sddm.canReboot, act: function () { sddm.reboot() } },
        { label: "SHUT DOWN", ok: sddm.canPowerOff, act: function () { sddm.powerOff() } }
      ]
      Text {
        visible: modelData.ok !== false
        font.family: root.face
        font.pixelSize: Math.round(14 * root.unit)
        font.letterSpacing: Math.round(14 * root.unit * 0.14)
        color: powerArea.containsMouse ? c.fg : c.muted
        text: modelData.label
        MouseArea {
          id: powerArea
          anchors.fill: parent
          anchors.margins: -8
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: modelData.act()
        }
      }
    }
  }

  // ------------------------------------------------------------- bottom-left
  Column {
    id: card
    x: root.margin
    anchors.bottom: parent.bottom
    anchors.bottomMargin: root.margin
    width: Math.round(root.col * 3)
    spacing: Math.round(10 * root.unit)

    Text {
      font.family: root.face
      font.pixelSize: Math.round(12 * root.unit)
      font.letterSpacing: Math.round(12 * root.unit * 0.14)
      color: c.muted
      text: "USER"
    }
    Text {
      font.family: root.face
      font.pixelSize: Math.round(22 * root.unit)
      color: c.fg
      text: root.currentUser
      MouseArea {   // more than one user: click to cycle
        anchors.fill: parent
        enabled: userModel.count > 1
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
          var names = []
          for (var i = 0; i < userModel.count; i++)
            names.push((userModel.data(userModel.index(i, 0), Qt.UserRole + 1) || "").toString())
          var at = names.indexOf(root.currentUser)
          root.currentUser = names[(at + 1) % names.length]
          password.forceActiveFocus()
        }
      }
    }

    Item { width: 1; height: Math.round(4 * root.unit) }

    Rectangle {
      id: field
      width: parent.width
      height: Math.round(44 * root.unit)
      radius: 2
      color: c.well
      // amber 2 px focus ring; error ember 2 px on failure; hair otherwise
      border.width: (root.loginFailed || password.activeFocus) ? 2 : 1
      border.color: root.loginFailed ? c.error : (password.activeFocus ? c.amber : c.hair)

      Row {
        anchors.left: parent.left
        anchors.leftMargin: Math.round(16 * root.unit)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Math.round(6 * root.unit)
        Repeater {
          model: Math.min(password.text.length, 24)
          Rectangle { width: Math.round(6 * root.unit); height: width; color: c.fg }
        }
      }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: Math.round(16 * root.unit)
        anchors.verticalCenter: parent.verticalCenter
        visible: password.text.length === 0
        font.family: root.face
        font.pixelSize: Math.round(15 * root.unit)
        color: c.muted
        text: "Password"
      }

      TextInput {
        id: password
        anchors.fill: parent
        anchors.leftMargin: Math.round(16 * root.unit)
        anchors.rightMargin: Math.round(16 * root.unit)
        verticalAlignment: TextInput.AlignVCenter
        echoMode: TextInput.Password
        font.family: root.face
        font.pixelSize: Math.round(18 * root.unit)
        color: "transparent"
        selectionColor: "transparent"
        selectedTextColor: "transparent"
        cursorDelegate: Item {}
        focus: true

        onTextChanged: if (text.length > 0) root.loginFailed = false

        Keys.onPressed: function (event) {
          if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            sddm.login(root.currentUser, password.text, root.sessionIndex)
            event.accepted = true
          }
        }
      }
    }

    Text {
      // failure is said in words, not colour alone; the row stays reserved
      opacity: root.loginFailed ? 1 : 0
      font.family: root.face
      font.pixelSize: Math.round(13 * root.unit)
      color: c.error
      text: "Try again"
    }

    Text {
      id: sessionButton
      font.family: root.face
      font.pixelSize: Math.round(13 * root.unit)
      font.letterSpacing: Math.round(13 * root.unit * 0.06)
      color: sessionArea.containsMouse ? c.fg : c.muted
      text: "SESSION  " + root.sessionName
      MouseArea {
        id: sessionArea
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, sessionModel.rowCount())
          password.forceActiveFocus()
        }
      }
    }
  }

  // ------------------------------------------------------------ bottom-right
  // The logomark, alive. Paths are the approved master's, verbatim.
  Item {
    id: mark
    width: Math.round(112 * root.unit)
    height: width
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    // the viewBox pads the frame 16 units at the sides, 40 top and bottom:
    // align the visible frame, not the box, to the safe margin
    anchors.rightMargin: root.margin - Math.round(width * 16 / 256)
    anchors.bottomMargin: root.margin - Math.round(width * 40 / 256)

    property real glance: 0      // ±10 viewBox units
    property real lid: 1         // 1 open, ~0.1 closed
    readonly property real squint: root.loginFailed ? 0.38 : 1

    Item {
      width: 256; height: 256
      scale: mark.width / 256
      transformOrigin: Item.TopLeft

      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          fillColor: c.amber
          strokeWidth: -1
          fillRule: ShapePath.OddEvenFill
          PathSvg { path: "M40 40H216Q240 40 240 64V192Q240 216 216 216H40Q16 216 16 192V64Q16 40 40 40Z M108 60H220V168Q220 196 192 196H36V154L86 72Q94 60 108 60Z" }
        }
        ShapePath {
          fillColor: c.ground
          strokeWidth: -1
          PathSvg { path: "M108 60H220V168Q220 196 192 196H36V154L86 72Q94 60 108 60Z" }
        }
      }

      Repeater {
        model: [100, 166]
        Rectangle {
          x: modelData - 14 + mark.glance
          y: 118 - 14
          width: 28; height: 28; radius: 14
          color: c.bright
          antialiasing: true
          transform: Scale { origin.x: 14; origin.y: 14; yScale: Math.min(mark.lid, mark.squint) }
        }
      }
    }

    // Blink every 3–6 s; now and then glance left or right instead.
    SequentialAnimation {
      id: life
      running: true
      PauseAnimation { id: rest; duration: 4000 }
      ScriptAction {
        script: {
          rest.duration = 3000 + Math.random() * 3000
          life.glanceTo = Math.random() < 0.3 ? (Math.random() < 0.5 ? -10 : 10) : 0
        }
      }
      SequentialAnimation {
        NumberAnimation { target: mark; property: "lid"; to: 0.08; duration: 90; easing.type: Easing.InQuad }
        NumberAnimation { target: mark; property: "lid"; to: 1; duration: 140; easing.type: Easing.OutQuad }
      }
      PauseAnimation { duration: 300 }
      NumberAnimation { target: mark; property: "glance"; to: life.glanceTo; duration: 380; easing.type: Easing.InOutSine }
      PauseAnimation { duration: life.glanceTo === 0 ? 0 : 1400 }
      NumberAnimation { target: mark; property: "glance"; to: 0; duration: 380; easing.type: Easing.InOutSine }
      onFinished: life.restart()
      property real glanceTo: 0
    }
  }

  Component.onCompleted: password.forceActiveFocus()
}
