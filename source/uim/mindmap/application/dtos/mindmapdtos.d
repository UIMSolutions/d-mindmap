module uim.mindmap.application.dtos.mindmapdtos;

struct NodeDto
{
    string id;
    string parentId; // empty for the root
    string text;
    double x;
    double y;
    string color;
    string shape;
    bool collapsed;
    string description;
    string[] assigneeIds;
    string linkedMindmapId; // empty if the element links nowhere
}

struct MindmapDto
{
    string id;
    string title;
    string createdAt;
    string updatedAt;
    NodeDto[] nodes;
    string projectId; // empty if not assigned
}

struct MindmapSummaryDto
{
    string id;
    string title;
    size_t nodeCount;
    string createdAt;
    string updatedAt;
    string projectId;
    string projectName;
}

struct ExportSavedDto
{
    string path;
    string fileName;
    size_t bytes;
}

struct ProjectDto
{
    string id;
    string name;
    string description;
    string createdAt;
    string updatedAt;
    size_t mindmapCount;
}

struct PersonDto
{
    string id;
    string name;
    string email;
    string role;
    string initials;
    string createdAt;
    string updatedAt;
    size_t assignmentCount;
}

/// An element (of `mindmapId`) that links to another map.
struct BacklinkDto
{
    string mindmapId;
    string mindmapTitle;
    string nodeId;
    string nodeText;
}

/// An element a person is assigned to.
struct AssignmentDto
{
    string mindmapId;
    string mindmapTitle;
    string nodeId;
    string nodeText;
}

struct SearchHitDto
{
    /// "project" | "mindmap" | "node"
    string kind;
    string mindmapId;
    string mindmapTitle;
    string projectId;
    string projectName;
    string nodeId;
    string nodeText;
    /// Where the query matched: "name", "title", "text", "description", "assignee"
    string field;
    /// Excerpt around the match (plain text).
    string snippet;
}

struct SearchResultDto
{
    string query;
    string projectId;   // scope; empty = across all projects
    string projectName;
    SearchHitDto[] hits;
    bool truncated;
}
