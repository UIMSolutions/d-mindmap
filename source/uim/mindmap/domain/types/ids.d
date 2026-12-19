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

    // Explicit value semantics: identifiers are equal if their strings are equal
    // (also inside arrays and as associative-array keys).
    bool opEquals(const T other) const @safe pure nothrow @nogc
    {
        return value == other.value;
    }

    size_t toHash() const @safe nothrow
    {
        return hashOf(value);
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

    // equality by content, not by string pointer
    string p = "xp"[1 .. $];
    const(NodeId)[] ids = [NodeId(p)];
    assert(ids == [NodeId("p")]);
    int[NodeId] aa = [NodeId("p"): 1];
    assert(NodeId(p) in aa);
}
