/// Converts between persistence records and domain aggregates.
module uim.mindmap.persistence.mappers;

import std.algorithm : map;
import std.array : array;
import std.datetime.systime : SysTime;

import uim.mindmap.domain;
import uim.mindmap.persistence.records;

MindmapRecord toRecord(Mindmap m) @safe
{
    MindmapRecord r;
    r.id = m.id.value;
    r.title = m.title;
    r.createdAt = m.createdAt.toISOExtString;
    r.updatedAt = m.updatedAt.toISOExtString;
    r.nodes = m.nodes.map!(n => NodeRecord(n.id.value, n.parentId.value, n.text,
            n.position.x, n.position.y, n.color.hex, cast(string) n.shape, n.collapsed)).array;
    return r;
}

Mindmap toDomain(MindmapRecord r) @safe
{
    auto nodes = r.nodes.map!(n => new MindmapNode(NodeId(n.id), NodeId(n.parentId), n.text,
            Position(n.x, n.y), NodeColor.parse(n.color), parseNodeShape(n.shape), n.collapsed)).array;
    return Mindmap.restore(MindmapId(r.id), r.title, nodes,
        SysTime.fromISOExtString(r.createdAt), SysTime.fromISOExtString(r.updatedAt));
}
