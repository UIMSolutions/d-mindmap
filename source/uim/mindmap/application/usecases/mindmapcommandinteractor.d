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
        IMindmapEventPublisher _events;
        SysTime delegate() _clock;
    }

    this(IMindmapRepository repository, IMindmapEventPublisher events = null,
        SysTime delegate() clock = null)
    {
        _repository = repository;
        _events = events;
        _clock = clock !is null ? clock : () => Clock.currTime;
    }

    MindmapDto createMindmap(CreateMindmapRequest request)
    {
        auto m = new Mindmap(MindmapId.generate(), request.title, _clock());
        return commit(m);
    }

    MindmapDto renameMindmap(string mindmapId, RenameMindmapRequest request)
    {
        return change(mindmapId, (m, now) => m.rename(request.title, now));
    }

    void deleteMindmap(string mindmapId)
    {
        if (!_repository.remove(MindmapId(mindmapId)))
            throw new NotFoundException("Mindmap '" ~ mindmapId ~ "' nicht gefunden");
        if (_events !is null)
            _events.publish(mindmapId, "deleted", "");
    }

    MindmapDto addNode(string mindmapId, AddNodeRequest request)
    {
        return change(mindmapId, (m, now) {
            m.addChild(NodeId(request.parentId), request.text, Position(request.x, request.y), now);
        });
    }

    MindmapDto updateNode(string mindmapId, string nodeId, UpdateNodeRequest request)
    {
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
