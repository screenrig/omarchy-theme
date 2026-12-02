import QtQuick

// The logo of Omarchy's boot splash, unlock prompt and login screen
// (Splash.qml), as the screenRIG theme draws it. Splash.qml sizes it as it
// sizes Omarchy's wordmark and gives it the theme's accent. Under the screenRIG
// theme, the one whose accent is screenRIG amber, it shows the living screenRIG
// mark, standing on the wordmark's baseline so the unlock field keeps its
// place below; under any other theme it shows Omarchy's own wordmark
// (OmarchyLogo.qml, Omarchy's Logo.qml under another name), so switching
// themes needs no rebuild of the boot image.
Item {
  id: logo

  property color color

  width: 810
  height: 190

  readonly property bool screenrig: Qt.colorEqual(color, "#f8b334")

  Loader {
    anchors.fill: parent
    active: !logo.screenrig
    source: "OmarchyLogo.qml"
    onLoaded: item.color = Qt.binding(function() { return logo.color })
  }

  ScreenrigMark {
    visible: logo.screenrig
    alive: logo.screenrig
    // The mark's width for a height of the wordmark's.
    size: Math.round(logo.height * 224 / 176)
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    frameColor: logo.color
    faceColor: "#2A3547"
    eyeColor: "#FFFFFF"
  }
}
