pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    property ListModel popups: ListModel {}
    property ListModel history: ListModel {}
    property bool dndEnabled: false
    property var _liveNotifs: ({})

    function toggleDnd() {
        root.dndEnabled = !root.dndEnabled;
        if (root.dndEnabled) {
            while (popups.count > 0) {
                let item = popups.get(0);
                let n = root._liveNotifs[item.notifId];
                if (n) n.dismiss();
                popups.remove(0);
            }
        }
    }

    property NotificationServer server: NotificationServer {
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true

        onNotification: (notif) => {
            notif.tracked = true;
            let nid = notif.id;
            let timeStr = Qt.formatTime(new Date(), "HH:mm");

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

            root.history.insert(0, {
                "notifId": nid,
                "appName": notif.appName || "System",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "time": timeStr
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
                "appName": notif.appName || "System",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency,
                "time": timeStr,
                "actionsJson": JSON.stringify(actLabels)
            };

            root.popups.insert(0, item);
            if (root.popups.count > 4) {
                let old = root.popups.get(root.popups.count - 1);
                let oldObj = root._liveNotifs[old.notifId];
                if (oldObj) oldObj.dismiss();
                root.popups.remove(root.popups.count - 1);
            }
        }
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
                popups.remove(i);
                break;
            }
        }
    }

    function dismissById(id) {
        for (let i = 0; i < popups.count; i++) {
            let item = popups.get(i);
            if (item.notifId === id) {
                let n = root._liveNotifs[item.notifId];
                if (n) n.dismiss();
                popups.remove(i);
                break;
            }
        }
    }

    function clearHistory() {
        history.clear();
    }
}
