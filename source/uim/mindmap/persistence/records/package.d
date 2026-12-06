/// Technical persistence models (JSON document schema, version 1).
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
}

struct MindmapRecord
{
    int schemaVersion = 1;
    string id;
    string title;
    string createdAt;
    string updatedAt;
    NodeRecord[] nodes;
}
