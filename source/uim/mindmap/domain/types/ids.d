/// Strongly typed identifiers for the mindmap domain.
module uim.mindmap.domain.types.ids;

import std.uuid : randomUUID;

private mixin template IdentifierBody(T)
{
    string value;

    /// Creates a new, random identifier.
    static T generate() @safe
    {
        return T(randomUUID().toString());
    }

    bool isEmpty() const @safe pure nothrow @nogc
    {
        return value.length == 0;
    }

    string toString() const @safe pure nothrow @nogc
    {
        return value;
    }
}

/// Identity of a mindmap aggregate.
struct MindmapId
{
    mixin IdentifierBody!MindmapId;
}

/// Identity of a node inside a mindmap.
struct NodeId
{
    mixin IdentifierBody!NodeId;
}

/// Identity of a project (groups mindmaps).
struct ProjectId
{
    mixin IdentifierBody!ProjectId;
}

/// Identity of a person (can be assigned to mindmap elements).
struct PersonId
{
    mixin IdentifierBody!PersonId;
}

unittest
{
    auto a = MindmapId.generate();
    auto b = MindmapId.generate();
    assert(!a.isEmpty);
    assert(a != b);
    assert(NodeId.init.isEmpty);
}
