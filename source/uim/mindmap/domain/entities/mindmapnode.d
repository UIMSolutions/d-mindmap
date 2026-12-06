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
    }

    this(NodeId id, NodeId parentId, string text, Position position, NodeColor color,
        NodeShape shape = NodeShape.rounded, bool collapsed = false) @safe
    {
        _id = id;
        _parentId = parentId;
        _text = text;
        _position = position;
        _color = color;
        _shape = shape;
        _collapsed = collapsed;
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
    }

    // Mutators are package-private: only the Mindmap aggregate root may change nodes,
    // so that its invariants (single root, no cycles, valid text) always hold.
    package(uim.mindmap.domain) @safe pure nothrow @nogc
    {
        void text(string value) { _text = value; }
        void position(Position value) { _position = value; }
        void color(NodeColor value) { _color = value; }
        void shape(NodeShape value) { _shape = value; }
        void collapsed(bool value) { _collapsed = value; }
        void parentId(NodeId value) { _parentId = value; }
    }
}
