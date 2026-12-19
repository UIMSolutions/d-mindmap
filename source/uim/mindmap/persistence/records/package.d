/// Technical persistence models (JSON document schema, version 2; version 1 documents load unchanged).
module uim.mindmap.persistence.records;

import vibe.data.serialization : optional;

struct NodeRecord
{
    string id;
    @optional string parentId;
    string text;
    double x = 0;
    double y = 0;
    @optional string color = "#206bc4";
    @optional string shape = "rounded";
    @optional bool collapsed;
    @optional string description;
    @optional string[] assigneeIds;
    @optional string linkedMindmapId;
}

struct MindmapRecord
{
    int schemaVersion = 2;
    string id;
    string title;
    @optional string projectId;
    string createdAt;
    string updatedAt;
    NodeRecord[] nodes;
}

struct ProjectRecord
{
    int schemaVersion = 1;
    string id;
    string name;
    @optional string description;
    string createdAt;
    string updatedAt;
}

struct PersonRecord
{
    int schemaVersion = 1;
    string id;
    string name;
    @optional string email;
    @optional string role;
    string createdAt;
    string updatedAt;
}
