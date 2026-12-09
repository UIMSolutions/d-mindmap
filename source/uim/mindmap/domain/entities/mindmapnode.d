/// Entity: a single node (idea) inside a mindmap.
module uim.mindmap.domain.entities.mindmapnode;

import uim.mindmap.domain.types;
import uim.mindmap.domain.enumerations;

final class MindmapNode
{
    private
    {
        NodeId _id;
        NodeId _parentId; // empty for the root node
        string _text;
        Position _position;
        NodeColor _color;
        NodeShape _shape = NodeShape.rounded;
        bool _collapsed;
        string _description;      // free multi-line text, may be empty
        PersonId[] _assignees;    // persons responsible for / involved in this element
        MindmapId _linkedMindmap; // link to another mindmap, empty if none
    }

    this(NodeId id, NodeId parentId, string text, Position position, NodeColor color,
        NodeShape shape = NodeShape.rounded, bool collapsed = false, string description = null,
        PersonId[] assignees = null, MindmapId linkedMindmap = MindmapId.init) @safe
    {
        _id = id;
        _parentId = parentId;
        _text = text;
        _position = position;
        _color = color;
        _shape = shape;
        _collapsed = collapsed;
        _description = description;
        _assignees = assignees;
        _linkedMindmap = linkedMindmap;
    }

    @safe pure nothrow @nogc
    {
        NodeId id() const { return _id; }
        NodeId parentId() const { return _parentId; }
        bool isRoot() const { return _parentId.isEmpty; }
        string text() const { return _text; }
        Position position() const { return _position; }
        NodeColor color() const { return _color; }
        NodeShape shape() const { return _shape; }
        bool collapsed() const { return _collapsed; }
        string description() const { return _description; }
        const(PersonId)[] assignees() const { return _assignees; }
        MindmapId linkedMindmap() const { return _linkedMindmap; }
        bool hasLink() const { return !_linkedMindmap.isEmpty; }
    }

    bool isAssigned(PersonId person) const @safe pure nothrow @nogc
    {
        foreach (a; _assignees)
            if (a == person)
                return true;
        return false;
    }

    // Mutators are package-private: only the Mindmap aggregate root may change nodes,
    // so that its invariants (single root, no cycles, valid text) always hold.
    package(uim.mindmap.domain) @safe pure nothrow
    {
        void text(string value) { _text = value; }
        void position(Position value) { _position = value; }
        void color(NodeColor value) { _color = value; }
        void shape(NodeShape value) { _shape = value; }
        void collapsed(bool value) { _collapsed = value; }
        void parentId(NodeId value) { _parentId = value; }
        void description(string value) { _description = value; }
        void assignees(PersonId[] value) { _assignees = value; }
        void linkedMindmap(MindmapId value) { _linkedMindmap = value; }
    }
}
