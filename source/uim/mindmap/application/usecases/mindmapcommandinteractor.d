module uim.mindmap.application.usecases.mindmapcommandinteractor;

import std.datetime.systime : Clock, SysTime;

import uim.mindmap.application.dtos;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

final class MindmapCommandInteractor : IMindmapCommands
{
    private
    {
        IMindmapRepository _repository;
        IProjectRepository _projects;
        IPersonRepository _persons;
        IMindmapEventPublisher _events;
        SysTime delegate() _clock;
    }

    this(IMindmapRepository repository, IProjectRepository projects, IPersonRepository persons,
        IMindmapEventPublisher events = null, SysTime delegate() clock = null)
    {
        _repository = repository;
        _projects = projects;
        _persons = persons;
        _events = events;
        _clock = clock !is null ? clock : () => Clock.currTime;
    }

    MindmapDto createMindmap(CreateMindmapRequest request)
    {
        auto m = new Mindmap(MindmapId.generate(), request.title, _clock(),
            projectRef(_projects, request.projectId));
        return commit(m);
    }

    MindmapDto assignProject(string mindmapId, AssignProjectRequest request)
    {
        auto project = projectRef(_projects, request.projectId);
        return change(mindmapId, (m, now) => m.assignToProject(project, now));
    }

    MindmapDto renameMindmap(string mindmapId, RenameMindmapRequest request)
    {
        return change(mindmapId, (m, now) => m.rename(request.title, now));
    }

    void deleteMindmap(string mindmapId)
    {
        if (!_repository.remove(MindmapId(mindmapId)))
            throw new NotFoundException("err.mindmapNotFound", [mindmapId]);
        if (_events !is null)
            _events.publish(mindmapId, "deleted", "");
        // no dangling links: elements pointing to the deleted map lose their link
        auto now = _clock();
        foreach (other; _repository.findAll())
            if (other.unlinkMindmapEverywhere(MindmapId(mindmapId), now))
                commit(other);
    }

    MindmapDto addNode(string mindmapId, AddNodeRequest request)
    {
        return change(mindmapId, (m, now) {
            m.addChild(NodeId(request.parentId), request.text, Position(request.x, request.y), now);
        });
    }

    MindmapDto updateNode(string mindmapId, string nodeId, UpdateNodeRequest request)
    {
        // references to other aggregates are checked before anything changes
        PersonId[] assignees;
        if (!request.assigneeIds.isNull)
            foreach (pid; request.assigneeIds.get)
                assignees ~= loadPersonOrThrow(_persons, pid).id;
        MindmapId link;
        if (!request.linkedMindmapId.isNull && request.linkedMindmapId.get.length)
        {
            if (request.linkedMindmapId.get == mindmapId)
                throw new InvalidOperationException("err.linkSelf");
            link = loadOrThrow(_repository, request.linkedMindmapId.get).id;
        }

        return change(mindmapId, (m, now) {
            auto id = NodeId(nodeId);
            m.node(id); // fail early on unknown node
            if (!request.text.isNull)
                m.changeNodeText(id, request.text.get, now);
            if (!request.color.isNull)
                m.changeNodeColor(id, NodeColor.parse(request.color.get), request.colorWholeBranch, now);
            if (!request.shape.isNull)
                m.changeNodeShape(id, parseNodeShape(request.shape.get), now);
            if (!request.collapsed.isNull)
                m.setCollapsed(id, request.collapsed.get, now);
            if (!request.description.isNull)
                m.changeNodeDescription(id, request.description.get, now);
            if (!request.assigneeIds.isNull)
                m.assignPersons(id, assignees, now);
            if (!request.linkedMindmapId.isNull)
                m.linkNode(id, link, now);
            if (!request.x.isNull || !request.y.isNull)
            {
                auto p = m.node(id).position;
                m.moveNode(id, Position(request.x.isNull ? p.x : request.x.get,
                    request.y.isNull ? p.y : request.y.get), now);
            }
        });
    }

    MindmapDto moveNodes(string mindmapId, MoveNodesRequest request)
    {
        return change(mindmapId, (m, now) {
            foreach (mv; request.moves)
                m.moveNode(NodeId(mv.nodeId), Position(mv.x, mv.y), now);
        });
    }

    MindmapDto reparentNode(string mindmapId, string nodeId, ReparentNodeRequest request)
    {
        return change(mindmapId, (m, now) => m.reparent(NodeId(nodeId), NodeId(request.parentId), now));
    }

    MindmapDto deleteNode(string mindmapId, string nodeId)
    {
        return change(mindmapId, (m, now) => m.removeNode(NodeId(nodeId), now));
    }

    MindmapDto applyLayout(string mindmapId, LayoutRequest request)
    {
        return change(mindmapId, (m, now) {
            m.applyPositions(computeLayout(m, parseLayoutKind(request.kind)), now);
        });
    }

private:
    /// Load → mutate (all or nothing) → save → publish.
    MindmapDto change(string mindmapId, void delegate(Mindmap, SysTime) mutation)
    {
        auto m = loadOrThrow(_repository, mindmapId);
        mutation(m, _clock());
        return commit(m);
    }

    MindmapDto commit(Mindmap m)
    {
        _repository.save(m);
        if (_events !is null)
            _events.publish(m.id.value, "changed", m.updatedAt.toISOExtString);
        return toDto(m);
    }
}

unittest
{
    import std.typecons : nullable;
    import uim.mindmap.persistence.repositories;

    auto maps = new MemoryMindmapRepository;
    auto persons = new MemoryPersonRepository;
    auto projects = new MemoryProjectRepository;
    auto cmd = new MindmapCommandInteractor(maps, projects, persons);

    auto now = Clock.currTime;
    auto project = new Project(ProjectId.generate(), "P", "", now);
    projects.save(project);
    auto ada = new Person(PersonId.generate(), "Ada", "", "", now);
    persons.save(ada);

    auto a = cmd.createMindmap(CreateMindmapRequest("A", project.id.value));
    auto b = cmd.createMindmap(CreateMindmapRequest("B"));
    assert(a.projectId == project.id.value && b.projectId == "");

    bool unknownProject;
    try cmd.createMindmap(CreateMindmapRequest("C", "nope"));
    catch (NotFoundException e) unknownProject = e.key == "err.projectNotFound";
    assert(unknownProject);

    UpdateNodeRequest u;
    u.description = "Beschreibung";
    u.assigneeIds = [ada.id.value];
    u.linkedMindmapId = b.id;
    auto updated = cmd.updateNode(a.id, a.nodes[0].id, u);
    assert(updated.nodes[0].description == "Beschreibung");
    assert(updated.nodes[0].assigneeIds == [ada.id.value]);
    assert(updated.nodes[0].linkedMindmapId == b.id);

    UpdateNodeRequest bad;
    bad.assigneeIds = ["ghost"];
    bool unknownPerson;
    try cmd.updateNode(a.id, a.nodes[0].id, bad);
    catch (NotFoundException e) unknownPerson = e.key == "err.personNotFound";
    assert(unknownPerson);

    // deleting the target map removes the link
    cmd.deleteMindmap(b.id);
    assert(maps.findById(MindmapId(a.id)).root.linkedMindmap.isEmpty);

    assert(cmd.assignProject(a.id, AssignProjectRequest("")).projectId == "");
}
