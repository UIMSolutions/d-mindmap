/// Repositories storing each aggregate as a JSON document in an IDocumentStorage.
module uim.mindmap.persistence.repositories.documentmindmaprepository;

import vibe.core.log : logWarn;
import vibe.data.json : deserializeJson, parseJsonString, serializeToPrettyJson;

import uim.mindmap.domain;
import uim.mindmap.persistence.mappers;
import uim.mindmap.persistence.records;
import uim.mindmap.ports;

/// Shared implementation: `Aggregate` ⇄ `Record` (JSON) ⇄ storage key = id.
private mixin template DocumentRepositoryBody(Aggregate, Record, Id)
{
    private IDocumentStorage _storage;

    this(IDocumentStorage storage)
    {
        _storage = storage;
    }

    Aggregate findById(Id id)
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

    Aggregate[] findAll()
    {
        Aggregate[] result;
        foreach (key; _storage.keys)
        {
            try
                result ~= load(key);
            catch (Exception e)
                logWarn("Dokument '%s' (%s) wird übersprungen: %s", key, Aggregate.stringof, e.msg);
        }
        return result;
    }

    void save(Aggregate aggregate)
    {
        _storage.write(aggregate.id.value, serializeToPrettyJson(toRecord(aggregate)));
    }

    bool remove(Id id)
    {
        try
            return _storage.remove(id.value);
        catch (Exception)
            return false;
    }

    private Aggregate load(string key)
    {
        return toDomain(deserializeJson!Record(parseJsonString(_storage.read(key))));
    }
}

class DocumentMindmapRepository : IMindmapRepository
{
    mixin DocumentRepositoryBody!(Mindmap, MindmapRecord, MindmapId);
}

class DocumentProjectRepository : IProjectRepository
{
    mixin DocumentRepositoryBody!(Project, ProjectRecord, ProjectId);
}

class DocumentPersonRepository : IPersonRepository
{
    mixin DocumentRepositoryBody!(Person, PersonRecord, PersonId);
}
