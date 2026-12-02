import QtQuick

// The logo of Omarchy's boot splash, unlock prompt and login screen
// (Splash.qml), as the screenRIG theme draws it. Splash.qml sizes it as it
// sizes Omarchy's wordmark and gives it the theme's accent. Under the screenRIG
// theme, the one whose accent is screenRIG amber, it shows the living screenRIG
// mark, standing on the wordmark's baseline so the unlock field keeps its
// place below; under any other theme it shows Omarchy's own wordmark
// (OmarchyLogo.qml, Omarchy's Logo.qml under another name), so switching
// themes needs no rebuild of the boot image.
//
// The mark is loaded rather than declared: should it ever fail to load, the
// wordmark takes its place, and the screen with the unlock prompt on it still
// comes up.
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
    source: "ScreenrigMark.qml"
    onLoaded: {
      // The mark's width for a height of the wordmark's.
      item.size = Qt.binding(function() { return Math.round(logo.height * 224 / 176) })
      item.frameColor = Qt.binding(function() { return logo.color })
      item.faceColor = "#2A3547"
      item.eyeColor = "#FFFFFF"
    }
  }

  Loader {
    anchors.fill: parent
    active: !logo.markShown
    source: "OmarchyLogo.qml"
    onLoaded: item.color = Qt.binding(function() { return logo.color })
  }
}
