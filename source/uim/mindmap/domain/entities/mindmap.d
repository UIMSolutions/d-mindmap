/// Aggregate root: a mindmap with its tree of nodes.
module uim.mindmap.domain.entities.mindmap;

import std.algorithm : canFind, countUntil, filter, remove;
import std.array : array;
import std.datetime.systime : SysTime;
import std.string : strip;
import std.utf : count;

import uim.mindmap.domain.entities.mindmapnode;
import uim.mindmap.domain.enumerations;
import uim.mindmap.domain.exceptions;
import uim.mindmap.domain.types;

enum size_t maxTitleLength = 200;
enum size_t maxNodeTextLength = 1000;
enum size_t maxNodesPerMindmap = 5000;

final class Mindmap
{
    private
    {
        MindmapId _id;
        string _title;
        MindmapNode[] _nodes; // _nodes[0] is always the root
        SysTime _createdAt;
        SysTime _updatedAt;
    }

    /// Creates a new mindmap with a root node carrying the title.
    this(MindmapId id, string title, SysTime now) @safe
    {
        _id = id;
        _title = validateTitle(title);
        _createdAt = now;
        _updatedAt = now;
        _nodes ~= new MindmapNode(NodeId.generate(), NodeId.init, _title, Position(0, 0),
            NodeColor.parse("#1d273b"), NodeShape.pill);
    }

    private this() @safe
    {
    }

    /// Rebuilds an aggregate from persisted state, re-checking all invariants.
    static Mindmap restore(MindmapId id, string title, MindmapNode[] nodes,
        SysTime createdAt, SysTime updatedAt) @safe
    {
        auto roots = nodes.filter!(n => n.isRoot).array;
        if (roots.length != 1)
            throw new ValidationException("Eine Mindmap braucht genau einen Wurzelknoten");
        auto m = new Mindmap();
        m._id = id;
        m._title = validateTitle(title);
        m._createdAt = createdAt;
        m._updatedAt = updatedAt;
        m._nodes = roots ~ nodes.filter!(n => !n.isRoot).array;
        foreach (n; m._nodes[1 .. $])
            if (m.indexOf(n.parentId) < 0)
                throw new ValidationException("Knoten " ~ n.id.value ~ " hat einen unbekannten Elternknoten");
        return m;
    }

    // ---- queries ------------------------------------------------------------

    @safe
    {
        MindmapId id() const pure nothrow @nogc { return _id; }
        string title() const pure nothrow @nogc { return _title; }
        SysTime createdAt() const pure nothrow { return _createdAt; }
        SysTime updatedAt() const pure nothrow { return _updatedAt; }
        MindmapNode root() pure nothrow @nogc { return _nodes[0]; }
        MindmapNode[] nodes() pure nothrow @nogc { return _nodes; }
        size_t nodeCount() const pure nothrow @nogc { return _nodes.length; }

        bool hasNode(NodeId nodeId) const pure nothrow { return indexOf(nodeId) >= 0; }

        MindmapNode node(NodeId nodeId)
        {
            auto i = indexOf(nodeId);
            if (i < 0)
                throw new NotFoundException("Knoten '" ~ nodeId.value ~ "' nicht gefunden");
            return _nodes[i];
        }

        MindmapNode[] childrenOf(NodeId nodeId)
        {
            return _nodes.filter!(n => n.parentId == nodeId).array;
        }

        /// Ids of `nodeId` and all of its descendants.
        NodeId[] subtreeIds(NodeId nodeId)
        {
            NodeId[] result = [nodeId];
            for (size_t i = 0; i < result.length; i++)
                foreach (child; childrenOf(result[i]))
                    result ~= child.id;
            return result;
        }

        /// Depth of a node (root = 0).
        size_t depthOf(NodeId nodeId)
        {
            size_t depth;
            for (auto n = node(nodeId); !n.isRoot; n = node(n.parentId))
                depth++;
            return depth;
        }
    }

    // ---- commands -----------------------------------------------------------

    /// Renames the map; the root node mirrors the title.
    void rename(string title, SysTime now) @safe
    {
        _title = validateTitle(title);
        root.text = _title;
        touch(now);
    }

    /// Adds a child below `parentId`. Colour is inherited from the branch,
    /// first-level branches get the next palette colour.
    MindmapNode addChild(NodeId parentId, string text, Position position, SysTime now) @safe
    {
        if (_nodes.length >= maxNodesPerMindmap)
            throw new InvalidOperationException("Maximale Anzahl an Knoten erreicht");
        if (!position.isValid)
            throw new ValidationException("Ungültige Position");
        auto parent = node(parentId);
        NodeColor color = parent.isRoot
            ? NodeColor.parse(branchPalette[childrenOf(parentId).length % branchPalette.length])
            : parent.color;
        auto child = new MindmapNode(NodeId.generate(), parentId, validateText(text), position, color,
            parent.isRoot ? NodeShape.rounded : NodeShape.pill);
        parent.collapsed = false;
        _nodes ~= child;
        touch(now);
        return child;
    }

    void changeNodeText(NodeId nodeId, string text, SysTime now) @safe
    {
        auto n = node(nodeId);
        if (n.isRoot)
        {
            rename(text, now);
            return;
        }
        n.text = validateText(text);
        touch(now);
    }

    void changeNodeColor(NodeId nodeId, NodeColor color, bool wholeBranch, SysTime now) @safe
    {
        node(nodeId); // existence check
        foreach (id; wholeBranch ? subtreeIds(nodeId) : [nodeId])
            node(id).color = color;
        touch(now);
    }

    void changeNodeShape(NodeId nodeId, NodeShape shape, SysTime now) @safe
    {
        node(nodeId).shape = shape;
        touch(now);
    }

    void setCollapsed(NodeId nodeId, bool collapsed, SysTime now) @safe
    {
        node(nodeId).collapsed = collapsed;
        touch(now);
    }

    void moveNode(NodeId nodeId, Position position, SysTime now) @safe
    {
        if (!position.isValid)
            throw new ValidationException("Ungültige Position");
        node(nodeId).position = position;
        touch(now);
    }

    /// Attaches a node (with its subtree) to a new parent; cycles are rejected.
    void reparent(NodeId nodeId, NodeId newParentId, SysTime now) @safe
    {
        auto n = node(nodeId);
        if (n.isRoot)
            throw new InvalidOperationException("Der Wurzelknoten kann nicht verschoben werden");
        node(newParentId);
        if (subtreeIds(nodeId).canFind(newParentId))
            throw new InvalidOperationException("Ein Knoten kann nicht unter seinen eigenen Teilbaum gehängt werden");
        n.parentId = newParentId;
        touch(now);
    }

    /// Removes a node together with its whole subtree.
    void removeNode(NodeId nodeId, SysTime now) @safe
    {
        if (node(nodeId).isRoot)
            throw new InvalidOperationException("Der Wurzelknoten kann nicht gelöscht werden");
        auto doomed = subtreeIds(nodeId);
        _nodes = _nodes.filter!(n => !doomed.canFind(n.id)).array;
        touch(now);
    }

    /// Applies positions computed e.g. by a layout service.
    void applyPositions(const Position[NodeId] positions, SysTime now) @safe
    {
        foreach (n; _nodes)
            if (auto p = n.id in positions)
                n.position = *p;
        touch(now);
    }

private:
    ptrdiff_t indexOf(NodeId nodeId) const @safe pure nothrow
    {
        foreach (i, n; _nodes)
            if (n.id == nodeId)
                return i;
        return -1;
    }

    void touch(SysTime now) @safe pure nothrow
    {
        _updatedAt = now;
    }

    static string validateTitle(string title) @safe
    {
        auto t = title.strip;
        if (t.length == 0)
            throw new ValidationException("Der Titel darf nicht leer sein");
        if (t.count > maxTitleLength)
            throw new ValidationException("Der Titel ist zu lang");
        return t;
    }

    static string validateText(string text) @safe
    {
        auto t = text.strip;
        if (t.length == 0)
            throw new ValidationException("Der Knotentext darf nicht leer sein");
        if (t.count > maxNodeTextLength)
            throw new ValidationException("Der Knotentext ist zu lang");
        return t;
    }
}

unittest
{
    import std.datetime.systime : Clock;

    auto now = Clock.currTime;
    auto m = new Mindmap(MindmapId.generate(), "  Projekt  ", now);
    assert(m.title == "Projekt" && m.root.text == "Projekt");

    auto a = m.addChild(m.root.id, "A", Position(200, 0), now);
    auto a1 = m.addChild(a.id, "A1", Position(400, 0), now);
    auto b = m.addChild(m.root.id, "B", Position(-200, 0), now);
    assert(m.nodeCount == 4);
    assert(a.color != b.color, "first-level branches get distinct colours");
    assert(a1.color == a.color, "children inherit the branch colour");
    assert(m.depthOf(a1.id) == 2);

    // cycles are rejected
    bool rejected;
    try m.reparent(a.id, a1.id, now);
    catch (InvalidOperationException) rejected = true;
    assert(rejected);

    m.reparent(a1.id, b.id, now);
    assert(m.node(a1.id).parentId == b.id);

    m.removeNode(b.id, now);
    assert(m.nodeCount == 2 && !m.hasNode(a1.id));

    m.changeNodeText(m.root.id, "Neu", now);
    assert(m.title == "Neu");
}
