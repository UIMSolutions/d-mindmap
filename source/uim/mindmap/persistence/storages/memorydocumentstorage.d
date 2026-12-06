/// In-memory implementation of IDocumentStorage (tests, ephemeral mode).
module uim.mindmap.persistence.storages.memorydocumentstorage;

import uim.mindmap.ports.storages;

final class MemoryDocumentStorage : IDocumentStorage
{
    private string[string] _docs;

    string[] keys() { return _docs.keys; }
    bool exists(string key) { return (key in _docs) !is null; }
    string read(string key) { return _docs[key]; }
    void write(string key, string content) { _docs[key] = content; }
    bool remove(string key) { return _docs.remove(key); }
}
