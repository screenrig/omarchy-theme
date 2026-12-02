import QtQuick

// The logo of the desktop's startup cover (Omarchy's shell/startup-cover.qml),
// as the screenRIG theme draws it. cover-launcher puts it, as Logo.qml, in the
// copy of Omarchy's splash UI that only the startup cover sees, beside
// ScreenrigMark.qml and Omarchy's Logo.qml as OmarchyLogo.qml.
//
// It is Logo.qml (the boot splash's and login screen's) but for one thing: the
// cover takes over from the boot splash or the login screen, where the mark is
// awake already, so here the mark is made awake rather than waking up. That
// is decided as the mark is made, so it is given then (setSource), not after.
// Under any theme but screenRIG, or should the mark fail to load, it shows
// Omarchy's wordmark, as Logo.qml does.
Item {
  id: logo

  property color color

  width: 810
  height: 190

  readonly property bool screenrig: Qt.colorEqual(color, "#f8b334")
  readonly property bool markShown: mark.status === Loader.Ready

  Loader {
    id: mark
    active: logo.screenrig
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    Component.onCompleted: setSource("ScreenrigMark.qml", {
      wakeOnStart: false,
      faceColor: "#2A3547",
      eyeColor: "#FFFFFF"
    })
    onLoaded: {
      // The mark's width for a height of the wordmark's.
      item.size = Qt.binding(function() { return Math.round(logo.height * 224 / 176) })
      item.frameColor = Qt.binding(function() { return logo.color })
    }
  }

  Loader {
    anchors.fill: parent
    active: !logo.markShown
    source: "OmarchyLogo.qml"
    onLoaded: item.color = Qt.binding(function() { return logo.color })
  }
}
