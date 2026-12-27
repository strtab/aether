import QtQuick

// PopupMenuItem with a check mark in the left column while checked is true
PopupMenuItem {
  id: toggle

  property bool checked: false

  checkable: true
  mark: toggle.checked ? "check" : ""
}
