// Icon.qml
import QtQuick

import "../config/"

Text {
    property int fill: 1
    // Decorative glyph only; the control it decorates carries the name.
    Accessible.ignored: true
    text: ""
    font.family: "Material Symbols Rounded"
    font.pixelSize: Options.font.size
    font.bold: true
    color: Colors.text
    renderType: Text.NativeRendering
    font.variableAxes: ({ "FILL": fill })
}


