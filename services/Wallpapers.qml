pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Models
import qs.services
import qs.utils

Searcher {
    id: root

    readonly property string currentNamePath: `${Paths.state}/wallpaper/path.txt`
    readonly property string screenWallpapersPath: `${Paths.state}/wallpaper/screens.json`
    readonly property list<string> smartArg: GlobalConfig.services.smartScheme ? [] : ["--no-smart"]
    readonly property string fallback: Quickshell.shellPath("assets/wallpaper.webp")

    // --- Multi-monitor support ---
    // Generalised to N screens (not hardcoded to a specific output name like "eDP-1").
    // "Primary" is just whichever screen is first in the connected list; it's the one
    // that drives the actual system colour scheme (Material You extraction). Every
    // other connected screen can optionally have its own wallpaper override.
    readonly property var screenNames: Screens.screens.map(s => s.name)
    readonly property string primaryScreen: screenNames[0] ?? ""
    property string selectedScreen: primaryScreen

    // Keep selectedScreen valid across monitor unplug/replug
    onScreenNamesChanged: {
        if (!screenNames.includes(selectedScreen))
            selectedScreen = primaryScreen;
    }

    property bool showPreview: false
    readonly property string current: showPreview ? previewPath : actualCurrent
    property string previewPath
    property string actualCurrent
    property bool previewColourLock
    property bool pendingPreviewClear

    property var screenWallpapers: ({})

    signal screenWallpaperUpdated(string screenName, string path)

    function wallpaperForScreen(screenName: string): string {
        if (screenName && screenWallpapers[screenName])
            return screenWallpapers[screenName];
        return actualCurrent;
    }

    // Cycle to the next screen in the list
    function cycleSelectedScreen(): void {
        const names = screenNames;
        if (names.length <= 1)
            return;
        const idx = names.indexOf(selectedScreen);
        selectedScreen = names[(idx + 1) % names.length];
    }

    function getCategoryFor(w: FileSystemEntry): string {
        let category = w.parentDir.slice(Paths.wallsdir.length + 1);
        if (category.includes("/"))
            category = category.slice(0, category.indexOf("/"));
        return category;
    }

    function setRandom(): void {
        Quickshell.execDetached(["caelestia", "wallpaper", "-r", ...smartArg]);
    }

    function setWallpaper(path: string, screenName: string): void {
        const target = (screenName && screenName !== "undefined") ? screenName : selectedScreen;
        const resolved = (target && target !== "undefined") ? target : primaryScreen;

        if (resolved === primaryScreen || !resolved) {
            actualCurrent = path;
            // Primary always tracks actualCurrent directly, so drop any stale override
            const updated = Object.assign({}, screenWallpapers);
            delete updated[resolved];
            screenWallpapers = updated;
            saveScreensProc.running = true;
            Quickshell.execDetached(["caelestia", "wallpaper", "-f", path, ...smartArg]);
        } else {
            const updated = Object.assign({}, screenWallpapers);
            updated[resolved] = path;
            screenWallpapers = updated;
            saveScreensProc.running = true;
        }

        screenWallpaperUpdated(resolved, path);
        previewColourLock = false;
        stopPreview();
    }

    function preview(path: string): void {
        previewPath = path;
        showPreview = true;

        if (Colours.scheme === "dynamic")
            getPreviewColoursProc.running = true;
    }

    function stopPreview(): void {
        showPreview = false;
        if (previewColourLock)
            pendingPreviewClear = true;
        else
            Colours.showPreview = false;
    }

    onPreviewColourLockChanged: {
        if (!previewColourLock && pendingPreviewClear)
            Colours.showPreview = false;
    }

    list: wallpapers.entries
    key: "relativePath"
    useFuzzy: GlobalConfig.launcher.useFuzzy.wallpapers
    extraOpts: useFuzzy ? ({}) : ({
            forward: false
        })

    IpcHandler {
        function get(): string {
            return root.actualCurrent;
        }

        function set(path: string): void {
            root.setWallpaper(path, root.primaryScreen);
        }

        // Bonus: lets you target a specific monitor from the CLI too, e.g.
        // `caelestia shell ipc call wallpaper setFor DP-2 /path/to/img.png`
        function setFor(screen: string, path: string): void {
            root.setWallpaper(path, screen);
        }

        function list(): string {
            return root.list.map(w => w.path).join("\n");
        }

        target: "wallpaper"
    }

    FileView {
        path: root.currentNamePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let wall = text().trim();
            if (!wall) {
                wall = root.fallback;
                Quickshell.execDetached(["caelestia", "wallpaper", "-f", root.fallback, ...root.smartArg]);
            }
            root.actualCurrent = wall;
            root.previewColourLock = false;
        }
        onLoadFailed: {
            root.actualCurrent = root.fallback;
            root.previewColourLock = false;
            Quickshell.execDetached(["caelestia", "wallpaper", "-f", root.fallback, ...root.smartArg]);
        }
    }

    FileView {
        id: screensFileView

        path: root.screenWallpapersPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text().trim());
                root.screenWallpapers = parsed;
                for (const [screen, path] of Object.entries(parsed))
                    root.screenWallpaperUpdated(screen, path);
            } catch (e) {
                root.screenWallpapers = ({});
            }
        }
    }

    Component.onCompleted: {
        Qt.callLater(() => {
            for (const [screen, path] of Object.entries(root.screenWallpapers))
                root.screenWallpaperUpdated(screen, path);
        });
    }

    Process {
        id: saveScreensProc

        command: [
            "sh", "-c",
            `mkdir -p "$(dirname '${root.screenWallpapersPath}')" && printf '%s' '${JSON.stringify(root.screenWallpapers)}' > '${root.screenWallpapersPath}'`
        ]
    }

    FileSystemModel {
        id: wallpapers

        recursive: true
        path: Paths.wallsdir
        filter: FileSystemModel.Images
    }

    Process {
        id: getPreviewColoursProc

        command: ["caelestia", "wallpaper", "-p", root.previewPath, ...root.smartArg]
        stdout: StdioCollector {
            onStreamFinished: {
                Colours.load(text, true);
                Colours.showPreview = true;
            }
        }
    }
}
