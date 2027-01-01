pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "."

// One notification, used by both the popups and the panel.
// Popup mode: shows a timeout bar and hides (to the panel) when it runs out or is swiped.
// Panel mode: swiping or the close button dismisses it for good.
Item {
	id: card

	required property var entry
	property bool isPopup: false

	readonly property var n: entry?.notification ?? null
	readonly property var cfg: NotificationSettings
	readonly property bool critical: n?.urgency === NotificationUrgency.Critical
	readonly property var buttons: n ? n.actions.filter(a => a.identifier !== "default" && a.text) : []
	readonly property string iconSource: {
		if (!n)
			return "";
		if (n.image)
			return n.image;
		// App icon hint, else the icon from the app's .desktop file (by desktop-entry hint or app name).
		const entry = DesktopEntries.heuristicLookup(n.desktopEntry || n.appName) ?? DesktopEntries.applications.values.find(e => e.name.toLowerCase() === n.appName.toLowerCase());
		const name = n.appIcon || entry?.icon || "";
		if (!name)
			return "";
		if (name.startsWith("/") || name.startsWith("file://"))
			return name;
		return Quickshell.iconPath(name, true);
	}

	implicitHeight: surface.implicitHeight

	function close() {
		if (isPopup)
			NotificationService.hidePopup(entry);
		else
			n?.dismiss();
	}

	Rectangle {
		id: surface
		width: card.width
		implicitHeight: layout.implicitHeight + 28 + (timeBar.visible ? 6 : 0)
		radius: card.cfg.radius
		color: card.critical ? Qt.alpha(card.cfg.criticalBgColor, card.cfg.bgOpacity) : Qt.alpha(hover.hovered ? card.cfg.cardHoverColor : card.isPopup ? card.cfg.bgColor : card.cfg.cardColor, card.isPopup ? card.cfg.bgOpacity : 1)
		border.width: 1
		border.color: card.critical ? card.cfg.criticalColor : card.cfg.borderColor
		clip: true
		opacity: 1 - Math.min(1, Math.abs(x) / width) * 0.8

		Behavior on color {
			ColorAnimation {
				duration: 150
			}
		}
		// Springs back when a swipe is released short.
		Behavior on x {
			enabled: !swipe.active
			NumberAnimation {
				duration: 250
				easing.type: Easing.OutCubic
			}
		}

		HoverHandler {
			id: hover
		}

		// Swipe sideways to dismiss.
		DragHandler {
			id: swipe
			yAxis.enabled: false
			onActiveChanged: {
				if (active)
					return;
				if (Math.abs(surface.x) > surface.width / 3)
					card.close();
				else
					surface.x = 0;
			}
		}

		TapHandler {
			enabled: card.cfg.clickToActivate
			onTapped: NotificationService.activate(card.entry)
		}

		RowLayout {
			id: layout
			anchors {
				left: parent.left
				right: parent.right
				top: parent.top
				margins: 14
			}
			spacing: 14

			// App icon or notification image.
			Rectangle {
				Layout.alignment: Qt.AlignTop
				Layout.preferredWidth: card.cfg.iconSize
				Layout.preferredHeight: card.cfg.iconSize
				radius: card.n?.image ? 14 : card.cfg.iconSize / 2
				color: card.critical ? card.cfg.criticalColor : card.cfg.iconBgColor
				clip: true

				Image {
					id: iconImage
					anchors.fill: parent
					anchors.margins: card.n?.image ? 0 : 8
					source: card.iconSource
					sourceSize: Qt.size(card.cfg.iconSize * 2, card.cfg.iconSize * 2)
					fillMode: card.n?.image ? Image.PreserveAspectCrop : Image.PreserveAspectFit
					asynchronous: true
					visible: status === Image.Ready
				}
				Text {
					anchors.centerIn: parent
					visible: !iconImage.visible
					text: card.critical ? "priority_high" : "notifications"
					font.family: card.cfg.iconFont
					font.pixelSize: card.cfg.iconSize / 2
					color: card.critical ? card.cfg.criticalBgColor : card.cfg.iconFgColor
				}
			}

			ColumnLayout {
				Layout.fillWidth: true
				spacing: 2

				// App name · time, with close button.
				RowLayout {
					Layout.fillWidth: true
					spacing: 6
					Text {
						Layout.fillWidth: true
						text: (card.n?.appName || "Notification") + "  ·  " + (card.entry ? NotificationService.timeAgo(card.entry.time) : "")
						color: card.critical ? card.cfg.criticalTextColor : card.cfg.mutedTextColor
						font.family: card.cfg.font
						font.pixelSize: 11
						elide: Text.ElideRight
					}
					Rectangle {
						Layout.preferredWidth: 26
						Layout.preferredHeight: 26
						radius: 13
						color: closeHover.hovered ? Qt.alpha(card.cfg.textColor, 0.12) : "transparent"
						opacity: hover.hovered || card.critical ? 1 : 0
						Behavior on opacity {
							NumberAnimation {
								duration: 150
							}
						}
						Text {
							anchors.centerIn: parent
							text: "close"
							font.family: card.cfg.iconFont
							font.pixelSize: 18
							color: card.critical ? card.cfg.criticalTextColor : card.cfg.mutedTextColor
						}
						HoverHandler {
							id: closeHover
						}
						TapHandler {
							onTapped: card.close()
						}
					}
				}

				Text {
					Layout.fillWidth: true
					visible: text !== ""
					text: card.n?.summary ?? ""
					textFormat: Text.PlainText
					color: card.critical ? card.cfg.criticalTextColor : card.cfg.textColor
					font.family: card.cfg.font
					font.pixelSize: 14
					font.weight: Font.DemiBold
					wrapMode: Text.Wrap
					maximumLineCount: 2
					elide: Text.ElideRight
				}

				Text {
					Layout.fillWidth: true
					visible: text !== ""
					text: card.n?.body ?? ""
					textFormat: Text.StyledText
					color: card.critical ? card.cfg.criticalTextColor : card.cfg.mutedTextColor
					linkColor: card.cfg.accentColor
					font.family: card.cfg.font
					font.pixelSize: 12
					wrapMode: Text.Wrap
					maximumLineCount: card.isPopup ? card.cfg.bodyLinesPopup : card.cfg.bodyLinesPanel
					elide: Text.ElideRight
					onLinkActivated: link => Qt.openUrlExternally(link)
				}

				// Action buttons (tonal pills).
				Flow {
					Layout.fillWidth: true
					Layout.topMargin: 8
					visible: card.buttons.length > 0
					spacing: 6

					Repeater {
						model: card.buttons
						Rectangle {
							id: action
							required property var modelData
							width: actionText.implicitWidth + 28
							height: 32
							radius: 16
							color: actionHover.hovered ? Qt.lighter(card.cfg.actionColor, 1.15) : card.cfg.actionColor
							Text {
								id: actionText
								anchors.centerIn: parent
								text: action.modelData.text
								color: card.cfg.actionTextColor
								font.family: card.cfg.font
								font.pixelSize: 12
								font.weight: Font.Medium
							}
							HoverHandler {
								id: actionHover
							}
							TapHandler {
								onTapped: NotificationService.invoke(card.entry, action.modelData)
							}
						}
					}
				}
			}
		}

		// Time left before the popup hides; pauses while hovered.
		Rectangle {
			id: timeBar
			readonly property int timeout: card.isPopup && card.n ? NotificationService.timeoutFor(card.n) : 0
			property real progress: 1
			visible: timeout > 0
			anchors {
				left: parent.left
				bottom: parent.bottom
				leftMargin: card.cfg.radius / 2
				bottomMargin: 6
			}
			width: (surface.width - card.cfg.radius) * progress
			height: 3
			radius: 1.5
			color: card.critical ? card.cfg.criticalColor : card.cfg.accentColor
			opacity: 0.7

			NumberAnimation on progress {
				id: countdown
				from: 1
				to: 0
				duration: timeBar.timeout
				running: timeBar.timeout > 0
				paused: running && (hover.hovered || swipe.active)
				onFinished: NotificationService.hidePopup(card.entry)
			}
		}
	}

	// Restart the countdown when an app replaces the notification's content.
	Connections {
		target: card.entry
		function onTimeChanged() {
			if (card.isPopup && timeBar.timeout > 0)
				countdown.restart();
		}
	}
}
