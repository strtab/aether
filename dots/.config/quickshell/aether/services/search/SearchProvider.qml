import QtQuick
import Quickshell

// Base for search providers (port of Vicinae's RootProvider idea: a provider
// has a stable id and produces items for a query; src/services/root-item-manager/root-item-manager.hpp).
// Subclasses override query() and fill `results`.
Scope {
  id: provider

  property string providerId: ""
  property string prefix: ""
  property list<var> results: []
  property bool loading: false

  function query(q) {
    results = [];
    return results;
  }

  function cancel() {
    results = [];
    loading = false;
  }
}