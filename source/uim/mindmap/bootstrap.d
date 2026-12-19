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
    auto repos = createRepositories(cfg.storage.kind, resolveDataDir(cfg));
    auto bus = new InProcessEventBus;
    auto metrics = new RequestMetrics;

    IMindmapCommands commands = new MindmapCommandInteractor(repos.mindmaps, repos.projects, repos.persons, bus);
    IMindmapQueries queries = new MindmapQueryInteractor(repos.mindmaps, repos.projects);
    IProjectUseCases projects = new ProjectInteractor(repos.projects, repos.mindmaps, bus);
    IPersonUseCases persons = new PersonInteractor(repos.persons, repos.mindmaps, bus);
    ISearchQueries search = new SearchInteractor(repos.mindmaps, repos.projects, repos.persons);
    auto exportDir = resolveExportDir(cfg);
    IMindmapExportService exporter = new MindmapExportService(repos.mindmaps, new FileExportStore(exportDir));
    IMindmapImportService importer = new MindmapImportService(repos.mindmaps, repos.projects, bus);
    logInfo("Exportverzeichnis (Desktop-Modus): %s", exportDir);

    version (MindmapDesktop) enum desktopMode = true;
    else enum desktopMode = false;

    auto api = new MindmapApiController(commands, queries, importer, exporter);
    auto orgApi = new OrganisationApiController(projects, persons, search);
    auto events = new EventsController(bus);
    auto health = new HealthController(metrics, bus, cfg.storage.kind);
    auto web = new WebController(commands, queries, exporter, importer, projects, search, desktopMode);
    auto orgWeb = new OrganisationWebController(projects, persons, queries, search);

    startHttpServer(cfg, metrics, (URLRouter router) {
        health.register(router);
        events.register(router);
        api.register(router);
        orgApi.register(router);
        web.register(router);
        orgWeb.register(router);
    });
}

/// All repositories of one storage backend.
struct Repositories
{
    IMindmapRepository mindmaps;
    IProjectRepository projects;
    IPersonRepository persons;
}

/// File storage: maps in `dataDir`, projects and persons in its subfolders
/// `projects/` and `persons/` (the map store only lists `*.json` files, so they do not collide).
Repositories createRepositories(string kind, string dataDir)
{
    import std.path : buildPath;

    switch (kind)
    {
    case "memory":
        logInfo("Speicher: In-Memory (Daten gehen beim Beenden verloren)");
        return Repositories(new MemoryMindmapRepository, new MemoryProjectRepository, new MemoryPersonRepository);
    case "file":
        logInfo("Speicher: Dateisystem (%s)", dataDir);
        return Repositories(new FileMindmapRepository(dataDir),
            new FileProjectRepository(buildPath(dataDir, "projects")),
            new FilePersonRepository(buildPath(dataDir, "persons")));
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
