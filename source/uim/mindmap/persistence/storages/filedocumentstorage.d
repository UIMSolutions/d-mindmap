/// File-system implementation of IDocumentStorage: one `<key>.json` file per document.
module uim.mindmap.persistence.storages.filedocumentstorage;

import std.algorithm : all, endsWith, filter, map;
import std.array : array;
import std.ascii : isAlphaNum;
import std.file : dirEntries, isFile, mkdirRecurse, readText, rename, SpanMode;
static import std.file;
import std.path : baseName, buildPath, stripExtension;

import uim.mindmap.ports.storages;

final class FileDocumentStorage : IDocumentStorage
{
    private string _dir;

    this(string directory)
    {
        _dir = directory;
        mkdirRecurse(_dir);
    }

    string[] keys()
    {
        return dirEntries(_dir, "*.json", SpanMode.shallow)
            .filter!(e => e.isFile)
            .map!(e => e.name.baseName.stripExtension)
            .array;
    }

    bool exists(string key)
    {
        return std.file.exists(pathOf(key));
    }

    string read(string key)
    {
        return readText(pathOf(key));
    }

    /// Atomic write: write to a temp file, then rename over the target.
    void write(string key, string content)
    {
        auto target = pathOf(key);
        auto tmp = target ~ ".tmp";
        std.file.write(tmp, content);
        rename(tmp, target);
    }

    bool remove(string key)
    {
        auto p = pathOf(key);
        if (!std.file.exists(p))
            return false;
        std.file.remove(p);
        return true;
    }

private:
    /// Keys are restricted to [A-Za-z0-9_-] to rule out path traversal.
    string pathOf(string key)
    {
        if (key.length == 0 || key.length > 64 || !key.all!(c => c.isAlphaNum || c == '-' || c == '_'))
            throw new Exception("Ungültiger Speicherschlüssel");
        return buildPath(_dir, key ~ ".json");
    }
}
