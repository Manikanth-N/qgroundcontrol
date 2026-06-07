// TARA GCS — Alert System
// Severity-tiered alert manager. Instantiate once in TaraMainRootWindow
// and expose as alertSystem property. Access from any component via mainWindow.alertSystem.

import QtQuick 2.12

QtObject {
    id: _root

    // ── Severity constants ────────────────────────────────────────────────────
    readonly property int info:     0
    readonly property int caution:  1
    readonly property int warning:  2
    readonly property int critical: 3

    // ── Observable state ─────────────────────────────────────────────────────
    property int highestSeverity: -1    // -1 = no active alerts
    property int activeCount:     0
    property int _revision:       0     // increment to re-trigger QML bindings

    // ── Internal store ───────────────────────────────────────────────────────
    property var _store: []

    // ── Public API ────────────────────────────────────────────────────────────

    // Add or update an alert. tag = unique string key for condition-based alerts.
    // Calling add() with the same tag updates severity/message without duplicating.
    function add(severity, message, action, tag) {
        var now   = Date.now()
        var found = tag ? _find(tag) : null
        if (found) {
            found.severity = severity
            found.message  = message
            found.action   = action || ""
            found.ts       = now
        } else {
            _store.push({
                id:        now + Math.random(),
                severity:  severity,
                message:   message,
                action:    action || "",
                tag:       tag    || "",
                dismissed: false,
                ts:        now
            })
        }
        _commit()
    }

    // Remove all alerts with this tag (condition cleared).
    function clearTag(tag) {
        if (!tag) return
        var prev = _store.length
        _store = _store.filter(function(a) { return a.tag !== tag })
        if (_store.length !== prev) _commit()
    }

    // Dismiss (hide) the top-most alert. For CRITICAL alerts this only hides;
    // clearTag() must be called when the condition resolves.
    function dismissTop() {
        var t = _topActive()
        if (t) { t.dismissed = true; _commit() }
    }

    // Dismiss a specific alert by id.
    function dismissId(id) {
        for (var i = 0; i < _store.length; i++) {
            if (_store[i].id === id) { _store[i].dismissed = true; break }
        }
        _commit()
    }

    // Returns the top (highest severity, undismissed) alert object or null.
    // This function is reactive: references _revision so QML bindings update.
    function topAlert() {
        var _dummy = _revision   // reactive dependency
        return _topActive()
    }

    // Returns all undismissed alerts sorted by severity desc.
    function allActive() {
        var _dummy = _revision
        return _store.filter(function(a) { return !a.dismissed })
                     .sort(function(a, b) { return b.severity - a.severity })
    }

    // ── Internal helpers ──────────────────────────────────────────────────────

    function _topActive() {
        var best = null
        for (var i = 0; i < _store.length; i++) {
            var a = _store[i]
            if (a.dismissed) continue
            if (!best || a.severity > best.severity) best = a
        }
        return best
    }

    function _find(tag) {
        for (var i = 0; i < _store.length; i++) {
            if (_store[i].tag === tag) return _store[i]
        }
        return null
    }

    function _commit() {
        var active = _store.filter(function(a) { return !a.dismissed })
        active.sort(function(a, b) { return b.severity - a.severity })
        highestSeverity = active.length > 0 ? active[0].severity : -1
        activeCount     = active.length
        _revision++
    }
}
