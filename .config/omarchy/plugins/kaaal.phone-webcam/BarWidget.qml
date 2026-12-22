import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "kaaal.phone-webcam"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool running: false
  property bool v4l2Ready: true
  property bool busy: false
  property string deviceName: ""

  property string cameraMode: "front"
  property string resolution: "2560x1440"
  property string fps: "30"
  property string zoom: "1.0"
  property string rotation: "0"
  property bool torch: false

  readonly property string scriptPath: Qt.resolvedUrl("webcam.sh").toString().replace(/^file:\/\//, "")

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
      if (typeof data.v4l2 === "boolean") root.v4l2Ready = data.v4l2
      if (typeof data.device === "string") root.deviceName = root.sanitizeText(data.device)
      if (typeof data.cameraMode === "string") root.cameraMode = data.cameraMode
      if (typeof data.resolution === "string") root.resolution = data.resolution
      if (typeof data.fps === "string") root.fps = data.fps
      if (typeof data.zoom === "string") root.zoom = data.zoom
      if (typeof data.rotation === "string") root.rotation = data.rotation
      if (typeof data.torch === "boolean") root.torch = data.torch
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
      root.cameraMode,
      root.resolution,
      root.fps,
      root.zoom,
      root.rotation,
      root.torch ? "1" : "0"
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
    text: "\u{F0567}"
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
    contentWidth: popup.fittedContentWidth(Style.space(310))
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
            text: !root.v4l2Ready
              ? strings.t("status.noV4l2")
              : (root.deviceName === ""
                  ? strings.t("status.noDevice")
                  : (root.running ? strings.t("status.live") : strings.t("status.ready").arg(root.deviceName)))
            color: root.running ? Commons.Color.accent : Commons.Color.popups.text
            opacity: root.running ? 1.0 : 0.72
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        ToggleSwitch {
          checked: root.running
          busy: root.busy
          onToggled: root.runScript([root.running ? "stop" : "start", root.cameraMode, root.resolution, root.fps, root.zoom, root.rotation, root.torch ? "1" : "0"])
        }
      }

      PanelSeparator { width: parent.width }

      // Camera selector
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: strings.t("section.camera")
          color: Commons.Color.popups.text
          opacity: 0.75
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Button {
            Layout.fillWidth: true
            bordered: true
            text: strings.t("camera.front")
            selected: root.cameraMode === "front"
            onClicked: {
              root.cameraMode = "front"
              if (root.resolution === "3840x2160") root.resolution = "2560x1440"
              if (root.zoom === "0.6") root.zoom = "1.0"
              root.torch = false
              root.applyConfig("set")
            }
          }

          Button {
            Layout.fillWidth: true
            bordered: true
            text: strings.t("camera.back")
            selected: root.cameraMode === "back"
            onClicked: {
              root.cameraMode = "back"
              if (root.zoom === "0.6") root.zoom = "1.0"
              root.applyConfig("set")
            }
          }

          Button {
            Layout.fillWidth: true
            bordered: true
            text: strings.t("camera.wide")
            selected: root.cameraMode === "wide"
            onClicked: {
              root.cameraMode = "wide"
              root.zoom = "0.6"
              root.applyConfig("set")
            }
          }
        }
      }

      // Resolution selector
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
              { label: "720p", value: "1280x720" },
              { label: "1080p", value: "1920x1080" },
              { label: "1440p", value: "2560x1440" },
              { label: "4K", value: "3840x2160" }
            ]

            Button {
              Layout.fillWidth: true
              bordered: true
              text: modelData.label
              visible: modelData.value !== "3840x2160" || root.cameraMode !== "front"
              selected: root.resolution === modelData.value
              onClicked: {
                root.resolution = modelData.value
                if (root.fps === "120") root.fps = "30"
                root.applyConfig("set")
              }
            }
          }
        }
      }

      // FPS selector
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: strings.t("section.fps")
          color: Commons.Color.popups.text
          opacity: 0.75
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: ["24", "30", "120"]

            Button {
              Layout.fillWidth: true
              bordered: true
              text: modelData + " fps"
              selected: root.fps === modelData
              onClicked: {
                root.fps = modelData
                root.applyConfig("set")
              }
            }
          }
        }
      }

      // Zoom selector
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: strings.t("section.zoom")
          color: Commons.Color.popups.text
          opacity: 0.75
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: ["0.6", "1.0", "1.5", "2.0"]

            Button {
              Layout.fillWidth: true
              bordered: true
              text: modelData + "x"
              visible: modelData !== "0.6" || root.cameraMode !== "front"
              selected: root.zoom === modelData
              onClicked: {
                root.zoom = modelData
                if (modelData === "0.6" && root.cameraMode === "back") root.cameraMode = "wide"
                if (modelData !== "0.6" && root.cameraMode === "wide") root.cameraMode = "back"
                root.applyConfig("set")
              }
            }
          }
        }
      }

      // Rotation selector
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          textFormat: Text.PlainText
          text: strings.t("section.rotation")
          color: Commons.Color.popups.text
          opacity: 0.75
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: ["0", "90", "180", "270"]

            Button {
              Layout.fillWidth: true
              bordered: true
              text: modelData + "°"
              selected: root.rotation === modelData
              onClicked: {
                root.rotation = modelData
                root.applyConfig("set")
              }
            }
          }
        }
      }

      // Torch toggle (back camera only)
      RowLayout {
        width: parent.width
        visible: root.cameraMode !== "front"
        spacing: Style.space(8)

        Text {
          Layout.fillWidth: true
          textFormat: Text.PlainText
          text: strings.t("torch.label")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        ToggleSwitch {
          checked: root.torch
          busy: root.busy
          onToggled: {
            root.torch = !root.torch
            root.applyConfig("set")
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
