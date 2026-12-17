import QtQuick 2.15
import QtQuick.Effects
import org.kde.plasma.plasmoid 2.0
import QtQuick.Window


WallpaperItem {
    id: main
    anchors.fill: parent

    readonly property bool isTargetScreen: (typeof Screen !== "undefined" && Screen.name === "DP-1")
    readonly property bool showBgImage: isTargetScreen && backgroundImage.source.toString() !== ""

    property int fontSize:       main.configuration.fontSize       !== undefined ? main.configuration.fontSize       : 16
    property int speed:          main.configuration.speed          !== undefined ? main.configuration.speed          : 50
    property int colorMode:      main.configuration.colorMode      !== undefined ? main.configuration.colorMode      : 0
    property color singleColor:  main.configuration.singleColor    !== undefined ? main.configuration.singleColor    : "#00ff00"
    property int paletteIndex:   main.configuration.paletteIndex   !== undefined ? main.configuration.paletteIndex   : 0
    property real jitter:        main.configuration.jitter         !== undefined ? main.configuration.jitter         : 0
    property int glitchChance:   main.configuration.glitchChance   !== undefined ? main.configuration.glitchChance   : 1
    property string fontFamily:  main.configuration.fontFamily     !== undefined ? main.configuration.fontFamily     : "monospace"
    property int charSetMask:    main.configuration.charSetMask    !== undefined ? main.configuration.charSetMask    : 1
    property int trailLength:    main.configuration.trailLength    !== undefined ? main.configuration.trailLength    : 20
    property int trailLengthMin: main.configuration.trailLengthMin !== undefined ? main.configuration.trailLengthMin : 5
    property int fadeStep:       main.configuration.fadeStep       !== undefined ? main.configuration.fadeStep       : 10
    property int density:        main.configuration.density        !== undefined ? main.configuration.density        : 100
    property bool leadHighlight: main.configuration.leadHighlight  !== undefined ? main.configuration.leadHighlight  : false
    property int glowSize:       main.configuration.glowSize       !== undefined ? main.configuration.glowSize       : 0
    property color bgColor:      main.configuration.bgColor        !== undefined ? main.configuration.bgColor        : "#000000"
    property int direction:      main.configuration.direction      !== undefined ? main.configuration.direction      : 0
    property bool varSpeed:      main.configuration.varSpeed       !== undefined ? main.configuration.varSpeed       : false
    property int dropsPerColumn: main.configuration.dropsPerColumn !== undefined ? main.configuration.dropsPerColumn : 1
    property int restartDelay:   main.configuration.restartDelay   !== undefined ? main.configuration.restartDelay   : 0

    property var palettes: [
        ["#00ff00","#ff00ff","#00ffff","#ff0000","#ffff00","#0000ff"],
        ["#ff0066","#33ff99","#ffcc00","#6600ff","#00ccff","#ff3300"],
        ["#ff00ff","#00ffcc","#cc00ff","#ffcc33","#33ccff","#ccff00"]
    ]

    property string currentChars: {
        var mask = main.charSetMask
        var s = ""
        if (mask & 1)  { for (var i = 0;    i < 96;   i++) s += String.fromCharCode(0x30A0 + i) }
        if (mask & 2)  { for (var i = 0x21; i <= 0x7E; i++) s += String.fromCharCode(i) }
        if (mask & 4)  { s += "01" }
        if (mask & 8)  { for (var i = 0;    i < 256;  i++) s += String.fromCharCode(0x2800 + i) }
        if (mask & 16) { for (var i = 0;    i < 256;  i++) s += String.fromCharCode(0x2600 + i) }
        if (mask & 32) { for (var i = 0;    i < 89;   i++) s += String.fromCharCode(0x16A0 + i) }
        return s || "?"
    }

    property var collisionGrid: []

        function buildCollisionMap() {
        var src = backgroundImage.source
        if (!main.showBgImage || !canvas.isImageLoaded(src) ||
            canvas.width <= 0 || canvas.height <= 0 ||
            backgroundImage.sourceSize.width <= 0 || backgroundImage.sourceSize.height <= 0) {
            collisionGrid = []
            return
        }

        var ctx = canvas.getContext("2d")
        if (!ctx) return

        ctx.clearRect(0, 0, canvas.width, canvas.height)

        var imgRatio = backgroundImage.sourceSize.width / backgroundImage.sourceSize.height
        var canvasRatio = canvas.width / canvas.height
        var drawW, drawH, offsetX, offsetY

        if (canvasRatio > imgRatio) {
            drawW = canvas.width
            drawH = canvas.width / imgRatio
            offsetX = 0
            offsetY = (canvas.height - drawH) / 2
        } else {
            drawH = canvas.height
            drawW = canvas.height * imgRatio
            offsetX = (canvas.width - drawW) / 2
            offsetY = 0
        }

        ctx.drawImage(src, offsetX, offsetY, drawW, drawH)

        var imgData = ctx.getImageData(0, 0, canvas.width, canvas.height).data
        var sz = Math.max(1, main.fontSize)
        var cols = Math.ceil(canvas.width / sz)
        var rows = Math.ceil(canvas.height / sz)
        var grid = new Array(cols)

        // Sample 9 points (3x3) inside each character cell so thin edges never clip
        var offsets = [0.15, 0.5, 0.85]

        for (var c = 0; c < cols; c++) {
            grid[c] = new Array(rows)
            for (var r = 0; r < rows; r++) {
                var hit = false
                for (var ox = 0; ox < 3 && !hit; ox++) {
                    var px = Math.min(canvas.width - 1, Math.floor((c + offsets[ox]) * sz))
                    for (var oy = 0; oy < 3 && !hit; oy++) {
                        var py = Math.min(canvas.height - 1, Math.floor((r + offsets[oy]) * sz))
                        var idx = (py * canvas.width + px) * 4

                        var red   = imgData[idx]
                        var green = imgData[idx + 1]
                        var blue  = imgData[idx + 2]
                        var alpha = imgData[idx + 3]

                        if ((alpha > 64) && ((red + green + blue) > 5)) {
                            hit = true
                        }
                    }
                }
                grid[c][r] = hit
            }
        }

        collisionGrid = grid
        ctx.clearRect(0, 0, canvas.width, canvas.height)
        canvas.needsClear = true
    }


    Rectangle {
        id: bgRect
        anchors.fill: parent
        color: main.bgColor
    }

    // 2. Source image (hidden so MultiEffect renders the tinted version)
    Image {
        id: backgroundImage
        anchors.fill: parent
        source: (main.configuration.backgroundImage || "")
        visible: false
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Ready && main.showBgImage) {
                canvas.loadImage(source)
            } else if (!main.showBgImage) {
                main.collisionGrid = []
            }
        }
    }

    // 3. Dynamically tinted image layer (only visible on your target monitor)
    MultiEffect {
        anchors.fill: backgroundImage
        source: backgroundImage
        visible: main.showBgImage
        // Colorizes the green pixels to match your rain color while keeping #000000 pure black
        colorization: 1.0
        colorizationColor: main.colorMode === 0
            ? main.singleColor
            : main.palettes[main.paletteIndex][0]
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onImageLoaded: buildCollisionMap()
        Component.onCompleted: {
            initDrops()
            if (main.showBgImage) {
                loadImage(backgroundImage.source)
            }
        }

        }
        onWidthChanged: {
            initDrops()
            buildCollisionMap()
        }
        onHeightChanged: {
            initDrops()
            buildCollisionMap()
        }

        renderStrategy: Canvas.Threaded
        visible: false

        property var drops: []
        property var columnLastHeadRow: []
        property var columnCooldowns: []
        property var columnSpeeds: []
        property var columnActive: []
        property var columnTrailLengths: []
        property var columnStopped: []
        property bool needsClear: true
        property int fadeAcc: 0

        function columnCount() {
            return main.direction <= 1
                ? Math.floor(canvas.width  / main.fontSize)
                : Math.floor(canvas.height / main.fontSize)
        }
        function rowCount() {
            return main.direction <= 1
                ? Math.floor(canvas.height / main.fontSize)
                : Math.floor(canvas.width  / main.fontSize)
        }

                function initDrops() {
            if (canvas.width <= 0 || canvas.height <= 0) return
            var cols = columnCount()
            var rows = rowCount()
            var dpc  = Math.max(1, main.dropsPerColumn)
            var tMax = Math.max(2, main.trailLength)
            var tMin = Math.min(Math.max(2, main.trailLengthMin), tMax)

            drops              = []
            columnLastHeadRow  = []
            columnCooldowns    = []
            columnSpeeds       = []
            columnActive       = []
            columnTrailLengths = []
            columnStopped      = []

            for (var j = 0; j < cols; j++) {
                var colDrops = []
                var colLast  = []
                var colCool  = []
                var colStop  = []
                for (var d = 0; d < dpc; d++) {
                    colDrops.push((rows / dpc) * d + Math.random() * (rows / dpc))
                    colLast.push(-1)
                    colCool.push(0)
                    colStop.push(false)
                }
                drops.push(colDrops)
                columnLastHeadRow.push(colLast)
                columnCooldowns.push(colCool)
                columnStopped.push(colStop)
                columnSpeeds.push(main.varSpeed ? (0.5 + Math.random() * 1.5) : 1.0)
                columnActive.push(Math.random() * 100 < main.density)
                columnTrailLengths.push(tMin === tMax
                    ? tMin
                    : tMin + Math.floor(Math.random() * (tMax - tMin + 1)))
            }
            needsClear = true
            fadeAcc = 0
        }

        Timer {
            id: timer
            interval: 1000 / main.speed
            running: true
            repeat: true
            onTriggered: canvas.requestPaint()
        }

        onPaint: {
            if (drops.length === 0) initDrops()

            var ctx    = getContext("2d")
            var w      = width,  h = height
            var sz     = main.fontSize
            var rows   = rowCount()
            var chars  = main.currentChars
            var clen   = chars.length
            var dir    = main.direction
            var glitch = main.glitchChance
            var lead   = main.leadHighlight
            var jitter = main.jitter
            var rd     = main.restartDelay
            var multi  = main.colorMode !== 0
            var palArr = main.palettes[main.paletteIndex]
            var palLen = palArr.length
            var single = main.singleColor
            var tMax   = Math.max(2, main.trailLength)
            var fadeMin = Math.min(0.5, Math.max(0.01, main.fadeStep / 100))
            var grid   = main.collisionGrid
            var fadeRow = 1.5 / tMax
            var palLen = palArr.length
            var single = main.singleColor
            var tMax   = Math.max(2, main.trailLength)
            var fadeMin = Math.min(0.5, Math.max(0.01, main.fadeStep / 100))
            var grid   = main.collisionGrid

            var fadeRow = 1.5 / tMax

            if (needsClear) {
                ctx.clearRect(0, 0, w, h)
                needsClear = false
                fadeAcc = 0
            }

            fadeAcc += 1
            var fadeNow = 1 - Math.pow(1 - fadeRow, fadeAcc)
            if (fadeNow >= fadeMin) {
                ctx.globalCompositeOperation = "destination-out"
                ctx.globalAlpha = fadeNow
                ctx.fillStyle = "#000"
                ctx.fillRect(0, 0, w, h)
                ctx.globalCompositeOperation = "source-over"
                ctx.globalAlpha = 1.0
                fadeAcc = 0
            }

            ctx.font = sz + "px \"" + main.fontFamily + "\", monospace"

            for (var i = 0; i < drops.length; i++) {
                if (!columnActive[i]) continue

                var colTrailLen = columnTrailLengths[i] || tMax
                var doWipe      = colTrailLen < rows
                var baseColor   = multi ? palArr[i % palLen] : single

                for (var d = 0; d < drops[i].length; d++) {
                    if (columnCooldowns[i][d] > 0) {
                        columnCooldowns[i][d]--
                        continue
                    }

                    var prevRow = columnLastHeadRow[i][d]
                    var headRow = drops[i][d] | 0

                                        var stopped = columnStopped[i] ? columnStopped[i][d] : false

                    if (!stopped && headRow !== prevRow) {
                        if (lead && prevRow >= 0) {
                            var prevR = ((prevRow % rows) + rows) % rows
                            var ppx, ppy
                            switch (dir) {
                                case 0: ppx = i * sz;                   ppy = prevR * sz; break
                                case 1: ppx = i * sz;                   ppy = (rows - 1 - prevR) * sz; break
                                case 2: ppx = prevR * sz;               ppy = i * sz; break
                                case 3: ppx = (rows - 1 - prevR) * sz;  ppy = i * sz; break
                            }
                            ctx.clearRect(ppx, ppy, sz, sz)
                            ctx.globalAlpha = 1.0
                            ctx.fillStyle = baseColor
                            ctx.fillText(chars.charAt((Math.random() * clen) | 0), ppx, ppy + sz)
                        }

                        var startRow, endRow
                        if (prevRow < 0 || headRow < prevRow) {
                            startRow = headRow; endRow = headRow
                        } else {
                            startRow = prevRow + 1; endRow = headRow
                        }

                        for (var r = startRow; r <= endRow; r++) {
                            var actualRow = ((r % rows) + rows) % rows

                            // Stop painting as soon as we reach a solid image cell
                            var hitCell = false
                            if (actualRow > 0 && grid && grid.length > 0) {
                                var cCol = (dir === 0 || dir === 1) ? i : (dir === 2 ? actualRow : rows - 1 - actualRow)
                                var cRow = (dir === 0) ? actualRow : (dir === 1 ? rows - 1 - actualRow : i)
                                if (cCol >= 0 && cCol < grid.length && grid[cCol] &&
                                    cRow >= 0 && cRow < grid[cCol].length && grid[cCol][cRow]) {
                                    hitCell = true
                                }
                            }

                            if (hitCell) {
                                if (columnStopped[i]) columnStopped[i][d] = true
                                stopped = true
                                break
                            }

                            var px, py
                            switch (dir) {
                                case 0: px = i * sz;                    py = actualRow * sz; break
                                case 1: px = i * sz;                    py = (rows - 1 - actualRow) * sz; break
                                case 2: px = actualRow * sz;            py = i * sz; break
                                case 3: px = (rows - 1 - actualRow) * sz; py = i * sz; break
                            }

                            var isHead = (r === endRow)
                            var charColor
                            if (isHead && lead) {
                                charColor = "#ffffff"
                            } else if (Math.random() * 100 < glitch) {
                                charColor = "#ffffff"
                            } else {
                                charColor = baseColor
                            }

                            ctx.globalAlpha = 1.0
                            ctx.fillStyle = charColor
                            ctx.fillText(chars.charAt((Math.random() * clen) | 0), px, py + sz)

                            if (doWipe) {
                                var wipeR = (((r - colTrailLen) % rows) + rows) % rows
                                var wpx, wpy
                                switch (dir) {
                                    case 0: wpx = i * sz;                    wpy = wipeR * sz; break
                                    case 1: wpx = i * sz;                    wpy = (rows - 1 - wipeR) * sz; break
                                    case 2: wpx = wipeR * sz;                wpy = i * sz; break
                                    case 3: wpx = (rows - 1 - wipeR) * sz;   wpy = i * sz; break
                                }
                                ctx.clearRect(wpx, wpy, sz, sz)
                            }
                        }

                        columnLastHeadRow[i][d] = headRow
                    } else if (stopped && headRow !== prevRow) {
                        // Continue wiping the tail above the impact point until the trail drains completely
                        if (doWipe) {
                            for (var r2 = prevRow + 1; r2 <= headRow; r2++) {
                                var wipeR2 = r2 - colTrailLen
                                if (wipeR2 >= 0 && wipeR2 < rows) {
                                    var wpx2, wpy2
                                    switch (dir) {
                                        case 0: wpx2 = i * sz;                     wpy2 = wipeR2 * sz; break
                                        case 1: wpx2 = i * sz;                     wpy2 = (rows - 1 - wipeR2) * sz; break
                                        case 2: wpx2 = wipeR2 * sz;                wpy2 = i * sz; break
                                        case 3: wpx2 = (rows - 1 - wipeR2) * sz;   wpy2 = i * sz; break
                                    }
                                    ctx.clearRect(wpx2, wpy2, sz, sz)
                                }
                            }
                        }
                        columnLastHeadRow[i][d] = headRow
                    }

                    var jitDelta = jitter > 0 ? (Math.random() - 0.5) * 2 * jitter : 0
                    var advance  = columnSpeeds[i] + jitDelta
                    if (advance < 0) advance = 0
                    var newPos = drops[i][d] + advance

                    // Reset once the drop (and its draining tail if stopped) reaches the bottom
                    var resetLimit = stopped ? (rows + colTrailLen) : rows
                    if (newPos >= resetLimit) {
                        drops[i][d]             = 0
                        columnLastHeadRow[i][d] = -1
                        if (columnStopped[i]) columnStopped[i][d] = false
                        if (rd > 0) {
                            columnCooldowns[i][d] = (Math.random() * (rd + 1)) | 0
                        }
                    } else {
                        drops[i][d] = newPos
                    }

                }
            }

            ctx.globalAlpha = 1.0
        }
    }

    MultiEffect {
        anchors.fill: canvas
        source: canvas
        blurMax: 32
        autoPaddingEnabled: true
        shadowEnabled: main.glowSize > 0
        shadowBlur: Math.min(1.0, main.glowSize / 30)
        shadowOpacity: 1.0
        shadowColor: main.colorMode === 0 ? main.singleColor : "#ffffff"
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
        shadowScale: 1.0
    }

    onFontSizeChanged:       { canvas.initDrops(); buildCollisionMap(); canvas.requestPaint() }
    onColorModeChanged:      canvas.requestPaint()
    onSingleColorChanged:    canvas.requestPaint()
    onPaletteIndexChanged:   canvas.requestPaint()
    onJitterChanged:         canvas.requestPaint()
    onGlitchChanceChanged:   canvas.requestPaint()
    onFontFamilyChanged:     canvas.requestPaint()
    onCurrentCharsChanged:   canvas.requestPaint()
    onTrailLengthChanged:    { canvas.initDrops(); canvas.requestPaint() }
    onTrailLengthMinChanged: { canvas.initDrops(); canvas.requestPaint() }
    onFadeStepChanged:       canvas.requestPaint()
    onLeadHighlightChanged:  canvas.requestPaint()
    onGlowSizeChanged:       canvas.requestPaint()
    onBgColorChanged:        canvas.requestPaint()
    onDirectionChanged:      { canvas.initDrops(); canvas.requestPaint() }
    onDensityChanged:        { canvas.initDrops(); canvas.requestPaint() }
    onVarSpeedChanged:       { canvas.initDrops(); canvas.requestPaint() }
    onDropsPerColumnChanged: { canvas.initDrops(); canvas.requestPaint() }
    onRestartDelayChanged:   canvas.requestPaint()
}

