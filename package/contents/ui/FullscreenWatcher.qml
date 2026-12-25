import QtQuick
import org.kde.taskmanager as TaskManager

// Tells whether the currently focused window is fullscreen (e.g. a game).
// Loaded separately so that, if the task manager module were missing, the
// rest of the widget keeps working (the overlay then simply always shows).
Item {
    id: watcher

    property bool fullscreenActive: false

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        filterMinimized: false
        onActiveTaskChanged: watcher.check()
        onDataChanged: (topLeft, bottomRight, roles) => watcher.check()
        onCountChanged: watcher.check()
    }

    function check() {
        const idx = tasks.activeTask
        fullscreenActive = !!(idx && idx.valid
            && tasks.data(idx, TaskManager.AbstractTasksModel.IsFullScreen) === true)
    }

    // safety net in case a change notification is missed
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: watcher.check()
    }
    Component.onCompleted: check()
}
