/// Aggregate root: a mindmap with its tree of nodes.
module uim.mindmap.domain.entities.mindmap;

import std.algorithm : canFind, filter;
import std.array : array;
import std.datetime.systime : SysTime;

import uim.mindmap.domain.entities.mindmapnode;
public import uim.mindmap.domain.entities.textrules : maxTitleLength, maxNodeTextLength, maxDescriptionLength;
import uim.mindmap.domain.entities.textrules;
import uim.mindmap.domain.enumerations;
import uim.mindmap.domain.exceptions;
import uim.mindmap.domain.types;

enum size_t maxNodesPerMindmap = 5000;
enum size_t maxAssigneesPerNode = 50;

final class Mindmap
{
    private
    {
        MindmapId _id;
        string _title;
        ProjectId _projectId; // empty: not assigned to a project
        MindmapNode[] _nodes; // _nodes[0] is always the root
        SysTime _createdAt;
        SysTime _updatedAt;
    }

    /// Creates a new mindmap with a root node carrying the title.
    this(MindmapId id, string title, SysTime now, ProjectId projectId = ProjectId.init) @safe
    {
        _id = id;
        _title = validateTitle(title);
        _projectId = projectId;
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
        SysTime createdAt, SysTime updatedAt, ProjectId projectId = ProjectId.init) @safe
    {
        auto roots = nodes.filter!(n => n.isRoot).array;
        if (roots.length != 1)
            throw new ValidationException("err.singleRoot");
        auto m = new Mindmap();
        m._id = id;
        m._title = validateTitle(title);
        m._projectId = projectId;
        m._createdAt = createdAt;
        m._updatedAt = updatedAt;
        m._nodes = roots ~ nodes.filter!(n => !n.isRoot).array;
        foreach (n; m._nodes[1 .. $])
            if (m.indexOf(n.parentId) < 0)
                throw new ValidationException("err.unknownParent", [n.id.value]);
        return m;
    }

    // ---- queries ------------------------------------------------------------

    @safe
    {
        MindmapId id() const pure nothrow @nogc { return _id; }
        string title() const pure nothrow @nogc { return _title; }
        ProjectId projectId() const pure nothrow @nogc { return _projectId; }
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
                throw new NotFoundException("err.nodeNotFound", [nodeId.value]);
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

        /// Nodes linking to the mindmap `target`.
        MindmapNode[] nodesLinkingTo(MindmapId target)
        {
            return _nodes.filter!(n => n.linkedMindmap == target).array;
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

    /// Assigns the map to a project (empty id: no project). Existence of the
    /// project is checked by the application layer.
    void assignToProject(ProjectId projectId, SysTime now) @safe
    {
        _projectId = projectId;
        touch(now);
    }

    /// Adds a child below `parentId`. Colour is inherited from the branch,
    /// first-level branches get the next palette colour.
    MindmapNode addChild(NodeId parentId, string text, Position position, SysTime now) @safe
    {
        if (_nodes.length >= maxNodesPerMindmap)
            throw new InvalidOperationException("err.tooManyNodes");
        if (!position.isValid)
            throw new ValidationException("err.invalidPosition");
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

    /// Sets the (optional, multi-line) description of an element.
    void changeNodeDescription(NodeId nodeId, string description, SysTime now) @safe
    {
        node(nodeId).description = optionalText(description, maxDescriptionLength, "err.descriptionTooLong");
        touch(now);
    }

    /// Replaces the persons assigned to an element (duplicates are removed).
    /// Existence of the persons is checked by the application layer.
    void assignPersons(NodeId nodeId, PersonId[] persons, SysTime now) @safe
    {
        auto n = node(nodeId);
        PersonId[] unique;
        foreach (p; persons)
        {
            if (p.isEmpty)
                throw new ValidationException("err.personIdEmpty");
            if (!unique.canFind(p))
                unique ~= p;
        }
        if (unique.length > maxAssigneesPerNode)
            throw new ValidationException("err.tooManyAssignees");
        n.assignees = unique;
        touch(now);
    }

    /// Removes a person from all elements; returns true if anything changed.
    bool unassignPersonEverywhere(PersonId person, SysTime now) @safe
    {
        bool changed;
        foreach (n; _nodes)
            if (n.isAssigned(person))
            {
                n.assignees = n.assignees.filter!(a => a != person).array.dup;
                changed = true;
            }
        if (changed)
            touch(now);
        return changed;
    }

    /// Links an element to another mindmap (empty id removes the link).
    void linkNode(NodeId nodeId, MindmapId target, SysTime now) @safe
    {
        auto n = node(nodeId);
        if (target == _id)
            throw new InvalidOperationException("err.linkSelf");
        n.linkedMindmap = target;
        touch(now);
    }

    /// Removes all links pointing to `target` (e.g. after it was deleted); returns true if anything changed.
    bool unlinkMindmapEverywhere(MindmapId target, SysTime now) @safe
    {
        bool changed;
        foreach (n; _nodes)
            if (n.linkedMindmap == target)
            {
                n.linkedMindmap = MindmapId.init;
                changed = true;
            }
        if (changed)
            touch(now);
        return changed;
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
            throw new ValidationException("err.invalidPosition");
        node(nodeId).position = position;
        touch(now);
    }

    /// Attaches a node (with its subtree) to a new parent; cycles are rejected.
    void reparent(NodeId nodeId, NodeId newParentId, SysTime now) @safe
    {
        auto n = node(nodeId);
        if (n.isRoot)
            throw new InvalidOperationException("err.rootNotMovable");
        node(newParentId);
        if (subtreeIds(nodeId).canFind(newParentId))
            throw new InvalidOperationException("err.cycle");
        n.parentId = newParentId;
        touch(now);
    }

    /// Removes a node together with its whole subtree.
    void removeNode(NodeId nodeId, SysTime now) @safe
    {
        if (node(nodeId).isRoot)
            throw new InvalidOperationException("err.rootNotDeletable");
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
        return requireText(title, maxTitleLength, "err.titleEmpty", "err.titleTooLong");
    }

    static string validateText(string text) @safe
    {
        return requireText(text, maxNodeTextLength, "err.nodeTextEmpty", "err.nodeTextTooLong");
    }
}

unittest
{
    import std.datetime.systime : Clock;

    auto now = Clock.currTime;
    auto m = new Mindmap(MindmapId.generate(), "  Projekt  ", now);
    assert(m.title == "Projekt" && m.root.text == "Projekt");
    assert(m.projectId.isEmpty);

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

unittest
{
    import std.datetime.systime : Clock;

    auto now = Clock.currTime;
    auto m = new Mindmap(MindmapId.generate(), "Map", now, ProjectId("p1"));
    assert(m.projectId == ProjectId("p1"));
    auto a = m.addChild(m.root.id, "A", Position(1, 1), now);

    m.changeNodeDescription(a.id, "  Zeile 1\r\nZeile 2 ", now);
    assert(m.node(a.id).description == "Zeile 1\nZeile 2");

    auto alice = PersonId("alice"), bob = PersonId("bob");
    m.assignPersons(a.id, [alice, bob, alice], now);
    assert(m.node(a.id).assignees.length == 2);
    assert(m.unassignPersonEverywhere(alice, now));
    assert(m.node(a.id).assignees == [bob]);
    assert(!m.unassignPersonEverywhere(alice, now));

    auto other = MindmapId("other");
    m.linkNode(a.id, other, now);
    assert(m.nodesLinkingTo(other).length == 1);
    bool self;
    try m.linkNode(a.id, m.id, now);
    catch (InvalidOperationException e) self = e.key == "err.linkSelf";
    assert(self);
    assert(m.unlinkMindmapEverywhere(other, now) && !m.node(a.id).hasLink);

    m.assignToProject(ProjectId.init, now);
    assert(m.projectId.isEmpty);
}
