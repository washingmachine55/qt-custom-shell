pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "."

// Owns org.freedesktop.Notifications (replaces swaync) and keeps popup/history state.
// Control it from keybinds with:  qs -p ~/.config/quickshell/qt-custom-shell ipc call notifications <fn>
Singleton {
	id: root

	property bool dnd: false
	property bool panelOpen: false

	// Newest first. Each entry wraps a Notification with its arrival time and popup state.
	property var entries: []
	readonly property var popups: entries.filter(e => e.popup).slice(0, NotificationSettings.maxPopups)
	readonly property int count: entries.length

	// Ticks so "2m ago" labels stay current; only runs while something is on screen.
	property date now: new Date()
	Timer {
		interval: 30000
		repeat: true
		running: root.panelOpen || root.popups.length > 0
		triggeredOnStart: true
		onTriggered: root.now = new Date()
	}

	function timeAgo(time: date): string {
		const s = Math.max(0, Math.floor((now - time) / 1000));
		if (s < 60)
			return "now";
		if (s < 3600)
			return Math.floor(s / 60) + "m ago";
		if (s < 86400)
			return Math.floor(s / 3600) + "h ago";
		return Qt.formatDateTime(time, "MMM d");
	}

	// Popup lifetime in ms; 0 = stays until dismissed.
	function timeoutFor(n: Notification): int {
		if (!NotificationSettings.forceTimeouts && n.expireTimeout > 0)
			return n.expireTimeout * 1000;
		const secs = n.urgency === NotificationUrgency.Critical ? NotificationSettings.timeoutCritical : n.urgency === NotificationUrgency.Low ? NotificationSettings.timeoutLow : NotificationSettings.timeoutNormal;
		return secs * 1000;
	}

	function shouldPopup(n: Notification): bool {
		return !dnd || (NotificationSettings.criticalBypassesDnd && n.urgency === NotificationUrgency.Critical);
	}

	function add(n: Notification, announce: bool) {
		const popup = announce && shouldPopup(n);
		const e = entryComponent.createObject(root, {
			notification: n,
			time: new Date(),
			popup: popup
		});
		entries = [e, ...entries];
		if (popup)
			playSound(n);
	}

	function playSound(n: Notification) {
		const cmd = NotificationSettings.soundCommand;
		if (dnd || !cmd || cmd.length === 0)
			return;
		if (n.urgency === NotificationUrgency.Low && !NotificationSettings.soundOnLowUrgency)
			return;
		Quickshell.execDetached(cmd);
	}

	function removeEntry(e) {
		entries = entries.filter(x => x !== e);
		// Delay so the card's remove animation can still read it.
		e.destroy(NotificationSettings.animDuration + 200);
	}

	// Popup timed out or was swiped away: keep it in the panel unless it's transient.
	function hidePopup(e) {
		if (!e || !e.popup)
			return;
		e.popup = false;
		if (NotificationSettings.honorTransient && e.notification?.transient)
			e.notification.expire();
	}

	// Runs an action (or the default one), then dismisses unless the app already closed it.
	function invoke(e, action) {
		const n = e?.notification;
		if (!n)
			return;
		const a = action ?? n.actions.find(x => x.identifier === "default");
		if (a)
			a.invoke();
		if (!n.resident && entries.includes(e))
			n.dismiss();
	}

	// Click on a card: run the default action, and/or focus the sending app's window.
	function activate(e) {
		const n = e?.notification;
		if (!n)
			return;
		const hasDefault = n.actions.some(x => x.identifier === "default");
		// Grab the window before invoking: the app may close the notification (and its data) on invoke.
		const win = NotificationSettings.focusAppOnClick && (!hasDefault || NotificationSettings.focusAppAlways) ? findWindow(n) : null;
		invoke(e, null);
		if (win) {
			win.activate();
			if (NotificationSettings.closePanelOnFocus)
				panelOpen = false;
		}
	}

	// Best guess at the sender's window: match the notification's desktop-entry hint / app name
	// against each window's app id (directly or through its .desktop file). When an app has
	// several windows, prefer one whose title mentions the summary (e.g. the chat it came from).
	function findWindow(n: Notification): var {
		const norm = s => (s ?? "").toLowerCase().replace(/\.desktop$/, "");
		const keys = new Set([n.desktopEntry, n.appName].map(norm).filter(k => k));
		const entry = DesktopEntries.heuristicLookup(n.desktopEntry || n.appName);
		if (entry)
			keys.add(norm(entry.id));
		const matches = ToplevelManager.toplevels.values.filter(t => {
			const id = norm(t.appId);
			return keys.has(id) || keys.has(id.split(".").pop()) || keys.has(norm(DesktopEntries.heuristicLookup(t.appId)?.id));
		});
		if (matches.length === 0)
			return null;
		const summary = norm(n.summary);
		return matches.find(t => summary && norm(t.title).includes(summary)) ?? matches[0];
	}

	function clearAll() {
		// Copy first: dismissing emits closed(), which edits `entries`.
		for (const e of [...entries])
			e.notification?.dismiss();
	}

	function hideAllPopups() {
		for (const e of popups)
			hidePopup(e);
	}

	// ── Waybar ──
	readonly property bool hasCritical: entries.some(e => e.notification?.urgency === NotificationUrgency.Critical)

	// Everything the Waybar module shows, as one line of JSON. Being a binding, it also catches
	// changes that leave the count alone, like an app replacing a notification's summary.
	readonly property string waybarStatus: {
		const classes = [];
		if (dnd)
			classes.push("dnd");
		if (hasCritical)
			classes.push("critical");
		if (panelOpen)
			classes.push("panel-open");

		const state = hasCritical ? "critical" : count > 0 ? "notification" : "none";
		const tooltip = [count === 0 ? "No notifications" : count === 1 ? "1 notification" : count + " notifications", "Do Not Disturb: " + (dnd ? "on" : "off")];
		const shown = entries.slice(0, NotificationSettings.waybarTooltipItems).filter(e => e.notification);
		if (shown.length > 0)
			tooltip.push("");
		for (const e of shown)
			tooltip.push("<b>" + pangoText(e.notification.appName || "Unknown") + "</b>: " + pangoText(e.notification.summary));
		if (count > shown.length && shown.length > 0)
			tooltip.push("… and " + (count - shown.length) + " more");

		return JSON.stringify({
			// Leading space separates it from the icon without leaving a gap when there's no count.
			text: count > 0 ? " " + count : "",
			alt: dnd ? "dnd-" + state : state,
			class: classes,
			tooltip: tooltip.join("\n")
		});
	}
	onWaybarStatusChanged: notifyWaybar()

	// Untrusted text -> one short line that's safe inside Pango markup. One bad character would
	// make Pango reject the whole tooltip, so control characters go too.
	function pangoText(text: string): string {
		const max = NotificationSettings.waybarTooltipChars;
		// Spread by code point so cutting never splits an emoji; cut before escaping so it never splits an entity.
		const chars = [...text.replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029\ufffe\uffff]+/g, " ").trim()];
		const cut = chars.length > max ? chars.slice(0, max - 1).join("") + "…" : chars.join("");
		return cut.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");
	}

	function notifyWaybar() {
		// start(), not restart(): a steady stream of changes must not postpone the update forever.
		if (NotificationSettings.waybarIntegration)
			waybarTimer.start();
	}

	// Collapses bursts (clearAll closes entries one by one) into a single signal.
	Timer {
		id: waybarTimer
		interval: 100
		// -x: a real-time signal kills processes that don't handle it, so never match "waybar-*" helpers.
		onTriggered: Quickshell.execDetached(["pkill", "-x", "-RTMIN+" + NotificationSettings.waybarSignal, "waybar"])
	}

	component Entry: QtObject {
		id: entry
		required property Notification notification
		required property date time
		property bool popup: false

		// Fires if the app replaces this notification in place (same id): show it again.
		property Connections updates: Connections {
			target: entry.notification
			function onClosed() {
				root.removeEntry(entry);
			}
			function onSummaryChanged() {
				entry.refresh();
			}
			function onBodyChanged() {
				entry.refresh();
			}
		}

		function refresh() {
			time = new Date();
			if (root.shouldPopup(notification))
				popup = true;
		}
	}

	Component {
		id: entryComponent
		Entry {}
	}

	NotificationServer {
		id: server
		keepOnReload: true
		persistenceSupported: true
		bodySupported: true
		bodyMarkupSupported: true
		bodyHyperlinksSupported: true
		actionsSupported: true
		actionIconsSupported: false
		imageSupported: true

		onNotification: n => {
			n.tracked = true;
			root.add(n, true);
		}
	}

	// Notifications kept across a shell reload come back silently (history only).
	Component.onCompleted: {
		for (const n of server.trackedNotifications.values)
			add(n, false);
		// Waybar may have started first, or still show the state from before a reload.
		notifyWaybar();
	}

	IpcHandler {
		target: "notifications"

		function toggle(): void {
			root.panelOpen = !root.panelOpen;
		}
		function open(): void {
			root.panelOpen = true;
		}
		function close(): void {
			root.panelOpen = false;
		}
		// Jump to the app behind the newest notification; returns its app id, or "none".
		function focusLatest(): string {
			const n = root.entries[0]?.notification;
			const win = n ? root.findWindow(n) : null;
			if (!win)
				return "none";
			win.activate();
			root.panelOpen = false;
			return win.appId;
		}
		function clear(): void {
			root.clearAll();
		}
		function hidePopups(): void {
			root.hideAllPopups();
		}
		function toggleDnd(): string {
			root.dnd = !root.dnd;
			return root.dnd ? "true" : "false";
		}
		function setDnd(on: bool): void {
			root.dnd = on;
		}
		function dndStatus(): string {
			return root.dnd ? "true" : "false";
		}
		function count(): int {
			return root.count;
		}
		// Output for Waybar's custom/notification module.
		function waybar(): string {
			return root.waybarStatus;
		}
	}
}
