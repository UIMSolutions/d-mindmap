/// Importers turning external documents into a format-neutral outline.
module uim.mindmap.application.services.importers;

import std.algorithm : canFind, startsWith;
import std.path : extension;
import std.string : stripLeft, toLower;

public import uim.mindmap.application.services.importers.outline;
import uim.mindmap.application.services.importers.markdownimporter;
import uim.mindmap.application.services.importers.opmlimporter;
import uim.mindmap.application.services.importers.freemindimporter;
import uim.mindmap.application.services.importers.jsonimporter;
import uim.mindmap.domain.exceptions;

immutable string[] importFormats = ["markdown", "opml", "freemind", "json"];

/// Resolves "auto" by file extension, then by sniffing the content.
string detectImportFormat(string format, string fileName, string content) @safe
{
    auto f = format.toLower;
    if (f.length && f != "auto")
    {
        if (f == "md" || f == "text" || f == "txt") return "markdown";
        if (f == "mm") return "freemind";
        if (!importFormats.canFind(f))
            throw new ValidationException("Unbekanntes Importformat '" ~ format ~ "'");
        return f;
    }
    switch (fileName.extension.toLower)
    {
    case ".md", ".markdown", ".txt": return "markdown";
    case ".opml": return "opml";
    case ".mm": return "freemind";
    case ".json": return "json";
    default: break;
    }
    auto head = content.stripLeft;
    if (head.startsWith("{") || head.startsWith("[")) return "json";
    auto probe = head.length > 512 ? head[0 .. 512] : head;
    if (probe.canFind("<opml")) return "opml";
    if (probe.canFind("<map")) return "freemind";
    return "markdown";
}

/// Parses `content` in the given (resolved) format.
OutlineNode parseImport(string format, string content)
{
    if (content.startsWith("﻿"))
        content = content[3 .. $];
    if (content.stripLeft.length == 0)
        throw new ValidationException("Die Importdatei ist leer");
    switch (format)
    {
    case "markdown": return parseMarkdown(content);
    case "opml": return parseOpml(content);
    case "freemind": return parseFreeMind(content);
    case "json": return parseJsonDocument(content);
    default: throw new ValidationException("Unbekanntes Importformat '" ~ format ~ "'");
    }
}

unittest
{
    assert(detectImportFormat("auto", "x.opml", "") == "opml");
    assert(detectImportFormat("auto", "", `  {"nodes":[]}`) == "json");
    assert(detectImportFormat("auto", "", `<?xml version="1.0"?><map version="1.0.1">`) == "freemind");
    assert(detectImportFormat("auto", "notes", "# Hallo") == "markdown");
    assert(detectImportFormat("MM", "", "") == "freemind");
}
