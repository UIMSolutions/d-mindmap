/// Driven ports: low-level stores.
module uim.mindmap.ports.storages;

/// A key/document store.
interface IDocumentStorage
{
    string[] keys();
    bool exists(string key);
    string read(string key);
    void write(string key, string content);
    bool remove(string key);
}

/// Target directory for exported files (desktop mode).
interface IExportFileStore
{
    /// Stores `data` under a unique variant of `fileName`; returns the absolute path.
    string save(string fileName, const(ubyte)[] data);
}
