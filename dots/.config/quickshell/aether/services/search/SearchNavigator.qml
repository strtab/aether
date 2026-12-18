pragma Singleton

import QtQuick
import Quickshell

// View stack of the search panel (port of the Vicinae NavigationController
// idea, src/navigation-controller.hpp, GPL-3.0: a stack of views with the
// result list as the root; backspace on empty input / Esc pops it).
Singleton {
  id: navigator

  // Stack of view descriptors: { type: "list" } is the root; a detail view is
  // { type: "detail", entry: <result> }.
  property list<var> stack: [{ type: "list" }]

  property var top: stack.length > 0 ? stack[stack.length - 1] : null
  readonly property int depth: stack.length
  readonly property bool canPop: depth > 1

  function push(view) {
    navigator.stack = navigator.stack.concat([view]);
  }

  function pop() {
    if (navigator.canPop)
      navigator.stack = navigator.stack.slice(0, -1);
  }

  // Called when the panel opens so a stale detail view does not survive
  function reset() {
    navigator.stack = [{ type: "list" }];
  }
}