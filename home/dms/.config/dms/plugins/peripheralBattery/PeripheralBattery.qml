import QtQuick
import Quickshell.Services.UPower
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Services

PluginComponent {
    id: root

    readonly property int threshold: pluginData.threshold ?? 20
    readonly property bool alwaysShow: pluginData.alwaysShow ?? false

    readonly property var devices: UPower.devices.values.filter(dev => dev && dev.ready && !dev.isLaptopBattery && BatteryService.peripheralIcon(dev.type) !== "").map(dev => ({
                "name": dev.model || UPowerDeviceType.toString(dev.type),
                "level": Math.round(dev.percentage * 100),
                "icon": BatteryService.peripheralIcon(dev.type),
                "charging": dev.state === UPowerDeviceState.Charging
            })).sort((a, b) => a.level - b.level)

    readonly property var shown: alwaysShow ? devices : devices.filter(d => d.level <= threshold && !d.charging)

    popoutWidth: 340

    onShownChanged: setVisibilityOverride(shown.length > 0)
    Component.onCompleted: setVisibilityOverride(shown.length > 0)

    function levelColor(level) {
        if (level <= 15)
            return Theme.error;
        if (level <= 30)
            return Theme.warning;
        return Theme.primary;
    }

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingS

            Repeater {
                model: root.shown

                Row {
                    required property var modelData
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    DIcon {
                        name: modelData.charging ? "bolt" : modelData.icon
                        size: root.iconSize
                        color: modelData.level <= 15 ? Theme.error : Theme.widgetIconColor
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: modelData.level + "%"
                        font.pixelSize: root.textSize
                        color: Theme.widgetTextColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingS

            Repeater {
                model: root.shown

                Column {
                    required property var modelData
                    spacing: 2
                    anchors.horizontalCenter: parent.horizontalCenter

                    DIcon {
                        name: modelData.charging ? "bolt" : modelData.icon
                        size: root.iconSize
                        color: modelData.level <= 15 ? Theme.error : Theme.widgetIconColor
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    StyledText {
                        text: modelData.level
                        font.pixelSize: root.textSize
                        color: Theme.widgetTextColor
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }
        }
    }

    popoutContent: Component {
        PopoutComponent {
            headerText: "Peripherals"

            Column {
                width: parent.width
                spacing: Theme.spacingS

                StyledText {
                    visible: root.devices.length === 0
                    text: "No devices reporting battery"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                Repeater {
                    model: root.devices

                    StyledRect {
                        id: row
                        required property var modelData

                        width: parent.width
                        height: 56
                        radius: Theme.cornerRadius
                        color: Theme.cardSurface

                        DIcon {
                            id: icon
                            name: row.modelData.icon
                            size: Theme.iconSize
                            color: Theme.surfaceText
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            anchors.left: icon.right
                            anchors.right: parent.right
                            anchors.leftMargin: Theme.spacingM
                            anchors.rightMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingXS

                            Item {
                                width: parent.width
                                height: name.implicitHeight

                                StyledText {
                                    id: name
                                    text: row.modelData.name
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                    elide: Text.ElideRight
                                    width: parent.width - pct.implicitWidth - Theme.spacingS
                                }

                                StyledText {
                                    id: pct
                                    text: (row.modelData.charging ? "Charging · " : "") + row.modelData.level + "%"
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            StyledRect {
                                width: parent.width
                                height: 4
                                radius: 2
                                color: Theme.withAlpha(Theme.surfaceText, 0.12)

                                StyledRect {
                                    width: parent.width * row.modelData.level / 100
                                    height: parent.height
                                    radius: 2
                                    color: root.levelColor(row.modelData.level)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
