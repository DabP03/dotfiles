pragma Singleton

import Quickshell
import QtQuick

// Clock strings shared by the bar and the dash.
//
// The bar only needs minutes, so the shared clock ticks once a minute. The
// dash shows seconds, and asks for the second-precision clock only while it is
// open (see DashComp), instead of formatting five strings every second all
// session long.
Singleton {
    id: root

    // User's locale, not a hardcoded Polish one.
    readonly property var locale: Qt.locale()

    // Set while the dash is open.
    property bool showSeconds: false

    readonly property string time: Qt.formatDateTime(secondClock.date, "hh:mm:ss")

    readonly property string timeI: Qt.formatDateTime(minuteClock.date, "󰥔 hh:mm")

    readonly property string date: Qt.formatDateTime(minuteClock.date, "dd.MM.yyyy")


    readonly property string fancyDate: minuteClock.date.toLocaleDateString(locale, "dd MMMM yyyy")

    readonly property string year: Qt.formatDateTime(minuteClock.date, "yyyy")

    SystemClock {
        id: minuteClock
        precision: SystemClock.Minutes
    }

    SystemClock {
        id: secondClock
        precision: SystemClock.Seconds
        enabled: root.showSeconds
    }
}
