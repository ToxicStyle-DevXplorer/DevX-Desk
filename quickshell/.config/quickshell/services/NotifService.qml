pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    property ListModel popups: ListModel {}
    property ListModel history: ListModel {}
    readonly property int unreadCount: history.count
    property bool dndEnabled: false
    property int lastNotifSeq: 0
    property string lastAppName: ""
    property int latestId: -1
    property string latestAppName: ""
    property string latestSummary: ""
    property string latestBody: ""
    property string latestTime: ""
    property bool latestHasReply: false
    property string latestReplyPlaceholder: "Quick reply..."
    property int latestUrgency: 1
    property var _liveNotifs: ({})

    function toggleDnd() {
        root.dndEnabled = !root.dndEnabled;
        if (root.dndEnabled) {
            while (popups.count > 0) {
                let item = popups.get(0);
                let n = root._liveNotifs[item.notifId];
                popups.remove(0);
                if (n) n.dismiss();
            }
        }
    }

    function setDnd(val) {
        if (root.dndEnabled === !!val) return;
        toggleDnd();
    }

    property NotificationServer server: NotificationServer {
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        inlineReplySupported: true
        imageSupported: true

        onNotification: (notif) => {
            notif.tracked = true;
            let nid = notif.id;
            let timeStr = Qt.formatTime(new Date(), "HH:mm");
            let app = notif.appName || "System";

            root._liveNotifs[nid] = notif;

            notif.closed.connect(() => {
                delete root._liveNotifs[nid];
                root.removePopupOnly(nid);
            });

            let actLabels = [];
            if (notif.actions) {
                for (let i = 0; i < notif.actions.length; i++) {
                    actLabels.push(notif.actions[i].text || "Action");
                }
            }

            let hasReply = !!notif.hasInlineReply;
            let replyPlaceholder = notif.inlineReplyPlaceholder || "Quick reply...";

            root.history.insert(0, {
                "notifId": nid,
                "appName": app,
                "summary": notif.summary || "",
                "body": notif.body || "",
                "time": timeStr,
                "hasReply": hasReply,
                "replyPlaceholder": replyPlaceholder,
                "actionsJson": JSON.stringify(actLabels)
            });
            if (root.history.count > 25) {
                root.history.remove(root.history.count - 1);
            }

            if (root.dndEnabled && notif.urgency !== 2) {
                notif.dismiss();
                return;
            }

            let item = {
                "notifId": nid,
                "appName": app,
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency,
                "time": timeStr,
                "hasReply": hasReply,
                "replyPlaceholder": replyPlaceholder,
                "actionsJson": JSON.stringify(actLabels)
            };

            root.popups.insert(0, item);
            while (root.popups.count > 4) {
                let lastIdx = root.popups.count - 1;
                let old = root.popups.get(lastIdx);
                let oldObj = root._liveNotifs[old.notifId];
                root.popups.remove(lastIdx);
                if (oldObj) oldObj.dismiss();
            }

            root.lastAppName = app;
            root.latestId = nid;
            root.latestAppName = app;
            root.latestSummary = notif.summary || "";
            root.latestBody = notif.body || "";
            root.latestTime = timeStr;
            root.latestHasReply = hasReply;
            root.latestReplyPlaceholder = replyPlaceholder;
            root.latestUrgency = notif.urgency;
            root.lastNotifSeq++;
        }
    }

    function sendInlineReply(id, text) {
        let msg = (text || "").trim();
        if (msg.length === 0) return;
        let n = root._liveNotifs[id];
        if (n && n.hasInlineReply) {
            n.sendInlineReply(msg);
        }
        dismissById(id);
    }

    function invokeAction(id, actionIndex) {
        let n = root._liveNotifs[id];
        if (n && n.actions && actionIndex >= 0 && actionIndex < n.actions.length) {
            n.actions[actionIndex].invoke();
        }
        dismissById(id);
    }

    function removePopupOnly(id) {
        for (let i = 0; i < popups.count; i++) {
            if (popups.get(i).notifId === id) {
                if (i >= 0 && i < popups.count) popups.remove(i);
                break;
            }
        }
    }

    function dismissById(id) {
        for (let i = 0; i < popups.count; i++) {
            let item = popups.get(i);
            if (item.notifId === id) {
                let n = root._liveNotifs[item.notifId];
                popups.remove(i);
                if (n) n.dismiss();
                break;
            }
        }
    }

    function clearHistory() {
        history.clear();
        while (popups.count > 0) {
            let item = popups.get(0);
            let n = root._liveNotifs[item.notifId];
            popups.remove(0);
            if (n) n.dismiss();
        }
    }
}
