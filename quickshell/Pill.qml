import QtQuick

Rectangle {
    default property alias content: row.data

    height: 36
    width: row.implicitWidth + 24
    radius: Theme.isM3 ? height / 2 : Math.min(height / 2, Theme.shapeRadius)
    color: Theme.isM3 && !Theme.liquidGlass ? Theme.surfaceMid : Theme.panelBg
    border.width: Theme.borderWidth
    border.color: Theme.border

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10
    }
}
