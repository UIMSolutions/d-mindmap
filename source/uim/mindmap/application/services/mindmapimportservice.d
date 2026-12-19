/// Application service: imports documents as new mindmaps or as branches of existing ones.
module uim.mindmap.application.services.mindmapimportservice;

import std.datetime.systime : Clock, SysTime;
import std.string : strip;

import uim.mindmap.application.dtos;
import uim.mindmap.application.services.importers;
import uim.mindmap.application.usecases.common;
import uim.mindmap.domain;
import uim.mindmap.ports;

final class MindmapImportService : IMindmapImportService
{
    private
    {
        IMindmapRepository _repository;
        IProjectRepository _projects;
        IMindmapEventPublisher _events;
        SysTime delegate() _clock;
    }

    this(IMindmapRepository repository, IProjectRepository projects = null,
        IMindmapEventPublisher events = null, SysTime delegate() clock = null)
    {
        _repository = repository;
        _projects = projects;
        _events = events;
        _clock = clock !is null ? clock : () => Clock.currTime;
    }

    MindmapDto importAsNew(ImportRequest request)
    {
        auto outline = parse(request.format, request.fileName, request.content);
        checkSize(outline.size, 0);
        auto now = _clock();
        auto title = request.title.strip.length ? request.title : outline.text;
        auto m = new Mindmap(MindmapId.generate(), title, now, projectRef(_projects, request.projectId));
        bool positioned = outline.hasPosition || hasAnyPosition(outline);
        graft(m, m.root.id, outline, now, positioned);
        if (!positioned)
            m.applyPositions(computeLayout(m, LayoutKind.radial), now);
        return commit(m);
    }

    MindmapDto importInto(string mindmapId, ImportIntoRequest request)
    {
        auto m = loadOrThrow(_repository, mindmapId);
        auto parentId = NodeId(request.parentId);
        m.node(parentId); // existence check
        auto outline = parse(request.format, request.fileName, request.content);
        checkSize(outline.size, m.nodeCount);
        auto now = _clock();
        auto branch = m.addChild(parentId, outline.text, m.node(parentId).position, now);
        graft(m, branch.id, outline, now, false);
        m.applyPositions(computeBranchLayout(m, branch.id), now);
        return commit(m);
    }

private:
    OutlineNode parse(string format, string fileName, string content)
    {
        return parseImport(detectImportFormat(format, fileName, content), content);
    }

    static void checkSize(size_t importing, size_t existing)
    {
        if (importing + existing > maxNodesPerMindmap)
            throw new InvalidOperationException("err.import.tooLarge", [toStr(maxNodesPerMindmap)]);
    }

    static bool hasAnyPosition(OutlineNode n)
    {
        foreach (c; n.children)
            if (c.hasPosition || hasAnyPosition(c))
                return true;
        return false;
    }

    /// Adds the children of `src` below `parentId` (recursively) with their attributes.
    static void graft(Mindmap m, NodeId parentId, OutlineNode src, SysTime now, bool usePositions)
    {
        foreach (c; src.children)
        {
            auto pos = usePositions && c.hasPosition ? Position(c.x, c.y) : m.node(parentId).position;
            auto n = m.addChild(parentId, c.text, pos, now);
            if (!c.color.isNull)
                m.changeNodeColor(n.id, NodeColor.parse(c.color.get), false, now);
            if (!c.shape.isNull)
                m.changeNodeShape(n.id, parseNodeShape(c.shape.get), now);
            if (c.description.length)
                m.changeNodeDescription(n.id, c.description, now);
            graft(m, n.id, c, now, usePositions);
            if (c.collapsed && c.children.length)
                m.setCollapsed(n.id, true, now); // after the children: addChild expands the parent
        }
    }

    MindmapDto commit(Mindmap m)
    {
        _repository.save(m);
        if (_events !is null)
            _events.publish(m.id.value, "changed", m.updatedAt.toISOExtString);
        return toDto(m);
    }
}

private string toStr(size_t v)
{
    import std.conv : to;

    return v.to!string;
}

unittest
{
    import uim.mindmap.persistence.repositories.memorymindmaprepository;

    auto repo = new MemoryMindmapRepository;
    auto svc = new MindmapImportService(repo);

    auto dto = svc.importAsNew(ImportRequest("auto", "plan.md", "# Plan\n- A\n  - A1\n- B\n"));
    assert(dto.title == "Plan" && dto.nodes.length == 4);

    auto root = dto.nodes[0].id;
    auto merged = svc.importInto(dto.id, ImportIntoRequest(root, "opml", "",
        `<opml version="2.0"><body><outline text="X"><outline text="Y"/></outline></body></opml>`));
    assert(merged.nodes.length == 6);

    // lossless round trip through the native JSON format
    import uim.mindmap.application.services.mindmapexportservice : MindmapExportService;

    auto exporter = new MindmapExportService(repo, null);
    auto copy = svc.importAsNew(ImportRequest("auto", "", exporter.toJson(dto.id)));
    assert(copy.nodes.length == merged.nodes.length && copy.id != dto.id);
    foreach (i, n; copy.nodes)
    {
        assert(n.text == merged.nodes[i].text && n.color == merged.nodes[i].color);
        assert(n.x == merged.nodes[i].x && n.y == merged.nodes[i].y);
    }

    // descriptions survive OPML (`_note`) and JSON round trips
    auto withNote = svc.importAsNew(ImportRequest("opml", "", `<opml version="2.0"><body><outline text="R">` ~
        `<outline text="A" _note="Zeile 1&#10;Zeile 2"/></outline></body></opml>`));
    assert(withNote.nodes[1].description == "Zeile 1\nZeile 2");
    auto opmlCopy = svc.importAsNew(ImportRequest("opml", "", exporter.toOpml(withNote.id)));
    assert(opmlCopy.nodes[1].description == "Zeile 1\nZeile 2");
    auto jsonCopy = svc.importAsNew(ImportRequest("json", "", exporter.toJson(withNote.id)));
    assert(jsonCopy.nodes[1].description == "Zeile 1\nZeile 2");
}
