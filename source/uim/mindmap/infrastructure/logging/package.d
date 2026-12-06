/// Technical logging setup.
module uim.mindmap.infrastructure.logging;

import vibe.core.log : LogLevel, setLogLevel, logInfo, logWarn;

void configureLogging(string level)
{
    LogLevel lvl;
    switch (level)
    {
    case "trace": lvl = LogLevel.trace; break;
    case "debug": lvl = LogLevel.debug_; break;
    case "info": lvl = LogLevel.info; break;
    case "warn": lvl = LogLevel.warn; break;
    case "error": lvl = LogLevel.error; break;
    default:
        logWarn("Unbekanntes Log-Level '%s', verwende 'info'", level);
        lvl = LogLevel.info;
    }
    setLogLevel(lvl);
}
