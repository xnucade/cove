/* Installer · Location: time zone (region chips + a searchable city list), then the language
   and the date/number formats. `config` is Calamares' locale Config (regionModel,
   regionalZonesModel, currentLocation, setCurrentLocation, supportedLocales,
   currentLanguageCode, currentLCCode). */
import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick
import "CoveUi.js" as U

PageScaffold {
    id: page
    glyph: "pin"
    compact: true
    title: qsTr("Where are you?")
    subtitle: qsTr("Sets your clock, and how dates and numbers look. You can change this later.")

    property string region: config.currentLocation ? config.currentLocation.region : ""

    function onActivate() {
        if (region !== "") config.regionalZonesModel.region = region;
        enter();
    }
    function onLeave() { }

    // "America/Argentina/Buenos_Aires" style keys → "Buenos Aires"
    function cityOf(zone) {
        const parts = String(zone || "").split("/");
        return parts[parts.length - 1].replace(/_/g, " ");
    }
    // "de_DE.UTF-8 UTF-8" → "Deutsch · Deutschland"
    function localeLabel(code) {
        const raw = String(code || "");
        const base = raw.split(/[ .@]/)[0];
        const loc = Qt.locale(base);
        if (!base || loc.name === "C" || loc.nativeLanguageName === "") return raw;
        let text = loc.nativeLanguageName;
        if (loc.nativeTerritoryName !== "") text += " · " + loc.nativeTerritoryName;
        const enc = raw.indexOf(" ") > 0 ? raw.substring(raw.indexOf(" ") + 1) : "";
        if (enc !== "" && enc !== "UTF-8") text += " (" + enc + ")";
        if (raw.indexOf("@") > 0) text += " · " + raw.split("@")[1].split(/[ .]/)[0];
        return text;
    }
    function localeIndex(code) {
        const list = config.supportedLocales;
        const want = String(code || "");
        for (let i = 0; i < list.length; ++i)
            if (list[i] === want || list[i].split(" ")[0] === want) return i;
        return -1;
    }

    Column {
        width: parent.width
        spacing: 14

        // Where the clock is set now.
        Row {
            spacing: 8
            CoveIcon { anchors.verticalCenter: parent.verticalCenter; kind: "clock"; size: 18; color: U.accent }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (config.currentLocation ? page.cityOf(config.currentLocation.zone) : "")
                      + [config.currentTimezoneName, config.currentTimezoneCode]
                        .filter((s) => s && s !== "").map((s) => " · " + s).join("")
                color: U.ink
                font.family: U.font
                font.pixelSize: 15
                font.weight: Font.Medium
            }
        }

        // Regions as chips.
        Flow {
            id: chips
            width: parent.width
            spacing: 6
            Repeater {
                model: config.regionModel
                delegate: Rectangle {
                    id: chip
                    required property string name
                    required property string key
                    readonly property bool on: key === page.region
                    width: chipText.implicitWidth + 26
                    height: 34
                    radius: 17
                    color: on ? U.accent : chipHover.hovered ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.6)
                    border.width: on ? 0 : 1
                    border.color: chipHover.hovered ? U.lineStrong : U.line
                    Behavior on color { ColorAnimation { duration: U.fast } }
                    Text {
                        id: chipText
                        anchors.centerIn: parent
                        text: chip.name
                        color: chip.on ? U.onAccent : U.ink
                        font.family: U.font
                        font.pixelSize: U.labelSize
                        font.weight: chip.on ? Font.DemiBold : Font.Medium
                    }
                    HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            page.region = chip.key;
                            config.regionalZonesModel.region = chip.key;
                        }
                    }
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: chip.name
                    Accessible.checked: chip.on
                }
            }
        }

        CoveList {
            width: parent.width
            // what is left after the chips (≈ 40–80), the time zone line and the pickers
            height: Math.max(188, Math.min(360, page.bodyRoom - chips.height - 28 - 64 - 48))
            model: config.regionalZonesModel
            labelRole: "name"
            keyRole: "key"
            currentKey: config.currentLocation && config.currentLocation.region === page.region
                        ? config.currentLocation.zone : ""
            placeholder: qsTr("Search for a city")
            onSelected: (i) => {
                const m = config.regionalZonesModel;
                const key = m.data(m.index(i, 0), Qt.UserRole);
                if (key) config.setCurrentLocation(page.region, key);
            }
        }

        Row {
            width: parent.width
            spacing: 12
            CoveSelect {
                width: (parent.width - 12) / 2
                glyph: "globe"
                label: qsTr("Language")
                value: page.localeLabel(config.currentLanguageCode)
                model: config.supportedLocales
                labelFn: (code) => page.localeLabel(code)
                currentIndex: page.localeIndex(config.currentLanguageCode)
                onChosen: (i) => config.currentLanguageCode = config.supportedLocales[i]
            }
            CoveSelect {
                width: (parent.width - 12) / 2
                glyph: "clock"
                label: qsTr("Dates, times and numbers")
                value: page.localeLabel(config.currentLCCode)
                model: config.supportedLocales
                labelFn: (code) => page.localeLabel(code)
                currentIndex: page.localeIndex(config.currentLCCode)
                onChosen: (i) => config.currentLCCode = config.supportedLocales[i]
            }
        }
    }
}
