/// Command-line interface.
module uim.mindmap.presentation.cli;

import std.getopt : defaultGetoptPrinter, getopt, GetoptResult;

import uim.mindmap.infrastructure.configuration;

struct CommandLine
{
    bool helpWanted;
    bool openBrowser;
    string configPath;
    string host;
    ushort port;
    string storage;
    string dataDir;
    string logLevel;

    /// Command-line values have the highest priority.
    void applyTo(ref AppConfig cfg) const
    {
        if (host.length) cfg.server.host = host;
        if (port) cfg.server.port = port;
        if (storage.length) cfg.storage.kind = storage;
        if (dataDir.length) cfg.storage.dataDir = dataDir;
        if (logLevel.length) cfg.logging.level = logLevel;
    }
}

CommandLine parseCommandLine(ref string[] args)
{
    CommandLine cl;
    auto r = getopt(args,
        "config|c", "Konfigurationsdatei (Standard: mitgelieferte Defaults + ~/.config/d-mindmap/config.json)", &cl.configPath,
        "host", "Bind-Adresse", &cl.host,
        "port|p", "HTTP-Port", &cl.port,
        "storage", "Speicher: file | memory", &cl.storage,
        "data-dir", "Verzeichnis für Mindmap-Dateien (Standard: ~/.local/share/d-mindmap/mindmaps)", &cl.dataDir,
        "log-level", "trace | debug | info | warn | error", &cl.logLevel,
        "open|o", "Im Systembrowser öffnen (Server-Modus)", &cl.openBrowser);
    if (r.helpWanted)
    {
        cl.helpWanted = true;
        defaultGetoptPrinter("D-Mindmap – Mindmaps mit vibe.d\n\nOptionen:", r.options);
    }
    return cl;
}
