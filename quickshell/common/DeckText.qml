import QtQuick
import "CrimsonTheme.js" as Theme

Text {
    color: Theme.terminal.text
    font.family: Theme.mono
    font.pixelSize: 17
    textFormat: Text.PlainText
    renderType: Text.CurveRendering
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
