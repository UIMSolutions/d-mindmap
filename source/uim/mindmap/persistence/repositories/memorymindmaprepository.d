/// In-memory mindmap repository. Stores serialised snapshots so callers
/// never share mutable aggregate instances (same semantics as the file repo).
module uim.mindmap.persistence.repositories.memorymindmaprepository;

import uim.mindmap.persistence.repositories.documentmindmaprepository;
import uim.mindmap.persistence.storages.memorydocumentstorage;

final class MemoryMindmapRepository : DocumentMindmapRepository
{
    this()
    {
        super(new MemoryDocumentStorage);
    }
}

final class MemoryProjectRepository : DocumentProjectRepository
{
    this()
    {
        super(new MemoryDocumentStorage);
    }
}

final class MemoryPersonRepository : DocumentPersonRepository
{
    this()
    {
        super(new MemoryDocumentStorage);
    }
}

unittest
{
    import std.datetime.systime : Clock;
    import uim.mindmap.domain;

    auto repo = new MemoryMindmapRepository;
    auto m = new Mindmap(MindmapId.generate(), "Test", Clock.currTime);
    auto child = m.addChild(m.root.id, "Kind", Position(10, 20), Clock.currTime);
    m.changeNodeDescription(child.id, "Text", Clock.currTime);
    m.assignPersons(child.id, [PersonId("p")], Clock.currTime);
    m.linkNode(child.id, MindmapId("other"), Clock.currTime);
    m.assignToProject(ProjectId("proj"), Clock.currTime);
    repo.save(m);

    auto loaded = repo.findById(m.id);
    assert(loaded !is null && loaded !is m);
    assert(loaded.nodeCount == 2);
    assert(loaded.node(child.id).position == Position(10, 20));
    assert(loaded.node(child.id).description == "Text");
    assert(loaded.node(child.id).assignees == [PersonId("p")]);
    assert(loaded.node(child.id).linkedMindmap == MindmapId("other"));
    assert(loaded.projectId == ProjectId("proj"));

    auto projects = new MemoryProjectRepository;
    auto p = new Project(ProjectId.generate(), "P", "D", Clock.currTime);
    projects.save(p);
    assert(projects.findById(p.id).description == "D" && projects.findAll().length == 1);
    assert(repo.findAll().length == 1);
    assert(repo.findById(MindmapId("../etc/passwd")) is null);
    assert(repo.remove(m.id) && repo.findById(m.id) is null);
}
