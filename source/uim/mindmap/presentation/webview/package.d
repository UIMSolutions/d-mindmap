/// Desktop shell: shows the web UI in a native window (webview / WebKitGTK).
/// Only compiled in the `desktop` dub configuration (version MindmapDesktop).
module uim.mindmap.presentation.webview;

version (MindmapDesktop):

import core.sync.semaphore : Semaphore;
import core.thread : Thread;
import std.string : toStringz;
import vibe.core.core : runEventLoop;
import vibe.core.log : logError, logInfo;

import webview;

import uim.mindmap.infrastructure.configuration;

version (linux) private extern (C) nothrow @nogc
{
    void g_set_prgname(const(char)* prgname);
    void g_set_application_name(const(char)* name);
}

/// Runs the vibe.d server on a background thread (own event loop) and the
/// native webview on the main thread (GTK requirement).
int runDesktop(AppConfig cfg, void delegate() startServer)
{
    auto ready = new Semaphore(0); // portable across druntime versions
    shared bool failed;

    auto serverThread = new Thread({
        try
        {
            startServer();
        }
        catch (Exception e)
        {
            logError("Server-Start fehlgeschlagen: %s", e.msg);
            failed = true;
            ready.notify();
            return;
        }
        ready.notify();
        runEventLoop();
    });
    serverThread.isDaemon = true;
    serverThread.start();
    ready.wait();
    if (failed)
        return 1;

    version (linux)
    {
        // lets GNOME/KDE match the window to io.github.UIMSolutions.DMindmap.desktop (icon, name)
        g_set_prgname(appId.toStringz);
        g_set_application_name(appName.toStringz);
    }
    auto w = webview_create(cfg.desktop.debugMode ? 1 : 0, null);
    if (w is null)
    {
        logError("WebView konnte nicht erzeugt werden (WebKitGTK installiert?)");
        return 1;
    }
    scope (exit) webview_destroy(w);
    webview_set_title(w, cfg.desktop.title.toStringz);
    webview_set_size(w, cfg.desktop.width, cfg.desktop.height, webview_hint_t.WEBVIEW_HINT_NONE);
    webview_navigate(w, (cfg.baseUrl ~ "/").toStringz);
    logInfo("Desktop-Fenster geöffnet: %s", cfg.baseUrl);
    webview_run(w);
    return 0;
}
