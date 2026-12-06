/// Maps domain objects to DTOs.
module uim.mindmap.application.dtos.dtomapper;

import std.algorithm : map;
import std.array : array;

import uim.mindmap.domain;
import uim.mindmap.application.dtos.mindmapdtos;

NodeDto toDto(MindmapNode n) @safe
{
    return NodeDto(n.id.value, n.parentId.value, n.text, n.position.x, n.position.y,
        n.color.hex, cast(string) n.shape, n.collapsed);
}

MindmapDto toDto(Mindmap m) @safe
{
    return MindmapDto(m.id.value, m.title, m.createdAt.toISOExtString,
        m.updatedAt.toISOExtString, m.nodes.map!(n => toDto(n)).array);
}

MindmapSummaryDto toSummaryDto(Mindmap m) @safe
{
    return MindmapSummaryDto(m.id.value, m.title, m.nodeCount,
        m.createdAt.toISOExtString, m.updatedAt.toISOExtString);
}
