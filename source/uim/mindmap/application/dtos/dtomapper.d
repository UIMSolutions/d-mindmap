/// Maps domain objects to DTOs.
module uim.mindmap.application.dtos.dtomapper;

import std.algorithm : map;
import std.array : array;
import std.string : split, strip;
import std.uni : toUpper;
import std.utf : decode;

import uim.mindmap.domain;
import uim.mindmap.application.dtos.mindmapdtos;

NodeDto toDto(MindmapNode n) @safe
{
    return NodeDto(n.id.value, n.parentId.value, n.text, n.position.x, n.position.y,
        n.color.hex, cast(string) n.shape, n.collapsed, n.description,
        n.assignees.map!(a => a.value.idup).array, n.linkedMindmap.value);
}

MindmapDto toDto(Mindmap m) @safe
{
    return MindmapDto(m.id.value, m.title, m.createdAt.toISOExtString,
        m.updatedAt.toISOExtString, m.nodes.map!(n => toDto(n)).array, m.projectId.value);
}

MindmapSummaryDto toSummaryDto(Mindmap m, string projectName = null) @safe
{
    return MindmapSummaryDto(m.id.value, m.title, m.nodeCount,
        m.createdAt.toISOExtString, m.updatedAt.toISOExtString, m.projectId.value, projectName);
}

ProjectDto toDto(Project p, size_t mindmapCount) @safe
{
    return ProjectDto(p.id.value, p.name, p.description, p.createdAt.toISOExtString,
        p.updatedAt.toISOExtString, mindmapCount);
}

PersonDto toDto(Person p, size_t assignmentCount) @safe
{
    return PersonDto(p.id.value, p.name, p.email, p.role, initialsOf(p.name),
        p.createdAt.toISOExtString, p.updatedAt.toISOExtString, assignmentCount);
}

/// "Ada Lovelace" → "AL", "Ada" → "AD", "Émile" → "ÉM".
string initialsOf(string name) @safe
{
    dstring first(string word)
    {
        size_t i;
        return word.length ? [decode(word, i)] : ""d;
    }

    auto words = name.strip.split;
    if (words.length == 0)
        return "?";
    dstring r;
    if (words.length == 1)
    {
        import std.conv : to;
        import std.range : take;

        r = words[0].to!dstring.take(2).to!dstring;
    }
    else
        r = first(words[0]) ~ first(words[$ - 1]);
    import std.conv : to;

    return r.to!string.toUpper;
}

unittest
{
    assert(initialsOf("Ada Lovelace") == "AL");
    assert(initialsOf("ada") == "AD");
    assert(initialsOf("Émile van Zola") == "ÉZ");
}
