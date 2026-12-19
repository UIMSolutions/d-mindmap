/// Application service exporting mindmaps to Markdown and OPML.
module uim.mindmap.application.services.mindmapexportservice;

import std.algorithm : all, canFind, map, startsWith;
import std.array : appender, array, replicate;
import std.ascii : isAlphaNum;
import std.datetime.systime : Clock;
import std.string : replace;
import std.uni : isAlpha, isNumber;
import vibe.data.json : Json, serializeToJson;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

/// Export formats and their file extensions.
immutable string[string] exportExtensions;
shared static this()
{
    exportExtensions = ["md": ".md", "opml": ".opml", "json": ".json", "mm": ".mm", "png": ".png", "svg": ".svg"];
}

enum size_t maxRenderedExportBytes = 30 * 1024 * 1024;

/// File name from a title. `asciiOnly` for HTTP headers, otherwise Unicode letters stay.
string exportFileBase(string title, bool asciiOnly) @safe
{
    auto name = title.map!(c => (asciiOnly ? (c < 128 && isAlphaNum(cast(char) c)) : (isAlpha(c) || isNumber(c)))
            || c == '-' || c == '_' ? c : '_').array;
    import std.conv : to;

    auto s = name.to!string;
    return s.length ? s : "mindmap";
}

final class MindmapExportService : IMindmapExportService
{
    private IMindmapRepository _repository;
    private IExportFileStore _files;

    this(IMindmapRepository repository, IExportFileStore files)
    {
        _repository = repository;
        _files = files;
    }

    string toJson(string mindmapId)
    {
        auto dto = toDto(loadOrThrow(_repository, mindmapId));
        auto j = serializeToJson(dto);
        j["format"] = "uim-mindmap";
        j["version"] = 1;
        return j.toPrettyString;
    }

    string toFreeMind(string mindmapId)
    {
        auto m = loadOrThrow(_repository, mindmapId);
        auto root = m.root;
        auto buf = appender!string;
        buf ~= `<map version="1.0.1">` ~ "\n";
        void walk(MindmapNode n, size_t depth)
        {
            auto indent = "  ".replicate(depth + 1);
            buf ~= indent ~ `<node TEXT="` ~ xmlEscape(n.text) ~ `" COLOR="` ~ n.color.hex ~ `"`;
            if (depth == 1)
                buf ~= n.position.x < root.position.x ? ` POSITION="left"` : ` POSITION="right"`;
            if (n.collapsed)
                buf ~= ` FOLDED="true"`;
            auto children = m.childrenOf(n.id);
            if (children.length == 0)
            {
                buf ~= "/>\n";
                return;
            }
            buf ~= ">\n";
            foreach (c; children)
                walk(c, depth + 1);
            buf ~= indent ~ "</node>\n";
        }
        walk(root, 0);
        buf ~= "</map>\n";
        return buf.data;
    }

    ExportSavedDto saveExport(string mindmapId, string format, const(ubyte)[] rendered)
    {
        auto ext = format in exportExtensions;
        if (ext is null)
            throw new ValidationException("err.export.unknownFormat", [format]);
        if (_files is null)
            throw new InvalidOperationException("err.export.noDir");
        auto title = titleOf(mindmapId);

        const(ubyte)[] data;
        switch (format)
        {
        case "md": data = cast(const(ubyte)[]) toMarkdown(mindmapId); break;
        case "opml": data = cast(const(ubyte)[]) toOpml(mindmapId); break;
        case "json": data = cast(const(ubyte)[]) toJson(mindmapId); break;
        case "mm": data = cast(const(ubyte)[]) toFreeMind(mindmapId); break;
        case "png":
            if (!rendered.startsWith(cast(const(ubyte)[]) "\x89PNG\r\n\x1a\n"))
                throw new ValidationException("err.export.png");
            data = rendered;
            break;
        case "svg":
            auto text = cast(const(char)[]) rendered;
            if (!(text.startsWith("<svg") || text.startsWith("<?xml")) || !text.canFind("</svg>"))
                throw new ValidationException("err.export.svg");
            data = rendered;
            break;
        default: assert(0);
        }
        if (data.length > maxRenderedExportBytes)
            throw new ValidationException("err.export.tooLarge");

        auto fileName = exportFileBase(title, false) ~ *ext;
        auto path = _files.save(fileName, data);
        import std.path : baseName;

        return ExportSavedDto(path, path.baseName, data.length);
    }

    string titleOf(string mindmapId)
    {
        return loadOrThrow(_repository, mindmapId).title;
    }

    string toMarkdown(string mindmapId)
    {
        auto m = loadOrThrow(_repository, mindmapId);
        auto buf = appender!string;
        buf ~= "# " ~ m.title ~ "\n\n";
        void walk(NodeId id, size_t depth)
        {
            foreach (child; m.childrenOf(id))
            {
                buf ~= "  ".replicate(depth) ~ "- " ~ child.text.replace("\n", " ") ~ "\n";
                walk(child.id, depth + 1);
            }
        }
        walk(m.root.id, 0);
        return buf.data;
    }

    string toOpml(string mindmapId)
    {
        auto m = loadOrThrow(_repository, mindmapId);
        auto buf = appender!string;
        buf ~= `<?xml version="1.0" encoding="UTF-8"?>` ~ "\n";
        buf ~= `<opml version="2.0">` ~ "\n";
        buf ~= "  <head><title>" ~ xmlEscape(m.title) ~ "</title></head>\n  <body>\n";
        void walk(MindmapNode n, size_t depth)
        {
            auto indent = "  ".replicate(depth + 2);
            auto children = m.childrenOf(n.id);
            buf ~= indent ~ `<outline text="` ~ xmlEscape(n.text) ~ `"`;
            if (n.description.length)
                buf ~= ` _note="` ~ xmlEscape(n.description) ~ `"`;
            if (children.length == 0)
            {
                buf ~= "/>\n";
                return;
            }
            buf ~= ">\n";
            foreach (c; children)
                walk(c, depth + 1);
            buf ~= indent ~ "</outline>\n";
        }
        walk(m.root, 0);
        buf ~= "  </body>\n</opml>\n";
        return buf.data;
    }
}

private string xmlEscape(string s) @safe
{
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        .replace(`"`, "&quot;").replace("\n", "&#10;");
}
