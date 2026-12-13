import QtQuick
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets

PluginSettings {
    pluginId: "peripheralBattery"

    SettingsCard {
        title: "Peripheral Battery"
        iconName: "battery_5_bar"

        SliderSetting {
            settingKey: "threshold"
            label: "Show below"
            description: "Devices at or under this level appear in the bar"
            defaultValue: 20
            minimum: 5
            maximum: 100
            unit: "%"
        }

        ToggleSetting {
            settingKey: "alwaysShow"
            label: "Always show"
            description: "Keep every connected device in the bar"
            defaultValue: false
        }
    }
}
