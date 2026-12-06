/// Composition root: wires adapters, use cases and infrastructure together.
module uim.mindmap.bootstrap;

import vibe.core.core : runEventLoop;
import vibe.core.log : logInfo;
import vibe.http.router : URLRouter;

import uim.mindmap.application;
import uim.mindmap.infrastructure;
import uim.mindmap.persistence;
import uim.mindmap.ports;
import uim.mindmap.presentation;

int run(string[] args)
{
    auto cli = parseCommandLine(args);
    if (cli.helpWanted)
        return 0;

    auto cfg = loadConfiguration(cli.configPath);
    cli.applyTo(cfg);
    configureLogging(cfg.logging.level);

    version (MindmapDesktop)
    {
        // the desktop shell only talks to its own embedded server
        cfg.server.host = "127.0.0.1";
        cfg.server.tls.enabled = false;
        cfg.server.port = cfg.desktop.port ? cfg.desktop.port : findFreePort();
        return runDesktop(cfg, () { startServer(cfg); });
    }
    else
    {
        startServer(cfg);
        if (cli.openBrowser)
            openInSystemBrowser(cfg.baseUrl ~ "/");
        return runEventLoop();
    }
}

/// Builds the object graph and starts the HTTP listener (in the calling thread).
void startServer(AppConfig cfg)
{
    IMindmapRepository repository = createRepository(cfg.storage.kind, resolveDataDir(cfg));
    auto bus = new InProcessEventBus;
    auto metrics = new RequestMetrics;

    IMindmapCommands commands = new MindmapCommandInteractor(repository, bus);
    IMindmapQueries queries = new MindmapQueryInteractor(repository);
    auto exportDir = resolveExportDir(cfg);
    IMindmapExportService exporter = new MindmapExportService(repository, new FileExportStore(exportDir));
    IMindmapImportService importer = new MindmapImportService(repository, bus);
    logInfo("Exportverzeichnis (Desktop-Modus): %s", exportDir);

    version (MindmapDesktop) enum desktopMode = true;
    else enum desktopMode = false;

    auto api = new MindmapApiController(commands, queries, importer, exporter);
    auto events = new EventsController(bus);
    auto health = new HealthController(metrics, bus, cfg.storage.kind);
    auto web = new WebController(commands, queries, exporter, importer, desktopMode);

    startHttpServer(cfg, metrics, (URLRouter router) {
        health.register(router);
        events.register(router);
        api.register(router);
        web.register(router);
    });
}

IMindmapRepository createRepository(string kind, string dataDir)
{
    switch (kind)
    {
    case "memory":
        logInfo("Speicher: In-Memory (Daten gehen beim Beenden verloren)");
        return new MemoryMindmapRepository;
    case "file":
        logInfo("Speicher: Dateisystem (%s)", dataDir);
        return new FileMindmapRepository(dataDir);
    default:
        throw new Exception("Unbekannter Speichertyp '" ~ kind ~ "' (erlaubt: file, memory)");
    }
}

/// Asks the OS for a free TCP port on the loopback interface.
ushort findFreePort()
{
    import std.conv : to;
    import std.socket : InternetAddress, TcpSocket;

    auto s = new TcpSocket;
    scope (exit) s.close();
    s.bind(new InternetAddress("127.0.0.1", InternetAddress.PORT_ANY));
    return s.localAddress.toPortString.to!ushort;
}
