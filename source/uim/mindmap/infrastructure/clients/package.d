/// Technical clients: opening the system browser (server mode convenience).
module uim.mindmap.infrastructure.clients;

import std.process : spawnProcess, Config;
import vibe.core.log : logWarn;

void openInSystemBrowser(string url)
{
    version (Windows) auto cmd = ["cmd", "/c", "start", "", url];
    else version (OSX) auto cmd = ["open", url];
    else auto cmd = ["xdg-open", url];
    try
        spawnProcess(cmd, null, Config.detached);
    catch (Exception e)
        logWarn("Browser konnte nicht geöffnet werden: %s", e.msg);
}
