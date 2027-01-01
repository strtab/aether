pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.lock
import qs.modules.common.panels.lock
import QtQuick

LockScreen {
    id: root

    lockSurface: LockSurface {
        context: root.context
    }
}
