/// Writes exported files into a directory, never overwriting existing files.
module uim.mindmap.persistence.storages.fileexportstore;

import std.conv : to;
import std.file : exists, mkdirRecurse, write;
import std.path : absolutePath, buildPath, extension, stripExtension, baseName;

import uim.mindmap.ports.storages;

final class FileExportStore : IExportFileStore
{
    private string _dir;

    this(string directory)
    {
        _dir = directory;
    }

    string directory() const
    {
        return _dir;
    }

    string save(string fileName, const(ubyte)[] data)
    {
        mkdirRecurse(_dir);
        auto name = fileName.baseName; // never leave the export directory
        auto stem = name.stripExtension, ext = name.extension;
        auto path = buildPath(_dir, name);
        for (int i = 2; exists(path); i++)
            path = buildPath(_dir, stem ~ "-" ~ i.to!string ~ ext);
        write(path, data);
        return path.absolutePath;
    }
}

unittest
{
    import std.file : remove, rmdirRecurse, tempDir;

    auto dir = buildPath(tempDir, "mindmap-export-test");
    scope (exit) if (exists(dir)) rmdirRecurse(dir);
    auto store = new FileExportStore(dir);
    auto a = store.save("../Plan.md", cast(const(ubyte)[]) "a");
    auto b = store.save("Plan.md", cast(const(ubyte)[]) "b");
    assert(a.baseName == "Plan.md" && b.baseName == "Plan-2.md");
}
