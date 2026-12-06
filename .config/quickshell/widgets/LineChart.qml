import QtQuick

import "../config/"

// Line + area chart for the power popup: the battery history plot and the
// CPU/GPU sparklines. A Canvas repaints only when data or geometry changes
// (requestPaint), so the 1 Hz sampler costs one small repaint per chart per
// second — not a per-frame JS draw loop.
Canvas {
    id: chart

    property var data: []              // numbers, oldest first
    property real yMin: 0
    property real yMax: 1
    property color lineColor: Colors.green
    property real fillOpacity: 0.16
    property real lineWidth: 2
    property bool showGrid: false      // mid line + bottom axis (history plot)
    property bool showDot: false       // marker on the newest sample
    property color dotColor: lineColor

    onDataChanged: chart.requestPaint()
    onYMinChanged: chart.requestPaint()
    onYMaxChanged: chart.requestPaint()
    onLineColorChanged: chart.requestPaint()
    onFillOpacityChanged: chart.requestPaint()
    onLineWidthChanged: chart.requestPaint()
    onShowGridChanged: chart.requestPaint()
    onShowDotChanged: chart.requestPaint()
    onDotColorChanged: chart.requestPaint()
    onWidthChanged: chart.requestPaint()
    onHeightChanged: chart.requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const n = data.length;
        if (n < 2 || yMax <= yMin || width <= 0 || height <= 0)
            return;

        const span = yMax - yMin;
        const px = i => i / (n - 1) * width;
        const py = v => height - (Math.min(Math.max(v, yMin), yMax) - yMin) / span * height;

        if (showGrid) {
            ctx.strokeStyle = Colors.surface1;
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(0, height / 2);
            ctx.lineTo(width, height / 2);
            ctx.stroke();
            ctx.strokeStyle = Colors.surface2;
            ctx.beginPath();
            ctx.moveTo(0, height - 0.5);
            ctx.lineTo(width, height - 0.5);
            ctx.stroke();
        }

        // area fill under the line
        ctx.beginPath();
        ctx.moveTo(px(0), py(data[0]));
        for (let i = 1; i < n; i++)
            ctx.lineTo(px(i), py(data[i]));
        ctx.lineTo(width, height);
        ctx.lineTo(0, height);
        ctx.closePath();
        ctx.fillStyle = Qt.rgba(lineColor.r, lineColor.g, lineColor.b, fillOpacity);
        ctx.fill();

        // line
        ctx.beginPath();
        ctx.moveTo(px(0), py(data[0]));
        for (let i = 1; i < n; i++)
            ctx.lineTo(px(i), py(data[i]));
        ctx.strokeStyle = lineColor;
        ctx.lineWidth = lineWidth;
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        ctx.stroke();

        if (showDot) {
            // pulled 5 px in from the right edge so the marker stays fully
            // visible instead of being clipped by the canvas bitmap
            const x = Math.min(px(n - 1), width - 5);
            const y = py(data[n - 1]);
            ctx.beginPath();
            ctx.arc(x, y, 4.5, 0, 2 * Math.PI);
            ctx.fillStyle = dotColor;
            ctx.fill();
            ctx.strokeStyle = Colors.mantle;
            ctx.lineWidth = 2;
            ctx.stroke();
        }
    }
}