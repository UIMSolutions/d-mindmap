/// Builds the router, wraps it with cross-cutting concerns and starts listening.
module uim.mindmap.presentation.http.httpserver;

import core.time : MonoTime, msecs;
import std.conv : to;
import vibe.core.log : logInfo;
import vibe.http.fileserver : HTTPFileServerSettings, serveStaticFiles;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPListener, HTTPServerRequest, HTTPServerResponse,
    HTTPServerSettings, listenHTTP;

import uim.mindmap.infrastructure;

/// Starts the HTTP(S) listener. `routes` registers all controllers.
HTTPListener startHttpServer(AppConfig cfg, RequestMetrics metrics, scope void delegate(URLRouter) routes)
{
    auto router = new URLRouter;
    routes(router);

    auto fileSettings = new HTTPFileServerSettings;
    fileSettings.maxAge = 0.msecs;
    router.get("*", serveStaticFiles(publicDir ~ "/", fileSettings));

    auto settings = new HTTPServerSettings;
    settings.port = cfg.server.port;
    settings.bindAddresses = [cfg.server.host];
    settings.serverString = "mindmap";
    settings.maxRequestSize = 40 * 1024 * 1024; // imports and PNG exports
    if (cfg.server.tls.enabled)
        settings.tlsContext = createServerTlsContext(cfg.server.tls.certFile, cfg.server.tls.keyFile);

    auto listener = listenHTTP(settings, (HTTPServerRequest req, HTTPServerResponse res) @safe {
        auto started = MonoTime.currTime;
        applySecurityHeaders(res);
        scope (exit)
            metrics.record(req.method.to!string, req.requestPath.toString,
                res.statusCode, MonoTime.currTime - started);
        router.handleRequest(req, res);
    });
    logInfo("%s läuft auf %s (Ressourcen: %s)", appName, cfg.baseUrl, resourceDir);
    return listener;
}

