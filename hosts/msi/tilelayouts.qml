import QtQuick
import org.kde.kwin as KWinComponents

Item {
    id: root

    readonly property var layouts: [
        { name: "¼ ½ ¼", columns: [{ width: 0.25 }, { width: 0.5 }, { width: 0.25 }] },
        { name: "⅔ ⅓", columns: [{ width: 2 / 3 }, { width: 1 / 3 }] },
        { name: "½ ½", columns: [{ width: 0.5 }, { width: 0.5 }] },
        { name: "Split left + right", columns: [{ width: 0.4, rows: 2 }, { width: 0.6 }] },
    ]

    function leafWindows(tile, out) {
        if (tile.tiles.length === 0) {
            const g = tile.relativeGeometry;
            for (const w of tile.windows) {
                out.push({ window: w, x: g.x + g.width / 2, y: g.y + g.height / 2 });
            }
            return;
        }
        for (const child of tile.tiles) {
            leafWindows(child, out);
        }
    }

    function matches(rootTile, layout) {
        if (rootTile.tiles.length !== layout.columns.length) {
            return false;
        }
        for (let i = 0; i < layout.columns.length; i++) {
            const tile = rootTile.tiles[i];
            const column = layout.columns[i];
            if (Math.abs(tile.relativeGeometry.width - column.width) > 0.02) {
                return false;
            }
            if (tile.tiles.length !== (column.rows || 0)) {
                return false;
            }
        }
        return true;
    }

    function leafAt(rootTile, x, y) {
        let column = rootTile.tiles[rootTile.tiles.length - 1];
        for (const t of rootTile.tiles) {
            const g = t.relativeGeometry;
            if (x >= g.x && x < g.x + g.width) {
                column = t;
                break;
            }
        }
        if (column.tiles.length === 0) {
            return column;
        }
        for (const t of column.tiles) {
            const g = t.relativeGeometry;
            if (y >= g.y && y < g.y + g.height) {
                return t;
            }
        }
        return column.tiles[column.tiles.length - 1];
    }

    function apply(rootTile, layout) {
        const placed = [];
        leafWindows(rootTile, placed);
        while (rootTile.tiles.length > 0) {
            rootTile.tiles[0].remove();
        }
        const columns = layout.columns;
        rootTile.split(KWinComponents.Tile.Horizontal);
        for (let i = 2; i < columns.length; i++) {
            rootTile.tiles[0].split(KWinComponents.Tile.Horizontal);
        }
        let x = 0;
        for (let i = 0; i < columns.length - 1; i++) {
            rootTile.tiles[i].relativeGeometry = Qt.rect(x, 0, columns[i].width, 1);
            x += columns[i].width;
        }
        for (let i = 0; i < columns.length; i++) {
            for (let r = 1; r < (columns[i].rows || 0); r++) {
                rootTile.tiles[i].split(KWinComponents.Tile.Vertical);
            }
        }
        for (const p of placed) {
            leafAt(rootTile, p.x, p.y).manage(p.window);
        }
        osd.arguments = ["view-grid-symbolic", "Tiles: " + layout.name];
        osd.call();
    }

    function cycle() {
        const rootTile = KWinComponents.Workspace.rootTile(KWinComponents.Workspace.activeScreen, KWinComponents.Workspace.currentDesktop);
        if (!rootTile) {
            return;
        }
        let next = 0;
        for (let i = 0; i < layouts.length; i++) {
            if (matches(rootTile, layouts[i])) {
                next = (i + 1) % layouts.length;
            }
        }
        apply(rootTile, layouts[next]);
    }

    KWinComponents.DBusCall {
        id: osd
        service: "org.kde.plasmashell"
        path: "/org/kde/osdService"
        dbusInterface: "org.kde.osdService"
        method: "showText"
    }

    KWinComponents.ShortcutHandler {
        name: "Cycle Tile Layout"
        text: "Cycle tile layout"
        sequence: "Meta+Shift+L"
        onActivated: root.cycle()
    }
}
