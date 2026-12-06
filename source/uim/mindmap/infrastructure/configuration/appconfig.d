/// Type-safe application configuration.
/// Precedence (lowest → highest): built-in defaults → config file → environment → command line.
module uim.mindmap.infrastructure.configuration.appconfig;

import std.conv : to;
import std.file : exists, readText;
import std.process : environment;
import vibe.data.json : deserializeJson, Json, parseJsonString;

import uim.mindmap.infrastructure.configuration.paths;
import vibe.data.serialization : name, optional;

struct TlsConfig
{
    @optional bool enabled;
    @optional string certFile;
    @optional string keyFile;
}

struct ServerConfig
{
    @optional string host = "127.0.0.1";
    @optional ushort port = 8090;
    @optional TlsConfig tls;
}

struct StorageConfig
{
    /// "file" or "memory"
    @optional string kind = "file";
    /// Empty = $XDG_DATA_HOME/d-mindmap/mindmaps
    @optional string dataDir;
}

struct ExportConfig
{
    /// Where server-side exports are written (desktop mode). Empty = ~/Downloads or data/exports.
    @optional string dir;
}

struct LoggingConfig
{
    /// trace | debug | info | warn | error
    @optional string level = "info";
}

struct DesktopConfig
{
    @optional string title = appName;
    /// 0 = pick a free local port automatically
    @optional ushort port;
    @optional int width = 1400;
    @optional int height = 900;
    @optional @name("debug") bool debugMode;
}

struct AppConfig
{
    @optional ServerConfig server;
    @optional StorageConfig storage;
    @optional LoggingConfig logging;
    @optional ExportConfig exports;
    @optional DesktopConfig desktop;

    string baseUrl() const
    {
        auto host = server.host == "0.0.0.0" || server.host == "::" ? "127.0.0.1" : server.host;
        return (server.tls.enabled ? "https://" : "http://") ~ host ~ ":" ~ server.port.to!string;
    }
}

/// Loads the configuration and applies environment overrides.
/// Without an explicit path, the bundled `config/default.json` is merged with the
/// optional user file `$XDG_CONFIG_HOME/d-mindmap/config.json` (user values win).
AppConfig loadConfiguration(string path = null)
{
    if (path.length == 0)
        path = environment.get("MINDMAP_CONFIG", "");

    Json merged = Json.emptyObject;
    foreach (file; path.length ? [path] : [defaultConfigFile, userConfigFile])
        if (exists(file))
            merged = deepMerge(merged, parseJsonString(readText(file), file));

    auto cfg = deserializeJson!AppConfig(merged);
    applyEnvironment(cfg);
    return cfg;
}

/// Recursively overlays `overlay` onto `base` (objects are merged, everything else replaced).
Json deepMerge(Json base, Json overlay)
{
    if (base.type != Json.Type.object || overlay.type != Json.Type.object)
        return overlay;
    auto result = Json.emptyObject;
    foreach (string k, v; base)
        result[k] = v;
    foreach (string k, v; overlay)
        result[k] = k in result ? deepMerge(result[k], v) : v;
    return result;
}

/// Directory for mindmap JSON files.
string resolveDataDir(const AppConfig cfg)
{
    import std.path : buildPath, expandTilde;

    return cfg.storage.dataDir.length ? cfg.storage.dataDir.expandTilde : buildPath(userDataDir, "mindmaps");
}

/// Resolves the export directory: configured value, else $XDG_DOWNLOAD_DIR / ~/Downloads, else data/exports.
string resolveExportDir(const AppConfig cfg)
{
    import std.file : isDir;
    import std.path : buildPath, expandTilde;

    if (cfg.exports.dir.length)
        return cfg.exports.dir.expandTilde;
    foreach (candidate; [environment.get("XDG_DOWNLOAD_DIR", ""), "~/Downloads".expandTilde])
        if (candidate.length && exists(candidate) && isDir(candidate))
            return candidate;
    return buildPath(userDataDir, "exports");
}

/// Environment variables (highest priority apart from the CLI):
/// MINDMAP_HOST, MINDMAP_PORT, MINDMAP_STORAGE, MINDMAP_DATA_DIR, MINDMAP_LOG_LEVEL,
/// MINDMAP_EXPORT_DIR,
/// MINDMAP_TLS_CERT, MINDMAP_TLS_KEY (TLS is enabled when both are set).
void applyEnvironment(ref AppConfig cfg)
{
    if (auto v = environment.get("MINDMAP_HOST")) cfg.server.host = v;
    if (auto v = environment.get("MINDMAP_PORT")) cfg.server.port = v.to!ushort;
    if (auto v = environment.get("MINDMAP_STORAGE")) cfg.storage.kind = v;
    if (auto v = environment.get("MINDMAP_DATA_DIR")) cfg.storage.dataDir = v;
    if (auto v = environment.get("MINDMAP_LOG_LEVEL")) cfg.logging.level = v;
    if (auto v = environment.get("MINDMAP_EXPORT_DIR")) cfg.exports.dir = v;
    auto cert = environment.get("MINDMAP_TLS_CERT");
    auto key = environment.get("MINDMAP_TLS_KEY");
    if (cert.length && key.length)
    {
        cfg.server.tls = TlsConfig(true, cert, key);
    }
}

unittest
{
    environment["MINDMAP_PORT"] = "9999";
    scope (exit) environment.remove("MINDMAP_PORT");
    auto cfg = loadConfiguration("does-not-exist.json");
    assert(cfg.server.port == 9999);
    assert(cfg.storage.kind == "file");
    assert(resolveDataDir(cfg).length);

    auto m = deepMerge(parseJsonString(`{"a":{"x":1,"y":2},"b":1}`), parseJsonString(`{"a":{"y":3}}`));
    assert(m["a"]["x"].get!int == 1 && m["a"]["y"].get!int == 3 && m["b"].get!int == 1);
    assert(cfg.baseUrl == "http://127.0.0.1:9999");
}
