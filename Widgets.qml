import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."
import "widgets"

// Desktop widgets, created on every screen. Add, remove or position widgets here;
// each widget lives in widgets/.
Variants {
	model: Quickshell.screens

	PanelWindow {
		id: win

		required property var modelData
		screen: modelData

		implicitWidth: modelData.width
		implicitHeight: modelData.height
		color: "transparent"
		focusable: true
		aboveWindows: false
		WlrLayershell.layer: WlrLayer.Background

		// Only the lock takes clicks; everything else passes through to the desktop.
		mask: Region {
			item: inputContainer
		}

		Item {
			id: inputContainer
			anchors.fill: parent

			LockToggle {
				id: lock
				x: win.width - width - 10
				y: 10
			}

			Calandar {
				id: calandarModule
				opacity: ShellState.isWidgetsActive ? 1 : 0

				Behavior on opacity {
					NumberAnimation {
						duration: 1000
						easing.type: Easing.OutCubic
					}
				}
			}

			DropShelf {
				id: dropShelfModule
				visible: ShellState.isWidgetsActive
			}

			DateAndTime {
				id: dateAndTime
				implicitWidthCustom: win.modelData.width
				implicitHeightCustom: win.modelData.height
				opacity: ShellState.isWidgetsActive ? 1 : 0
				Behavior on opacity {
					NumberAnimation {
						duration: 1000
						easing.type: Easing.OutCubic
					}
				}
			}

			NorthStar {
				id: northStar
				opacity: ShellState.isWidgetsActive ? 0 : 1
				fontSize: 76
				width: parent.width
				widgetWidth: win.modelData.width / 1.5
				y: (win.modelData.height - height) - 360

				textToShow: quoteCollector.text.trim()
				textBaseOpacity: 0.45
				fontFamily: "climate crisis"
				fontColor: Colors.md3.on_primary_container
				fontLetterSpacing: -12
				lineSpacing: -24
				wordSpacing: 62
				fadeOutDuration: 350
				fadeInDuration: 50

				Behavior on opacity {
					NumberAnimation {
						duration: 1000
						easing.type: Easing.OutCubic
					}
				}
			}
		}

		Process {
			id: quoteProcess
			command: [Qt.resolvedUrl("./scripts/northStarText.sh")]
			running: ShellState.isWidgetsActive
			stdout: StdioCollector {
				id: quoteCollector
			}
		}

		Rectangle {
			x: (win.width - width) / 2
			y: 30
			color: "transparent"

			implicitWidth: timersAndShit.implicitWidth
			implicitHeight: timersAndShit.implicitHeight

			Behavior on implicitHeight {
				NumberAnimation {
					duration: 1000
					easing.type: Easing.OutCubic
				}
			}

			RowLayout {
				id: timersAndShit
				anchors.horizontalCenter: parent.horizontalCenter
				spacing: 10

				implicitWidth: timer.implicitWidth + timer.implicitWidth

				Behavior on implicitHeight {
					NumberAnimation {
						duration: 1000
						easing.type: Easing.OutCubic
					}
				}

				TaskTimer {
					id: countdown

					activeIcon: "hourglass_arrow_down"
					inactiveIcon: "hourglass_disabled"

					scriptUrl: Qt.resolvedUrl("./scripts/countdownTimer.sh")
					opacity: ShellState.isWidgetsActive ? 1 : 0

					Behavior on opacity {
						NumberAnimation {
							duration: 1000
							easing.type: Easing.OutCubic
						}
					}
				}

				TaskTimer {
					id: timer

					opacity: ShellState.isWidgetsActive ? 1 : 0

					Behavior on opacity {
						NumberAnimation {
							duration: 1000
							easing.type: Easing.OutCubic
						}
					}
				}
			}
		}

		Cava {
			visible: ShellState.isWidgetsActive
			screenName: win.modelData.name
			// screens: ["eDP-1"] // e.g. ["HDMI-A-1"]; empty = all screens
			screens: [] // e.g. ["HDMI-A-1"]; empty = all screens
			z: -1 // behind the other widgets; raise it to bring it forward

			// Position: anchor to a screen edge/corner, offsets are gaps from it.
			anchor: "center" // top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right
			// offsetX: 250
			// offsetY: 250
			fillWidth: false // stretch across the screen

			bars: 62
			barWidth: 2
			barSpacing: 18
			barHeight: 780
			direction: "center" // up, down, center
			roundBars: true

			// Colors: single, gradient, vertical, level or palette (any Colors.md3.* works).
			colorMode: "single"
			color: Colors.md3.on_primary_container
			gradientStart: Colors.md3.primary
			gradientEnd: Qt.alpha(Colors.md3.scrim, 0)
			paletteColors: [Colors.md3.primary, Colors.md3.secondary, Colors.md3.tertiary]
			barOpacity: 0.75

			framerate: 60 // lower (e.g. 30) to use less CPU
			pauseWhenCovered: true // stop while the focused window covers most of this screen
			coverThreshold: 0.8 // 0–1, fraction of the screen
			// smoothing: 60 // ms
			hideWhenSilent: true
			stereo: true
		}
	}
}
