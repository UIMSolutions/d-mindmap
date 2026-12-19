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
    r.projectId = m.projectId.value;
    r.createdAt = m.createdAt.toISOExtString;
    r.updatedAt = m.updatedAt.toISOExtString;
    r.nodes = m.nodes.map!(n => NodeRecord(n.id.value, n.parentId.value, n.text,
            n.position.x, n.position.y, n.color.hex, cast(string) n.shape, n.collapsed,
            n.description, n.assignees.map!(a => a.value.idup).array, n.linkedMindmap.value)).array;
    return r;
}

Mindmap toDomain(MindmapRecord r) @safe
{
    auto nodes = r.nodes.map!(n => new MindmapNode(NodeId(n.id), NodeId(n.parentId), n.text,
            Position(n.x, n.y), NodeColor.parse(n.color), parseNodeShape(n.shape), n.collapsed,
            n.description, n.assigneeIds.map!(a => PersonId(a)).array, MindmapId(n.linkedMindmapId))).array;
    return Mindmap.restore(MindmapId(r.id), r.title, nodes,
        SysTime.fromISOExtString(r.createdAt), SysTime.fromISOExtString(r.updatedAt), ProjectId(r.projectId));
}

ProjectRecord toRecord(Project p) @safe
{
    return ProjectRecord(1, p.id.value, p.name, p.description, p.createdAt.toISOExtString,
        p.updatedAt.toISOExtString);
}

Project toDomain(ProjectRecord r) @safe
{
    return Project.restore(ProjectId(r.id), r.name, r.description,
        SysTime.fromISOExtString(r.createdAt), SysTime.fromISOExtString(r.updatedAt));
}

PersonRecord toRecord(Person p) @safe
{
    return PersonRecord(1, p.id.value, p.name, p.email, p.role, p.createdAt.toISOExtString,
        p.updatedAt.toISOExtString);
}

Person toDomain(PersonRecord r) @safe
{
    return Person.restore(PersonId(r.id), r.name, r.email, r.role,
        SysTime.fromISOExtString(r.createdAt), SysTime.fromISOExtString(r.updatedAt));
}
