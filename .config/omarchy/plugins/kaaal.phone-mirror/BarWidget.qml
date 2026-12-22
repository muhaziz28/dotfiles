import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "kaaal.phone-mirror"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool running: false
  property bool busy: false
  property string deviceName: ""

  property string maxSize: "1080"
  property bool screenOff: true
  property bool stayAwake: true
  property bool audio: true
  property bool alwaysOnTop: false

  readonly property string scriptPath: Qt.resolvedUrl("mirror.sh").toString().replace(/^file:\/\//, "")

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function close() {
    popupOpen = false
  }

  function sanitizeText(value) {
    return String(value || "").replace(/[<>&]/g, "")
  }

  function parseStatus(raw) {
    try {
      var data = JSON.parse((raw || "").trim())
      if (typeof data.running === "boolean") root.running = data.running
      if (typeof data.device === "string") root.deviceName = root.sanitizeText(data.device)
      if (typeof data.maxSize === "string") root.maxSize = data.maxSize
      if (typeof data.screenOff === "boolean") root.screenOff = data.screenOff
      if (typeof data.stayAwake === "boolean") root.stayAwake = data.stayAwake
      if (typeof data.audio === "boolean") root.audio = data.audio
      if (typeof data.alwaysOnTop === "boolean") root.alwaysOnTop = data.alwaysOnTop
    } catch (e) {
    }
  }

  function runScript(args) {
    if (cmdProc.running) return
    root.busy = true
    cmdProc.command = [root.scriptPath].concat(args)
    cmdProc.running = true
  }

  function refreshStatus() {
    runScript(["status"])
  }

  function applyConfig(action) {
    runScript([
      action,
      root.maxSize,
      root.screenOff ? "1" : "0",
      root.stayAwake ? "1" : "0",
      root.audio ? "1" : "0",
      root.alwaysOnTop ? "1" : "0"
    ])
  }

  Component.onCompleted: refreshStatus()

  onPopupOpenChanged: {
    if (popupOpen) refreshStatus()
  }

  Process {
    id: cmdProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.busy = false
        root.parseStatus(text)
      }
    }
    onExited: root.busy = false
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F011E}"
    active: root.running
    tooltipText: root.running ? strings.t("tooltip.live") : strings.t("tooltip.idle")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.runScript(["toggle"])
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      // Header + On/Off switch
      RowLayout {
        width: parent.width
        spacing: Style.space(8)

        Column {
          Layout.fillWidth: true
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            text: root.deviceName === ""
              ? strings.t("status.noDevice")
              : (root.running ? strings.t("status.live") : strings.t("status.ready").arg(root.deviceName))
            color: root.running ? Commons.Color.accent : Commons.Color.popups.text
            opacity: root.running ? 1.0 : 0.72
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        ToggleSwitch {
          checked: root.running
          busy: root.busy
          onToggled: root.applyConfig(root.running ? "stop" : "start")
        }
      }

      PanelSeparator { width: parent.width }

      // Max Resolution selector
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: strings.t("section.resolution")
          color: Commons.Color.popups.text
          opacity: 0.75
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: [
              { label: "720p", value: "720" },
              { label: "1080p", value: "1080" },
              { label: "1440p", value: "1440" },
              { label: strings.t("res.native"), value: "0" }
            ]

            Button {
              Layout.fillWidth: true
              bordered: true
              text: modelData.label
              selected: root.maxSize === modelData.value
              onClicked: {
                root.maxSize = modelData.value
                root.applyConfig("set")
              }
            }
          }
        }
      }

      // Options
      Column {
        width: parent.width
        spacing: Style.space(8)

        RowLayout {
          width: parent.width
          spacing: Style.space(8)
          Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: strings.t("option.screenOff")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          ToggleSwitch {
            checked: root.screenOff
            busy: root.busy
            onToggled: {
              root.screenOff = !root.screenOff
              root.applyConfig("set")
            }
          }
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(8)
          Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: strings.t("option.stayAwake")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          ToggleSwitch {
            checked: root.stayAwake
            busy: root.busy
            onToggled: {
              root.stayAwake = !root.stayAwake
              root.applyConfig("set")
            }
          }
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(8)
          Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: strings.t("option.audio")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          ToggleSwitch {
            checked: root.audio
            busy: root.busy
            onToggled: {
              root.audio = !root.audio
              root.applyConfig("set")
            }
          }
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(8)
          Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: strings.t("option.alwaysOnTop")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
          ToggleSwitch {
            checked: root.alwaysOnTop
            busy: root.busy
            onToggled: {
              root.alwaysOnTop = !root.alwaysOnTop
              root.applyConfig("set")
            }
          }
        }
      }

      PanelSeparator { width: parent.width }

      Button {
        width: parent.width
        bordered: true
        active: root.running
        text: root.running ? strings.t("action.stop") : strings.t("action.start")
        onClicked: root.applyConfig(root.running ? "stop" : "start")
      }
    }
  }
}
