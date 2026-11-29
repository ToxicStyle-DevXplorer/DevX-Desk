pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    property ListModel popups: ListModel {}

    property NotificationServer server: NotificationServer {
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true

        onNotification: (notif) => {
            notif.tracked = true;
            let item = {
                "notifId": notif.id,
                "appName": notif.appName || "System",
                "summary": notif.summary || "",
                "body": notif.body || "",
                "urgency": notif.urgency,
                "notifObj": notif
            };
            root.popups.insert(0, item);
            if (root.popups.count > 4) {
                let old = root.popups.get(root.popups.count - 1);
                if (old.notifObj) old.notifObj.dismiss();
                root.popups.remove(root.popups.count - 1);
            }
        }
    }

    function dismissById(id) {
        for (let i = 0; i < popups.count; i++) {
            let item = popups.get(i);
            if (item.notifId === id) {
                if (item.notifObj) item.notifObj.dismiss();
                popups.remove(i);
                break;
            }
        }
    }
}
