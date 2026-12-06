/// Driven port: persistence of mindmap aggregates.
module uim.mindmap.ports.repositories;

import uim.mindmap.domain;

interface IMindmapRepository
{
    /// Returns null if the mindmap does not exist.
    Mindmap findById(MindmapId id);
    Mindmap[] findAll();
    void save(Mindmap mindmap);
    /// Returns false if nothing was removed.
    bool remove(MindmapId id);
}
