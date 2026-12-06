/// Repository storing each mindmap as a JSON document in an IDocumentStorage.
module uim.mindmap.persistence.repositories.documentmindmaprepository;

import std.algorithm : map, filter;
import std.array : array;
import vibe.core.log : logWarn;
import vibe.data.json : deserializeJson, parseJsonString, serializeToPrettyJson;

import uim.mindmap.domain;
import uim.mindmap.persistence.mappers;
import uim.mindmap.persistence.records;
import uim.mindmap.ports;

class DocumentMindmapRepository : IMindmapRepository
{
    private IDocumentStorage _storage;

    this(IDocumentStorage storage)
    {
        _storage = storage;
    }

    Mindmap findById(MindmapId id)
    {
        try
        {
            if (!_storage.exists(id.value))
                return null;
            return load(id.value);
        }
        catch (DomainException e)
            throw e;
        catch (Exception e)
            return null; // invalid key or unreadable document
    }

    Mindmap[] findAll()
    {
        Mindmap[] result;
        foreach (key; _storage.keys)
        {
            try
                result ~= load(key);
            catch (Exception e)
                logWarn("Mindmap-Dokument '%s' wird übersprungen: %s", key, e.msg);
        }
        return result;
    }

    void save(Mindmap mindmap)
    {
        _storage.write(mindmap.id.value, serializeToPrettyJson(toRecord(mindmap)));
    }

    bool remove(MindmapId id)
    {
        try
            return _storage.remove(id.value);
        catch (Exception)
            return false;
    }

private:
    Mindmap load(string key)
    {
        return toDomain(deserializeJson!MindmapRecord(parseJsonString(_storage.read(key))));
    }
}
