/// File-system locations: bundled resources, XDG config and data directories.
/// Works for a source checkout (build/bin), a system install (/usr/bin + /usr/share)
/// and Flatpak (/app/bin + /app/share).
module uim.mindmap.infrastructure.configuration.paths;

import std.file : exists, getcwd, thisExePath;
import std.path : buildNormalizedPath, buildPath, dirName, expandTilde;
import std.process : environment;

enum appName = "D-Mindmap";
enum appId = "io.github.UIMSolutions.DMindmap";
enum appDirName = "d-mindmap";

/// Directory containing `public/` and `config/`.
/// Order: $MINDMAP_RESOURCE_DIR, <exe>/../share/d-mindmap, <exe>/../.. (checkout), cwd.
string resourceDir()
{
    static string cached;
    if (cached.length)
        return cached;

    string[] candidates;
    if (auto env = environment.get("MINDMAP_RESOURCE_DIR"))
        candidates ~= env;
    try
    {
        auto exeDir = thisExePath.dirName;
        candidates ~= buildNormalizedPath(exeDir, "..", "share", appDirName);
        candidates ~= buildNormalizedPath(exeDir, "..", "..");
    }
    catch (Exception)
    {
    }
    candidates ~= getcwd();

    foreach (c; candidates)
        if (exists(buildPath(c, "public", "js", "mindmap-editor.js")))
            return cached = c;
    return cached = getcwd();
}

string publicDir()
{
    return buildPath(resourceDir, "public");
}

/// Bundled defaults (lowest-priority config file).
string defaultConfigFile()
{
    return buildPath(resourceDir, "config", "default.json");
}

/// $XDG_CONFIG_HOME/d-mindmap/config.json – optional user overrides.
string userConfigFile()
{
    return buildPath(xdgDir("XDG_CONFIG_HOME", "~/.config"), appDirName, "config.json");
}

/// $XDG_DATA_HOME/d-mindmap – default location of the mindmaps.
string userDataDir()
{
    return buildPath(xdgDir("XDG_DATA_HOME", "~/.local/share"), appDirName);
}

private string xdgDir(string variable, string fallback)
{
    auto v = environment.get(variable, "");
    return v.length ? v : fallback.expandTilde;
}
